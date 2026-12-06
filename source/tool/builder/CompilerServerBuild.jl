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
# package, the options, the trace of the workload, the launcher and the end
# steps that each build has.
#
# The image holds the code of two lists of calls. Each package compiles its
# recorded calls when the first build loads it. The builder traces the workload
# of the binary in a process of its own, and the first build compiles the
# statements of that trace (`trace_workload!`). The trace belongs to the
# output: a build makes it when the output has none, and with `found`.

# Loaded by its identity in the step that compiles, as `PACKAGE_COMPILER` is.
const COMPILER_SERVER =
    Base.PkgId(Base.UUID("b9f42e07-4c72-477d-b783-e20d04cdfd76"), "CompilerServer")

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
    it. The first build of a binary traces the workload of the binary, loads the
    sources and writes the image. Every later build of the same output writes a
    small file of changes beside the image, or the whole image when a file can
    not carry the edit. No edit is refused. --found makes the first build and
    the trace again. --no-reactive compiles the whole program with PackageCompiler.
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
                                     strip_uncompiled::Symbol, cpu_target::AbstractString)
    incremental || return "a fresh image"
    (isempty(cpu_target) || occursin(';', cpu_target)) && return "code for several processor targets"
    strip_metadata && return "an image without docstrings and source locations"
    strip_uncompiled === :none ||
        return "an image without the calls that it holds no machine code for"
    nothing
end

# The way of a build: `:compiler_server`, `:reactive` or `:plain`.
#
# The Julia that runs the build chooses. With the hooks of the compiler server,
# `reactive = :auto` builds with the compiler server, unless the build asks for
# what that way does not give: such a build compiles the whole program with
# PackageCompiler and says so. Without them, `_choose_reactive_build` chooses
# between the reactive build and the plain one. `reactive = false` is the plain
# way with each Julia, and `reactive = true` is the reactive build for a Julia
# that has the reactive compiler. The facts about the Julia are keywords, so
# that a test does not depend on the Julia that runs it.
function _choose_build_way(reactive::Union{Bool,Symbol}, output::AbstractString,
                           incremental::Bool, performance_counters::Bool, compile::Bool;
                           strip_metadata::Bool = false, strip_uncompiled::Symbol = :none,
                           cpu_target::AbstractString = "native",
                           compiler_server_julia::Bool = has_compiler_server_julia(),
                           find_missing_compiler_server_part = _find_missing_compiler_server_part,
                           reactive_julia::Bool = has_reactive_julia(),
                           find_missing_part = _find_missing_reactive_part)
    if compiler_server_julia && compile &&
       (reactive === :auto || (reactive === true && !reactive_julia))
        reactive === true &&
            error("build_executable: `reactive = true` (--reactive, --dev, --watch) asks for " *
                  "the reactive build, and this Julia has no reactive compiler. It has the " *
                  "hooks of CompilerServer.jl: a build with `reactive = :auto`, the default, " *
                  "writes a file of changes for an edit")
        limit = _find_compiler_server_limit(incremental, strip_metadata, strip_uncompiled, cpu_target)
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
        return :plain
    end
    chosen = _choose_reactive_build(reactive, output, incremental, performance_counters, compile;
                                    strip_uncompiled, reactive_julia, find_missing_part)
    chosen isa Bool ||
        error("build_executable: `reactive` is true, false or :auto, not $(repr(reactive))")
    chosen ? :reactive : :plain
end

