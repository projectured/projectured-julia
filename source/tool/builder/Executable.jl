# Fragment of `BuilderModule` — write the package, compile it, bundle what
# it reads by path, and report.
#
# PackageCompiler is loaded by the one step that compiles, and not at the top of
# this fragment. A build is also described where no compiler is installed — a
# test asserts what a build would write — and that must not drag a compiler in.

# Loaded by its identity rather than with `@eval import`: an import at run time
# creates a binding in a later world than the code that reads it, which a
# recent Julia warns about and a later one will refuse.
const PACKAGE_COMPILER =
    Base.PkgId(Base.UUID("9b87118b-4619-50d2-8e1e-99f35a4d4d9d"), "PackageCompiler")

"""
    INCREMENTAL_MARK

What an incrementally built binary says about itself in its own build record.

**One string, written in one place and read in another.** `build_info` writes it
and `check_relocation` looks for it in what the built binary prints, so a
developer image cannot be archived by accident. A marker rather than a sentence,
because the two ends have to agree exactly.
"""
const INCREMENTAL_MARK = "INCREMENTAL BUILD"

"""
    PORTABLE_CPU_TARGET

The processor to compile for when the binary TRAVELS.

It is the empty string, and an empty target is the one thing [`compile_app!`](@ref)
does not pass on. `create_app` then picks its own, which is several code variants
for the architecture — on x86_64, `generic`, a `sandybridge` clone of everything,
and a `haswell` one. A binary compiled that way runs on a processor that is not
the one that compiled it, and it generates native code once per variant to do so.

**Only a distribution travels.** A distribution build asks for this constant
explicitly, and nothing else does; every other build compiles for `native`.
"""
const PORTABLE_CPU_TARGET = ""

_create_app(args...; kwargs...) =
    Base.invokelatest(getfield(Base.require(PACKAGE_COMPILER), :create_app),
                      args...; kwargs...)

"""
    _drop_stale_manifest(project) -> Bool

Delete the manifest beside `project` when a path it names is wrong. A path is
wrong in two cases: no package is at that path, or the project holds another
source path for that package. Answer whether the manifest went.

**A manifest that disagrees is not resolved, it is an assertion.** `Pkg.resolve`
walks the `[sources]` of the project against the entries of the manifest and
asserts `normpath(entry.path) == normpath(path)`; a package that was renamed or
split between two builds fails there, with no line naming the file to delete.
The manifest is a build artefact and the project beside it is the truth, so the
one that disagrees goes.

**A package that leaves the tree leaves its entry behind.** The manifest names
by path every package the build resolved, direct and indirect alike, and the
project names only the direct ones. A package that is deleted therefore stays in
the manifest and in no `[sources]` table, and `Pkg.resolve` throws `expected
package X to exist at path`. That path is gone, so the manifest is older than
the tree, and it goes.
"""
function _drop_stale_manifest(project::AbstractString)
    manifest = joinpath(project, "Manifest.toml")
    isfile(manifest) || return false
    held = get(TOML.parsefile(manifest), "deps", Dict{String,Any}())
    # A manifest holds one entry per name here, but the format is a list.
    for (name, entries) in held, entry in entries
        entry_path = get(entry, "path", nothing)
        entry_path === nothing && continue
        isdir(joinpath(project, entry_path)) && continue
        @info "Removing $manifest: no package for $name is at the path it names" entry_path
        rm(manifest)
        return true
    end
    sources = get(TOML.parsefile(joinpath(project, "Project.toml")), "sources", nothing)
    sources isa AbstractDict || return false
    for (name, source) in sources
        path = get(source, "path", nothing)
        path === nothing && continue
        for entry in get(held, name, ())
            entry_path = get(entry, "path", nothing)
            entry_path === nothing && continue
            normpath(entry_path) == normpath(path) && continue
            @info "Removing $manifest: it names another path for $name than the " *
                  "project beside it" entry_path path
            rm(manifest)
            return true
        end
    end
    false
end

