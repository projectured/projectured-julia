# Writes the folder that a person gets: a program of Giulia with a window, and the libraries, the tables, the fonts and the licence texts that it needs.
# The computer of the person needs no Julia, no Giulia and no SDL. The program that includes this file loads `SimpleDirectMediaLayer` before,
# because SDL loads the libraries, and `ConverterModule`.

using .ConverterModule: ask_command

const REPOSITORY_FOLDER = realpath(joinpath(@__DIR__, "..", "..", ".."))
const FONT_FOLDER = joinpath(REPOSITORY_FOLDER, "asset", "font")

"The libraries that the program opens by name. Each other file of `lib` is one that these need."
const OPENED_LIBRARIES = ["libSDL2-2.0.so.0", "libSDL2_ttf-2.0.so.0"]

"The library of C and its parts come from the system, because two of them in one process do not work."
const SYSTEM_LIBRARIES = ["ld-linux-x86-64.so.2", "libc.so.6", "libdl.so.2", "libm.so.6", "libpthread.so.0", "librt.so.1"]

"The licence texts of the libraries whose package files carry none: Julia ships this one."
const LIBRARY_TEXTS = Dict("libz.so.1" => joinpath(REPOSITORY_FOLDER, "asset", "licence", "Zlib.txt"))

"""
A program that a person gets as a folder. `name` is the name of its folder and of its executable, `start` is the function that starts it, `text` is the README,
and `examples` is a folder with files that a person can open, or `nothing`.
"""
struct FolderProgram
    name::String
    start::String
    text::String
    examples::Union{Nothing, String}
end

"The end of each README: what the folder has, and where the sources are."
const SOURCE_TEXT = """
share/licenses/README names each part of this folder with its licence. The source of the editor is at https://github.com/projectured/projectured-julia
and is under the Mozilla Public License 2.0. The source of Giulia is at https://github.com/projectured/giulia and is under the MIT License.
"""

"The JSON editor."
const JSON_EDITOR = FolderProgram("json-editor", "run_json_editor(Vector{String})", """
The JSON editor of ProjecturEd, compiled with Giulia.

Start it with bin/json-editor. It needs Linux with an x86-64 processor and the library of C in version 2.34 or newer, which systems since 2022 have.
The editor shows an example. It can not open or save a file yet.

""" * SOURCE_TEXT, nothing)

"The whole editor."
const WHOLE_EDITOR = FolderProgram("projectured", "run_projectured(Vector{String})", """
ProjecturEd, compiled with Giulia. This is a first test, not a release.

Start it with bin/projectured, in the folder that the Explorer must show. Each argument is a file that gets a tab. The folder example has small files:

    cd example
    ../bin/projectured person.json

Run bin/projectured --help for the options. The program refuses an option that it does not know.

It needs Linux with an x86-64 processor and the library of C in version 2.34 or newer, which systems since 2022 have.

The assistant is a separate program, an agent that speaks the Agent Client Protocol. The agent claude-code-acp runs the Claude Code program on your computer:
Claude Code must be installed, and you must be signed in to it. The agent starts with your first message. The program looks for the agent in this order:

  1. The command that you set, with --agent-command or as "Agent command" in the group "Start" of the Settings tab.
  2. claude-code-acp/bin/claude-code-acp in this folder, if the folder has it.
  3. claude-code-acp in your PATH.

The agent does not have the tools of the editor yet, so it does not see your open tabs.

The program does not ask before it closes. Save with Ctrl+S.

The memory page, the formulas and the code that a person runs are not available yet. The program then shows a message and goes on.

""" * SOURCE_TEXT, joinpath(@__DIR__, "example"))

"The whole editor without a screen. The script `application-window-tests.jl` starts it one time for each of its cases."
const EDITOR_CASES = FolderProgram("projectured-cases", "write_window_case(Vector{String})", """
The tests of ProjecturEd, compiled with Giulia. The script tool/converter/rule/application-window-tests.jl of the source starts bin/projectured-cases.

""" * SOURCE_TEXT, nothing)

"The names of the libraries that the file of a library asks for."
function read_needed_libraries(file::String)
    found = [match(r"\(NEEDED\).*\[(.+)\]", line) for line in eachline(`readelf --dynamic --wide $file`)]
    return [String(something(name)[1]) for name in found if name !== nothing]
end

"The file of each library that the program needs, by the name that the program or another library asks for. `folders` is a text as for `LD_LIBRARY_PATH`."
function find_library_files(folders::String)
    files, waiting = Dict{String, String}(), copy(OPENED_LIBRARIES)
    while !isempty(waiting)
        name = pop!(waiting)
        (haskey(files, name) || name in SYSTEM_LIBRARIES) && continue
        places = filter(isfile, joinpath.(split(folders, ':'), name))
        isempty(places) && error("the program needs the library ", name, ", and none of these folders has it: ", folders)
        files[name] = realpath(first(places))
        append!(waiting, read_needed_libraries(files[name]))
    end
    return files
end

"The licence texts of a library, as the name of the part and its files. The package files of Julia have them beside the folder of the library."
function find_licence_files(name::String, file::String)
    haskey(LIBRARY_TEXTS, name) && return [first(splitext(basename(LIBRARY_TEXTS[name]))) => [LIBRARY_TEXTS[name]]]
    parts = joinpath(dirname(dirname(file)), "share", "licenses")
    isdir(parts) || error("the library ", name, " has no licence text beside it, in ", parts)
    return [part => readdir(joinpath(parts, part); join = true) for part in readdir(parts)]
end

