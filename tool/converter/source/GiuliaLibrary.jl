# Reads the library of Giulia: a program in Giulia with functions that have the names and
# the results of Julia.
#
# The library belongs to a checkout of Giulia, in the folder `library` there, and it grows.
# So the converter reads its functions from its files, and no table of the converter names
# them. A converted program starts with the library: it calls these functions, and it can
# give them more methods.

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
- `types`: the names of its structs.
- `long_numbers`: the long numbers of its things and of its methods, which stay as they are.
"""
struct GiuliaLibrary
    folder::String
    names::Set{String}
    functions::Dict{String, LibraryFunction}
    types::Set{String}
    long_numbers::Set{String}
end

GiuliaLibrary() = GiuliaLibrary("", Set(), Dict(), Set(), Set())

"The start of a definition in the files of a program: its kind, its name and its short number."
const DEFINITION_HEAD = r"^(mutable struct|struct|abstract type|const|function) ([A-Za-z0-9_!]+)([₀-₉]+)"

"The library of the checkout of Giulia that has the file `giulia_file` in its root folder."
read_giulia_library(giulia_file::String) = read_library_files(joinpath(dirname(abspath(giulia_file)), "library"))

"Read a library from its folder, which has the files that `giulia save` writes for a program."
function read_library_files(folder::String)
    library = GiuliaLibrary(folder, Set(), Dict(), Set(), Set())
    for (root, _, files) in walkdir(folder), file in files
        endswith(file, ".gl") || continue
        for line in eachline(joinpath(root, file))
            head = match(DEFINITION_HEAD, line)
            head === nothing && continue
            push!(library.names, head[2])
            head[1] in ("struct", "mutable struct") && push!(library.types, head[2])
            head[1] == "function" && add_library_method!(get!(LibraryFunction, library.functions, head[2]), line[ncodeunits(head.match)+1:end])
        end
    end
    for line in eachline(joinpath(folder, "numbers"))
        push!(library.long_numbers, match(r" ([a-z][0-9a-z]{9})(?: |$)", line)[1])
    end
    return library
end

"Add the method whose head goes on with `text` behind its name. The line `function name end` has no method."
function add_library_method!(found::LibraryFunction, text::AbstractString)
    startswith(text, "(") || return nothing
    positional, named = split_signature(text[2:end])
    most = length(positional)
    union!(found.counts, most - count(contains(" = "), positional):most)
    foreach(keyword -> push!(found.keywords, match(r"^\w+!?", keyword).match), named)
    return nothing
end
