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
A function of the library of Giulia: the counts of values that its methods take, and the
names of their keywords.
"""
struct LibraryFunction
    counts::Set{Int}
    keywords::Set{String}
end

LibraryFunction() = LibraryFunction(Set(), Set())

"""
The library of a checkout of Giulia.

- `folder`: its files, or an empty text for a program without a library.
- `names`: the names of all its things. A thing of the program with such a name gets another one.
- `functions`: its functions by their names.
- `types`: the names of its structs and abstract types, each with the count of its type parameters.
- `operations`: its methods of the functions of the language, such as `in(Any,Vector{Any})`.
- `slots`: the slots of the methods of its functions, such as `floor(Type{Int},Float64)`.
- `long_numbers`: the long numbers of its things and of its methods, which stay as they are.
- `support`: the text of the support functions that the library does not have.
- `support_names`: their names. `names`, `functions` and `types` have them too.
"""
struct GiuliaLibrary
    folder::String
    names::Set{String}
    functions::Dict{String, LibraryFunction}
    types::Dict{String, Int}
    operations::Set{String}
    slots::Set{String}
    long_numbers::Set{String}
    support::Vector{String}
    support_names::Set{String}
end

GiuliaLibrary(folder = "") = GiuliaLibrary(folder, Set(), Dict(), Dict(), Set(), Set(), Set(), String[], Set())

"The start of a definition in the files of a program: its kind, its name and its short number."
const DEFINITION_HEAD = r"^(mutable struct|struct|abstract type|const|function) ([A-Za-z0-9_!]+)([₀-₉]+)"

"The library of the checkout of Giulia that has the file `giulia_file` in its root folder, with the support functions that it does not have."
read_giulia_library(giulia_file::String) = add_support_files!(read_library_files(joinpath(dirname(abspath(giulia_file)), "library")), SUPPORT_FOLDER)

const SUPPORT_FOLDER = joinpath(@__DIR__, "..", "support")

"The support file with methods for functions that the library has for other types."
const LIBRARY_METHODS_FILE = "LibraryMethods.gl"

"The start of a method of a function of the language."
const OPERATION_HEAD = r"^function Base\.([^\s(]+)\("

"The slot of the method of a function of the language that starts with `line`, such as `in(Any,Vector{Any})`. A type parameter counts as `Any`."
function read_operation_slot(line::AbstractString)
    head = match(OPERATION_HEAD, line)
    arguments, _ = split_signature(line[ncodeunits(head.match)+1:end])
    types = join([occursin("::", argument) ? last(split(argument, "::")) : "Any" for argument in arguments], ",")
    parameters = match(r" where \{(.*)\}$", line)
    for parameter in (parameters === nothing ? [] : split_types(parameters[1]))
        types = replace(types, Regex(string("\\b", match(r"^\w+", parameter).match, "\\b")) => "Any")
    end
    return string(head[1], "(", types, ")")
end

"""
Add the definitions of the support files in `folder` that the library does not have. A name of the library is
enough. For a function of the language and for a method in `LIBRARY_METHODS_FILE`, the types also count.
"""
function add_support_files!(library::GiuliaLibrary, folder::String)
    old_names = copy(library.names)
    for file in filter(endswith(".gl"), readdir(folder; join = true))
        push!(library.support, string("# group converter/", basename(file)))
        for text in split(read(file, String), "\n\n"; keepempty = false)
            operation = match(r"^function Base\..*$"m, text)
            if operation !== nothing
                read_operation_slot(operation.match) in library.operations || push!(library.support, strip(text))
                continue
            end
            head = match(r"^(struct|function|const) ([A-Za-z0-9_!]+)(.*)$"m, text)
            head === nothing && continue
            (basename(file) == LIBRARY_METHODS_FILE ? compute_method_slot(head.match) in library.slots : head[2] in old_names) && continue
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

"Read a library from its folder, which has the files that `giulia save` writes for a program."
function read_library_files(folder::String)
    library = GiuliaLibrary(folder)
    for (root, _, files) in walkdir(folder), file in files
        endswith(file, ".gl") || continue
        for line in eachline(joinpath(root, file))
            occursin(OPERATION_HEAD, line) && push!(library.operations, read_operation_slot(line))
            head = match(DEFINITION_HEAD, line)
            head === nothing && continue
            push!(library.names, head[2])
            rest = line[ncodeunits(head.match)+1:end]
            head[1] in ("struct", "mutable struct", "abstract type") && (library.types[head[2]] = count_type_parameters(rest))
            head[1] == "function" || continue
            add_library_method!(get!(LibraryFunction, library.functions, head[2]), rest)
            startswith(rest, "(") && push!(library.slots, compute_method_slot(string("function ", head[2], rest)))
        end
    end
    for line in eachline(joinpath(folder, "numbers"))
        push!(library.long_numbers, match(r" ([a-z][0-9a-z]{9})(?: |$)", line)[1])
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

"Add the method whose head goes on with `text` behind its name. The line `function name end` has no method."
function add_library_method!(found::LibraryFunction, text::AbstractString)
    startswith(text, "(") || return found
    positional, named = split_signature(text[2:end])
    most = length(positional)
    union!(found.counts, most - count(contains(" = "), positional):most)
    foreach(keyword -> push!(found.keywords, match(r"^\w+!?", keyword).match), named)
    return found
end
