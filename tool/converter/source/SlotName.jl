# The slot of a method: the name that Giulia gives it, such as `f(Vector{#1},#1)`.
#
# The converter needs it to find the definition of a message. Two texts define one method when
# they accept the same calls, so a slot has no name of a type parameter. The rules are those of
# `TypeParameter.gl` in the compiler of Giulia.

"""
A type in the text of Giulia: its name, and the types in its braces. `<:Item` has the name `<:`
and one part, a part `name::Type` of a named tuple has the name `name::` and one part, and the
first use of a type parameter in a slot, such as `#1<:Item`, has the name `#1` and one part.
"""
struct TypeTree
    name::String
    parts::Vector{TypeTree}
end

TypeTree(name::AbstractString) = TypeTree(String(name), TypeTree[])
Base.:(==)(a::TypeTree, b::TypeTree) = a.name == b.name && a.parts == b.parts

const ANY_TYPE = TypeTree("Any")
const EMPTY_UNION = TypeTree("Union{}")                                       # `Union` without braces is the type of a union
const ANY_TUPLE = TypeTree("Tuple", [TypeTree("Vararg", [ANY_TYPE])])      # its text is `Tuple`, because `Tuple{}` is the tuple without parts

"The name of an abstract array with one or two dimensions, as Julia prints it. The key is the text of the number of the dimensions."
const ARRAY_NAMES = Dict("1" => "AbstractVector", "2" => "AbstractMatrix")

is_limit(type::TypeTree) = type.name == "<:"
is_limited_parameter(type::TypeTree) = startswith(type.name, '#') && !isempty(type.parts)

"A symbol with its text, such as `Symbol(\"if\")`. The text can have a brace."
const SYMBOL_TEXT = r"Symbol\(\"((?:[^\"\\]|\\.)*)\"\)"

"""
The text of a type with each symbol as Julia prints it, such as `:if` and `:(::)`. The text of a method has `Symbol("if")`, because the text `:if` is no symbol
there. Giulia also writes `Symbol("⊻=")` in a message, and in the file `numbers`, which needs the text of Giulia.
"""
print_symbols(text::AbstractString) = replace(text, SYMBOL_TEXT => found -> repr(Symbol(unescape_string(match(SYMBOL_TEXT, found)[1]))))

function parse_type(text::AbstractString)
    text = strip(text)
    limited = match(r"^(#\d+)?<:(.*)$"s, text)
    limited === nothing || return TypeTree(something(limited[1], "<:"), [parse_type(limited[2])])
    head = findfirst('{', text)
    symbol = match(SYMBOL_TEXT, text)
    symbol !== nothing && symbol.match == text && return TypeTree(text)
    head === nothing && return text == "Tuple" ? ANY_TUPLE : simplify_type(TypeTree(text))
    name = text[1:head-1]
    parts = split_types(chop(text, head = head, tail = 1))
    name == "Union" && isempty(parts) && return EMPTY_UNION
    name == "@NamedTuple" || return simplify_type(TypeTree(name, map(parse_type, parts)))
    return TypeTree(name, map(parts) do part
        label, type = occursin("::", part) ? split(part, "::"; limit = 2) : (part, "Any")
        return TypeTree(string(label, "::"), [parse_type(type)])
    end)
end

"""
The one text of a type: `Slot{Int}` for `Slot{Int,<:Any}`, `AbstractMatrix{Int}` for
`AbstractArray{Int,2}`, and the members of a union in the order of their names, with `Missing`
and then `Nothing` before all others. A union with `Any` in it is `Any`, and `Union{}` has no members.
"""
function simplify_type(type::TypeTree)
    type.name == "Cvoid" && return TypeTree("Nothing")
    Symbol(type.name) in SECOND_TYPE_NAMES && return TypeTree(GIULIA_TYPES[getfield(Base, Symbol(type.name))], type.parts)
    isempty(type.parts) && return type
    if type.name == "Union"
        members = TypeTree[]
        foreach(part -> append!(members, part.name == "Union" ? part.parts : part == EMPTY_UNION ? [] : [part]), type.parts)
        ANY_TYPE in members && return ANY_TYPE
        members = unique(write_type_tree, members)
        isempty(members) && return EMPTY_UNION
        return length(members) == 1 ? only(members) : TypeTree("Union", sort!(members; by = member -> (member.name != "Missing", member.name != "Nothing", write_type_tree(member))))
    end
    type.name == "NTuple" && return TypeTree("Tuple", fill(type.parts[2], parse(Int, type.parts[1].name)))
    (type.name in ("Tuple", "@NamedTuple") || is_limited_parameter(type)) && return type
    array_name = type.name == "AbstractArray" && length(type.parts) == 2 ? get(ARRAY_NAMES, type.parts[2].name, nothing) : nothing
    array_name === nothing || return simplify_type(TypeTree(array_name, type.parts[1:1]))
    count = something(findlast(part -> !(is_limit(part) && only(part.parts) == ANY_TYPE), type.parts), 0)
    return TypeTree(type.name, type.parts[1:count])
