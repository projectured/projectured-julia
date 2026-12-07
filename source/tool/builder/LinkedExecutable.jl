# Fragment of `BuilderModule` — the program of a bundle: the launcher of this
# builder.
#
# The launcher of PackageCompiler compiles the parser at every start. The
# launcher of this builder does not. It loads the image of the bundle from
# `lib/julia/sys.so`, where the runtime finds it beside its own libraries. A
# build with the compiler server needs the image as a file, because its program
# finds the file of changes of its image beside the file of the image.

"""
    LAUNCHER

The C entry of the program of a bundle, in place of the launcher of
PackageCompiler.

**The launcher of PackageCompiler compiles the parser at every start.** It
reaches `Base.ARGS` and `Base.PROGRAM_FILE` with `jl_eval_string`, and the first
such call compiles the JuliaSyntax parser to read one line: about 90 ms before
the first instruction of the program. This one uses only the C API on objects
that the image holds, so a start pays the restore of the image and nothing
else.
"""
const LAUNCHER = joinpath(@__DIR__, "launcher.c")

# The link helpers of the compiler, so that the link line below and the one the
# compiler writes for its own launcher agree about the compiler, the include
# directory, the libraries and the rpath.
_compiler_flag(name::Symbol, arguments...) =
    Base.invokelatest(getfield(Base.require(PACKAGE_COMPILER), name), arguments...)

"""
    compile_launcher_app!(project, output, name; force, optimization, debug_info,
                          strip_metadata, cpu_target, incremental,
                          filter_stdlibs) -> String

Compile `project` into `output`: the image through `create_app` with no
executable of PackageCompiler, then [`link_launcher!`](@ref). The bundle keeps
the image in `lib/julia/sys.so`.

**The plain build on Linux.** A build with the compiler server writes the
bundle through `CompilerServer.executable_build`, and links the same launcher.
"""
function compile_launcher_app!(project::AbstractString, output::AbstractString, name::AbstractString;
                               force::Bool = true, optimization::Integer = 3,
                               debug_info::Integer = 1, strip_metadata::Bool = false,
                               cpu_target::AbstractString = "", incremental::Bool = true,
                               filter_stdlibs::Bool = false)
    arguments = `-O$(optimization) -g$(debug_info)`
    strip_metadata && (arguments = `$arguments --strip-metadata`)
    @info "Compiling $name" incremental
    # Splatted in only when it has a value: `create_app` takes a `String` and
    # refuses `nothing`, so an absent one has to be absent rather than empty.
    _create_app(project, output;
                executables = Pair{String,String}[],
                force = force,
                incremental = incremental,
                filter_stdlibs = filter_stdlibs,
                include_lazy_artifacts = true,
                sysimage_build_args = arguments,
                (isempty(cpu_target) ? () : (; cpu_target = String(cpu_target)))...)
    link_launcher!(output, name)
    output
end

"""
    link_launcher!(output, name) -> String

Link `bin/<name>` from the launcher, as a program that loads the image of the
bundle from `lib/julia/sys.so`, where the runtime finds it beside its own
libraries.

**The image is a file, so that it has a name.** A program that a build with the
compiler server made reads the path of its image, and it loads the file of
changes of the image from the folder beside it.

The program is written beside its place and moved over it: Linux refuses to
open a running program for writing, and a build can run beside the program.
"""
function link_launcher!(output::AbstractString, name::AbstractString)
    executable = joinpath(output, "bin", String(name))
    mkpath(dirname(executable))
    flags = Base.shell_split(join((_compiler_flag(:cflags), _compiler_flag(:ldflags),
                                   _compiler_flag(:ldlibs)), " "))
    tls = getfield(Base.require(PACKAGE_COMPILER), :TLS_SYNTAX)
    draft = executable * ".draft"
    @info "Linking $executable" image = joinpath("lib", "julia", "sys.so")
    _compiler_flag(:run_compiler,
        `-DJULIA_MAIN=\"$(get_app_module_name(name)).julia_main\" $tls
         $(_compiler_flag(:bitflag)) $(_compiler_flag(:march))
         -o $draft $LAUNCHER
         $(_compiler_flag(:rpath_executable)) $flags`)
    mv(draft, executable; force = true)
    executable
end

"""
    is_launcher_stale(output, name) -> Bool

Whether `bin/<name>` of the bundle `output` must be linked: it is not there, or
it is older than the source of the launcher.
"""
function is_launcher_stale(output::AbstractString, name::AbstractString)
    executable = joinpath(output, "bin", String(name))
    !isfile(executable) || mtime(executable) < mtime(LAUNCHER)
end
