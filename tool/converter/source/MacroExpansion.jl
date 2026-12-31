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
    expanded = try
        Base.invokelatest(macroexpand, owner, marked)
    catch
        return remove_hints(expand_each_macro(owner, marked))
    end
    return remove_hints(expanded)
end

has_macro_call(x) = x isa Expr && (x.head === :macrocall || x.head !== :quote && any(has_macro_call, x.args))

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
starts_task(x) = get_head(x) === :call && length(x.args) == 2 && x.args[1] == GlobalRef(Base, :schedule) && get_head(x.args[2]) === :call && x.args[2].args[1] == GlobalRef(Core, :Task)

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
        name === Symbol("@raw_str") && return arguments[1]
        name === Symbol("@MIME_str") && return Expr(:curly, GlobalRef(Base, :MIME), QuoteNode(Symbol(arguments[1])))
        # `JumpText.jl` knows some of the jumps, and each other one is a form that Giulia does not have.
        name === Symbol("@goto") && return Expr(:symbolicgoto, arguments...)
        name === Symbol("@label") && length(arguments) == 1 && return Expr(:symboliclabel, arguments...)
        name === Symbol("@cmd") && return Expr(:call, LibraryMacro(name), list_command_words(owner, x)...)
        # `@async value` is a task with a function without arguments, and `@lock` is a `try` with a `finally`.
        name === Symbol("@async") && length(arguments) == 1 && !has_interpolation(arguments[1]) &&
            return Expr(:call, GlobalRef(Base, :schedule), Expr(:call, GlobalRef(Core, :Task), Expr(:->, Expr(:tuple), Expr(:block, arguments[1]))))
        # With one thread, `Threads.@spawn value` starts such a task too. The first of two arguments names a group of threads.
        name === Symbol("@spawn") && rules.has_one_thread && !isempty(arguments) && !has_interpolation(arguments[end]) &&
            return mark_library_macros(rules, owner, Expr(:macrocall, GlobalRef(Base, Symbol("@async")), x.args[2], x.args[end]))
        name === Symbol("@sync") && length(arguments) == 1 && return make_waiting_block(arguments[1])
        # The tasks of a program share one thread, so a plain field gives what an atomic field gives.
        name === Symbol("@atomic") && length(arguments) == 1 && is_plain_atomic(arguments[1]) && return arguments[1]
        name === Symbol("@static") && length(x.args) == 3 && return mark_library_macros(rules, owner, take_static_branch(owner, x.args[3]))
        expanded = name in EXPANDED_MACROS ? expand_macro(owner, Expr(:macrocall, x.args[1], x.args[2], arguments...)) : nothing
        expanded === nothing || return something(expanded)
        # The place of the call says which folder `@__DIR__` gives.
        name === Symbol("@__DIR__") && return Expr(:call, LibraryMacro(name), x.args[2])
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
change of a field, such as `x.count += value()`, is none of them: with `@atomic`, no other task runs
between its read and its write.
"""
is_plain_atomic(x) = get_head(x) === :(::) || is_field(x) || get_head(x) === :(=) && is_field(x.args[1])
is_field(x) = get_head(x) === :. && length(x.args) == 2 && x.args[2] isa QuoteNode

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
