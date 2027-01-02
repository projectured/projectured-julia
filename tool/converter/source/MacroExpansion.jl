# Expands the macros of the program with Julia. A macro of a library stays as a mark,
# so the report names it and does not show the code that it makes.

"Stands in the place of a macro of a library. The other parts of the call follow it."
struct LibraryMacro
    name::Symbol
end

"Stands in the place of a macro that does not expand after the load of its module."
struct UnexpandedMacro
    name::Symbol
end

"""
The macros of Julia whose code has only forms that the converter knows, so Julia expands them. `@nexprs` and `@ntuple` write one piece of code some times.
"""
const EXPANDED_MACROS = Set{Symbol}(Symbol.(("@NamedTuple", "@lock", "@nexprs", "@ntuple")))

"The module at the root of `owner`."
function find_root_module(owner::Module)
    while parentmodule(owner) !== owner && parentmodule(owner) !== Main
        owner = parentmodule(owner)
    end
    return owner
end

"The package of the program that has the module `owner`, or `nothing`. A package can be a module inside of another one, such as `Base.JuliaSyntax`."
function find_own_package(rules::ProgramRules, owner::Module)
    while !(owner in rules.packages)
        parentmodule(owner) === owner && return nothing
        owner = parentmodule(owner)
    end
    return owner
end

is_own_module(rules::ProgramRules, owner::Module) = find_own_package(rules, owner) !== nothing || is_foreign_module(rules, owner) || owner === OpenTypeModule

function is_own_macro(rules::ProgramRules, owner::Module, callee)
    value = try
        Base.invokelatest(Core.eval, owner, callee)
    catch
        return false
    end
    return value isa Function && is_own_module(rules, parentmodule(value))
end

"Whether the name of a macro has a value in the module. A mark of this converter stands for a macro of the library."
is_known_macro(owner::Module, callee) = !(callee isa Symbol) || Base.invokelatest(isdefined, owner, callee)

"The form without the macros of the program, or with a mark when a macro does not expand."
function expand_macros(rules::ProgramRules, owner::Module, form)
    marked = mark_library_macros(rules, owner, mark_refused_checks(rules, owner, form))
    has_macro_call(marked) || return marked
    marked = mark_inner_macros(rules, owner, marked)
    expanded = try
        Base.invokelatest(macroexpand, owner, marked)
    catch
        return remove_hints(expand_each_macro(owner, marked))
    end
    return remove_hints(expanded)
end

"""
Whether the converter knows the macro `name` of Julia also in the code that a macro of the program writes: a line of the log, as from `@warnv 1 "a message"` of a
package, and a task, as from `@spawn_interactive run(job)`.
"""
is_inner_macro(name) = name in LOG_MACROS || name === Symbol("@spawn")

"""
The form with the code of each macro of the program that writes a macro of `is_inner_macro`, which gets its mark there. Only a macro behind `esc` gets it: it then
stands in the code around the macro of the program, and the names in it have their meaning there. Julia expands each other macro.
"""
function mark_inner_macros(rules::ProgramRules, owner::Module, x)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    if x.head === :macrocall && is_own_macro(rules, owner, x.args[1])
        code = try
            Base.invokelatest(Base.invokelatest(Core.eval, owner, x.args[1]), x.args[2], owner, x.args[3:end]...)
        catch
            return x
        end
        is_marked(part) = get_head(part) === :macrocall && is_inner_macro(get_macro_name(part.args[1]))
        mark(part, is_escaped) = !(part isa Expr) || part.head in (:quote, :inert) ? part :
            is_escaped && is_marked(part) ? mark_library_macros(rules, owner, name_log_line(part, x.args[2])) : Expr(part.head, Any[mark(inner, is_escaped || part.head === :escape) for inner in part.args]...)
        marked = mark(code, false)
        source = parentmodule(Base.invokelatest(Core.eval, owner, x.args[1]))
        return marked == code ? x : Expr(Symbol("hygienic-scope"), marked, source, x.args[2])
    end
    parts = Any[mark_inner_macros(rules, owner, part) for part in x.args]
    return all(place -> parts[place] === x.args[place], eachindex(parts)) ? x : Expr(x.head, parts...)
