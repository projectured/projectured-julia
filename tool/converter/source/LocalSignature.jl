# Local functions with `items...`. A closure of Giulia takes no list of arguments, so these arguments become one tuple.

"""
A local function with `items...`: its `definition`, its `name`, and the `count` of the arguments before `items...`.
"""
struct LocalSignature
    definition::Expr
    name::Symbol
    count::Int
end

"A use of a local function that needs its count of arguments at the run, so the function stays as it is."
struct KeptSignatureException <: Exception end

"""
The code of a method in which a local function has no `items...`: for `join_all(items...) = …`, the function takes one argument, and the call
`join_all(1, 2)` becomes `join_all((1, 2))`. The keywords stay. A function stays as it is when it is a value, when a call has a list before the
place of `items...`, and when the code changes the function.
"""
function change_local_signatures(names::ProgramNames, form)
    kept = Base.IdSet{Any}()
    while true
        block, row = find_local_signature(form, kept)
        row === nothing && return form
        changed = has_use_outside(form, block, row.name) ? block : try_change_signature(names, block, row)
        changed === block ? push!(kept, row.definition) : (form = replace_part(names, form, block, changed))
    end
end

"The first block with a local function of this kind that is not in `kept`, together with this function, or `nothing` two times. The last value of a block is no such place."
function find_local_signature(x, kept)
    x isa Expr && !(x.head in (:quote, :inert)) || return nothing, nothing
    for statement in (x.head === :block ? x.args[1:max(end - 1, 0)] : ())
        row = statement in kept ? nothing : read_local_signature(statement)
        row === nothing || return x, row
    end
    for part in x.args
        block, row = find_local_signature(part, kept)
        row === nothing || return block, row
    end
    return nothing, nothing
end

replace_part(names::ProgramNames, x, old, new) = x === old ? new : x isa Expr ? map_code(part -> replace_part(names, part, old, new), names, x) : x

function try_change_signature(names::ProgramNames, block::Expr, row::LocalSignature)
    return try
        map_code(part -> change_uses(names, part, row), names, block)
    catch exception
        exception isa KeptSignatureException || rethrow()
        block
    end
end

"The code with `change(part)` for each part. It stays the same object when no part changes, and a list from a rule keeps the type of its values."
function map_code(change, names::ProgramNames, x::Expr)
    parts = Any[change(part) for part in x.args]
    all(((part, old),) -> part === old, zip(parts, x.args)) && return x
    changed = Expr(x.head, parts...)
    x.head === :generator && (names.element_types[changed] = find_element_type(names, x))
    return changed
end

"Whether the code uses `name` outside of `block` and of each other block that defines a function with this name."
function has_use_outside(x, block::Expr, name::Symbol)
    x === name && return true
    x isa Expr && x !== block || return false
    x.head === :block && any(part -> is_local_function(part) && get_signature_call(part.args[1]).args[1] === name, x.args) && return false
    return any(part -> has_use_outside(part, block, name), x.head === :kw ? x.args[2:end] : x.args)
end

"The signature of the local function `x`, or `nothing` for other code, for a function that Giulia has in the same form, and for one with type parameters."
function read_local_signature(x)
    is_local_function(x) && !has_part(part -> get_head(part) === :where, x.args[1]) || return nothing
    name = get_signature_call(x.args[1]).args[1]
    arguments = filter(argument -> get_head(argument) !== :parameters, get_signature_arguments(x.args[1]))
    has_items = !isempty(arguments) && get_head(arguments[end]) === :... && arguments[end].args[1] isa Symbol
    has_default = any(argument -> get_head(argument) in (:kw, :...), arguments[1:end-1])
    return name isa Symbol && has_items && !has_default ? LocalSignature(x, name, length(arguments) - 1) : nothing
end

"The code in which each use of the function of `row` gives one tuple for `items...`, or a `KeptSignatureException`."
function change_uses(names::ProgramNames, x, row::LocalSignature)
    change(part) = change_uses(names, part, row)
    x === row.definition && return make_plain_function(change, row)
    x === row.name && throw(KeptSignatureException())
    x isa Expr && !(x.head in (:quote, :inert)) && mentions_name(x, (row.name,)) || return x
    keep_name(is_kept) = is_kept && throw(KeptSignatureException())
    if x.head === :call && x.args[1] === row.name
        return make_full_call(change, row, x.args[2:end])
    elseif x.head === :do && x.args[1].args[1] === row.name
        call = x.args[1]
        place = length(call.args) > 1 && get_head(call.args[2]) === :parameters ? 2 : 1
        return make_full_call(change, row, Any[call.args[2:place]; x.args[2]; call.args[place+1:end]])
    elseif x.head === :kw
        return map_code(part -> part === x.args[1] ? part : change(part), names, x)
    end
    keep_name(x.head in (:parameters, :local, :global) && any(==(row.name), x.args))
    keep_name((is_closure(x) || is_local_function(x)) && row.name in find_argument_names(x.args[1]))
    keep_name(is_local_function(x) && get_signature_call(x.args[1]).args[1] === row.name)
    keep_name((x.head === :(=) || haskey(COMPOUND_OPERATORS, x.head)) && !is_local_function(x) && row.name in find_names_of_argument(x.args[1]))
    return map_code(change, names, x)
end

"The definition of the function with one argument in the place of `items...`."
function make_plain_function(change, row::LocalSignature)
    replace_items(x) = get_head(x) === :call ? Expr(:call, row.name, x.args[2:end-1]..., x.args[end].args[1]) : Expr(x.head, replace_items(x.args[1]), x.args[2:end]...)
    return Expr(row.definition.head, replace_items(row.definition.args[1]), change(row.definition.args[2]))
end

"The call with one tuple for `items...`. The keywords stay in front, as the code of a call has them."
function make_full_call(change, row::LocalSignature, arguments)
    is_word(argument) = get_head(argument) in (:parameters, :kw)
    words = Any[change(argument) for argument in arguments if is_word(argument)]
    others = Any[change(argument) for argument in arguments if !is_word(argument)]
    length(others) >= row.count && !any(argument -> get_head(argument) === :..., others[1:row.count]) || throw(KeptSignatureException())
    return Expr(:call, row.name, words..., others[1:row.count]..., Expr(:tuple, others[row.count+1:end]...))
end