"""
    resolve_app_project(project; precompile = true) -> project

Make the package a build wrote loadable: resolve it, then instantiate it.

**RESOLVE, and not `instantiate` alone.** `instantiate` keeps a manifest that
exists, and this one is a build artefact that outlives a change in what a HELD
package depends on. Measured on a build whose manifest went stale this way: it
compiled for minutes and then failed to load, because `instantiate` notices a
DIRECT dependency that appears; it does not notice one that appears inside a
package the manifest already lists.

**It is here so that it is in one place.** A build needs the package resolved
before it compiles, and a run script needs it resolved before it loads — the same
need, and it belongs to whoever wrote the package rather than to each caller.

The caller's active environment is restored on the way out: this has to activate
the package it resolves, and a prompt must not be left in it.

**`precompile = false` when the caller will COMPILE**, because `create_app`
precompiles this same package again and the two caches are not the same cache.
`PackageCompiler.ensurecompiled` runs its `Pkg.precompile()` under
`--pkgimages=no`, so it writes the source-only cache a system image build reads;
`instantiate` here writes the ordinary cache, with the native code beside it,
which nothing in a build ever loads.

A run script wants the ordinary cache — it loads the package rather than
compiling it — so it takes the default and pays once.

**A manifest whose versions do not resolve goes, and the resolve runs once more.**
`Pkg.resolve` holds every version the manifest names and only adds what is
missing. A package that joins the build can need an older version of a package
the manifest holds, and a manifest that holds the newer one fails with
`Unsatisfiable requirements`. A resolve from the project alone picks versions
that agree. A second failure is a real conflict, and it is thrown.
"""
function resolve_app_project(project::AbstractString; precompile::Bool = true)
    @info "Resolving $project" precompile
    _drop_stale_manifest(project)
    let caller_project = Base.active_project(),
        caller_auto = get(ENV, "JULIA_PKG_PRECOMPILE_AUTO", nothing)
        try
            precompile || (ENV["JULIA_PKG_PRECOMPILE_AUTO"] = "0")
            Pkg.activate(project)
            try
                Pkg.resolve()
            catch exception
                manifest = joinpath(project, "Manifest.toml")
                (exception isa Pkg.Resolve.ResolverError && isfile(manifest)) || rethrow()
                @info "Removing $manifest: the versions it holds do not resolve " *
                      "against the project beside it"
                rm(manifest)
                Pkg.resolve()
            end
            Pkg.instantiate()
        finally
            caller_auto === nothing ? delete!(ENV, "JULIA_PKG_PRECOMPILE_AUTO") :
                                      (ENV["JULIA_PKG_PRECOMPILE_AUTO"] = caller_auto)
            caller_project === nothing || Pkg.activate(caller_project; io = devnull)
        end
    end
    project
end