end

"""
The line `x` of the log with a name that also has the line of the call around it. A logger counts the lines with one name for `maxlog`, and Julia gives each
call of a macro a line with a name of its own.
"""
function name_log_line(x::Expr, around)
    get_macro_name(x.args[1]) in LOG_MACROS && around isa LineNumberNode && x.args[2] isa LineNumberNode || return x
    any(part -> get_head(part) === :(=) && part.args[1] === :_id, x.args) && return x
    name = Symbol(first(splitext(basename(string(around.file)))), "_", around.line, "_", x.args[2].line)
    return Expr(:macrocall, x.args..., Expr(:(=), :_id, QuoteNode(name)))
end

"Whether Julia must still expand a part of the form. The code of a macro of the program can be there already, with the marks for the meaning of its names."
has_macro_call(x) = x isa Expr && (x.head in (:macrocall, Symbol("hygienic-scope")) || x.head !== :quote && any(has_macro_call, x.args))

"""
The form in which each macro call expands alone, with a mark for each one that throws. The test of a macro can have a
call that must throw, and the other macros of the same function still expand.
"""
function expand_each_macro(owner::Module, x)
    x isa Expr && x.head !== :quote || return x
    x.head === :macrocall || return Expr(x.head, map(part -> expand_each_macro(owner, part), x.args)...)
    return try
        Base.invokelatest(macroexpand, owner, x)
    catch
        Expr(:call, UnexpandedMacro(get_macro_name(x.args[1])))
    end
end

"The code that the macro call `x` makes, or `nothing` when the macro does not take its arguments, such as `@nexprs N code` with a count that only the run knows."
function expand_macro(owner::Module, x)
    return try
        Some(Base.invokelatest(macroexpand, owner, x))
    catch
        nothing
    end
end

"""
The code that `@static x` stands for on the computer that converts. Julia computes the condition of an `if`, an `&&` or an `||` when it reads the
code, and only the code of the chosen branch must have a meaning there. A condition inside of that branch belongs to the run.
"""
function take_static_branch(owner::Module, x)
    head = get_head(x)
    is_true = Base.invokelatest(Core.eval, owner, x.args[1])::Bool
    xor(is_true, head === :||) && return x.args[2]
    length(x.args) == 3 && return get_head(x.args[3]) === :elseif ? take_static_branch(owner, x.args[3]) : x.args[3]
    return head in (:if, :elseif) ? nothing : is_true
end

"Whether `x` is the code that starts a task for `@async` and `@spawn`."
starts_task(x) = get_head(x) === :call && length(x.args) == 2 && x.args[1] == GlobalRef(Base, :schedule) && get_head(x.args[2]) === :call && x.args[2].args[1] in (GlobalRef(Core, :Task), SPAWNED_TASK)

"The name of the type of a task in the code of a `Threads.@spawn`. It is the same type as the one of `@async`, and the other module tells the two macros apart."
const SPAWNED_TASK = GlobalRef(Threads, :Task)

"The code that starts a task of the type `type` for `value`. A pool of threads, such as `:default`, stands as a value without a use before it."
make_started_task(type::GlobalRef, value, pool...) = Expr(:call, GlobalRef(Base, :schedule), Expr(:call, type, Expr(:->, Expr(:tuple), Expr(:block, pool..., value))))

"Whether `x` is the code of an `@sync`, which waits for its tasks itself."
is_waiting_block(x) = get_head(x) === :let && get_head(x.args[2]) === :block &&
    any(part -> get_head(part) === :call && part.args[1] == GlobalRef(Base, :sync_end), x.args[2].args)

