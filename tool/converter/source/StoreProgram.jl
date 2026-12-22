# Puts a program into a branch of a store of Giulia.

"""
Put the files of a program, which `ask_giulia` wrote into `folder`, into the branch of the
rules in the store `store`. A server that runs for the store gets the request, and without
one a server runs until the program is there. The result is the answer of `giulia load`.

The branch gets the whole program, and each edit of it before goes away, because nobody
edits a converted program. A definition has the same number as in the program before, so the
store still knows the results of all code that did not change. The old branch goes away only
when the new program is in the store.
"""
function put_program_into_store(program::ConvertedProgram, folder::String, giulia_file::String, store::String)
    give_long_numbers!(program.names, folder)
    git(arguments...) = run(pipeline(`git -C $folder -c user.name=converter -c user.email=converter@localhost $(collect(arguments))`; stdout = devnull))
    git("init", "--quiet")
    git("add", "--all")
    git("commit", "--quiet", "--message", "the converted program")
    branch = program.names.rules.branch
    answer = Ref{Any}()
    function load_program(command)
        incoming = string(branch, "-incoming")
        ask_command(command, ["delete-branch", incoming])
        answer[] = ask_command(command, ["load", folder, incoming])
        haskey(answer[], "program") || error("the store does not take the program: ", first(string(answer[]), 1000))
        ask_command(command, ["delete-branch", branch])
        moved = ask_command(command, ["branch", branch, incoming])
        haskey(moved, "program") || error("the program stays in the branch ", incoming, ", because the branch ", branch, " is in use: ", first(string(moved), 1000))
        ask_command(command, ["delete-branch", incoming])
        return nothing
    end
    command = joinpath(store, "giulia")
    has_server(command) ? load_program(command) : run_giulia_server(load_program, giulia_file, store) || error("the server of Giulia does not start for ", store)
    return answer[]
end

"Whether a server runs for the store with this command. Without one, the exit code of a command is 100."
has_server(command::String) = isfile(command) && run(pipeline(ignorestatus(`$command list main`); stdout = devnull, stderr = devnull)).exitcode != 100