end

function write_type_tree(type::TypeTree)
    is_limit(type) && return string("<:", write_type_tree(only(type.parts)))
    is_limited_parameter(type) && return string(type.name, "<:", write_type_tree(only(type.parts)))
    endswith(type.name, "::") && return string(type.name, write_type_tree(only(type.parts)))
    type == ANY_TUPLE && return "Tuple"
    return isempty(type.parts) && type.name != "Tuple" ? type.name : string(type.name, "{", join(map(write_type_tree, type.parts), ","), "}")
end

change_parts(change, type::TypeTree) = isempty(type.parts) ? type : simplify_type(TypeTree(type.name, map(change, type.parts)))
replace_type(type::TypeTree, name::String, new::TypeTree) = type.name == name && isempty(type.parts) ? new : change_parts(part -> replace_type(part, name, new), type)

"Whether a type accepts more values when a part in its braces does: `Tuple{Any}` does, and `Vector{Any}` is no wider type than `Vector{Int}`."
grows_with_parts(type::TypeTree) = type.name in ("Union", "Tuple", "Vararg")

"How often `type` names the type parameter `name`: at each place, only as a `:limit` from above, or only `:alone`, as the type itself or a member of it."
function count_uses(type::TypeTree, name::String, place::Symbol)
    isempty(type.parts) && return type.name == name ? 1 : 0
    is_limit(type) && return count_uses(only(type.parts), name, place)
    count = sum(part -> grows_with_parts(type) || place === :each || place === :limit && is_limit(part) ? count_uses(part, name, place) : 0, type.parts)
    return type.name == "Vararg" ? 2 * count : count        # it stands for two parts or more
end

"The type of an argument with `<:` and the limit in the place of a type parameter that stands directly in its braces."
function put_limit_into_braces(type::TypeTree, name::String, limit::TypeTree)
    return change_parts(type) do part
        grows_with_parts(type) && return put_limit_into_braces(part, name, limit)
        return part == TypeTree(name) ? TypeTree("<:", [limit]) : part
    end
end

"Put the limit of a type parameter into its places when the types then accept the same calls, and say whether this is so."
function put_limit!(types::Vector{TypeTree}, limits::Dict{String, TypeTree}, name::String)
    limit = limits[name]
    count_all(place) = sum(type -> count_uses(type, name, place), types; init = 0)
    count_limits(place) = sum(type -> count_uses(type, name, place), values(limits); init = 0)
    count = count_all(:each) + count_limits(:each)
    if count_all(:limit) + count_limits(:limit) == count && count_all(:alone) < 2
        map!(type -> replace_type(type, name, limit), types, types)
        delete!(limits, name)
        foreach(other -> limits[other] = replace_type(limits[other], name, limit), collect(keys(limits)))
        return true
    end
    place = count == 1 ? findfirst(type -> put_limit_into_braces(type, name, limit) != type, types) : nothing
    place === nothing && return false
    types[place] = put_limit_into_braces(types[place], name, limit)
    delete!(limits, name)
    return true
end

"The type with a number in the place of each type parameter, in the order of the first uses. The first use has the limit too."
function number_parameters!(marks::Dict{String, String}, type::TypeTree, limits::Dict{String, TypeTree})
    if haskey(limits, type.name) && isempty(type.parts)
        haskey(marks, type.name) && return TypeTree(marks[type.name])
        mark = marks[type.name] = string("#", length(marks) + 1)
        limit = number_parameters!(marks, limits[type.name], limits)
        return limit == ANY_TYPE ? TypeTree(mark) : TypeTree(mark, [limit])
    elseif type.name == "Union"
        mask(member) = write_type_tree(foldl((other, name) -> replace_type(other, name, TypeTree("#")), keys(limits); init = member))
        return simplify_type(TypeTree("Union", [number_parameters!(marks, member, limits) for member in sort(type.parts; by = mask)]))
    end
    return change_parts(part -> number_parameters!(marks, part, limits), type)
end

"The types of a slot for the types of the arguments and the type parameters, such as `T<:Item`."
function compute_slot_types(texts, parameters)
    types = TypeTree[parse_type(print_symbols(text)) for text in texts]
    names = String[]; limits = Dict{String, TypeTree}()
    for parameter in parameters
        name, limit = occursin("<:", parameter) ? split(parameter, "<:"; limit = 2) : (parameter, "Any")
        push!(names, name)
        limits[name] = parse_type(limit)
    end
    while any(name -> haskey(limits, name) && put_limit!(types, limits, name), names); end
    marks = Dict{String, String}()
    return [write_type_tree(number_parameters!(marks, type, limits)) for type in types]