"""
The code of `@sync x`. In Julia, the tasks that `x` starts with `@async` and `@spawn` go into a channel, and `Base.sync_end` waits for
them. Here a list has the tasks. The macros in `x` have their code already. A task belongs to the nearest `@sync` around its text, also when
a closure starts it, and a task that a called function starts belongs to no block.
"""
function make_waiting_block(x)
    tasks, value = gensym("tasks"), gensym("value")
    keep_tasks(part) = part isa Expr && part.head !== :quote ? Expr(part.head, map(add_task, part.args)...) : part
    add_task(part) = is_waiting_block(part) ? part : starts_task(part) ? Expr(:call, GlobalRef(Base, :last), Expr(:call, GlobalRef(Base, :push!), tasks, keep_tasks(part))) : keep_tasks(part)
    wait_for_end = Expr(:call, GlobalRef(Base, :sync_end), tasks)
    body = get_head(x) in (:for, :while) ? (add_task(x), wait_for_end, nothing) : (Expr(:(=), value, add_task(x)), wait_for_end, value)
    return Expr(:let, Expr(:block, Expr(:(=), tasks, Expr(:ref, GlobalRef(Core, :Task)))), Expr(:block, body...))
end

function mark_library_macros(rules::ProgramRules, owner::Module, x)
    x isa Expr || return x
    x.head === :quote && return x
    if x.head === :macrocall
        name = get_macro_name(x.args[1])
        # A macro without a definition is a word that the macro around it reads. Alone, it does not expand.
        is_known_macro(owner, x.args[1]) || return x
        arguments = Any[mark_library_macros(rules, owner, argument) for argument in x.args[3:end]]
        is_own_macro(rules, owner, x.args[1]) && return Expr(:macrocall, x.args[1], x.args[2], arguments...)
        # `@doc name` is the documentation of `name`, and `@doc text definition` is the definition.
        name in HINT_MACROS && length(arguments) > (name === Symbol("@doc")) && return arguments[end]
        # A hint can stand alone in the body of a method, such as `Base.@_inline_meta`.
        name in BODY_HINTS && return nothing
        name === Symbol("@raw_str") && return arguments[1]
        name === Symbol("@v_str") && return VersionNumber(arguments[1])
        name === Symbol("@dateformat_str") && return Expr(:call, GlobalRef(Dates, :DateFormat), arguments[1])
        name === Symbol("@isdefined") && return Expr(:isdefined, arguments...)
        name === Symbol("@MIME_str") && return Expr(:curly, GlobalRef(Base, :MIME), QuoteNode(Symbol(arguments[1])))
        # `JumpText.jl` knows some of the jumps, and each other one is a form that Giulia does not have.
        name === Symbol("@goto") && return Expr(:symbolicgoto, arguments...)
        name === Symbol("@label") && length(arguments) == 1 && return Expr(:symboliclabel, arguments...)
        name === Symbol("@isdefined") && return Expr(:isdefined, arguments...)
        name === Symbol("@cmd") && return Expr(:call, LibraryMacro(name), list_command_words(owner, x)...)
        # Only an address of the version 6 has a colon.
        name === Symbol("@ip_str") && return Expr(:call, GlobalRef(Sockets, ':' in arguments[1] ? :IPv6 : :IPv4), arguments[1])
        # `@async value` is a task with a function without arguments, and `@lock` is a `try` with a `finally`.
        name === Symbol("@async") && length(arguments) == 1 && !has_interpolation(arguments[1]) &&
            return make_started_task(GlobalRef(Core, :Task), arguments[1])
        # With one thread, `Threads.@spawn value` starts such a task too. The first of two arguments names a pool of threads.
        name === Symbol("@spawn") && rules.has_one_thread && !isempty(arguments) && !has_interpolation(arguments[end]) &&
            return make_started_task(SPAWNED_TASK, arguments[end], filter(pool -> pool isa QuoteNode, arguments[1:end-1])...)
        # A macro of the program, such as `@samethreadpool_spawn` of a package, can start a task too.
        name === Symbol("@sync") && length(arguments) == 1 && return make_waiting_block(mark_inner_macros(rules, owner, arguments[1]))
        name === Symbol("@atomic") && length(arguments) == 1 && is_plain_atomic(arguments[1]) && return mark_atomic_field(arguments[1])
        name === Symbol("@static") && length(x.args) == 3 && return mark_library_macros(rules, owner, take_static_branch(owner, x.args[3]))
        expanded = name in EXPANDED_MACROS ? expand_macro(owner, Expr(:macrocall, x.args[1], x.args[2], arguments...)) : nothing
        expanded === nothing || return something(expanded)
        # The place of the call says which folder `@__DIR__` gives.
        name === Symbol("@__DIR__") && return Expr(:call, LibraryMacro(name), x.args[2])
        name === Symbol("@__FILE__") && x.args[2] isa LineNumberNode && return abspath(string(x.args[2].file))
        name === Symbol("@__LINE__") && x.args[2] isa LineNumberNode && return x.args[2].line
        # A line of the log has the place of its code.
        (name in LOG_MACROS || name === LOG_CHECK_MACRO) && return Expr(:call, LibraryMacro(name), something(x.args[2], LineNumberNode(0, :none)), arguments...)
        return Expr(:call, LibraryMacro(name), arguments...)
    end
    return Expr(x.head, Any[mark_library_macros(rules, owner, argument) for argument in x.args]...)
