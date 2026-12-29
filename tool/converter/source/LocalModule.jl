# Local names of modules and of types. A module is no value in Giulia, so the code reads each name from the module and not from the local name.
# A call of a type in a variable needs a list of the types that the variable can have, so the code names the type.

"""
The code of a method without its local names of modules: `tools = Kernel.Tools; tools.run(1)` becomes the call of `run` of the module. A name
stays as it is when it has another value too, and when the code uses it in another way than `tools.run`, `isdefined(tools, :run)` and
`Base.isexported(tools, :run)`. Julia answers the two questions here, because the names of a module do not change in a run. In the same way,
`Row = Kernel.TableRow; Row(1)` becomes the call of the type.
"""
function open_local_modules(names::ProgramNames, owner::Module, form)
    get_head(form) in (:function, :(=)) && length(form.args) == 2 || return form
    c = Conversion(names, owner)
    foreach(name -> c.locals[name] = "", [find_argument_names(form.args[1]); find_scope_names(form.args[2]; is_deep = true).assigned])
    values = Dict{Symbol, Vector{Any}}()
    collect_module_names!(values, c, form.args[2])
    for (name, modules) in values
        allequal(modules) && first(modules) !== nothing || continue
        if first(modules) isa Type
            count_name(form.args[1], name) == 0 && count_writes(form.args[2], name) == length(modules) && (form = replace_type_name(names, form, name, first(modules)))
            continue
        end
        count_name(form, name) == length(modules) + count_module_uses(form.args[2], name, first(modules)) || continue
        form = replace_module_name(names, form, name, first(modules))
    end
    return form
end

"Write down the module or the type that each statement such as `tools = Kernel.Tools` gives to a name, and `nothing` for another value. The last value of a block is no such statement."
function collect_module_names!(values, c::Conversion, x)
    x isa Expr && !(x.head in (:quote, :inert)) || return nothing
    for statement in (x.head === :block ? x.args[1:max(end - 1, 0)] : ())
        get_head(statement) === :(=) && statement.args[1] isa Symbol || continue
        meaning = find_global(c, statement.args[2])
        push!(get!(values, statement.args[1], Any[]), meaning !== nothing && (meaning.kind === :module || meaning.kind === :type) ? meaning.value : nothing)
    end
    foreach(part -> collect_module_names!(values, c, part), x.args)
    return nothing
end

"Whether `x` is `name.field`."
is_name_field(x, name::Symbol) = is_field(x) && x.args[1] === name

"The answer of Julia when `x` is `isdefined(name, :field)` or `Base.isexported(name, :field)` for the module `owner`, or `nothing` for other code."
function answer_name_question(x, name::Symbol, owner::Module)
    get_head(x) === :call && length(x.args) == 3 && x.args[2] === name && x.args[3] isa QuoteNode || return nothing
    question = x.args[1] === :isdefined ? isdefined : x.args[1] == :(Base.isexported) ? Base.isexported : return nothing
    return Base.invokelatest(question, owner, x.args[3].value)
end

count_module_uses(x, name::Symbol, owner::Module)::Int =
    is_name_field(x, name) || answer_name_question(x, name, owner) !== nothing ? 1 : x isa Expr ? sum(part -> count_module_uses(part, name, owner), x.args; init = 0) : 0

"The code `x` without the statements that give `name` its module, and with `owner` in the place of the name."
function replace_module_name(names::ProgramNames, x, name::Symbol, owner::Module)
    is_name_field(x, name) && return GlobalRef(owner, x.args[2].value)
    answer = answer_name_question(x, name, owner)
    answer === nothing || return answer
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    is_name_statement(statement) = get_head(statement) === :(=) && statement.args[1] === name
    x.head === :block && any(is_name_statement, x.args) && (x = Expr(:block, filter(!is_name_statement, x.args)...))
    return map_code(part -> replace_module_name(names, part, name, owner), names, x)
end

"How many times the code `x` gives the variable `name` a value, also as an argument of a closure."
function count_writes(x, name::Symbol)::Int
    names = ScopeNames(true, Symbol[], Set{Symbol}())
    visit_scope!(names, x)
    return count(==(name), names.assigned)
end

"The code `x` without the statements that give `name` its type, and with the type in the place of the name."
function replace_type_name(names::ProgramNames, x, name::Symbol, type)
    x === name && return GlobalRef(parentmodule(type), nameof(type))
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    is_name_statement(statement) = get_head(statement) === :(=) && statement.args[1] === name
    x.head === :block && any(is_name_statement, x.args) && (x = Expr(:block, filter(!is_name_statement, x.args)...))
    x.head === :. && length(x.args) == 2 && x.args[2] isa QuoteNode && return Expr(:., replace_type_name(names, x.args[1], name, type), x.args[2])
    x.head === :kw && return Expr(:kw, x.args[1], replace_type_name(names, x.args[2], name, type))
    return map_code(part -> replace_type_name(names, part, name, type), names, x)
end