"""
    build_executable(context; name, packages, main, precompile_calls, preferences,
                       performance_counters, cell_writer_check, fonts, assets, usage,
                       log_level, imports, init, stand_ins,
                       incremental, filter_stdlibs, optimization, debug_info,
                       strip_metadata, cpu_target, output, compile, resolve,
                       precompile, force, logfile, extra_info, after_write,
                       compile_app, compiler_server, found) -> String

Write a package holding `packages`, compile it into `output`, and answer the
output directory.

- `main` — an `Expr` whose value is the exit code, and the body of `julia_main`.
- `precompile_calls` — what each package of the build that compiles ahead
  compiles into the image: `"none"`, `"recorded"` or `"live"`, as the preference
  of the same name of `ProjecturedPrecompile` says. The build writes it for each
  such package, so the image does not depend on the preferences of the person
  who builds.
- `preferences` — what the image carries, from [`make_baked_preference`](@ref)
  and [`make_exposed_preferences`](@ref). Julia reads a preference only for a
  package that the project lists, so the package of each preference joins
  `imports` when `packages` and `imports` do not name it.
- `performance_counters` — compile the performance counters of the editor into
  the image, with the preference `performance_counters` of `ProjecturedKernel`,
  so the frame statistics of a window show the cell counts of each part of a
  frame. A build of packages that do not hold the kernel ignores it. The default
  is [`is_performance_counters_requested`](@ref), the environment variable
  `PROJECTURED_PERFORMANCE_COUNTERS`, so a script that builds, or that runs from
  source, takes the switch from its environment. The compiler server takes a
  changed preference as a changed input, and makes the first build again.
- `cell_writer_check` — whether each write of a cell checks that its task owns the
  cells of the editor, with the preference `cell_writer_check` of
  `ProjecturedKernel`. By default a binary that this build compiles has no check,
  so a write costs nothing more, and a package that runs from source has it. Pass
  `true` for a binary that shows a wrong write as a fault. A build of packages that
  do not hold the kernel ignores it.
- `fonts` — bundle the text faces. A binary that draws needs them and a binary
  that draws nothing does not; see [`bundle_fonts!`](@ref) for why they cannot
  travel any other way.
- `assets` — directories to copy into the bundle, as `"demo/catalog" =>
  "share/app/catalog"`: a path under `context.root`, and where it lands under
  the output. Same reason as the fonts; see [`bundle_assets!`](@ref).
- `usage` — a [`Usage`](@ref), and then the binary answers `--help` and
  `--version` too; or `nothing`, and then `main` owns the command line.
- `log_level` — the level the binary logs from when nobody says another:
  `:debug`, `:info`, `:warn`, `:error` or `:none`. Every binary answers
  `--log-level=<level>` over it, so this is the default and not the answer.
- `imports`, `init` and `stand_ins` — passed on to [`write_app_package`](@ref)
  unchanged; the build record names each stand-in. The default of `stand_ins` is
  [`PROJECTURED_STAND_INS`](@ref), so no binary carries the sound libraries, the
  image formats that `SDL2_image` does not read, or the parts of SDL that no
  program calls. After the resolve, the build stops when a package outside the
  `named_by` of a stand-in names it, see [`check_stand_ins`](@ref). A binary that
  plays sound passes a list without `alsa_plugins_jll` and `SDL2_mixer_jll`.
- `after_write` — a function called with the directory of the written package,
  after the package and its preferences are there and before it is resolved.
  A caller that must put another file into the package, or read what the last
  build wrote there, uses it.
- `resolve` — make the written package loadable, by
  [`resolve_app_project`](@ref). It follows `compile`, because a caller that only
  wants to see what a build would write pays nothing for it; a caller that will
  RUN the package rather than compile it asks for it.
- `precompile` — whether that resolve also precompiles. By default it does not
  when this build compiles, because `create_app` precompiles the same package
  again. A caller whose own `compile_app` does not precompile asks for it.
- `incremental` — build one system image on top of the base one instead of two
  from nothing. **On by default here where `create_app` defaults it to `false`**,
  because a non-incremental build compiles a fresh image from nothing and then,
  because that image holds no stdlibs, compiles every stdlib into it as well; an
  incremental build starts from the running Julia's image, which has them
  already. A distribution build — one a person is handed — asks for
  `incremental = false`, so what they get is the image that holds what it needs
  and no more; the record inside a binary says which it is.
- `cpu_target` — which machines the binary RUNS on, a separate question from
  `incremental`, which asks which image it is built ON. It defaults to
  `native`, on its own terms and whatever `incremental` says. A distribution
  build asks for [`PORTABLE_CPU_TARGET`](@ref) instead.
- `extra_info` — text [`build_info`](@ref) appends after everything it records
  itself, for a caller whose build does something this core does not know
  about.
- `compile_app` — the function that turns the written package into a bundle:
  `compile_app(project, output, name; force, optimization, debug_info,
  strip_metadata, cpu_target, incremental, filter_stdlibs)`. By default, on
  Linux, [`compile_launcher_app!`](@ref): the image through `create_app`, and
  the launcher of this builder; on another system, [`compile_app!`](@ref),
  with the launcher of PackageCompiler. A caller that trims passes one of its
  own. A build with the compiler server does not call it.
- `compiler_server` — which way compiles the written package. With `true`, the
  default, the Julia that runs the build chooses:
  - With the hooks of the compiler server ([`has_compiler_server_julia`](@ref)),
    the build compiles through `CompilerServer.executable_build`: the first
    build writes the image, and every later build of the same output writes a
    file of changes beside it, or the whole image when a file can not carry the
    edit. A build that asks for a fresh image, for several processor targets or
    for an image without metadata compiles the whole program with
    PackageCompiler and says so. See `CompilerServerBuild.jl`.
  - With another Julia, the build compiles the whole program with
    PackageCompiler, and says where a person reads about the compiler server.

  `false` compiles the whole program with each Julia. The state of the
  compiler server of the output goes then, with the old output.
- `found` — with the compiler server, make the first build again now. A build
  that compiles the whole program is a whole build each time, so `found`
  changes nothing there.

The caller's active environment is restored on the way out: the build has to
activate the package it wrote, and a prompt must not be left in it.
"""
function build_executable(context::BuildContext; name::AbstractString,
                            packages,
                            main::Expr,
                            precompile_calls::AbstractString = "recorded",
                            preferences = Preference[],
                            performance_counters::Bool = is_performance_counters_requested(),
                            fonts::Bool = false,
                            assets = Pair{String,String}[],
                            usage::Union{Usage,Nothing} = nothing,
                            log_level::Symbol = :warn,
                            imports = String[],
                            init::Union{Nothing,Expr,AbstractString} = nothing,
                            stand_ins = PROJECTURED_STAND_INS,
                            after_write = nothing,
                            incremental::Bool = true,
                            filter_stdlibs::Bool = false,
                            optimization::Integer = 3,
                            debug_info::Integer = 1,
                            strip_metadata::Bool = false,
                            cpu_target::AbstractString = get(ENV, "PROJECTURED_CPU_TARGET", "native"),
                            output::AbstractString = joinpath(context.root, "build", String(name)),
                            compile::Bool = true,
                            cell_writer_check::Bool = !compile,
                            resolve::Bool = compile,
                            precompile::Bool = !compile,
                            force::Bool = true,
                            logfile::Union{AbstractString,Nothing} = nothing,
                            extra_info::AbstractString = "",
                            compile_app = nothing,
                            compiler_server::Bool = true,
                            found::Bool = false)
    0 <= optimization <= 3 ||
        error("build_executable: `optimization` is 0 to 3, not $optimization")
    0 <= debug_info <= 2 ||
        error("build_executable: `debug_info` is 0 to 2, not $debug_info")
    isempty(packages) &&
        error("build_executable: a binary with no package holds nothing")
    precompile_calls in PRECOMPILE_CALLS_VALUES ||
        error("build_executable: `precompile_calls` is one of " *
              join(PRECOMPILE_CALLS_VALUES, ", ") * ", not $(repr(precompile_calls))")
    # Absolute, because the report runs the executable from wherever the caller
    # happens to be, and a relative path does not survive a change of directory.
    output = abspath(output)
    way = _choose_build_way(compiler_server, incremental, compile; strip_metadata, cpu_target)
    if way === :compiler_server
        extra_info *= COMPILER_SERVER_RECORD_LINE
        compile_app = _make_compiler_server_step(found)
    elseif compile_app === nothing
        compile_app = Sys.islinux() ? compile_launcher_app! : compile_app!
    end
    # The two switches are preferences of the kernel, which reads them when it
    # compiles. A binary that does not hold the kernel has neither.
    if "ProjecturedKernel" in _collect_local_dependencies(context, (packages..., imports...))
        performance_counters &&
            (preferences = Any[preferences,
                               make_baked_preference("ProjecturedKernel", "performance_counters", true)])
        cell_writer_check ||
            (preferences = Any[preferences,
                               make_baked_preference("ProjecturedKernel", "cell_writer_check", false)])
    end
    # What each package that compiles ahead compiles into the image.
    compiling = [package for package in _collect_local_dependencies(context, (packages..., imports...))
                 if is_compiling_package(get_package_directory(context, package))]
    preferences = Any[preferences;
                      [make_baked_preference(package, "precompile_calls", String(precompile_calls))
                       for package in sort!(collect(compiling))]]
    # The reader of each preference goes into the written package, or Julia does
    # not read the preference and the image holds the default.
    named = String[String(package) for package in (packages..., imports...)]
    imports = String[String[String(package) for package in imports];
                     _collect_preference_readers(preferences, named,
                                                 get_app_module_name(name))]

    missing_sources = collect_missing_sources(context, vcat(collect(packages), collect(imports)))
    isempty(missing_sources) ||
        error("build_executable: Pkg can not find a dependency whose path the " *
              "[sources] of its user do not give: " *
              join(["$package needs $dependency" for (package, dependency) in missing_sources], ", "))

    info = build_info(; name, packages, main, precompile_calls, preferences,
                        optimization, debug_info, cpu_target, assets,
                        incremental, log_level, extra_info, stand_ins)
    project = write_app_package(context; name, packages, imports, init, main,
                                 info, usage, log_level, stand_ins)
    write_preferences(preferences, project)
    after_write === nothing || after_write(project)
    # A build that compiles shows its progress on the console, so the
    # description of the binary stays out of it: the binary prints it.
    compile ? (@info "build_executable: wrote $project; `$name --build-info` prints what the binary holds") :
              (@info "build_executable: wrote $project\n" * info)
    # A caller that only wants to SEE what a build would write pays nothing for
    # it. A caller that will compile the package, or run it, needs it resolved.
    # Skip the precompile only when `compile_app` is going to do it again anyway.
    if resolve
        resolve_app_project(project; precompile = precompile)
        check_stand_ins(joinpath(project, "Manifest.toml"), stand_ins; user = "build_executable")
    end
    compile || return project
    # Another way writes another image than the one that the state belongs to.
    way === :compiler_server || _remove_compiler_server_state!(output)

    compile! = () -> compile_app(project, output, name; force, optimization, debug_info,
                                  strip_metadata, cpu_target, incremental, filter_stdlibs)
    if logfile === nothing
        compile!()
    else
        mkpath(dirname(abspath(logfile)))
        @info "build_executable: compiling — output goes to $(abspath(logfile))"
        open(logfile, "w") do io
            redirect_stdout(io) do
                redirect_stderr(io) do
                    compile!()
                end
            end
        end
    end
    # Right after the compile, so it holds for each kind of build.
    removed, bytes = remove_unread_files!(output, joinpath(project, "Manifest.toml"))
    @info "build_executable: removed $removed files and links that no run reads, " *
          "$(round(bytes / 2^20; digits = 1)) MB"
    fonts && bundle_fonts!(output)
    bundle_assets!(context, assets, output)
    print_build_report!(output, name)
    output