end

"""
The code `form` of the module `owner` with the name of this module in the place of `@__MODULE__`. A package on top of all others has its own name
inside. The hash of a definition is that of the code with the macro.
"""
function name_own_module(owner::Module, form)
    form isa Expr || return form
    form.head === :call && form.args[1] === LibraryMacro(Symbol("@__MODULE__")) && return GlobalRef(parentmodule(owner), nameof(owner))
    parts = Any[name_own_module(owner, part) for part in form.args]
    return all(place -> parts[place] === form.args[place], eachindex(parts)) ? form : Expr(form.head, parts...)
end

"The words of a literal command, as Julia splits its text. Each word is a tuple with its texts and its values."
list_command_words(owner::Module, x) =
    [Expr(:tuple, (part isa AbstractString ? String(part) : part for part in word.args)...) for word in Base.invokelatest(macroexpand, owner, x).args[end].args]

"""
Whether the form behind `@atomic` is the field of a struct, a read of a field or a write of a field. A
change of a field, such as `x.count += value()`, is none of them: Giulia takes only a variable or a literal
as the value of a change.
"""
is_plain_atomic(x) = get_head(x) === :(::) || is_field(x) || get_head(x) === :(=) && is_field(x.args[1])
is_field(x) = get_head(x) === :. && length(x.args) == 2 && x.args[2] isa QuoteNode

"""
The form behind `@atomic` with a mark at the field of a struct, or at the place of a write. A read has no mark, because a plain read of such a field is allowed and
gives the same value. The text of the source keeps its `@atomic` there.
"""
mark_atomic_field(x) = get_head(x) === :(::) ? Expr(:atomic, x) : get_head(x) === :(=) ? Expr(:(=), Expr(:atomic, x.args[1]), x.args[2]) : x

"Whether a form has a value behind a dollar sign, which a macro computes before the code around it."
has_interpolation(x) = x isa Expr && (x.head === :$ || !(x.head in (:quote, :inert)) && any(has_interpolation, x.args))

"The form without the notes that a macro leaves for the compiler of Julia."
function remove_hints(x)
    x isa Expr || return x
    x.head in (:quote, :inert) && return x
    arguments = Any[remove_hints(argument) for argument in x.args if !is_hint(argument)]
    x.head === :escape && return arguments[1]
    return Expr(x.head, arguments...)
end

is_hint(x) = get_head(x) in (:meta, :inbounds, :loopinfo, :aliasscope, :popaliasscope, :inline, :noinline)
