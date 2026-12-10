# The parts of the recording that need no process: the trace, the list, the
# graph of the dependencies, and the package that keeps a call.

using ProjecturedPrecompile.PrecompileModule: DEFAULT_JULIA_LOAD_PATH,
    collect_compiling_packages, collect_package_closures, collect_traced_calls,
    compute_call_owners, find_call_owner, find_repository_root, has_package_workload,
    read_recorded_calls, sort_packages_for_recording, write_recorded_calls!

function _write_text_file!(path::AbstractString, text::AbstractString)
    mkpath(dirname(path))
    write(path, text)
    path
end

"""
    test_precompile_recording()

The trace keeps each call once and drops what it cannot read back, a list reads
back what it wrote, a recording takes each package after the packages that it
depends on, and a call goes to the lowest package that sees what it names.
"""
function test_precompile_recording()
    @testset "recording" begin
        mktempdir() do folder
            @testset "the trace" begin
                trace = _write_text_file!(joinpath(folder, "trace.jl"), """
                    precompile(Tuple{typeof(Base.sum), Array{Int64, 1}})
                    precompile(Tuple{typeof(Base.sum), Array{Int64, 1}})
                    precompile(Tuple{typeof(Main.driver), Int64})
                    precompile(Tuple{typeof(ProjecturedPrecompile.PrecompileModule.f), Base.PkgId})
                    precompile(Tuple{typeof(Base.length), String}) # recompile
                    #= 12.5 ms =# precompile(Tuple{typeof(Base.first), String})
                    precompile(Tuple{typeof(Base.identity), Base.Val{Base.Rational{Int64}(num=1, den=1)}})
                    precompile(Tuple{typeof(Base.last), )
                    not a call
                    """)
                @test collect_traced_calls(trace) == ["Tuple{typeof(Base.first), String}",
                                                      "Tuple{typeof(Base.identity), Base.Val{Base.Rational{Int64}(1, 1)}}",
                                                      "Tuple{typeof(Base.length), String}",
                                                      "Tuple{typeof(Base.sum), Array{Int64, 1}}"]
            end
            @testset "the list" begin
                path = joinpath(folder, "Probe", "precompile", "workload.txt")
                calls = ["Tuple{typeof(Base.sum), Array{Int64, 1}}", "Tuple{typeof(Base.length), String}"]
                @test write_recorded_calls!(path, calls; workload = "Probe") == path
                @test read_recorded_calls(path) == calls
                @test startswith(read(path, String), "# The calls that the workload of Probe compiled")
                write_recorded_calls!(path, String[]; workload = "Probe")
                @test !isfile(path)
            end
            @testset "the repository" begin
                root = joinpath(folder, "repository")
                _write_text_file!(joinpath(root, "package", "Low", "src", "Low.jl"),
                                  "module Low\nusing ProjecturedPrecompile: @compile_ahead\n@compile_ahead\nend\n")
                _write_text_file!(joinpath(root, "package", "Quiet", "src", "Quiet.jl"),
                                  "module Quiet\n# @compile_ahead is only named here\nend\n")
                @test collect_compiling_packages(root) == ["Low"]
                @test !has_package_workload(joinpath(root, "package", "Low"))
                _write_text_file!(joinpath(root, "package", "Busy", "src", "Busy.jl"),
                                  "module Busy\n@compile_ahead begin\n    run_it()\nend\nend\n")
                @test has_package_workload(joinpath(root, "package", "Busy"))
                @test collect_compiling_packages(root) == ["Busy", "Low"]
                @test find_repository_root(joinpath(root, "package", "Low", "src")) == root
                @test find_repository_root(folder) === nothing
                manifest = _write_text_file!(joinpath(root, "environment", "all", "Manifest.toml"), """
                    manifest_format = "2.0"
                    [[deps.Low]]
                    deps = ["Base64"]
                    [[deps.High]]
                    deps = ["Low"]
                    [[deps.Base64]]
                    """)
                closures = collect_package_closures(dirname(manifest))
                @test closures["High"] == Set(["High", "Low", "Base64"])
                @test closures["Base64"] == Set(["Base64"])
            end
            @testset "the order of a recording" begin
                # Each package depends on Platform, and Pivot depends on Chart too.
                packages = ["Book", "Chart", "Data", "Math", "Pivot", "Platform", "XML", "YAML"]
                closures = Dict(package => Set([package, "Platform"]) for package in packages)
                push!(closures["Pivot"], "Chart")
                order = sort_packages_for_recording(packages, closures)
                @test order == ["Platform", "Book", "Chart", "Data", "Math", "XML", "YAML", "Pivot"]
                @test all(findfirst(==(other), order) <= findfirst(==(package), order)
                          for package in packages for other in closures[package])
                @test packages == ["Book", "Chart", "Data", "Math", "Pivot", "Platform", "XML", "YAML"]
            end
            @testset "a process of a recording or a measure gets the default load path" begin
                preferences = joinpath(folder, "preferences")
                @test Base.parse_load_path(DEFAULT_JULIA_LOAD_PATH) == Base.DEFAULT_LOAD_PATH
                @test Base.parse_load_path(string(preferences, DEFAULT_JULIA_LOAD_PATH)) ==
                      [preferences; Base.DEFAULT_LOAD_PATH]
            end
            @testset "the owner of a call" begin
                closures = Dict("Kernel" => Set(["Kernel"]),
                                "Platform" => Set(["Platform", "Kernel"]),
                                "Json" => Set(["Json", "Platform", "Kernel"]),
                                "Graph" => Set(["Graph", "Platform", "Kernel"]),
                                "Fsm" => Set(["Fsm", "Graph", "Platform", "Kernel"]),
                                "Application" => Set(["Application", "Json", "Graph", "Fsm",
                                                      "Platform", "Kernel"]))
                candidates = ["Platform", "Json", "Graph", "Fsm", "Application"]
                owner(call) = find_call_owner(call, candidates, closures; fallback = "Application")
                # The lowest package that sees what the call names.
                @test owner("Tuple{typeof(Platform.f), Graph.Node}") == "Graph"
                @test owner("Tuple{typeof(Platform.f), Kernel.Cell}") == "Platform"
                # A bare name of a package counts as a module that the call names.
                @test owner("Tuple{typeof(Platform.f), Base.Val{Graph}}") == "Graph"
                # Base and a module that the manifest does not name are seen by all.
                @test owner("Tuple{typeof(Base.sum), Array{Int64, 1}}") == "Platform"
                # A call that joins two packages, where neither depends on the other.
                @test owner("Tuple{typeof(Json.f), Graph.Node}") == "Application"
                # The fallback when no candidate sees the call.
                @test find_call_owner("Tuple{typeof(Json.f), Graph.Node}", ["Json", "Graph"], closures;
                                      fallback = "Application") == "Application"
                owners = compute_call_owners(["Tuple{typeof(Platform.f), Graph.Node}",
                                              "Tuple{typeof(Json.f), Graph.Node}",
                                              "Tuple{typeof(Fsm.f), Graph.Node}"],
                                             candidates, closures; fallback = "Application")
                @test owners == Dict("Graph" => ["Tuple{typeof(Platform.f), Graph.Node}"],
                                     "Fsm" => ["Tuple{typeof(Fsm.f), Graph.Node}"],
                                     "Application" => ["Tuple{typeof(Json.f), Graph.Node}"])
            end
        end
    end
end
