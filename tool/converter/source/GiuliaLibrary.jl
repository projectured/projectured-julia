# Reads the library of Giulia: a program in Giulia with functions that have the names and
# the results of Julia.
#
# The library belongs to a checkout of Giulia, in the folder `library` there, and it grows.
# So the converter reads its functions from its files, and no table of the converter names
# them. A converted program starts with the library: it calls these functions, and it can
# give them more methods.
#
# The folder `support` of the converter has a few more functions of Julia, and functions that the
# text of the converter calls. They stand beside the library until Giulia has them.

"""
A function of the library of Giulia: the counts of values that its methods take, the names of
their keywords, and the types of the arguments of each method. A type is a list of names without
braces, and a union has more than one.
"""
struct LibraryFunction
    counts::Set{Int}
    keywords::Set{String}
    arguments::Vector{Vector{Vector{String}}}
end

LibraryFunction() = LibraryFunction(Set(), Set(), [])

"""
The library of a checkout of Giulia.

- `folder`: its files, or an empty text for a program without a library.
- `names`: the names of all its things. A thing of the program with such a name gets another one.
- `functions`: its functions by their names.
- `types`: the names of its structs and abstract types, each with the count of its type parameters.
- `operations`: its methods of the functions of the language, such as `in(Any,Vector{Any})`.
- `operation_keywords`: the keywords of these methods, by the names of their functions, such as `all` and `error` of `notify`.
- `language_names`: the names of `LANGUAGE_CALLS` that it has as functions of the language. `names` and `functions` have them too.
- `support`: the text of the support functions that the library does not have.
- `support_names`: the names there that the library does not have. `names`, `functions` and `types` have them too.
"""
struct GiuliaLibrary
    folder::String
    names::Set{String}
    functions::Dict{String, LibraryFunction}
    types::Dict{String, Int}
    operations::Set{String}
    operation_keywords::Dict{String, Set{String}}
    language_names::Set{String}
    support::Vector{String}
    support_names::Set{String}
end

GiuliaLibrary(folder = "") = GiuliaLibrary(folder, Set(), Dict(), Dict(), Set(), Dict(), Set(), String[], Set())

"The start of a definition in the files of a program: its kind, its name and its short number."
const DEFINITION_HEAD = r"^(?:@noinline )?(mutable struct|struct|abstract type|primitive type|const|function) ([A-Za-z0-9_!]+)([₀-₉]+)"

"The library of the checkout of Giulia that has the file `giulia_file` in its root folder, with the support functions that it does not have."
read_giulia_library(giulia_file::String) = add_support_files!(read_library_files(joinpath(dirname(abspath(giulia_file)), "library")), SUPPORT_FOLDER)

const SUPPORT_FOLDER = joinpath(@__DIR__, "..", "support")

"The start of the name of each group with support functions."
const SUPPORT_GROUPS = "converter/"

"The support file that calls `run_code`. Only a library with this function of Giulia gets the file."
const NEW_CODE_FILE = "CodeEvaluation.gl"

"The start of a method of a function of the language."
const OPERATION_HEAD = r"^function Base\.(?|:\(([^)]+)\)|([^\s(:]+))\("

"""
The functions that the language calls itself, as for `[items; last]`, and that a program calls as each function of the library. An older library has them with a number.
No program calls the names that start with `_`. A library that has `_join_rows` takes a matrix in brackets, such as `[1 2; 3 4]`, one that has `_get_dotted_item` takes a
call with a dot, such as `f.(items)`, and one that has `_assign_dotted!` takes `items .= values`. `isapprox` is the function of the operator `≈`.
"""
const LANGUAGE_CALLS = ("vcat", "typed_vcat", "which", "isapprox", "_join_rows", "_get_dotted_item", "_assign_dotted!")

"""
The slots of the method of a function of the language that starts with `line`, such as `in(Any,Vector{Any})`. A type parameter counts as its
limit, and as `Any` inside of braces. A limit such as `Union{NamedTuple,Tuple}` gives one slot for each type.
"""
function read_operation_slots(line::AbstractString)
    head = match(OPERATION_HEAD, line)
    arguments, _ = split_signature(line[ncodeunits(head.match)+1:end])
    slots = [join([occursin("::", argument) ? last(split(argument, "::")) : "Any" for argument in arguments], ",")]
    parameters = match(r" where \{(.*)\}$", line)
    for parameter in (parameters === nothing ? [] : split_types(parameters[1]))
        name, limit = match(r"^(\w+)(?:\s*<:\s*(.+))?", parameter)
        limits = limit === nothing ? ["Any"] : startswith(limit, "Union{") ? split_types(limit[7:end-1]) : [limit]
        slots = [replace(types, Regex(string("(^|,)", name, "(?=,|\$)")) => SubstitutionString(string("\\1", match(r"^\w+", type).match)), Regex(string("\\b", name, "\\b")) => "Any")
            for types in slots for type in limits]
    end
    return [string(head[1], "(", types, ")") for types in unique(slots)]
