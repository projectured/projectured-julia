# The shell front end of the builder: the first argument names a binary, and the
# options go to its build function, through `run_build_command`.
#
#     julia --project=environment/build tool/build-binary.jl --help
#     julia --project=environment/build tool/build-binary.jl projectured
#     julia --project=environment/build tool/build-binary.jl projectured --distribution
#
# `bin/build_projectured` runs it for the application. A build uses much memory:
# do not start a build beside another build.
#
# A Julia with the hooks of CompilerServer.jl builds in
# `environment/build-compiler-server`, whichever project the command line names:
# that environment holds CompilerServer.jl and the PackageCompiler that it
# builds with. Each other Julia builds in `environment/build`, and compiles the
# whole program with PackageCompiler at each build.

using Pkg

# The field is what `has_compiler_server_julia` of the builder reads. The
# builder is not loaded yet: its environment is chosen here.
if :deterministic_object_ids in fieldnames(Base.JLOptions)
    Pkg.activate(joinpath(dirname(@__DIR__), "environment", "build-compiler-server"); io = devnull)
end

# The build environment must load `ProjecturedBuilder` before this script can use
# it. `resolve` also finds a dependency that a package of this repository added
# since the last build, which `instantiate` alone does not.
Pkg.resolve(; io = devnull)
Pkg.instantiate(; io = devnull)

using ProjecturedBuilder
exit(run_build_command(ARGS))
