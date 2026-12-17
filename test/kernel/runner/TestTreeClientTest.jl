# A false tree of holders: it serves the socket of `test_tree_store()` in tasks of this process, and answers as the true
# one does. A fork is here a call of `run_test_worker` with the files of the request, or, for the part `hanging`, a process
# that sleeps. The first `kills` forks of a part end with SIGKILL, as when the kernel ends them.
struct FalseTestTree
    server::Sockets.PipeServer
    holder::Sockets.PipeServer
    requests::Vector{Vector{String}}    # the words of each request to the tree
    calls::Vector{String}               # the lists that the client gave
end

function start_false_test_tree(opened::String; hanging::String = "", kills::Int = 0)
    store = mkpath(test_tree_store())
    foreach(name -> rm(joinpath(store, name); force = true), ("tree.socket", "holder.socket"))
    tree = FalseTestTree(Sockets.listen(joinpath(store, "tree.socket")), Sockets.listen(joinpath(store, "holder.socket")), Vector{String}[], String[])
    serve(answer, server) = errormonitor(@async while isopen(server)
        connection = try
            Sockets.accept(server)
        catch
            break
        end
        errormonitor(@async (answer(connection); close(connection)))
    end)
    serve(tree.server) do connection
        for line in eachline(connection)
            words = String.(split(line, '\t'))
            push!(tree.requests, words)
            words[1] == "calls" && append!(tree.calls, readdir(words[2]))
            println(connection, words[1] == "open" ? opened : "status=ok")
        end
    end
    left = Ref(kills)
    serve(connection -> answer_false_fork(connection, String.(split(readline(connection), '\t')), hanging, left), tree.holder)
    tree
end

stop_false_test_tree(tree::FalseTestTree) = (close(tree.server); close(tree.holder))

function answer_false_fork(connection, words, hanging, kills)
    kind, calls, log, place, name = words
    @assert kind == "trace" && name == "ProjecturedKernelTest.run_test_worker"
    client = readlines(split(place, ':'; limit = 2)[2])
    input = only(split(line, '\t')[2] for line in client if startswith(line, "input\t"))
    write(calls, "precompile(Tuple{typeof(sin), Float64})\n")
    is_run = occursin("run\t", read(input, String))
    if is_run && kills[] > 0
        kills[] -= 1
        println(connection, "status=started\tpid=0\nstatus=ended\texit=-1\tsignal=9")
    elseif is_run && !isempty(hanging)
        process = run(`sleep 60`; wait = false)
        println(connection, "status=started\tpid=$(getpid(process))")
        wait(process)
        println(connection, "status=ended\texit=-1\tsignal=$(process.termsignal)")
    else
        println(connection, "status=started\tpid=$(getpid())")
        open(io -> ProjecturedKernelTest.run_test_worker(IOBuffer(read(input)), io), log, "w")
        println(connection, "status=ended\texit=0\tsignal=0")
    end
end

"""
    run_tree_client_tests()

The option `--tree` of the supervisor (`TestTreeClient.jl`) with a false tree: each part gets a result and a line in the
record, the tree gets the worktree, its base and the lists of the calls, a part over its time gets `timeout`, and a tree
that refuses the worktree leaves the run to the workers.
"""
function run_tree_client_tests()
    suite = ["ProjecturedKernelTest", "test_changed_parts"]
    holder = "status=ok\tsocket=$(joinpath(test_tree_store(), "holder.socket"))\tsandbox=0\tis_prepared=true"
    run_client(arguments...) = (output = IOBuffer();
                                code = run_in_test_tree(read_test_run_options([collect(arguments); suite]); output);
                                (code, String(take!(output))))

    @testset "the parts run in forks of the holder of the worktree" begin
        tree = start_false_test_tree(holder)
        record = joinpath(mktempdir(), "record.tsv")
        code, text = run_client("--tree", "--record", record)
        stop_false_test_tree(tree)
        @test code == 0
        @test occursin("Summary: 1 parts (1 done)", text)
        @test [(r.part, r.result, r.fail) for r in read_part_records(record)] == [("test_changed_parts", "done", 0)]
        @test first.(tree.requests) == ["open", "calls"]
        root = _git_text(pwd(), `rev-parse --show-toplevel`)
        @test tree.requests[1][3] == _git_text(root, `merge-base HEAD main`)
        @test "test_changed_parts-test_changed_parts.jl" in tree.calls
    end

    @testset "a part over its time gets timeout" begin
        tree = start_false_test_tree(holder; hanging = "test_changed_parts")
        code, text = run_client("--tree", "--limit", "1")
        stop_false_test_tree(tree)
        @test code == 1
        @test occursin("The part test_changed_parts/test_changed_parts takes more than 1 s", text)
        @test occursin("Summary: 1 parts (1 timeout)", text)
    end

    @testset "a part that the kernel ended runs one more time" begin
        for (kills, code_then, summary) in ((1, 0, "Summary: 1 parts (1 done)"), (2, 1, "Summary: 1 parts (1 memory)"))
            tree = start_false_test_tree(holder; kills)
            code, text = run_client("--tree")
            stop_false_test_tree(tree)
            @test code == code_then
            @test occursin("memory; the part runs again after the others.", text)
            @test occursin(summary, text)
        end
    end

    @testset "the client waits for a tree that another client starts" begin
        tool = joinpath(mktempdir(), "bounded-run")
        write(tool, "#!/bin/sh\necho 'the job is running'\nexit 1\n")
        chmod(tool, 0o755)
        rm(joinpath(test_tree_store(), "tree.socket"); force = true)
        starting = @async (sleep(1); start_false_test_tree(holder))
        code, text = withenv(() -> run_client("--tree"), "BOUNDED_RUN_BIN" => tool)
        stop_false_test_tree(fetch(starting))
        @test code == 0
        @test occursin("Summary: 1 parts (1 done)", text)
    end

    @testset "workers run what the tree does not take" begin
        tree = start_false_test_tree("status=refused\treason=the worktree has other inputs than the root")
        code, text = run_client("--tree")
        stop_false_test_tree(tree)
        @test code === nothing
        @test occursin("so workers run the parts: the worktree has other inputs than the root.", text)
        output = IOBuffer()
        @test run_in_test_tree(read_test_run_options(["--tree", "ProjecturedJSONTest", "test_json"]); output) === nothing
        @test occursin("The tree has no package ProjecturedJSONTest", String(take!(output)))
        # The machine has no room for the job of a new tree.
        tool = joinpath(mktempdir(), "bounded-run")
        write(tool, "#!/bin/sh\necho 'no room for the job'\nexit 3\n")
        chmod(tool, 0o755)
        code, text = withenv(() -> run_client("--tree"), "BOUNDED_RUN_BIN" => tool)
        @test code === nothing
        @test occursin("The tree of holders can not start: no room for the job", text)
    end
end
