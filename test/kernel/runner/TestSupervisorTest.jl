"""
    run_supervisor_tests()

The supervisor of `tool/run-tests.jl`, with real worker processes: each part of a
suite gets a result, a part that passes its time limit gets `timeout` and the
parts after it still run, the record file holds one line for each part, two
workers run parts at the same time, a part alone runs beside no other part, a part
over the memory runs once more before it gets the result `memory`, and
the record of a commit of main is stored and compared with a run of a branch, and
a session keeps its worker and runs each request with the changes of the files.
"""
function run_supervisor_tests()
    @testset "a supervised run gives each part a result, and a part that hangs stops no other" begin
        folder = mktempdir()
        fixture = joinpath(folder, "SupervisedFixture.jl")
        write(fixture, """
            module SupervisedFixture
            using Test
            using Main.ProjecturedKernelTest: TestPart, TestSuite
            plain_test() = @test true
            const fixture_suite = TestSuite("fixture", [
                TestPart(() -> (@test true); name = "passes"),
                TestPart(() -> (@test 1 == 2); name = "fails"),
                TestPart(() -> sleep(120); name = "hangs", limit = 3),
                TestPart(() -> (@test true; @test true); name = "after"),
            ])
            end
            """)
        record = joinpath(folder, "record.tsv")
        output = IOBuffer()
        code = run_test_supervisor(["--limit", "120", "--memory", "4G", "--record", record,
                                    fixture, "fixture_suite", fixture, "plain_test"]; output)
        text = String(take!(output))
        @test code == 1
        records = read_part_records(record)
        @test [(r.part, r.result) for r in records] ==
              [("passes", "done"), ("fails", "done"), ("hangs", "timeout"), ("after", "done"),
               ("plain_test", "done")]
        @test [(r.pass, r.fail) for r in records] == [(1, 0), (0, 1), (0, 0), (2, 0), (1, 0)]
        @test [r.suite for r in records] ==
              ["fixture", "fixture", "fixture", "fixture", "plain_test"]
        @test occursin("The part fixture/hangs takes more than 3 s", text)
        @test occursin(
            "Summary: 5 parts (4 done, 1 timeout); 4 pass, 1 fail, 0 error, 0 broken.", text)
    end

    @testset "two workers run two parts at the same time, and a part alone runs beside none" begin
        folder = mktempdir()
        log = joinpath(folder, "times.txt")
        fixture = joinpath(folder, "ParallelFixture.jl")
        write(fixture, """
            module ParallelFixture
            using Test
            using Main.ProjecturedKernelTest: TestPart, TestSuite
            const LOG = $(repr(log))
            mark(what, name) = open(io -> println(io, what, " ", name, " ", time()), LOG, "a")
            has_started(name) =
                isfile(LOG) && any(line -> startswith(line, "start \$name "), readlines(LOG))
            # A part that waits until `other` started, at most a minute.
            function waits_for(name, other)
                mark("start", name)
                timedwait(() -> has_started(other), 60.0)
                mark("end", name)
                @test true
            end
            timed(name; is_alone = false) =
                TestPart(() -> (mark("start", name); sleep(0.5); mark("end", name); @test true);
                         name, is_alone)
            const parallel_suite = TestSuite("parallel", [
                TestPart(() -> waits_for("a", "b"); name = "a"), timed("b"),
                timed("alone"; is_alone = true), timed("d"),
            ])
            end
            """)
        output = IOBuffer()
        code = run_test_supervisor(["--workers", "2", "--threads", "1", "--memory", "1G",
                                    fixture, "parallel_suite"]; output)
        @test code == 0
        times = Dict{Tuple{String, String}, Float64}()
        for line in readlines(log)
            what, name, at = split(line)
            times[(what, name)] = parse(Float64, at)
        end
        start(name) = times[("start", name)]
        stop(name) = times[("end", name)]
        if _usable_cpus() >= 2
            @test start("b") < stop("a") && start("a") < stop("b")
        end
        @test start("alone") >= max(stop("a"), stop("b"))
        @test start("d") >= stop("alone")
        @test occursin("[w2] ", String(take!(output)))
    end

    @testset "a part over the memory runs once more in a new worker, then gets memory" begin
        folder = mktempdir()
        fixture = joinpath(folder, "MemoryFixture.jl")
        write(fixture, """
            module MemoryFixture
            using Test
            using Main.ProjecturedKernelTest: TestPart, TestSuite
            const held = Any[]
            function grows()
                push!(held, ones(UInt8, 1500 * 2^20))    # 1.5 GiB, held
                sleep(60)
                @test true
            end
            const memory_suite = TestSuite("memory", [TestPart(grows; name = "grows"),
                                                      TestPart(() -> (@test true); name = "after")])
            end
            """)
        record = joinpath(folder, "record.tsv")
        output = IOBuffer()
        code = run_test_supervisor(["--memory", "1G", "--limit", "120", "--record", record,
                                    fixture, "memory_suite"]; output)
        text = String(take!(output))
        @test code == 1
        @test occursin("memory; the part runs again in a new worker", text)
        @test [(r.part, r.result) for r in read_part_records(record)] ==
              [("grows", "memory"), ("after", "done")]
    end

    @testset "the record of a commit of main is stored, and a branch run is compared with it" begin
        root = mktempdir()
        settings = ["-c", "user.name=test", "-c", "user.email=test@example.com",
                    "-c", "commit.gpgsign=false"]
        git(arguments...) =
            run(pipeline(`git -C $root $settings $arguments`; stdout = devnull, stderr = devnull))
        commit() = readchomp(`git -C $root rev-parse --short=12 HEAD`)
        git("init", "-q", "-b", "main")
        git("commit", "-q", "--allow-empty", "-m", "first")
        first_commit = commit()
        columns = ["repository", "commit", "suite", "part", "pass", "fail", "error", "broken",
                   "result", "seconds"]
        row(at, part, pass, fail) =
            Dict("repository" => "", "commit" => at, "suite" => "s", "part" => part,
                 "pass" => string(pass), "fail" => string(fail), "error" => "0", "broken" => "0",
                 "result" => "done", "seconds" => "1.0")
        withenv("PROJECTURED_TEST_RECORDS" => mktempdir()) do
            output = IOBuffer()
            first_rows = [row(first_commit, "a", 2, 0), row(first_commit, "b", 1, 1)]
            store_and_compare_records(first_rows, columns, root; output)
            text = String(take!(output))
            @test occursin("Stored the record of commit $first_commit in", text)
            stored = joinpath(test_record_store(), repository_name(root), first_commit * ".tsv")
            @test isfile(stored)
            git("checkout", "-q", "-b", "topic")
            git("commit", "-q", "--allow-empty", "-m", "second")
            second = commit()
            store_and_compare_records([row(second, "a", 2, 0), row(second, "b", 2, 0),
                                       row(second, "c", 1, 0)], columns, root; output)
            text = String(take!(output))
            @test occursin("Stored the record of commit $second in", text)
            @test occursin("Compared with the stored record of main at $first_commit", text)
            @test occursin("changed  s/b: done: 1 pass, 1 fail", text)
            @test occursin("new      s/c", text)
            @test !occursin("s/a", text)
            # The peaks of the stored records of main, each part from the newest record.
            peak_columns = vcat(columns, ["peak_bytes"])
            peak_row(at, part, peak) = merge(row(at, part, 1, 0), Dict("peak_bytes" => string(peak)))
            git("checkout", "-q", "main")
            store_and_compare_records([peak_row(first_commit, "a", 100), peak_row(first_commit, "b", 200)],
                                      peak_columns, root; output)
            git("commit", "-q", "--allow-empty", "-m", "third")
            third = commit()
            store_and_compare_records([peak_row(third, "a", 300)], peak_columns, root; output)
            options = read_test_run_options(["--memory-from", "auto", "P", "test_p"])
            @test _record_peaks(options, root) == Dict("s/a" => 300, "s/b" => 200)
        end
    end

    @testset "a session keeps its worker, and a request runs the files in their new form" begin
        folder = mktempdir()
        fixture = joinpath(folder, "StayFixture.jl")
        write_fixture(answer) = write(fixture, """
            module StayFixture
            using Test
            using Main.ProjecturedKernelTest: TestPart, TestSuite
            answer() = $answer
            checked() = @test answer() == 1
            const stay_suite = TestSuite("stay", [checked])
            end
            """)
        write_fixture("1")
        session_output = IOBuffer()
        options = TestRunOptions(stay = joinpath(folder, "session"), limit = 120.0)
        session = errormonitor(@async run_test_session(options; output = session_output))
        request(arguments...) = begin
            output = IOBuffer()
            code = send_test_request(joinpath(folder, "session"), [arguments...];
                                     output, wait_seconds = 300)
            (code, String(take!(output)))
        end
        code, text = request(fixture, "stay_suite")
        @test code == 0
        write_fixture("2")
        code, text = request(fixture, "stay_suite")
        # The open worker says whether it has Revise. With Revise, the changed file
        # runs in its new form, in the same worker.
        has_revise = occursin("applied the changes of the files with Revise", text)
        @test has_revise || occursin("The workers have no Revise", text)
        @test code == (has_revise ? 1 : 0)
        if has_revise
            write_fixture("1 +")                         # Revise can not apply this
            code, text = request(fixture, "stay_suite")
            @test occursin("Revise could not apply the changes of the files", text)
            @test code == 2
        end
        write_fixture("1")
        code, text = request("--restart", fixture, "stay_suite")
        @test code == 0
        @test request("--stop") == (0, "")
        @test timedwait(() -> istaskdone(session), 60.0) == :ok && fetch(session) == 0
    end

    @testset "a worker loads only the home of its part, and another home gets a new worker" begin
        folder = mktempdir()
        leaf = joinpath(folder, "LeafFixture.jl")
        write(leaf, """
            module LeafFixture
            using Test
            # The worker of this part has loaded this file and no other fixture.
            leaf_alone() = @test !isdefined(Main, :UmbrellaFixture)
            end
            """)
        umbrella = joinpath(folder, "UmbrellaFixture.jl")
        write(umbrella, """
            isdefined(Main, :LeafFixture) || Base.include(Main, $(repr(leaf)))
            module UmbrellaFixture
            using Test
            using Main.ProjecturedKernelTest: TestPart, TestSuite
            using Main.LeafFixture: leaf_alone
            umbrella_part() = @test isdefined(Main, :UmbrellaFixture)
            const umbrella_suite = TestSuite("umbrella", [
                TestPart(leaf_alone), TestPart(umbrella_part),
                TestPart(() -> (@test isdefined(Main, :UmbrellaFixture)); name = "closure"),
            ])
            end
            """)
        record = joinpath(folder, "record.tsv")
        output = IOBuffer()
        code = run_test_supervisor(["--record", record, leaf, "leaf_alone", umbrella, "umbrella_suite"];
                                   output)
        @test code == 0
        # The order of the record follows the run: a worker takes the parts of its package first.
        @test sort([(r.suite, r.part, r.pass) for r in read_part_records(record)]) ==
              sort([("leaf_alone", "leaf_alone", 1), ("umbrella", "leaf_alone", 1),
                    ("umbrella", "umbrella_part", 1), ("umbrella", "closure", 1)])
    end

    @testset "a worker starts when its memory from the record fits beside the others" begin
        folder = mktempdir()
        log = joinpath(folder, "times.txt")
        files = map(("A", "B")) do letter
            file = joinpath(folder, "Memory$(letter)Fixture.jl")
            write(file, """
                module Memory$(letter)Fixture
                using Test
                using Main.ProjecturedKernelTest: TestPart, TestSuite
                function part_$(letter)()
                    open(io -> println(io, "start $(letter) ", time()), $(repr(log)), "a")
                    sleep(1.0)
                    open(io -> println(io, "end $(letter) ", time()), $(repr(log)), "a")
                    @test true
                end
                const suite_$(letter) = TestSuite("$(letter)", [TestPart(part_$(letter))])
                end
                """)
            file
        end
        # A peak of 2.4 GiB asks for 3 GiB, so two such workers do not fit in 4 GiB.
        earlier = joinpath(folder, "earlier.tsv")
        write(earlier, "suite\tpart\tpeak_bytes\nA\tpart_A\t$(round(Int, 2.4 * 2^30))\n" *
                       "B\tpart_B\t$(round(Int, 2.4 * 2^30))\n")
        output = IOBuffer()
        code = run_test_supervisor(["--workers", "2", "--threads", "1", "--memory", "4G",
                                    "--memory-total", "4G", "--memory-from", earlier,
                                    files[1], "suite_A", files[2], "suite_B"]; output)
        @test code == 0
        times = Dict(Tuple(split(line)[1:2]) => parse(Float64, split(line)[3]) for line in readlines(log))
        first_end = min(times[("end", "A")], times[("end", "B")])
        second_start = max(times[("start", "A")], times[("start", "B")])
        @test first_end <= second_start
    end

    @testset "a run with coverage writes a map, and a change runs the parts that execute it" begin
        repository = mktempdir()
        git(words...) = run(pipeline(`git -C $repository $words`; stdout = devnull, stderr = devnull))
        git("init", "-q", "-b", "main")
        git("config", "user.email", "test@example.com")
        git("config", "user.name", "test")
        lib = joinpath(repository, "CoveredLib.jl")
        source = """
            module CoveredLib
            function alpha(x)
                y = x + 1
                return y * 2
            end
            function beta(x)
                z = x - 1
                return z * 3
            end
            function gamma(x)
                if x > 0
                    return 1
                else
                    return -1
                end
            end
            end
            """
        write(lib, source)
        tests = joinpath(repository, "CoveredTests.jl")
        write(tests, """
            isdefined(Main, :CoveredLib) || Base.include(Main, $(repr(lib)))
            module CoveredTests
            using Test
            using Main.ProjecturedKernelTest: TestPart, TestSuite
            alpha_part() = @test Main.CoveredLib.alpha(1) == 4
            beta_part() = @test Main.CoveredLib.beta(1) == 0
            gamma_positive() = @test Main.CoveredLib.gamma(1) == 1
            gamma_negative() = @test Main.CoveredLib.gamma(-1) == -1
            const covered_suite = TestSuite("covered", [TestPart(alpha_part), TestPart(beta_part),
                                                        TestPart(gamma_positive), TestPart(gamma_negative)])
            end
            """)
        git("add", "-A")
        git("commit", "-q", "-m", "base")
        coverage = mktempdir()
        output = IOBuffer()
        @test run_test_supervisor(["--coverage", coverage, "--coverage-root", repository,
                                   tests, "covered_suite"]; output) == 0
        map = read_coverage_map(joinpath(coverage, "map.tsv"))
        @test startswith(first(eachline(joinpath(coverage, "map.tsv"))), "#parts\t")
        @test read_coverage_map_parts(joinpath(coverage, "map.tsv")) ==
              Set(["covered/alpha_part", "covered/beta_part", "covered/gamma_positive",
                   "covered/gamma_negative"])
        lines = get(map, lib, Dict{Int, Vector{String}}())
        @test get(lines, 4, String[]) == ["covered/alpha_part"]
        @test get(lines, 8, String[]) == ["covered/beta_part"]
        # The coverage of all the code adds up the parts and the loads. This run is not in the
        # repository of the fixture, so the file keeps its whole path.
        @test !isempty(readdir(joinpath(coverage, "load")))
        lcov = read(joinpath(coverage, "lcov.info"), String)
        @test occursin("SF:$lib\n", lcov)
        @test occursin("\nDA:4,1\n", lcov) && occursin("\nDA:12,1\n", lcov)
        # A map relative to the repository serves each checkout of the commit.
        relative = joinpath(coverage, "relative.tsv")
        write_coverage_map(coverage, relative; root = repository)
        @test get(get(read_coverage_map(relative), "CoveredLib.jl", Dict{Int, Vector{String}}()), 8,
                  String[]) == ["covered/beta_part"]
        # The newest tested commit among the first parents of HEAD, in the clone of the store.
        commit = readchomp(`git -C $repository rev-parse HEAD`)
        store = mktempdir()
        folder = joinpath(store, repository_name(repository), commit[1:12])
        status(failed) = write_tested_commit_status!(joinpath(folder, "status.tsv"),
            TestedCommitStatus(commit, "2026-12-01T10:00:00Z", 4, 1, Pair{String, String}[], failed))
        withenv("PROJECTURED_TESTED_COMMITS" => store) do
            @test find_tested_commit(repository) === nothing
            join_coverage_maps!(joinpath(folder, "map.tsv.gz"), [relative])
            status(String[])
            @test find_tested_commit(repository) == (; folder, commit, distance = 0)
            write(joinpath(repository, "other.txt"), "other")
            git("add", "-A")
            git("commit", "-q", "-m", "other")
            @test find_tested_commit(repository) == (; folder, commit, distance = 1)
            git("reset", "-q", "--hard", "HEAD~1")
        end
        function chosen(text)
            write(lib, text)
            record = joinpath(mktempdir(), "record.tsv")
            run_test_supervisor(["--changed", "HEAD", "--coverage-map", relative,
                                 "--record", record, tests, "covered_suite"]; output = IOBuffer())
            isfile(record) ? sort([r.part for r in read_part_records(record)]) : String[]
        end
        # A change in the body of beta runs the part that executes beta.
        @test chosen(replace(source, "return z * 3" => "return z * 3 + 0")) == ["beta_part"]
        # A change in one branch of gamma runs the part that executes that branch, and not
        # each part that executes gamma.
        @test chosen(replace(source, "return -1" => "return -1 + 0")) == ["gamma_negative"]
        # A change of the signature of alpha runs each part that executes a method of alpha.
        @test chosen(replace(source, "function alpha(x)" => "function alpha(x::Integer)")) == ["alpha_part"]
        # --list writes the chosen parts and runs none.
        listed = joinpath(mktempdir(), "selected.tsv")
        write(lib, replace(source, "return z * 3" => "return z * 3 + 0"))
        @test run_test_supervisor(["--changed", "HEAD", "--coverage-map", relative, "--list", listed,
                                   tests, "covered_suite"]; output = IOBuffer()) == 0
        @test readlines(listed) == ["covered/beta_part"]
        write(lib, source)
        # With no option, the newest tested commit chooses the parts, and says so.
        function chosen_by_default(text; arguments = String[])
            write(lib, text)
            record = joinpath(mktempdir(), "record.tsv")
            output = IOBuffer()
            run_test_supervisor([arguments..., "--record", record, tests, "covered_suite"]; output)
            (isfile(record) ? sort([r.part for r in read_part_records(record)]) : String[],
             String(take!(output)))
        end
        beta_changed = replace(source, "return z * 3" => "return z * 3 + 0")
        withenv("PROJECTURED_TESTED_COMMITS" => store) do
            parts, text = chosen_by_default(beta_changed)
            @test parts == ["beta_part"]
            @test occursin("the tested commit $(commit[1:12]) chooses the parts; it is green and 0 commits before HEAD.", text)
            @test occursin("1 of 4 parts run, and 3 do not run.", text)
            # A red tested commit runs the parts that failed in it again.
            status(["covered/gamma_negative"])
            parts, text = chosen_by_default(beta_changed)
            @test parts == ["beta_part", "gamma_negative"]
            @test occursin("it is red", text)
            @test occursin("the parts that failed in the tested commit run again: covered/gamma_negative.", text)
            status(String[])
            # --all runs all the parts.
            @test first(chosen_by_default(beta_changed; arguments = ["--all"])) ==
                  ["alpha_part", "beta_part", "gamma_negative", "gamma_positive"]
        end
        # With a clone that holds no first parent of HEAD, the folders of the changes since main
        # choose, and a change outside each folder of a test reaches no part.
        withenv("PROJECTURED_TESTED_COMMITS" => mktempdir()) do
            mkpath(joinpath(get_tested_commit_store(), repository_name(repository)))
            parts, text = chosen_by_default(beta_changed)
            @test parts == String[]
            @test occursin("no first parent of HEAD is a tested commit", text)
        end
        # With no clone for the repository, all the parts run.
        withenv("PROJECTURED_TESTED_COMMITS" => mktempdir()) do
            parts, text = chosen_by_default(beta_changed)
            @test length(parts) == 4
            @test occursin("no clone of a repository of tested commits", text)
        end
        write(lib, source)
    end

    @testset "a changed type chooses its users by the table of names" begin
        repository = mktempdir()
        git(words...) = run(pipeline(`git -C $repository $words`; stdout = devnull, stderr = devnull))
        git("init", "-q", "-b", "main")
        git("config", "user.email", "test@example.com")
        git("config", "user.name", "test")
        shapes = joinpath(repository, "Shapes.jl")
        source = """
            module Shapes
            struct Square
                side::Int
            end
            area(s::Square) = s.side^2
            const UNIT = Square(1)
            unit_side() = UNIT.side
            const REGISTRY = Any[]
            register(x) = push!(REGISTRY, x)
            register(Square(3))
            registered_side() = REGISTRY[1].side
            other(x) = x + 1
            module Inner
            const LIMIT = 3
            limit() = LIMIT
            end
            end
            """
        write(shapes, source)
        tests = joinpath(repository, "ShapesTests.jl")
        write(tests, """
            isdefined(Main, :Shapes) || Base.include(Main, $(repr(shapes)))
            module ShapesTests
            using Test
            using Main.ProjecturedKernelTest: TestPart, TestSuite
            construct_part() = @test Main.Shapes.Square(2).side == 2
            area_part() = @test Main.Shapes.area(Main.Shapes.UNIT) == 1
            unit_part() = @test Main.Shapes.unit_side() == 1
            registry_part() = @test Main.Shapes.registered_side() == 3
            other_part() = @test Main.Shapes.other(1) == 2
            limit_part() = @test Main.Shapes.Inner.limit() == 3
            const shapes_suite = TestSuite("shapes", [TestPart(construct_part), TestPart(area_part),
                                                      TestPart(unit_part), TestPart(registry_part),
                                                      TestPart(other_part), TestPart(limit_part)])
            end
            """)
        git("add", "-A")
        git("commit", "-q", "-m", "base")
        coverage = mktempdir()
        output = IOBuffer()
        withenv("PROJECTURED_TEST_RECORDS" => mktempdir()) do
            cd(repository) do
                @test run_test_supervisor(["--all", "--coverage", coverage, "--coverage-root", repository,
                                           tests, "shapes_suite"]; output) == 0
            end
        end
        @test occursin("The table of names: ", String(take!(output)))
        # The table: what each unit defines and uses, by the module that owns each name.
        table = read_name_table(joinpath(coverage, "names.tsv"))
        row(line) = only(r for r in table if r.file == "Shapes.jl" && r.first == line)
        @test row(2).kind === :type && "Main.Shapes.Square" in row(2).defines
        @test "Main.Shapes.area" in row(5).defines && "Main.Shapes.Square" in row(5).uses
        @test "Main.Shapes.UNIT" in row(6).defines && "Main.Shapes.Square" in row(6).uses
        @test "Main.Shapes.UNIT" in row(7).uses
        @test row(10).kind === :statement && isempty(row(10).defines)
        # A constant of an inner module has the module of the methods of its scope.
        @test row(14).defines == ["Main.Shapes.Inner.LIMIT"] && "Main.Shapes.Inner.LIMIT" in row(15).uses
        # A changed type chooses the part that constructs it, the part that runs a function
        # that names it, and the part that reads a constant made from it.
        map = read_coverage_map(joinpath(coverage, "map.tsv"))
        write(shapes, replace(source, "side::Int" => "side::Int64"))
        selection = select_covered_parts(map, repository, "HEAD"; names = table)
        @test sort([last(split(part, '/')) for part in selection.parts]) ==
              ["area_part", "construct_part", "unit_part"]
        @test isempty(selection.fallback)
        # The rule is a guess: it misses a part that reads a value of the type through a table
        # that a statement filled at load, because the statement defines no name.
        @test !("shapes/registry_part" in selection.parts)
        # With no table, the change goes by the folders of the file.
        @test select_covered_parts(map, repository, "HEAD").fallback == ["Shapes.jl"]
        write(shapes, replace(source, "const LIMIT = 3" => "const LIMIT = 4"))
        @test select_covered_parts(map, repository, "HEAD"; names = table).parts == Set(["shapes/limit_part"])
        write(shapes, source)
    end

    @testset "the files of the jobs make the folder of a tested commit" begin
        jobs = [mktempdir() for _ in 1:3]
        write(joinpath(jobs[1], "map.tsv"),
              "#parts\ta/one\ta/two\nsource/A.jl\t3\t5\t1\nsource/A.jl\t7\t7\t1,2\n")
        write(joinpath(jobs[2], "map.tsv"), "#parts\tb/three\nsource/A.jl\t7\t7\t1\nsource/B.jl\t1\t2\t1\n")
        header = "repository\tcommit\tsuite\tpart\tpass\tfail\terror\tbroken\tresult\tseconds\n"
        write(joinpath(jobs[1], "record.tsv"),
              header * "r\tc\ta\tone\t3\t0\t0\t0\tdone\t1.0\nr\tc\ta\ttwo\t2\t1\t0\t0\tdone\t1.0\n")
        write(joinpath(jobs[2], "record.tsv"), header * "r\tc\tb\tthree\t1\t0\t0\t0\ttimeout\t9.0\n")
        # The third job ended before it kept a file.
        store = mktempdir()
        commit = "0123456789abcdef0123456789abcdef01234567"
        folder = joinpath(store, commit[1:12])
        status = make_tested_commit_folder!(folder, jobs,
                                            ["one" => "success", "two" => "failure", "three" => "cancelled"];
                                            commit, date = "2026-12-01T10:00:00+01:00")
        @test !is_tested_commit_green(status)
        @test (status.parts, status.jobs) == (3, 3)
        @test status.failed_jobs == ["two" => "failure", "three" => "cancelled"]
        @test status.failed_parts == ["a/two", "b/three"]
        read_back = read_tested_commit_status(joinpath(folder, "status.tsv"))
        @test (read_back.commit, read_back.date, read_back.parts, read_back.jobs,
               read_back.failed_jobs, read_back.failed_parts) ==
              (commit, status.date, 3, 3, status.failed_jobs, status.failed_parts)
        # The joined map holds the lines of each job, and a line of two jobs has the parts of both.
        map = read_coverage_map(joinpath(folder, "map.tsv.gz"))
        @test sort(map["source/A.jl"][7]) == ["a/one", "a/two", "b/three"]
        @test map["source/A.jl"][4] == ["a/one"]
        @test map["source/B.jl"][2] == ["b/three"]
        @test read_coverage_map_parts(joinpath(folder, "map.tsv.gz")) == Set(["a/one", "a/two", "b/three"])
        @test countlines(joinpath(folder, "record.tsv")) == 4
        # The check of the choice: the parts whose result changed since this tested commit,
        # and the ones of them that the runner did not choose.
        previous_rows = last(_read_record_rows(joinpath(folder, "record.tsv")))
        row(suite, part, result, pass, fail, seconds) =
            Dict("suite" => suite, "part" => part, "result" => result, "pass" => pass, "fail" => fail,
                 "error" => "0", "broken" => "0", "seconds" => seconds)
        rows = [row("a", "one", "done", "3", "0", "2.0"), row("a", "two", "done", "3", "0", "4.0"),
                row("b", "three", "timeout", "1", "0", "9.0"), row("c", "four", "done", "1", "0", "1.0")]
        check = compute_selection_check(commit, previous_rows, rows, Set(["a/two"]); unchecked = ["job three"])
        @test first.(check.changed) == ["a/two", "c/four"]
        @test check.changed[2] == ("c/four" => ("none", "done 1 0 0 0"))
        @test check.missed == ["c/four"]
        @test check.seconds == (selected = 4.0, all = 16.0)
        path = joinpath(mktempdir(), "check.tsv")
        write_selection_check!(path, check)
        @test readlines(path) == ["previous\t$commit", "selected\t1\t4.0", "all\t16.0",
                                  "changed\ta/two\tdone 2 1 0 0\tdone 3 0 0 0",
                                  "changed\tc/four\tnone\tdone 1 0 0 0", "missed\tc/four",
                                  "unchecked\tjob three"]
        # The tool makes the same folder from the command line, and keeps the newest folders.
        passing = mktempdir()
        write(joinpath(passing, "record.tsv"), header * "r\tc\ta\tone\t3\t0\t0\t0\tdone\t1.0\n")
        write(joinpath(passing, "map.tsv"), "#parts\ta/one\nsource/A.jl\t3\t5\t1\n")
        ends = joinpath(mktempdir(), "jobs.tsv")
        write(ends, "one\tsuccess\n")
        tool = joinpath(@__DIR__, "..", "..", "..", "tool", "make-tested-commit.jl")
        output = read(`$(Base.julia_cmd()) --startup-file=no $tool --commit $("a" ^ 40) --date 2026-12-02T10:00:00Z
                       --jobs $ends --into $store --keep 1 $passing`, String)
        @test occursin("The tested commit aaaaaaaaaaaa: 1 parts of 1 jobs, green.", output)
        @test occursin("Removed the folders of 1 older tested commits.", output)
        @test readdir(store) == ["aaaaaaaaaaaa"]
        @test is_tested_commit_green(read_tested_commit_status(joinpath(store, "aaaaaaaaaaaa", "status.tsv")))
    end

    @testset "the runner gives back the memory that its workers no longer hold" begin
        folder = mktempdir()
        calls = joinpath(folder, "calls")
        tool = joinpath(folder, "bounded-run")
        write(tool, """
            #!/bin/sh
            echo "\$@" >> $calls
            echo "\$2: cap 8.0G -> 3.0G"
            """)
        chmod(tool, 0o755)
        withenv("BOUNDED_RUN_JOB" => "fake", "BOUNDED_RUN_BIN" => tool) do
            output = IOBuffer()
            # A cap 1 GiB or more above the need goes down to the need, in steps of 512 MiB.
            @test _shrink_job!(2^31 + 1, output; cap = 8 * 2^30) == 3 * 2^30
            @test readchomp(calls) == "shrink fake 2560M"
            @test occursin("The job gave back memory: fake: cap 8.0G -> 3.0G", String(take!(output)))
            # A cap less than 1 GiB above the need stays, and a run with no cap gives nothing.
            @test _shrink_job!(7 * 2^30 + 1, output; cap = 8 * 2^30) == 0
            @test _shrink_job!(2^30, output; cap = 0) == 0
            @test countlines(calls) == 1
        end
        # With no job of bounded-run, nothing is called.
        withenv("BOUNDED_RUN_JOB" => nothing) do
            @test _shrink_job!(2^30, IOBuffer(); cap = 8 * 2^30) == 0
        end
    end

    @testset "the command line of the supervisor" begin
        options = read_test_run_options(["--memory", "800M", "--limit", "30", "--only", "r\"^a\"",
                                         "--workers", "3", "P", "test_p", "Q", "test_q"])
        @test options.workers == 3
        @test read_test_run_options(["--workers", "auto", "--memory-total", "10G", "--memory-from",
                                     "r.tsv", "P", "test_p"]) isa TestRunOptions
        @test read_test_run_options(["--workers", "auto", "P", "test_p"]).workers == 0
        @test read_test_run_options(["--all", "P", "test_p"]).all
        @test !read_test_run_options(["P", "test_p"]).all
        @test read_test_run_options(["--coverage-map", "none", "P", "test_p"]).coverage_map == ""
        @test run_test_supervisor(["--coverage-map", "auto", "P", "test_p"]; output = IOBuffer()) == 2
        @test read_test_run_options(["--memory-total", "10G", "P", "test_p"]).memory_total == 10 * 2^30
        @test options.memory_bytes == 800 * 2^20
        @test options.limit == 30.0
        @test read_name_filter(options.only) == r"^a"
        @test read_name_filter("text") == "text" && read_name_filter("") === nothing
        @test options.suites == [("P", "test_p"), ("Q", "test_q")]
        @test run_test_supervisor(["P"]; output = IOBuffer()) == 2
        @test run_test_supervisor(["--help"]; output = IOBuffer()) == 0
    end
end