end

"""
    compile_app!(project, output, name; force, optimization, debug_info,
                  strip_metadata, cpu_target, incremental, filter_stdlibs) -> String

Compile `project` into `output`, with the launcher of PackageCompiler: one
executable, `name => "julia_main"`, and nothing more.

**The path on a system other than Linux.** On Linux a build links the
launcher of this builder, [`compile_launcher_app!`](@ref); a caller that trims
passes a `compile_app` of its own to [`build_executable`](@ref), and a build
with the compiler server compiles through `CompilerServer.executable_build`.
"""
function compile_app!(project::AbstractString, output::AbstractString, name::AbstractString;
                       force::Bool = true, optimization::Integer = 3, debug_info::Integer = 1,
                       strip_metadata::Bool = false, cpu_target::AbstractString = "",
                       incremental::Bool = true, filter_stdlibs::Bool = false)
    arguments = `-O$(optimization) -g$(debug_info)`
    strip_metadata && (arguments = `$arguments --strip-metadata`)
    @info "Compiling $name" incremental
    # Splatted in only when it has a value: `create_app` takes a `String` and
    # refuses `nothing`, so an absent one has to be absent rather than empty.
    _create_app(project, output;
                executables = [String(name) => "julia_main"],
                force = force,
                incremental = incremental,
                filter_stdlibs = filter_stdlibs,
                include_lazy_artifacts = true,
                sysimage_build_args = arguments,
                (isempty(cpu_target) ? () : (; cpu_target = String(cpu_target)))...)
    output