"Copy the licence text of each part into `share/licenses/` of `folder`, and write the index `README` there."
function write_licence_texts(folder::String, libraries::Dict{String, String}, giulia_file::String, executable::String)
    sources = Dict{String, Vector{String}}()   # The file names that each part belongs to.
    texts = Dict{String, Vector{String}}(
        "ProjecturEd" => [joinpath(REPOSITORY_FOLDER, "LICENSE")],
        "Giulia" => joinpath.(dirname(realpath(giulia_file)), ["LICENSE", "THIRD-PARTY.md"]),
        "SimpleDirectMediaLayer.jl" => filter(file -> startswith(basename(file), "LICENSE"), readdir(pkgdir(SimpleDirectMediaLayer); join = true)),
        "palettes" => filter(file -> endswith(file, "-MIT.txt"), readdir(joinpath(REPOSITORY_FOLDER, "asset", "licence"); join = true)))
    foreach(part -> sources[part] = [executable], ("ProjecturEd", "Giulia", "SimpleDirectMediaLayer.jl"))
    sources["palettes"] = [string(executable, ", the colours of its palettes")]
    for (name, file) in libraries, (part, files) in find_licence_files(name, file)
        texts[part] = files
        push!(get!(sources, part, String[]), string("lib/", name, part == "Xorg_libX11" ? " and share/X11/locale" : ""))
    end
    for (part, files) in texts
        isempty(files) && error("no licence text for ", part)
        target = mkpath(joinpath(folder, "share", "licenses", part))
        foreach(file -> cp(file, joinpath(target, basename(file)); force = true), files)
    end
    lines = ["The parts of this folder, each with the folder of its licence texts here:", ""]
    append!(lines, [string("  ", part, "/  ", join(sort(sources[part]), ", ")) for part in sort!(collect(keys(texts)))])
    append!(lines, ["", "The licence of each font is beside it, in share/projectured/font.", "",
        "Portions of this software are copyright © 2026 The FreeType Project (https://freetype.org). All rights reserved."])
    write(joinpath(folder, "share", "licenses", "README"), join(lines, '\n') * "\n")
    return nothing
end

"""
Build `program`, which the open store has in `branch`, into the empty or new `folder`, with all that it needs. `library_folders` is a text as for
`LD_LIBRARY_PATH`. The result is the file that a person starts. The build of the whole editor needs about 30 minutes.
"""
function write_program_folder(program::FolderProgram, command::String, giulia_file::String, branch::String, library_folders::String, folder::String)
    file = joinpath(mkpath(joinpath(folder, "bin")), program.name)
    answer = ask_command(command, ["build", branch, program.start, file, "--processor", "x86-64", "--small"]; limit = 4 * 3600)
    isfile(file) || error("Giulia builds no executable: ", first(string(answer), 2000))
    libraries = find_library_files(library_folders)
    target = mkpath(joinpath(folder, "lib"))
    for (name, source) in libraries
        run(`strip --strip-unneeded -o $(joinpath(target, name)) $source`)
    end
    copy_folder(joinpath(dirname(dirname(libraries["libX11.so.6"])), "share", "X11", "locale"), joinpath(folder, "share", "X11", "locale"))
    copy_folder(FONT_FOLDER, joinpath(folder, "share", "projectured", "font"))
    write_licence_texts(folder, libraries, giulia_file, string("bin/", program.name))
    write(joinpath(folder, "README"), program.text)
    program.examples === nothing || copy_folder(program.examples, joinpath(folder, "example"))
    run(`chmod -R u+w,go-w,a+rX $folder`)   # The package files of Julia are read-only.
    return file
end

copy_folder(source::String, target::String) = (mkpath(dirname(target)); cp(source, target; force = true))

"""
Copy the agent program of the folder `agent` into the program folder `folder`, where the program looks for it first (`find_agent_program`). `agent` is what
`compile/build.jl` of ClaudeCodeACP.jl writes: a folder with `bin/claude-code-acp` and the libraries of the agent.
"""
function copy_agent_program(agent::String, folder::String)
    isfile(joinpath(agent, "bin", "claude-code-acp")) || error(agent, " has no bin/claude-code-acp")
    copy_folder(agent, joinpath(folder, "claude-code-acp"))
    run(`chmod -R u+w,go-w,a+rX $folder`)
    return nothing
end

"Write `folder` into one archive beside it, and give the archive. Two archives of equal folders are equal."
function write_program_archive(folder::String)
    archive = string(folder, ".tar.gz")
    run(pipeline(`tar --create --sort=name --mtime=2000-01-01 --owner=0 --group=0 --numeric-owner --directory $(dirname(folder)) $(basename(folder))`, `gzip --no-name -9`, archive))
    return archive
end

"""
A command that starts `program` from its `folder` in a system that has only the library of C: no other library, no Julia, no font and no home folder. It needs the
program `bwrap`. The variables make a window without a screen.
"""
function make_bare_system_command(program::FolderProgram, folder::String, arguments::Cmd)
    system = dirname(only(filter(file -> basename(file) == "libc.so.6", Base.Libc.Libdl.dllist())))
    views = reduce(vcat, ["--ro-bind", realpath(joinpath(system, name)), string("/lib/x86_64-linux-gnu/", name)] for name in SYSTEM_LIBRARIES)
    return `bwrap --unshare-all --die-with-parent --clearenv --setenv SDL_VIDEODRIVER dummy --setenv SDL_RENDER_DRIVER software --proc /proc --dev /dev --tmpfs /tmp
        $views --symlink /lib/x86_64-linux-gnu /lib64 --ro-bind $folder /program /program/bin/$(program.name) $arguments`
end
