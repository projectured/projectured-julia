# Fragment of `BuilderModule` — the build with the compiler server: the second
# build of a binary writes a small file of changes beside the image.
#
# `CompilerServer.executable_build` makes the bundle of the written package in
# the fastest way that carries what changed since the build before. The first
# build loads the sources and writes the image. A later build starts a process
# from that image, applies the sources of now, and writes a file of changes
# beside the image, or the whole image when a file can not carry the edit. It
# refuses no edit, and it makes the first build again by itself when an input
# of the build changed: the manifest or the preferences of the package, an
# option, the Julia.
#
# The compiler server needs a Julia with its hooks, and `build_executable`
# takes this way by itself with such a Julia. The part of the builder is the
# package, the options, the launcher and the end steps that each build has.

# Loaded by its identity in the step that compiles, as `PACKAGE_COMPILER` is.
const COMPILER_SERVER =
    Base.PkgId(Base.UUID("b9f42e07-4c72-477d-b783-e20d04cdfd76"), "CompilerServer")

# Where a person reads what the compiler server is and which Julia it needs.
const COMPILER_SERVER_URL = "https://github.com/projectured/CompilerServer.jl"

# The line that the record of a build with the compiler server ends with. The
# record is a part of the package of the binary, so each build writes the same
# line.
const COMPILER_SERVER_RECORD_LINE =
    "CompilerServer.jl: built by CompilerServer.executable_build; a later build of the " *
    "same output wrote a file of changes or the whole image\n"

"""
    has_compiler_server_julia() -> Bool

Whether the running Julia has the hooks of the compiler server. Such a Julia
declares `--deterministic-object-ids`, and the option is a field of
`Base.JLOptions`. A build with the compiler server needs it.
"""
has_compiler_server_julia() = :deterministic_object_ids in fieldnames(Base.JLOptions)

"""
    get_compiler_server_state(output) -> String

The folder where `CompilerServer.executable_build` keeps the state of the
builds of the bundle `output`: beside the bundle, in `<output>.build`. It holds
the machine code of each function, the image that a later build starts from,
and `builds.txt`, the record of the builds with the way and the reason of each
one.

**The state belongs to the image of the bundle.** A build of another way
writes another image, so it removes the state: a later build with the compiler
server would write a file of changes for an image that the bundle does not
hold.
"""
get_compiler_server_state(output::AbstractString) = abspath(output) * ".build"

"""
    describe_compiler_server_build() -> String

The words that tell a person what a build with the compiler server gives.
"""
describe_compiler_server_build() = """
    This Julia has the hooks of CompilerServer.jl, so the build compiles through
    it. The first build of a binary loads the sources and writes the
    image. Every later build of the same output writes a small file of changes
    beside the image, or the whole image when a file can not carry the edit. No
    edit is refused. --no-compiler-server compiles the whole program with
    PackageCompiler.
    """

# What is missing for a build with the compiler server, or `nothing`. Only a
# build that would take that way asks.
function _find_missing_compiler_server_part()
    Sys.islinux() || return "the compiler server builds on Linux only"
    Base.locate_package(COMPILER_SERVER) === nothing &&
        return "the environment of this build does not hold CompilerServer.jl; " *
               "environment/build-compiler-server holds it, and tool/build-binary.jl " *
               "builds in that environment with this Julia"
    nothing
end

# What a build asks for that a build with the compiler server does not give, or
# `nothing`. The image of such a build starts from the image of the running
# Julia, holds code for one processor target, and keeps its metadata, because a
# later build applies an edit to it.
function _find_compiler_server_limit(incremental::Bool, strip_metadata::Bool,
                                     cpu_target::AbstractString)
    incremental || return "a fresh image"
    (isempty(cpu_target) || occursin(';', cpu_target)) && return "code for several processor targets"
    strip_metadata && return "an image without docstrings and source locations"
    nothing
end

# The way of a build: `:compiler_server` or `:plain`.
#
# The Julia that runs the build chooses. With the hooks of the compiler server,
# a build that compiles builds with the compiler server, unless it asks for what
# that way does not give: such a build compiles the whole program with
# PackageCompiler and says so. A Julia with no hooks compiles the whole program
# and says where a person reads about the compiler server.
# `compiler_server = false` is the plain way with each Julia, and it says
# nothing. A call with `compile = false`, as a script that runs from source
# makes, compiles nothing, so it says nothing. The facts about the Julia are
# keywords, so that a test does not depend on the Julia that runs it.
function _choose_build_way(compiler_server::Bool, incremental::Bool, compile::Bool;
                           strip_metadata::Bool = false,
                           cpu_target::AbstractString = "native",
                           compiler_server_julia::Bool = has_compiler_server_julia(),
                           find_missing_compiler_server_part = _find_missing_compiler_server_part)
    compiler_server && compile || return :plain
    if !compiler_server_julia
        @info "build_executable: this Julia has no hooks of CompilerServer.jl, so this " *
              "build compiles the whole program with PackageCompiler. With such a Julia, " *
              "a build after an edit compiles the edit only: see $COMPILER_SERVER_URL. " *
              "--no-compiler-server asks for this build and says nothing."
        return :plain
    end
    limit = _find_compiler_server_limit(incremental, strip_metadata, cpu_target)
    if limit !== nothing
        @info "build_executable: this build asks for $limit, which a build with " *
              "CompilerServer.jl does not give, so it compiles the whole program with " *
              "PackageCompiler"
        return :plain
    end
    missing_part = find_missing_compiler_server_part()
    if missing_part === nothing
        @info "build_executable: this build compiles with CompilerServer.jl.\n" *
              describe_compiler_server_build()
        return :compiler_server
    end
    @info "build_executable: $missing_part, so this build compiles the whole program " *
          "with PackageCompiler"
    :plain
end

# The state of the compiler server of `output` goes when a build of another way
# writes the bundle; see `get_compiler_server_state`.
function _remove_compiler_server_state!(output::AbstractString)
    state = get_compiler_server_state(output)
    isdir(state) || return false
    @info "build_executable: removing $state, the state of CompilerServer.jl of the old " *
          "output: this build writes another image"
    rm(state; recursive = true)
    true
end

# The arguments with which a build calls `CompilerServer.executable_build`. The
# command makes no executable: the builder links its own launcher. `found` asks
# for the first build again.
_make_compiler_server_keywords(; optimization::Integer, debug_info::Integer,
                               cpu_target::AbstractString, found::Bool) =
    (; executables = Pair{String,String}[],
       sysimage_build_args = `-O$(optimization) -g$(debug_info)`,
       cpu_target = String(cpu_target),
       include_lazy_artifacts = true,
       first = found)

# The step that a build with the compiler server puts in the place of
# `compile_app`: the call of the one command, and then the launcher. A first
# build makes the bundle new, so its program is linked after it; a later build
# keeps the program.
function _make_compiler_server_step(found::Bool)
    (project, out, program; force, optimization, debug_info, strip_metadata,
     cpu_target, incremental, filter_stdlibs) -> begin
        build = getfield(Base.require(COMPILER_SERVER), :executable_build)
        @info "Building $program with CompilerServer.jl" found
        Base.invokelatest(build, String(project), String(out);
                          _make_compiler_server_keywords(; optimization, debug_info,
                                                         cpu_target, found)...)
        is_launcher_stale(out, program) && link_launcher!(out, program)
        out
    end
end