end

"""
    get_smoke_flag() -> String

The flag a build report starts a binary with, to measure the start.

**`--build-info` and not `--version`.** Every binary answers `--build-info`,
because the builder writes that line itself; `--version` reaches `main` in a
binary whose build function wrote no usage. A window binary then took the flag
for its project directory and opened a window, so a measurement taken with
`--version` was a hang and not a start.
"""
get_smoke_flag() = "--build-info"

"""
    build_info(; name, packages, main, precompile_calls, preferences, optimization,
                 debug_info, cpu_target, assets, incremental, log_level, extra_info,
                 stand_ins) -> String

What went into a binary, as text. It becomes a constant read at module scope, so
it is compiled into the image and `--build-info` prints it. Written from the same
values the build used, so it cannot drift from what was built.

`extra_info`, when given, is appended after everything this writes itself — for
a caller whose build does something this core does not know about.
"""
function build_info(; name, packages, main, precompile_calls = "recorded", preferences,
                      optimization, debug_info, cpu_target,
                      assets = Pair{String,String}[],
                      incremental::Bool = false, log_level::Symbol = :warn,
                      extra_info::AbstractString = "", stand_ins = StandIn[])
    lines = ["$name, built $(Dates.format(Dates.now(), "yyyy-mm-dd HH:MM")) by ProjecturedBuilder",
             "packages: " * join(packages, ", "),
             "main: " * string(Base.remove_linenums!(copy(main))),
             "precompile_calls: " * String(precompile_calls),
             "compiled at -O$optimization -g$debug_info" *
                 (isempty(cpu_target) ? "" : " for $cpu_target"),
             "logs from $log_level and up, unless --log-level says another"]
    for (source, target) in assets
        push!(lines, "asset: $source -> $target")
    end
    for stand_in in stand_ins
        push!(lines, "stand-in: $(stand_in.name), which this binary does not carry" *
                     (isempty(stand_in.keeps) ? "" :
                      "; it keeps " * join(first.(stand_in.keeps), ", ")))
    end
    # Named in the record, and named so that a person reading it knows what they
    # have. `check_relocation` reads this same line back out of the built binary
    # and refuses to archive it, which is why the wording is a marker and not a
    # sentence — see `INCREMENTAL_MARK`.
    incremental && push!(lines, INCREMENTAL_MARK *
        ": built on top of the base system image, for a rebuild while developing. " *
        "It carries the whole base image and it is not for distribution.")
    for preference in _preferences(preferences)
        push!(lines, "$(preference.package).$(preference.key) = $(repr(preference.value))")
    end
    isempty(extra_info) || push!(lines, extra_info)
    join(lines, "\n") * "\n"