end

"""
Add the definitions of the support files in `folder` that the library does not have. A method is
there when the library has a method of this function that replaces it.
"""
function add_support_files!(library::GiuliaLibrary, folder::String)
    old_names = copy(library.names)
    old_arguments = Dict(name => copy(found.arguments) for (name, found) in library.functions)
    for file in filter(endswith(".gl"), readdir(folder; join = true))
        basename(file) == NEW_CODE_FILE && !("run_code" in library.names) && continue
        push!(library.support, string("# group ", SUPPORT_GROUPS, basename(file)))
        for text in split(read(file, String), "\n\n"; keepempty = false)
            operation = match(r"^function Base\..*$"m, text)
            if operation !== nothing
                issubset(read_operation_slots(operation.match), library.operations) && continue
                push!(library.support, strip(text))
                head = match(OPERATION_HEAD, operation.match)
                # A library without the function gets it with the method of the support file.
                head[1] in LANGUAGE_CALLS || continue
                head[1] in old_names || (push!(library.names, head[1]); push!(library.support_names, head[1]))
                add_library_method!(get!(LibraryFunction, library.functions, head[1]), operation.match[ncodeunits(head.match):end])
                continue
            end
            head = match(r"^(?:mutable )?(struct|function|const) ([A-Za-z0-9_!]+)(.*)$"m, text)
            (head === nothing || head[2] in library.language_names) && continue
            if head[2] in old_names
                # A function of Julia has one meaning, also one of `Libc`, of the threads or of the log. A helper with a name of its own can have another one in the library,
                # and the names of the support functions (`has_support`) would not have it.
                head[1] == "function" && !any(owner -> isdefined(owner, Symbol(head[2])), (Base, Libc, Threads, Base.CoreLogging)) &&
                    error("the library of Giulia has a function ", head[2], " of its own; the support function in ", basename(file), " needs another name")
                types = head[1] == "function" ? read_argument_types(head[3]) : nothing
                # A type of another branch with the text of the support type is this type, so a text can name it.
                head[1] == "struct" && get!(library.types, head[2], count_type_parameters(head[3]))
                (types === nothing || any(old -> replaces_types(old, types), get(old_arguments, head[2], ()))) && continue
            end
            push!(library.support, strip(text))
            head[2] in old_names || (push!(library.names, head[2]); push!(library.support_names, head[2]))
            head[1] == "const" && continue
            head[1] == "struct" ? (library.types[head[2]] = count_type_parameters(head[3])) :
                add_library_method!(get!(LibraryFunction, library.functions, head[2]), head[3])
        end
    end
    return library
end

"The text of the support functions as one program."
get_support_text(library::GiuliaLibrary) = string(join(library.support, "\n\n"), "\n")

"""
Read a library from its folder, which has the files that `giulia save` writes for a program. A file that the folder `plain` does not have
has functions of another branch. The converter takes their names, so that nothing else gets them. A text can only call those in `called`.
"""
function read_library_files(folder::String; plain = folder, called = String[])
    library = GiuliaLibrary(folder)
    for (root, _, files) in walkdir(folder), file in files
        endswith(file, ".gl") || continue
        is_own = isfile(joinpath(plain, relpath(joinpath(root, file), folder)))
        lines = readlines(joinpath(root, file))
        for (place, line) in enumerate(lines)
            line = startswith(line, "function ") ? read_whole_head(lines, place) : line
            operation = is_own ? match(OPERATION_HEAD, line) : nothing
            if operation !== nothing
                union!(library.operations, read_operation_slots(line))
                _, named = split_signature(line[ncodeunits(operation.match)+1:end])
                isempty(named) || union!(get!(Set{String}, library.operation_keywords, operation[1]), map(get_keyword_name, named))
            end
            if operation !== nothing && operation[1] in LANGUAGE_CALLS
                push!(library.names, operation[1]); push!(library.language_names, operation[1])
                add_library_method!(get!(LibraryFunction, library.functions, operation[1]), line[ncodeunits(operation.match):end])
            end
            head = match(DEFINITION_HEAD, line)
            head === nothing && continue
            push!(library.names, head[2])
            is_own || head[2] in called || continue
            rest = line[ncodeunits(head.match)+1:end]
            head[1] in ("struct", "mutable struct", "abstract type") && (library.types[head[2]] = count_type_parameters(rest))
            head[1] == "function" || continue
            add_library_method!(get!(LibraryFunction, library.functions, head[2]), rest)
        end
    end
    return library
end

