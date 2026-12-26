# The package of Julia around the program "key press", its depot, and the three ways to an executable.

using TOML

const PROGRAM_NAME = "KeyPressProgram"
const PROGRAM_UUID = "5b0c8f0e-6d0a-4c55-9c0e-0f6f3f1d2a11"
const KEPT_DEPOT = joinpath(homedir(), ".julia")

"""
A program of Julia that the command measures. `text` is the folder of the converted text. Without it, the program is the control: the original packages of
`source`, a checkout of this repository. `tests` is then the folder of the converted text whose tests the control also runs, or nothing.
"""
struct JuliaProgram
    folder::String
    source::String
    text::Union{Nothing, String}
    tests::Union{Nothing, String}
end

JuliaProgram(folder, source, text) = JuliaProgram(folder, source, text, text)

"The file of the converted text that both languages compile."
get_text_file(folder::AbstractString) = joinpath(folder, "program.gl")

get_package_folder(program::JuliaProgram) = joinpath(program.folder, "package")
get_input_file(program::JuliaProgram) = joinpath(get_package_folder(program), "input.txt")
get_log_file(program::JuliaProgram) = joinpath(program.folder, "log.txt")

"The packages of the editor below JSON, with their folders."
const EDITOR_PACKAGES = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedJSON", "ProjecturedPrecompile"]

name_text_part(number::Integer) = joinpath("text", "part-$(lpad(number, 3, '0')).jl")

"The lines of one file of the converted text in Julia. The packages of the editor have about as many in a file."
const PART_LINES = 300

"""
Split the converted text into parts of about `PART_LINES` lines. The parts one after the other are the text, byte for byte, and each definition is whole. A
person works with many files, and an open session reads a changed file as a whole, so one large file would make each change slow.
"""
function split_text(text::String)
    parts, part_start, place, lines = SubString{String}[], 1, 1, 0
    while place <= ncodeunits(text)
        _, next = Meta.parse(text, place)
        lines += count(==('\n'), SubString(text, place, prevind(text, next)))
        place = next
        if lines >= PART_LINES || place > ncodeunits(text)
            push!(parts, SubString(text, part_start, prevind(text, place)))
            part_start, lines = place, 0
        end
    end
    join(parts) == text || error("the parts are not the converted text")
    return parts
end

"Write the converted text of the folder `text` into the package, and give the lines that include its parts."
function write_text_parts!(package, text)
    parts = split_text(read(get_text_file(text), String))
    rm(joinpath(package, "src", "text"); recursive = true, force = true)
    mkpath(joinpath(package, "src", "text"))
    foreach(((number, part),) -> write(joinpath(package, "src", name_text_part(number)), part), enumerate(parts))
    return join("include(\"$name\")\n" for name in ["head.jl"; name_text_part.(eachindex(parts)); "tail.jl"])
end

write_module!(package, body) = write(joinpath(package, "src", "$PROGRAM_NAME.jl"), "module $PROGRAM_NAME\n$(body)include(\"JuliaSupport.jl\")\nend\n")