end

"""
    bundle_fonts!(output) -> Nothing

Copy this repository's text faces into the bundle.

`create_app` bundles a package's artifacts and its compiled code. It does not
bundle a file a package opens through a path relative to its own source
directory, and the fonts are exactly that: a `StyleFont` carries the path
`asset/font` had in the projectured-julia checkout when the style package was
compiled — every caller of this builder gets its fonts from there, whichever
repository it builds in, because that is where `ProjecturedPlatform` lives.

`share/projectured/font` is where `ProjecturedPlatform.font_file` looks when the
compiled-in path is not there, relative to the executable. The two have to agree
about the name, and this comment and that function are where they say so.

**A font's licence travels with it.** The licence texts beside the fonts (the
`.txt` files) are copied too: the licences of Lucide and of Noto Emoji ask for
their notice in every copy, and neither font carries it in its own tables.
"""
function bundle_fonts!(output::AbstractString)
    source = normpath(joinpath(@__DIR__, "..", "..", "..", "asset", "font"))
    if !isdir(source)
        @warn "no fonts to bundle: the bundle will read them from wherever the \
               style package was compiled" source
        return nothing
    end
    target = joinpath(output, "share", "projectured", "font")
    mkpath(target)
    for file in readdir(source)
        any(extension -> endswith(file, extension), (".ttf", ".otf", ".txt")) || continue
        cp(joinpath(source, file), joinpath(target, file); force = true)
    end
    @info "Bundled the fonts" target count = length(readdir(target))
    nothing
end

"""
    bundle_assets!(context, assets, output) -> Nothing

Copy each `"<path under context.root>" => "<path under the bundle>"` directory
into the bundle.

The same reason as the fonts: `create_app` bundles a package's artifacts and its
compiled code, and not a directory a package opens through a path relative to its
own source. An asset directory can be sizable, so a binary that shows it has to
carry it, and the `main` a build function writes has to look beside the
executable before it looks where the compiled-in path points.
"""
function bundle_assets!(context::BuildContext, assets, output::AbstractString)
    for (source, target) in assets
        from = joinpath(context.root, String(source))
        isdir(from) || (@warn "no such asset directory" from; continue)
        to = joinpath(output, String(target))
        mkpath(dirname(to))
        cp(from, to; force = true)
        @info "Bundled an asset" from to
    end
    nothing
end

"""
    print_build_report!(output, name) -> nothing

The two numbers every build records: the size of the bundle, and the time the
executable takes to answer [`get_smoke_flag`](@ref). Measured here, so they are
measured the same way every time.
"""
function print_build_report!(output::AbstractString, name::AbstractString)
    size_bytes = parse(Int, split(read(`du -sb $output`, String))[1])
    @info "Built" size_MB = round(size_bytes / 1024^2; digits = 1)
    executable = joinpath(output, "bin", String(name))
    start = time()
    run(pipeline(`$executable $(get_smoke_flag())`; stdout = devnull))
    @info "Started" start_seconds = round(time() - start; digits = 2)
    nothing
end