end

"Whether a part in the braces of the type `name` is a value and no type: the value of a `Val`, and the number of the dimensions of an abstract array."
is_value_place(name::String, place::Int) = name == "Val" || name == "AbstractArray" && place == 2

"The type with the text `name_of(number)` in the place of each short number of a thing. A number that is a value stays, as in `Val{3}` and in `AbstractArray{Int,0}`."
function name_things(name_of, type::TypeTree)
    name = replace(type.name, r"(?<![#\w])\d+(?!\w)" => number -> name_of(parse(Int, number)))
    isempty(type.parts) && return TypeTree(name)
    return simplify_type(TypeTree(name, [is_value_place(type.name, place) ? part : name_things(name_of, part) for (place, part) in enumerate(type.parts)]))
end

"""
The types of a slot with the text `name_of(number)` in the place of each short number of a thing.
The new texts change the order of the members of a union, and with it the numbers of the type
parameters.
"""
function rename_slot_types(name_of, texts)
    limits = Dict{String, TypeTree}()
    function split_limit(type)
        startswith(type.name, '#') || return change_parts(split_limit, type)
        isempty(type.parts) ? get!(limits, type.name, ANY_TYPE) : (limits[type.name] = split_limit(only(type.parts)))
        return TypeTree(type.name)
    end
    types = [split_limit(name_things(name_of, parse_type(text))) for text in texts]
    marks = Dict{String, String}()
    return [write_type_tree(number_parameters!(marks, type, limits)) for type in types]
end

"The texts, the characters, the braces and the ends of the lines in a text."
const HEAD_SIGNS = r"\"(?:[^\"\\]++|\\.)*+\"|'(?:[^'\\]|\\.)+'|[(\[{)\]}\n]"

"The head of the method `text`: its first line, or more lines when the default value of an argument has lines of its own."
function find_method_head(text::String)
    depth = 0
    for sign in eachmatch(HEAD_SIGNS, text)
        sign.match == "\n" && depth == 0 && return text[1:prevind(text, sign.offset)]
        depth += sign.match in ("(", "[", "{") ? 1 : sign.match in (")", "]", "}") ? -1 : 0
    end
    return text
end

"The type parameters in the head of a method, such as `T<:Item`."
function find_type_parameters(head::AbstractString)
    found = match(r" where \{(.*)\}$", head)
    return found === nothing ? SubString{String}[] : split_types(found[1])
end

"The slot of the method with the head `head`."
function compute_method_slot(head::AbstractString)
    name = match(r"^function (?:Base\.)?(?::\(([^()\w]+)\)|\(\w*(::[^)]+)\)|([^(]+))\(", head)
    name === nothing && return String(head)
    types = String[]
    for argument in split_arguments(head[ncodeunits(name.match)+1:end])
        argument = first(split(argument, " = "))
        is_list = endswith(argument, "...")
        is_list && (argument = chop(argument; tail = 3))
        position = findfirst("::", argument)
        type = position === nothing ? "Any" : argument[last(position)+1:end]
        push!(types, is_list ? string("Vararg{", type, "}") : type)
    end
    # A method of a value has the slot `(::Box)(Int)`. The type of such a value and the type in the name `Box{T}` have the type parameters too.
    made = name[2] !== nothing ? name[2][3:end] : name[3] !== nothing && occursin('{', name[3]) ? name[3] : nothing
    made === nothing || pushfirst!(types, name[2] === nothing ? string("Vector{", made, "}") : made)
    types = compute_slot_types(types, find_type_parameters(head))
    label = made === nothing ? something(name[1], name[3]) : popfirst!(types)
    label = made === nothing ? label : name[2] === nothing ? chop(label; head = 7, tail = 1) : string("(::", label, ")")
    return string(label, "(", join(types, ","), ")")
end

"The slot of a message of Giulia in the form of `compute_method_slot`."
function normalize_slot(slot::AbstractString)
    found = match(r"^(\(::(.*?)\)|[^(]+)\((.*)\)$", slot)
    found === nothing && return String(slot)
    label = found[2] === nothing ? found[1] : string("(::", normalize_type(found[2]), ")")
    found[2] === nothing && occursin('{', found[1]) && (label = normalize_type(found[1]))
    return string(label, "(", join(map(normalize_type, split_types(found[3])), ","), ")")
end

normalize_type(text::AbstractString) = write_type_tree(parse_type(print_symbols(text)))