# A build with the compiler server takes none of the options of the reactive
# store: each one is refused before anything is written. `found` is the one that
# it takes, as the first build again.
function _check_compiler_server_options(tracked, refresh_trace::Bool, server::Bool,
                                        image::Symbol, delta_optimization::Integer,
                                        optimization::Integer, compact::Tuple{Int,Float64},
                                        trimmed::Bool)
    asked = tracked !== nothing ? "`tracked`" :
            refresh_trace ? "`refresh_trace` (--refresh-trace)" :
            !server ? "`server = false` (--no-server)" :
            image !== :overlay ? "`image = :$image` (--image)" :
            delta_optimization != optimization ? "`delta_optimization` (--delta-optimization, --dev)" :
            compact != _get_reactive_compact_default() ? "`compact` (--compact)" :
            trimmed ? "`trimmed` (--trim)" : nothing
    asked === nothing ||
        error("build_executable: $asked is an option of the reactive build, and this build " *
              "compiles with CompilerServer.jl, which has no such option. CompilerServer.jl " *
              "tracks the sources of each path package of the build by itself, and it " *
              "starts a process from the image for each build")
    nothing
end

# What a build of another way leaves beside the bundle, which no build with the
# compiler server reads: the folder of the object archive of a linked program.
# The first build with the compiler server replaces the bundle itself.
function _remove_linked_output!(output::AbstractString)
    folder = dirname(get_object_archive(output))
    isdir(folder) || return false
    @info "build_executable: removing $folder, the object archive of a build of another way"
    rm(folder; recursive = true)
    true
end

# The state of the compiler server of `output` and the trace of its workload go
# when a build of another way writes the bundle; see
# `get_compiler_server_state` and `get_workload_trace`.
function _remove_compiler_server_state!(output::AbstractString)
    rm(get_workload_trace(output); recursive = true, force = true)
    state = get_compiler_server_state(output)
    isdir(state) || return false
    @info "build_executable: removing $state, the state of CompilerServer.jl of the old " *
          "output: this build writes another image"
    rm(state; recursive = true)
    true
end

"""
    get_workload_trace(output) -> String

The folder where a build with the compiler server keeps the trace of the
workload of the bundle `output`: beside the bundle, in `<output>.trace`. Its
file `statements.jl` holds one `precompile` statement for each call that the
workload compiled, and the first build compiles them into the image.

**The trace belongs to the output.** A build makes it when the folder holds no
statements, and with `found`. Each other build gives the statements that are
there. The statements are an input of `CompilerServer.executable_build`, so
other statements give the first build again.
"""
get_workload_trace(output::AbstractString) = abspath(output) * ".trace"

# The file of the statements in the folder of a trace.
const WORKLOAD_STATEMENTS = "statements.jl"

# Whether a build of `output` makes the trace of the workload: the output has
# no statements, or `found` holds.
_needs_workload_trace(output::AbstractString, found::Bool) =
    found || !isfile(joinpath(get_workload_trace(output), WORKLOAD_STATEMENTS))

# Whether a build with the compiler server gives the statements of a trace to
# the image. With `precompile_calls = "none"` the image holds no code of a
# workload, and a binary with no package that compiles ahead has no workload.
_has_workload_trace(context::BuildContext, packages, precompile_calls::AbstractString) =
    precompile_calls != "none" &&
    any(is_compiling_package(get_package_directory(context, String(package))) for package in packages)

# The process that traces `workload`: a new Julia with the packages of `project`
# and the standard libraries, as the program has them. It compiles each call
# (`--compile=all`) and takes no machine code from a package file
# (`--pkgimages=no`), so `--trace-compile` writes a statement for each call of
# the workload.
function _make_trace_command(project::AbstractString, workload::AbstractString,
                             statements::AbstractString)
    julia = joinpath(Sys.BINDIR, Base.julia_exename())
    addenv(`$julia --startup-file=no --pkgimages=no --compile=all --trace-compile=$statements $workload`,
           "JULIA_LOAD_PATH" => string(project, ":@stdlib"))
end

