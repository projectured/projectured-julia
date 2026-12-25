# The three ways of Julia to an executable: the package builder of the editor, `juliac` with the whole library, and `juliac --trim`.

"The compilers of executables, with a depot and an environment of their own. A measure of the program never counts their compile."
struct JuliaTools
    folder::String
    source::String
end

get_tool_depot(tools::JuliaTools) = joinpath(tools.folder, "depot")

function run_tool(tools::JuliaTools, project::AbstractString, code::AbstractString)
    command = `$(Base.julia_cmd()[1]) --startup-file=no --project=$project -e $code`
    run(addenv(command, "JULIA_DEPOT_PATH" => "$(get_tool_depot(tools)):$KEPT_DEPOT:", "JULIA_LOAD_PATH" => nothing, "JULIA_PKG_PRECOMPILE_AUTO" => "0"))
    return nothing
end

"Install and compile the two compilers of executables, and Revise. The first call can need the network."
function prepare_tools!(tools::JuliaTools)
    juliac = joinpath(tools.folder, "juliac")
    mkpath(get_tool_depot(tools))
    isfile(joinpath(juliac, "Manifest.toml")) || (mkpath(juliac); run_tool(tools, juliac, "using Pkg; Pkg.add(\"JuliaC\")"))
    run_tool(tools, juliac, "using Pkg; Pkg.precompile(); using JuliaC")
    revise = joinpath(tools.folder, "revise")
    isfile(joinpath(revise, "Manifest.toml")) || (mkpath(revise); run_tool(tools, revise, "using Pkg; Pkg.add(\"Revise\")"))
    run_tool(tools, revise, "using Pkg; Pkg.precompile(); using Revise")
    run_tool(tools, joinpath(tools.source, "environment", "build"), "using Pkg; Pkg.instantiate(); Pkg.precompile(); using ProjecturedBuilder, PackageCompiler")
    return nothing
end

"The ways to an executable, with the name that the table gives each one."
const EXECUTABLE_WAYS = [:builder => "the package builder", :stripped => "the package builder without metadata", :juliac => "juliac", :trim => "juliac --trim"]

get_bundle_folder(program::JuliaProgram, way::Symbol) = joinpath(program.folder, "executable-$way")
get_executable(program::JuliaProgram, way::Symbol) = joinpath(get_bundle_folder(program, way), "bin", "key-press")

"The files with the code of the program. The builder keeps the image of the program in a file beside the small one that starts it."
get_program_files(program::JuliaProgram, way::Symbol) =
    filter(isfile, [get_executable(program, way), joinpath(get_bundle_folder(program, way), "lib", "julia", "sys.so")])

"""
Build the executable in one of the three ways, and give what the build used. The code is for the processor of this computer. The builder makes a new
image with only the standard libraries that the program needs. Without metadata, the image has no names of source files, lines and variables.
"""
function build_executable(program::JuliaProgram, tools::JuliaTools, way::Symbol; cores::Integer)
    bundle, package = get_bundle_folder(program, way), get_package_folder(program)
    rm(bundle; recursive = true, force = true)
    if way in (:builder, :stripped)
        project = joinpath(tools.source, "environment", "build")
        # The builder runs the program one time and compiles each function that it used. The compile ahead of the package is not enough for an image.
        used = joinpath(program.folder, "used-functions.jl")
        write(used, "using $PROGRAM_NAME\n$PROGRAM_NAME.run_program([$(repr(get_input_file(program))), $(repr(joinpath(package, "requests.txt"))), \"/dev/null\"])\n")
        code = """
            using ProjecturedBuilder, PackageCompiler
            builder = ProjecturedBuilder.BuilderModule
            PackageCompiler.create_app($(repr(package)), $(repr(bundle)); executables = ["key-press" => "julia_main"], force = true,
                incremental = false, filter_stdlibs = true, cpu_target = "native", sysimage_build_args = $(way === :stripped ? "`-O3 -g0 --strip-metadata`" : "`-O3 -g1`"),
                precompile_execution_file = $(repr(used)))
            builder.remove_unread_files!($(repr(bundle)), $(repr(joinpath(package, "Manifest.toml"))))
            """
    else
        project = joinpath(tools.folder, "juliac")
        trim = way === :trim ? ["--trim=safe", "--experimental"] : String[]
        code = "using JuliaC; JuliaC.main($(repr(["--output-exe", "key-press", "--bundle", bundle, "--cpu-target", "native", "--verbose", trim..., package])))"
    end
    command = `$(Base.julia_cmd()[1]) --startup-file=no --project=$project -e $code`
    command = addenv(command, "JULIA_DEPOT_PATH" => "$(joinpath(program.folder, "depot")):$(get_tool_depot(tools)):$KEPT_DEPOT:", "JULIA_LOAD_PATH" => nothing,
        "JULIA_PKG_OFFLINE" => "true", "JULIA_NUM_PRECOMPILE_TASKS" => string(cores), "JULIA_IMAGE_THREADS" => string(cores))
    return run_counted(command; cores, log = joinpath(program.folder, "build-$way.txt"))
end

"Why Julia did not make the executable: the calls that `--trim` refuses, or the memory at the end."
function describe_failure(failed::FailedCommand)
    calls = [match(r"for ([^:]+):", line) for line in eachline(failed.log) if startswith(line, "Error #")]
    memory = "it had $(round(failed.memory / 2^30; digits = 1)) GB"
    isempty(calls) && return "the build ended with a fault after $(round(Int, failed.seconds)) s; $memory"
    names = unique(String(last(split(call[1], '.'))) for call in calls if call !== nothing)
    editor_names = filter(name -> !isdefined(Base, Symbol(name)), names)
    return "Julia refuses it: $(length(calls)) calls whose method it does not know before the run, such as of `$(join(first(editor_names, 3), "`, `"))`; $memory"
end

"Write a package whose program prints one line and ends. Its executables show what each program of Julia has without the editor."
function write_small_package!(program::JuliaProgram)
    package = get_package_folder(program)
    rm(package; recursive = true, force = true)
    mkpath(joinpath(package, "src"))
    write(joinpath(package, "src", "$PROGRAM_NAME.jl"), """
        module $PROGRAM_NAME
        run_program(arguments) = println(Core.stdout, "started")
        julia_main()::Cint = (run_program(ARGS); 0)
        (@main)(arguments::Vector{String})::Cint = (run_program(arguments); 0)
        end
        """)
    open(io -> TOML.print(io, Dict("name" => PROGRAM_NAME, "uuid" => PROGRAM_UUID, "version" => "0.1.0")), joinpath(package, "Project.toml"), "w")
    write(get_input_file(program), "")
    write(joinpath(package, "requests.txt"), "")
    run_julia(program, `-e 'using Pkg; Pkg.resolve()'`)
    return nothing
end