"Write the package of the program. An edit of the command changes only this copy, and never the checkout."
function write_package!(program::JuliaProgram)
    package = get_package_folder(program)
    rm(package; recursive = true, force = true)
    mkpath(joinpath(package, "src"))
    rule, measure = joinpath(program.source, "tool", "converter", "rule"), joinpath(program.source, "tool", "converter", "measure")
    cp(joinpath(measure, "key-press-input.txt"), get_input_file(program))
    write(joinpath(package, "requests.txt"), "times 1000\npress 10\ndraw 2\nwrite /dev/null\nfacts\nstop\n")
    cp(joinpath(measure, "JuliaSupport.jl"), joinpath(package, "src", "JuliaSupport.jl"))
    dependencies = Dict{String,Any}("PrecompileTools" => "aea7be01-6a6a-4083-8856-8a6e6704d82a")
    project = Dict{String,Any}("name" => PROGRAM_NAME, "uuid" => PROGRAM_UUID, "version" => "0.1.0", "deps" => dependencies)
    if program.text === nothing
        copied = joinpath(program.folder, "checkout")
        rm(copied; recursive = true, force = true)
        mkpath(copied)
        run(pipeline(`git -C $(program.source) archive HEAD package source asset/font`, `tar -x -C $copied`))
        project["sources"] = Dict{String,Any}()
        project["preferences"] = Dict{String,Any}()
        for name in EDITOR_PACKAGES
            folder = joinpath(copied, "package", name)
            dependencies[name] = TOML.parsefile(joinpath(folder, "Project.toml"))["uuid"]
            project["sources"][name] = Dict("path" => folder)
            # The workload of the program compiles what the program uses, so the packages compile no list of calls of their own.
            name == "ProjecturedPrecompile" || (project["preferences"][name] = Dict("precompile_calls" => "none"))
        end
        dependencies["Test"] = "8dfed614-e22c-5e08-85e1-65c5234f0b40"
        foreach(name -> cp(joinpath(rule, name), joinpath(package, "src", name)), ["EditorKeyPress.jl", "EditorMeasure.jl"])
        body = "using ProjecturedKernel, ProjecturedPlatform, ProjecturedJSON\ninclude(\"EditorKeyPress.jl\")\ninclude(\"EditorMeasure.jl\")\nusing .EditorMeasure: run_editor_measure\n"
        program.tests === nothing || (body *= "include(\"RecordedTests.jl\")\n")
    else
        # Only Julia needs the files `head.jl` and `tail.jl`. Only Giulia needs `only-giulia.gl`: the functions that Julia has itself.
        foreach(name -> cp(joinpath(program.text, name), joinpath(package, "src", name)), ["head.jl", "tail.jl"])
        body = write_text_parts!(package, program.text)
    end
    write_module!(package, body)
    open(io -> TOML.print(io, project), joinpath(package, "Project.toml"), "w")
    run_julia(program, `-e 'using Pkg; Pkg.resolve()'`)
    program.text === nothing && program.tests !== nothing &&
        run_julia(program, `$(joinpath(measure, "write-recorded-tests.jl")) $(get_text_file(program.tests)) $(joinpath(package, "src", "RecordedTests.jl"))`)
    return nothing
end

"""
The depot of the program. It has the sources of the registered packages, and no compiled file but those of the program and of the packages below it. With
`keeps_base`, the base image of Julia that the package builder made stays.
"""
function empty_depot!(program::JuliaProgram; keeps_base = false)
    depot = joinpath(program.folder, "depot")
    mkpath(depot)
    foreach(name -> keeps_base && name == "scratchspaces" || rm(joinpath(depot, name); recursive = true), readdir(depot))
    foreach(name -> symlink(joinpath(KEPT_DEPOT, name), joinpath(depot, name)), ["packages", "registries", "artifacts"])
    return depot
end

"""
Julia with the package of the program, on one thread, and with a garbage collector of one thread. A compile uses all processors that the command gives it:
without a number in the environment, Julia compiles packages beside each other and shares the processors between them and the parts of an image.
"""
function make_julia_command(program::JuliaProgram, arguments::Cmd)
    command = `$(Base.julia_cmd()[1]) --startup-file=no --threads=1,0 --gcthreads=1 --project=$(get_package_folder(program)) $arguments`
    return addenv(command, "JULIA_DEPOT_PATH" => joinpath(program.folder, "depot") * ":", "JULIA_LOAD_PATH" => nothing, "JULIA_PKG_OFFLINE" => "true",
        "JULIA_PKG_PRECOMPILE_AUTO" => "0", "JULIA_NUM_PRECOMPILE_TASKS" => nothing, "JULIA_IMAGE_THREADS" => nothing)
end

run_julia(program::JuliaProgram, arguments::Cmd) =
    run(pipeline(make_julia_command(program, arguments); stdout = get_log_file(program), stderr = get_log_file(program), append = true))

"The program as a package in a process of Julia."
make_package_command(program::JuliaProgram) = make_julia_command(program, `-e "using $PROGRAM_NAME; $PROGRAM_NAME.run_program(ARGS)" --`)

"Compile the package and all packages below it, and load it."
compile_package(program::JuliaProgram; cores::Integer) =
    run_counted(make_julia_command(program, `-e "using $PROGRAM_NAME"`); cores, log = get_log_file(program))