"""
    trace_workload!(project, workload, output; run_trace = run) -> String

Trace the script `workload` with the packages of the written package `project`,
and answer the file of the statements, `statements.jl` in
[`get_workload_trace`](@ref) of `output`.

A new process runs the script and writes a `precompile` statement for each call
that it compiles. The workload runs in a process of its own, because the
process that writes the image must hold no window, no task and no other state
of a run. `run_trace` runs the command; a test gives another one.

A trace that fails stops the build, and it leaves the statements of before as
they are: the file gets its name only after the process ended with success.
"""
function trace_workload!(project::AbstractString, workload::AbstractString,
                         output::AbstractString; run_trace = run)
    folder = get_workload_trace(output)
    statements = joinpath(folder, WORKLOAD_STATEMENTS)
    partial = statements * ".partial"
    mkpath(folder)
    rm(partial; force = true)
    @info "build_executable: tracing the workload $workload in a process of its own"
    seconds = @elapsed try
        run_trace(_make_trace_command(project, workload, partial))
    catch exception
        rm(partial; force = true)
        error("build_executable: the trace of the workload $workload failed: " *
              sprint(showerror, exception))
    end
    isfile(partial) ||
        error("build_executable: the trace of the workload $workload wrote no statements")
    count = countlines(partial)
    mv(partial, statements; force = true)
    @info "build_executable: the trace of the workload wrote $count statements to " *
          "$statements in $(round(seconds; digits = 1)) s"
    statements
end

# The arguments with which a build calls `CompilerServer.executable_build`. The
# command makes no executable: the builder links its own launcher. `found` asks
# for the first build again. `statements` are the files of the trace of the
# workload.
_make_compiler_server_keywords(; optimization::Integer, debug_info::Integer,
                               cpu_target::AbstractString, found::Bool,
                               statements::Vector{String} = String[]) =
    (; statements,
       executables = Pair{String,String}[],
       sysimage_build_args = `-O$(optimization) -g$(debug_info)`,
       cpu_target = String(cpu_target),
       include_lazy_artifacts = true,
       first = found)

# What a build says when the compiler server made the first build again by
# itself and the image holds the statements of a trace of an earlier build, or
# `nothing`. Only `executable_build` compares the inputs of a build, in part
# in its process of the changes, so the builder can not make the trace before
# such a first build. `way` and `reason` are the answer of the command, and
# `traced` is whether this build made the trace.
function _describe_kept_trace(way::Symbol, reason::AbstractString, traced::Bool,
                              statements::AbstractString)
    way === :first && !traced || return nothing
    "build_executable: CompilerServer.jl made the first build again ($reason), and the " *
    "image holds the code of the trace of an earlier build: $statements, written " *
    Libc.strftime("%Y-%m-%d %H:%M", mtime(statements)) *
    ". --found (found = true) traces the workload again"
end

# The step that a build with the compiler server puts in the place of
# `compile_app`: the trace of the workload when the output has none or with
# `found`, the call of the one command, and then the launcher. A first build
# makes the bundle new, so its program is linked after it; a later build keeps
# the program.
function _make_compiler_server_step(context::BuildContext, packages,
                                    precompile_calls::AbstractString, found::Bool)
    traces = _has_workload_trace(context, packages, precompile_calls)
    (project, out, program; force, optimization, debug_info, strip_metadata,
     strip_uncompiled, cpu_target, incremental, filter_stdlibs) -> begin
        _remove_linked_output!(out)
        statements = traces ? String[joinpath(get_workload_trace(out), WORKLOAD_STATEMENTS)] : String[]
        traced = traces && _needs_workload_trace(out, found)
        traced && trace_workload!(project, write_trace_workload(context, project, packages), out)
        build = getfield(Base.require(COMPILER_SERVER), :executable_build)
        @info "Building $program with CompilerServer.jl" found statements
        answer = Base.invokelatest(build, String(project), String(out);
                                   _make_compiler_server_keywords(; optimization, debug_info,
                                                                  cpu_target, found, statements)...)
        kept = traces ? _describe_kept_trace(answer.way, answer.reason, traced, only(statements)) : nothing
        kept === nothing || @info kept
        is_launcher_stale(out, program) && link_launcher!(out, program)
        out
    end
end