"The count of the types in the braces with which `text` starts, or 0 without braces."
function count_type_parameters(text::AbstractString)
    startswith(text, "{") || return 0
    depth = 0; found = 1
    for letter in text
        depth += letter == '{' ? 1 : letter == '}' ? -1 : 0
        depth == 0 && return found
        depth == 1 && letter == ',' && (found += 1)
    end
    return found
end

"The count of the values that a call can give to an argument with `...`. No call of a program writes more of them."
const LONGEST_LIST = 100

"The name of the keyword `text` in the head of a method, such as `all` of `all::Bool = true`. It is `...` for a list that takes each keyword."
get_keyword_name(text::AbstractString) = endswith(text, "...") ? "..." : String(match(r"^\w+!?", text).match)

"Add the method whose head goes on with `text` behind its name. The line `function name end` has no method."
function add_library_method!(found::LibraryFunction, text::AbstractString)
    startswith(text, "(") || return found
    positional, named = split_signature(text[2:end])
    has_list = !isempty(positional) && endswith(last(positional), "...")
    most = length(positional) - has_list
    union!(found.counts, most-count(contains(" = "), positional):most + (has_list ? LONGEST_LIST : 0))
    union!(found.keywords, map(get_keyword_name, named))
    push!(found.arguments, read_argument_types(text))
    return found
end

"The head of the method that starts at the line `place`, with the lines on which it goes on."
function read_whole_head(lines::Vector{String}, place::Int)
    text = lines[place]
    while count(in(('(', '{')), text) > count(in((')', '}')), text) && place < length(lines)
        place += 1
        text = string(text, " ", strip(lines[place]))
    end
    return text
end

"""
The types of the arguments of the method whose head goes on with `text` behind its name. A type parameter counts as
its limit. A type has no types in braces here, but `Type{Int}` and `Vector{Int}` keep the type that they name, and so does a list of pairs.
"""
function read_argument_types(text::AbstractString)
    limits = Dict{String, String}()
    parameters = match(r" where \{(.*)\}$", text)
    for parameter in (parameters === nothing ? [] : split_types(parameters[1]))
        parts = split(parameter, "<:"; limit = 2)
        limits[strip(parts[1])] = length(parts) == 2 ? strip(parts[2]) : "Any"
    end
    return map(split_signature(text[2:end])[1]) do argument
        type = first(split(argument, " = "))
        type = occursin("::", type) ? strip(last(split(type, "::"; limit = 2))) : "Any"
        while haskey(limits, type)
            type = limits[type]
        end
        union = match(r"^Union\{(.*)\}$", type)
        return map(union === nothing ? [type] : split_types(union[1])) do part
            named = match(r"^(?:Type|Vector)\{([^<{]+|Pair\{.*\})\}$", part)
            named === nothing || haskey(limits, named[1]) ? String(match(r"^[^{]*", part).match) : String(part)
        end
    end
end

"The types of the texts of Giulia."
const TEXT_TYPES = ["String", "SubString{String}"]

"""
Whether a method with the types `old` takes each value that a method with the types `new` takes. A list of pairs needs the same type: the
methods of the library with two lists take only lists whose types have a common one, and two types of pairs do not have it.
"""
takes_types(old, new) = length(old) == length(new) && all(zip(old, new)) do (wide, narrow)
    all(narrow) do name
        plain = first(split(name, '{'))
        name == "AbstractString" && issubset(TEXT_TYPES, wide) && return true
        startswith(name, "Vector{Pair{") && return name in wide || "Any" in wide
        return any(other -> other in ("Any", name, plain) || other == "AbstractVector" && plain == "Vector", wide)
    end
end

"""
Whether a method of the library with the types `old` replaces a support method with the types `new`. A slot for each value does not replace a slot with
a type: `filter(test, items)` with a slot for each value also takes a tuple, but the filter of a tuple gives a tuple. At a call the method with the types is
the more exact one.
"""
replaces_types(old, new) = takes_types(old, new) && all(((wide, narrow),) -> !("Any" in wide) || "Any" in narrow, zip(old, new))

"Whether a function of the library has a method that takes each value of the types `types`, which have the form of `read_argument_types`."
has_library_method(library::GiuliaLibrary, name::String, types) = haskey(library.functions, name) && any(old -> takes_types(old, types), library.functions[name].arguments)

"Whether a function of the library has a method for each count of values, such as `error(parts...)`."
takes_many_values(library::GiuliaLibrary, name::String) = haskey(library.functions, name) && maximum(library.functions[name].counts; init = 0) >= LONGEST_LIST

"Whether the library has the method `name(value)` for each value, such as `==(value)`, which gives the function that compares its argument with `value`."
has_waiting_method(library::GiuliaLibrary, name::String) = string(name, "(Any)") in library.operations || has_library_method(library, name, [["Any"]])
