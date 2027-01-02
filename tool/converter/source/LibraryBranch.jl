# Functions that Giulia has in a branch of its own, such as `parse_code` in the branch `giulia-parser`.
#
# A program gets such a function and all that it uses with `giulia merge`. The converter makes this merge one time, into the
# library, and saves the result as a folder. So the rest of the converter sees one library: its names are taken, its numbers
# stay, and a new store loads it in one step. The folder stays for the next run with the same commit of Giulia.

"""
The library of the checkout of Giulia that has the file `giulia_file` in its root folder, for a program with the rules `rules`:
with the support functions that it does not have, and with the `branch_functions` of the rules.
"""
function read_giulia_library(giulia_file::String, rules::ProgramRules)
    isempty(rules.branch_functions) && return read_giulia_library(giulia_file)
    folder = find_wide_library(abspath(giulia_file), rules.branch_functions)
    library = read_library_files(folder; plain = joinpath(dirname(abspath(giulia_file)), "library"), called = reduce(vcat, last.(rules.branch_functions)))
    return add_support_files!(library, SUPPORT_FOLDER)
end

"The folder of the library with the functions of other branches. The first call for a commit of Giulia makes it."
function find_wide_library(giulia_file::String, branch_functions)
    commit = readchomp(`git -C $(dirname(giulia_file)) rev-parse HEAD`)
    key = string(hash((branch_functions, sort!(collect(read_support_names(SUPPORT_FOLDER))), sort!(collect(read_type_texts(SUPPORT_FOLDER))))); base = 16)
    folder = joinpath(tempdir(), string("giulia-library-", first(commit, 12), "-", key))
    isdir(folder) && return joinpath(folder, "library")
    mktempdir() do parent
        root = mkdir(joinpath(parent, "root"))
        commit_files(message) = foreach(run, (`git -C $root add --all`, `git -C $root -c user.name=converter -c user.email=converter@localhost commit --quiet --message $message`))
        run(`git -C $root init --quiet`)
        # Giulia reads the whole history of a folder, and a copy of the library has one commit.
        cp(joinpath(dirname(giulia_file), "library"), joinpath(root, "library"))
        commit_files("the library of Giulia")
        run_giulia_server(command -> save_wide_library(command, giulia_file, branch_functions, joinpath(root, "library")), giulia_file, joinpath(parent, "store")) ||
            error("the server of Giulia does not start")
        commit_files("the library with functions of other branches")
        isdir(folder) || mv(root, folder)
    end
    return joinpath(folder, "library")
end

"""
Load the copy of the library in `folder` into the store of `command`, merge the functions into it, and save it there again. A thing from another branch whose name the library or a
support function has gets the name of its branch before its own one, because a text of the converter names a function without its number. A type with the text of a support type keeps
its name: the two are one type, such as `AssertionError`, and `add_support_files!` leaves out the support type.
"""
function save_wide_library(command::String, giulia_file::String, branch_functions, folder::String)
    library = read_library_files(joinpath(dirname(giulia_file), "library"))
    taken = union(library.names, read_support_names(SUPPORT_FOLDER))
    function ask(arguments...)
        # The answer to a large merge leaves out its changes, and only the number of the program matters here.
        answer = read_json(run_request(command, collect(arguments), "", compute_time_limit("")))
        haskey(answer, "program") && isempty(get(answer, "errors", [])) || error("Giulia does not make the library with functions of other branches: ", first(string(answer), 1000))
        return answer["program"]
    end
    ask("load", folder, LIBRARY_BRANCH)
    for (branch, functions) in branch_functions
        link_program_files(giulia_file, dirname(command))
        number = ask("merge", branch, LIBRARY_BRANCH, "--only", functions..., "--with-used")
        ask("save", LIBRARY_BRANCH, folder)
        same_types = find_same_types(folder, library)
        for (name, short_number) in read_added_names(folder, library.folder)
            name in taken && !(name in same_types) || continue
            name in functions && error("the library or a support function has the name ", name, " of a function of the branch ", branch)
            number = ask("rename", LIBRARY_BRANCH, "--from", string(number), string(name, short_number), string(replace(branch, "-" => "_"), "_", name))
        end
        union!(taken, first.(read_added_names(folder, library.folder)))
    end
    ask("save", LIBRARY_BRANCH, folder)
    return nothing
end

"The names and the short numbers of the things in `folder` whose files the folder `old_folder` does not have."
function read_added_names(folder::String, old_folder::String)
    heads = Tuple{String, String}[]
    for (root, _, files) in walkdir(folder), file in files
        path = joinpath(root, file)
        endswith(file, ".gl") && !isfile(joinpath(old_folder, relpath(path, folder))) || continue
        for line in eachline(path)
            head = match(DEFINITION_HEAD, line)
            head === nothing || push!(heads, (head[2], head[3]))
        end
    end
    return unique(heads)
end

"The names of the types in `folder` that `library` does not have and whose text is that of a support type."
function find_same_types(folder::String, library::GiuliaLibrary)
    support_types = read_type_texts(SUPPORT_FOLDER)
    return Set(name for (name, text) in read_type_texts(folder) if !(name in library.names) && get(support_types, name, "") == text)
end

"The text of each struct in the files of `folder` by its name, without the numbers and the comments."
read_type_texts(folder::String) = Dict(String(found[1]) => replace(found.match, r" *#[^\n]*|[₀-₉]+" => "") for (root, _, files) in walkdir(folder) for file in files if endswith(file, ".gl")
    for found in eachmatch(r"^(?:mutable )?struct ([A-Za-z0-9_!]+)[^\n]*\n(?:(?!end$)[^\n]*\n)*end$"m, read(joinpath(root, file), String)))

"The server looks for the files of the parser beside its program, and the program of a store has only the tools there. So the store gets a link to each folder."
function link_program_files(giulia_file::String, store::String)
    for name in ("compiler", "parser")
        ispath(joinpath(store, name)) || symlink(joinpath(dirname(giulia_file), name), joinpath(store, name))
    end
end

"The names of the support functions, their types and their constants."
read_support_names(folder::String) = Set(String(head[1]) for file in readdir(folder; join = true) if endswith(file, ".gl")
    for head in eachmatch(r"^(?:mutable struct|struct|const|function) ([A-Za-z0-9_!]+)"m, read(file, String)) if head[1] != "Base")
