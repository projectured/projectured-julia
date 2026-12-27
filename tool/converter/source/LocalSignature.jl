# Local functions with keywords or with `items...`. A closure of Giulia has neither. So each keyword becomes an argument before the others,
# and the arguments of `items...` become one tuple.

"""
A local function with keywords or with `items...`: its `definition`, its `name` and its `keywords`, each with the name, the type or
`nothing`, and the default value or `nothing`. `rest` is the name behind `options...`, or `nothing`. `count` is the count of the other
arguments without `items...`, or -1 when some of them have a default value. `has_items` says whether the last argument is `items...`.
"""
struct LocalSignature
    definition::Expr
    name::Symbol
    keywords::Vector{NamedTuple{(:name, :type, :default), Tuple{Symbol, Any, Any}}}
    rest::Union{Symbol, Nothing}
    count::Int
    has_items::Bool
end

"A use of a local function that needs its keywords or its count of arguments at the run, so the function stays as it is."
struct KeptSignatureException <: Exception end

"""
The code of a method in which a local function has no keyword and no `items...`: `place(at; size = 2) = …` becomes `place(size, at) = …`,
and its call `place(1)` becomes `place(2, 1)`. For `join_all(items...) = …`, the call `join_all(1, 2)` becomes `join_all((1, 2))`. A default
value that is no literal stands in the function, and the call gives `NoKeyword()`. A function stays as it is when a call has keywords
that only the run knows, and when the code changes the function.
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
    name, arguments = get_signature_call(x.args[1]).args[1], get_signature_arguments(x.args[1])
    has_keywords = !isempty(arguments) && get_head(arguments[1]) === :parameters
    has_items = !isempty(arguments) && get_head(arguments[end]) === :... && arguments[end].args[1] isa Symbol
    name isa Symbol && (has_keywords || has_items) || return nothing
    keywords, rest = LocalSignature.types[3](), nothing
    for argument in (has_keywords ? arguments[1].args : ())
        if get_head(argument) === :...
            argument.args[1] isa Symbol || return nothing
            rest = argument.args[1]
            continue
        end
        target, default = get_head(argument) === :kw ? argument.args : (argument, nothing)
        target, type = get_head(target) === :(::) && length(target.args) == 2 ? target.args : (target, nothing)
        target isa Symbol || return nothing
        push!(keywords, (name = target, type = type, default = get_head(argument) === :kw ? Some(default) : nothing))
    end
    others = arguments[(has_keywords ? 2 : 1):(has_items ? end - 1 : end)]
    has_default = any(argument -> get_head(argument) in (:kw, :...), others)
    has_items && has_default && return nothing
    return LocalSignature(x, name, keywords, rest, has_default ? -1 : length(others), has_items)
end

"Whether a call can compute the value: it is the same at each place."
is_literal_value(x) = x isa Union{Number, String, Char, QuoteNode, Nothing} || x === :nothing || x isa GlobalRef && x.name === :nothing

"The code in which each use of the function of `row` gives all its keywords, or a `KeptSignatureException`."
function change_uses(names::ProgramNames, x, row::LocalSignature)
    change(part) = change_uses(names, part, row)
    x === row.definition && return make_plain_function(change, row)
    x === row.name && return make_plain_closure(row)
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

"The definition of the function with its keywords as the first arguments, and with one argument in the place of `items...`."
function make_plain_function(change, row::LocalSignature)
    signature, body = row.definition.args[1], change(row.definition.args[2])
    add_type(name, type) = type === nothing ? name : Expr(:(::), name, type)
    first_arguments = Any[]
    for keyword in reverse(row.keywords)
        is_given = keyword.default === nothing || is_literal_value(something(keyword.default))
        argument = is_given ? keyword.name : gensym(keyword.name)
        pushfirst!(first_arguments, is_given ? add_type(argument, keyword.type) : argument)
        is_given && continue
        is_missing = Expr(:call, GlobalRef(Core, :(===)), argument, Expr(:support, "NoKeyword"))
        value = Expr(:if, is_missing, change(something(keyword.default)), argument)
        body = Expr(:let, Expr(:block, Expr(:(=), keyword.name, add_type(value, keyword.type))), Expr(:block, body))
    end
    row.rest === nothing || push!(first_arguments, row.rest)
    others = Any[change(argument) for argument in get_signature_arguments(signature) if get_head(argument) !== :parameters]
    row.has_items && (others[end] = others[end].args[1])
    replace_call(x) = get_head(x) === :call ? Expr(:call, row.name, first_arguments..., others...) : Expr(x.head, replace_call(x.args[1]), x.args[2:end]...)
    return Expr(row.definition.head, replace_call(signature), body)
end

"The function as a value: a closure that gives each keyword its default value."
function make_plain_closure(row::LocalSignature)
    (row.count < 0 || row.has_items) && throw(KeptSignatureException())
    names = Any[gensym("argument") for _ in 1:row.count]
    return Expr(:->, Expr(:tuple, names...), Expr(:block, make_full_call(identity, row, names)))
end

"The call with a value for each keyword before the other arguments, and with one tuple for `items...`. The values are computed in the order of Julia."
function make_full_call(change, row::LocalSignature, arguments)
    is_word(argument) = get_head(argument) in (:parameters, :kw)
    others = Any[change(argument) for argument in arguments if !is_word(argument)]
    written = Any[word for argument in arguments if is_word(argument) for word in (get_head(argument) === :kw ? (argument,) : argument.args)]
    given, open = Pair{Symbol, Any}[], Any[]
    for word in written
        name, value = get_head(word) === :kw ? word.args : word isa Symbol ? (word, word) : get_head(word) === :. && word.args[2] isa QuoteNode ? (word.args[2].value, word) : (nothing, word)
        name === nothing && !(row.rest !== nothing && isempty(row.keywords)) && throw(KeptSignatureException())
        if any(keyword -> keyword.name === name, row.keywords)
            any(pair -> first(pair) === name, given) && throw(KeptSignatureException())
            push!(given, name => change(value))
        else
            row.rest === nothing && throw(KeptSignatureException())
            push!(open, name === nothing ? map_splat(change, word) : Expr(:kw, name, change(value)))
        end
    end
    # A value with an effect keeps its turn: the other arguments first, and then the keywords.
    is_free(x) = is_simple(x) || is_closure(x) || get_head(x) === :... && is_simple(x.args[1])
    lines = Any[]
    if count(!is_free, others) + count(pair -> !is_free(last(pair)), given) > 1
        !isempty(open) && throw(KeptSignatureException())
        function keep(x)
            is_free(x) && return x
            get_head(x) === :... && return Expr(:..., keep(x.args[1]))
            name = gensym("value")
            push!(lines, Expr(:(=), name, x))
            return name
        end
        others = Any[keep(argument) for argument in others]
        given = Pair{Symbol, Any}[name => keep(value) for (name, value) in given]
    end
    values = map(row.keywords) do keyword
        place = findfirst(pair -> first(pair) === keyword.name, given)
        place === nothing || return last(given[place])
        keyword.default === nothing && throw(KeptSignatureException())
        default = something(keyword.default)
        return is_literal_value(default) ? default : Expr(:support, "NoKeyword")
    end
    row.rest === nothing || push!(values, Expr(:tuple, Expr(:parameters, open...)))
    if row.has_items
        length(others) >= row.count && !any(argument -> get_head(argument) === :..., others[1:row.count]) || throw(KeptSignatureException())
        others = Any[others[1:row.count]; Expr(:tuple, others[row.count+1:end]...)]
    end
    call = Expr(:call, row.name, values..., others...)
    return isempty(lines) ? call : Expr(:let, Expr(:block, lines...), Expr(:block, call))
end

function map_splat(change, word)
    get_head(word) === :... || throw(KeptSignatureException())
    return Expr(:..., change(word.args[1]))
end
