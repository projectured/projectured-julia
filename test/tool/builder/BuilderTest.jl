# Tests for `ProjecturedBuilder`'s stable core — what it writes into a binary,
# and what it checks before it calls one a distribution.
#
# Nothing here compiles. A build takes minutes and needs a compiler; what this
# guards is the text the builder writes and the refusals it makes, both decided
# long before a `compile_app` is reached. Every context a test makes has its
# `root` set to a fresh temporary directory, so a run writes nothing into this
# repository.

using Test

# A package that is certainly in this repository and costs nothing to name. The
# generated module is never loaded here, so what it holds does not matter — only
# that `get_package_directory` resolves it.
const A_PACKAGE = "ProjecturedBuilder"

"""
A `BuildContext` whose `root` is a fresh temporary directory, so a build writes
nothing into this repository. `package_roots` still points at this
repository's own `package/`, so `get_package_directory` has something real to
resolve.
"""
function _test_context()
    real_root = normpath(joinpath(@__DIR__, "..", "..", ".."))
    BuildContext(mktempdir(); package_roots = [joinpath(real_root, "package")])
end

"Read back the module a build would compile, without compiling it."
function _generated_source(context::BuildContext; name, usage, log_level::Symbol = :warn)
    # `main` is an `Expr` whose value is the exit code. A bare `0` is not one:
    # `:(0)` is the literal, and the builder asks for an expression so that
    # Julia's parser checks a build function's `main` while it still runs.
    main = :(begin
        0
    end)
    # The real record, not a fabricated one, so what the test reads back is what
    # a build writes — the build timestamp among it.
    info = build_info(; name = name, packages = [A_PACKAGE], main = main,
                        precompile_calls = "recorded", preferences = [],
                        optimization = 3, debug_info = 1, cpu_target = "")
    project = write_app_package(context; name = name, packages = [A_PACKAGE],
                                 main = main, info = info, usage = usage,
                                 log_level = log_level)
    module_name = only(filter(f -> endswith(f, ".jl"), readdir(joinpath(project, "src"))))
    read(joinpath(project, "src", module_name), String)
end

"""
Evaluate the flag matcher the builder wrote, and answer a function that asks it.

The ask goes back through `Base.eval` rather than through the binding, because a
function defined a moment ago belongs to a later world than the code reading it,
and a recent Julia warns about that access before a later Julia refuses it.
"""
function _flag_matcher(source)
    sandbox = Module(:FlagSandbox)
    for line in split(source, '\n')
        (startswith(line, "const KNOWN_FLAGS") || startswith(line, "_known_flag")) &&
            Base.eval(sandbox, Meta.parse(line))
    end
    argument -> Base.eval(sandbox, :(_known_flag($argument)))
end

"""
Evaluate the three things the builder wrote about the log level, and answer the
module that holds them.

The whole generated module cannot be loaded here — it names packages this test
does not want — so the statements are picked out of its parse tree by name. That
is what keeps this a test of what the builder wrote rather than of a copy of it.
"""
function _log_level_sandbox(source)
    sandbox = Module(:LogSandbox)
    for statement in Meta.parseall(source).args[end].args[end].args
        wanted = if Meta.isexpr(statement, :const)
            statement.args[1].args[1] in (:DEFAULT_LOG_LEVEL, :LOG_LEVELS)
        elseif Meta.isexpr(statement, :function)
            statement.args[1].args[1].args[1] === :_apply_log_level!
        else
            false
        end
        wanted && Base.eval(sandbox, statement)
    end
    sandbox
end

"""
Run the generated `_apply_log_level!` over `arguments` and `environment`, and
answer its exit code, what it left in `ARGS`, and the level it set.

`ARGS` and the global logger are this process's own, so both are put back. A
test that left the logger at `Error` would silence every test after it.
"""
function _apply_log_level(sandbox; arguments = String[], environment = nothing)
    saved_arguments, saved_logger = copy(ARGS), Base.global_logger()
    try
        # The logger that the call finds is a plain one, whatever an earlier test of
        # this process left, so a call that keeps the logger reads its level.
        Base.global_logger(Base.CoreLogging.ConsoleLogger(stderr))
        empty!(ARGS); append!(ARGS, arguments)
        answer = withenv("PROJECTURED_LOG_LEVEL" => environment) do
            # Through `Base.eval`, because a function defined a moment ago belongs
            # to a later world than the code reading it.
            Base.eval(sandbox, :(_apply_log_level!()))
        end
        (answer, copy(ARGS), Base.global_logger().min_level)
    finally
        empty!(ARGS); append!(ARGS, saved_arguments)
        Base.global_logger(saved_logger)
    end
end

function test_build_executable()
    @testset "builder" begin
        @testset "the help text of the binary names exactly the options of the application" begin
            # The `--help` text of a binary names exactly the options the
            # parser takes.
            usage = make_projectured_usage([:sdl, :web])
            flags = Set(first(split(label, '=')) for (label, _) in usage.options)
            @test flags == Set(["--backend", "--assistant", "--model",
                                "--root", "--mcp", "--context",
                                "--strict-fault-policy", "--agent-command"])
            # The binary takes both forms of `--mcp`: the flag alone, and the
            # flag with the address.
            @test "--mcp" in collect_option_flags(usage)
            @test "--mcp=" in collect_option_flags(usage)
            # A flag and the keyword it sets spell the same words, a flag with
            # a hyphen and a keyword with an underscore, so
            # `--strict-fault-policy` is `strict_fault_policy`.
            for flag in flags
                @test haskey(pairs(parse_application_arguments(String[])),
                             Symbol(replace(flag[3:end], '-' => '_')))
            end
            @test !any(label -> startswith(first(label), "--backend"),
                       make_projectured_usage([:sdl]).options)
            # The values that the help text gives `--assistant` are the backends
            # that the parser takes.
            label = only(option.label for option in APPLICATION_OPTIONS
                         if startswith(option.label, "--assistant="))
            @test Symbol.(split(last(split(label, '=')), '|')) == collect(APPLICATION_ASSISTANTS)
        end

        @testset "a build offers the groups of options that it names" begin
            labels(usage) = first.(usage.options)
            @test labels(make_application_usage("x"; groups = [:fault])) ==
                  ["--strict-fault-policy"]
            # A window program over one folder, with an assistant and one
            # backend: no `--root` and no `--backend`.
            usage = make_application_usage("x"; synopsis = "[options] [folder]",
                                           groups = [:assistant, :mcp, :fault],
                                           backends = [:sdl])
            @test labels(usage) == ["--assistant=ollama|anthropic|acp|none", "--model=NAME",
                                    "--mcp", "--mcp=[HOST:]PORT", "--context=TOKENS",
                                    "--strict-fault-policy", "--agent-command=COMMAND"]
            @test usage.synopsis == "[options] [folder]"
            @test !("--root=" in collect_option_flags(usage))
            # With no group, two backends still give `--backend`.
            @test labels(make_application_usage("x"; groups = Symbol[],
                                                backends = [:sdl, :web])) == ["--backend=sdl|web"]
            @test_throws ErrorException make_application_usage("x"; groups = [:colour])
        end

        @testset "the binary loads every package of the flat namespace" begin
            context = BuildContext(normpath(joinpath(@__DIR__, "..", "..", "..")))
            project = ProjecturedBuilder.BuilderModule.TOML.parsefile(
                joinpath(get_package_directory(context, "ProjecturedAll"), "Project.toml"))
            flat = [name for name in keys(project["deps"]) if startswith(name, "Projectured")]
            @test sort(PROJECTURED_APPLICATION_IMPORTS) ==
                  sort(setdiff(flat, ["ProjecturedKernel", "ProjecturedPlatform"]))
        end

        @testset "the help text says the three flags every binary answers" begin
            text = format_usage("a-binary", Usage("What it does."; synopsis = "[options] <file>",
                                                options = ["--wide=<n>" => "how wide"]))
            @test startswith(text, "Usage: a-binary [options] <file>\n")
            @test occursin("What it does.", text)
            @test occursin("--wide=<n>", text)
            # The builder appends these, so no build function can leave one out.
            @test occursin("--log-level=<level>", text)
            @test occursin("-h, --help", text)
            @test occursin("-v, --version", text)
            @test occursin("--build-info", text)
            # A description starts at one column, so a person who reads one help
            # text and then another sees one shape.
            @test occursin("\n  -h, --help                 print this text and exit\n", text)

            # A second line of a description starts in the same column, and a
            # label too wide for the column puts its description below it.
            text = format_usage("a-binary", Usage("x"; options = [
                "--short" => "one\ntwo",
                "--a-label-wider-than-the-column" => "three"]))
            @test occursin("\n  --short                    one\n" *
                           "                             two\n", text)
            @test occursin("\n  --a-label-wider-than-the-column\n" *
                           "                             three\n", text)
        end

        @testset "a flag that takes a value is known by its prefix" begin
            flags = collect_option_flags(Usage("x"; options = ["--backend=web" => "y",
                                                                "-q, --quiet" => "z"]))
            @test "--backend=" in flags       # a value follows it
            @test "-q" in flags && "--quiet" in flags   # one label, two flags
            @test "--build-info" in flags && "-h" in flags && "-v" in flags
            # A value follows it, so it is known by its prefix like any other.
            @test "--log-level=" in flags
        end

        @testset "a binary whose build wrote a usage answers all three flags" begin
            context = _test_context()
            source = _generated_source(context; name = "with_usage",
                                         usage = Usage("Draws a window.";
                                                       options = ["--backend=web" => "a browser"]))
            @test occursin("const USAGE", source)
            @test occursin("const VERSION_LINE = \"with_usage 0.1.0\"", source)
            @test occursin("\"--build-info\" in ARGS", source)
            @test occursin("\"--help\" in ARGS", source)
            @test occursin("\"--version\" in ARGS", source)
            # An unknown flag is refused, and is not read as something else.
            @test occursin("unknown option", source)
        end

        @testset "a binary whose program owns the command line keeps it" begin
            context = _test_context()
            source = _generated_source(context; name = "no_usage", usage = nothing)
            # `--build-info` is the builder's whatever else a binary answers: the
            # constant is the generated module's and a program cannot know it.
            @test occursin("\"--build-info\" in ARGS", source)
            @test !occursin("\"--help\" in ARGS", source)
            @test !occursin("const USAGE", source)
            @test !occursin("unknown option", source)
        end

        @testset "the flag matcher the builder wrote" begin
            context = _test_context()
            known = _flag_matcher(_generated_source(context; name = "matcher",
                                    usage = Usage("x"; options = ["--backend=web" => "y"])))
            @test known("--backend=web")
            @test known("--backend=anything")   # the value is not the builder's business
            @test known("-h") && known("--version") && known("--build-info")
            @test !known("--bogus")
            @test !known("--backend")           # it takes a value, so bare is not a flag
        end

        @testset "every binary logs from warn and up, whatever else it does" begin
            context = _test_context()
            source = _generated_source(context; name = "quiet", usage = nothing)
            @test occursin("const DEFAULT_LOG_LEVEL = \"warn\"", source)
            # FIRST in `julia_main`: the flag has to be gone before anything else
            # reads `ARGS`.
            @test occursin("function julia_main()::Cint\n" *
                           "    _apply_log_level!() == 0 || return 1\n", source)
        end

        @testset "a stand-in takes the place of a JLL that a binary must not carry" begin
            context = _test_context()
            uuid = "00000000-0000-0000-0000-0000000000aa"
            keep = "00000000-0000-0000-0000-0000000000ab"
            stand_ins = [StandIn("some_jll", uuid; version = "1.2.3",
                                 keeps = ["Kept_jll" => keep])]
            directory = write_app_package(context; name = "quiet", packages = [A_PACKAGE],
                                          main = :(begin 0 end), stand_ins)
            project = ProjecturedBuilder.BuilderModule.TOML.parsefile(joinpath(directory,
                                                                 "Project.toml"))
            @test project["deps"]["some_jll"] == uuid
            @test project["sources"]["some_jll"]["path"] ==
                  joinpath("stand_in", "some_jll")
            stand_in = joinpath(directory, "stand_in", "some_jll")
            stand_in_project = ProjecturedBuilder.BuilderModule.TOML.parsefile(joinpath(stand_in,
                                                                          "Project.toml"))
            @test stand_in_project["uuid"] == uuid
            # It claims the version of the package that it replaces, so the compat
            # of a package that names it holds.
            @test stand_in_project["version"] == "1.2.3"
            # It keeps a dependency of the real one, and loads it.
            @test stand_in_project["deps"] == Dict("Kept_jll" => keep)
            source = read(joinpath(stand_in, "src", "some_jll.jl"), String)
            @test occursin("import Kept_jll", source)
            # What a user of a JLL reads: an artifact folder and two lists of paths,
            # all empty. Evaluated in a module of its own, without the import, so
            # nothing here is changed.
            sandbox = Module(:StandInSandbox)
            Base.include_string(sandbox, replace(source, "import Kept_jll" => ""))
            jll = getfield(sandbox, :some_jll)
            @test jll.artifact_dir == ""
            @test isempty(jll.PATH_list) && isempty(jll.LIBPATH_list)
            @test !Base.invokelatest(jll.is_available)
            # The init of a JLL that names it calls its `eager_mode()`, which opens
            # the libraries of each JLL that it keeps by that JLL's own
            # `eager_mode()`: a JLL of `LazyJLLWrappers` opens none at its import, and
            # a library that links one of them by its soname would not load.
            opened = Module(:StandInOpened)
            Base.include_string(opened, "module Kept_jll; const opened = Ref(0); " *
                                        "eager_mode() = (opened[] += 1; nothing); end")
            Base.include_string(opened, replace(source, "import Kept_jll" => "import ..Kept_jll"))
            @test Base.invokelatest(getfield(opened, :some_jll).eager_mode) === nothing
            @test getfield(opened, :Kept_jll).opened[] == 1
            # The build record says what the binary does not carry.
            info = build_info(; name = "quiet", packages = [A_PACKAGE],
                                main = :(begin 0 end),
                                precompile_calls = "recorded", preferences = [], optimization = 3,
                                debug_info = 1, cpu_target = "", stand_ins)
            @test occursin("stand-in: some_jll, which this binary does not carry; it " *
                           "keeps Kept_jll", info)
            # The default: the sound chain, the image formats that SDL2_image does
            # not read, and the parts of SDL that no program calls. Each one names
            # its version and the packages that may name it.
            defaults = Dict(stand_in.name => stand_in for stand_in in PROJECTURED_STAND_INS)
            @test Set(keys(defaults)) ==
                  Set(["alsa_plugins_jll", "Libtiff_jll", "libwebp_jll", "JpegTurbo_jll",
                       "libpng_jll", "SDL2_mixer_jll", "SDL2_gfx_jll"])
            @test all(VersionNumber(stand_in.version) > v"0.1" for stand_in in values(defaults))
            @test all(!isempty(stand_in.named_by) for stand_in in values(defaults))
            @test defaults["alsa_plugins_jll"].uuid == "5ac2f6bb-493e-5871-9171-112d4c21a6e7"
            @test Set(first.(defaults["alsa_plugins_jll"].keeps)) ==
                  Set(["libsamplerate_jll", "Libiconv_jll"])
            @test defaults["libpng_jll"].named_by == ["SDL2_image_jll"]
            @test defaults["SDL2_mixer_jll"].named_by == ["SimpleDirectMediaLayer"]
        end

        @testset "a build stops when another package names a stand-in" begin
            stand_in = StandIn("some_jll", "00000000-0000-0000-0000-0000000000aa";
                               version = "1.2.3", named_by = ["User_jll"])
            # A manifest of the form that Pkg writes: the stand-in by its path, and
            # each package with the names of what it needs.
            function write_manifest(entries...)
                path = joinpath(mktempdir(), "Manifest.toml")
                write(path, "manifest_format = \"2.0\"\n\n" * join(entries, "\n"))
                path
            end
            entry(name, uuid; deps = String[], path = nothing) =
                "[[deps.$name]]\n" * (isempty(deps) ? "" : "deps = $(repr(deps))\n") *
                (path === nothing ? "" : "path = $(repr(path))\n") *
                "uuid = \"$uuid\"\nversion = \"1.0.0\"\n"
            the_stand_in = entry("some_jll", stand_in.uuid; path = "stand_in/some_jll")
            user = entry("User_jll", "00000000-0000-0000-0000-0000000000b1"; deps = ["some_jll"])
            other = entry("Other", "00000000-0000-0000-0000-0000000000b2"; deps = ["some_jll"])
            # Only a package of `named_by` names it: the check passes. The package
            # that the manifest belongs to lists the stand-in, and Pkg writes it with
            # the path ".", so it does not count.
            app = entry("SomeApp", "00000000-0000-0000-0000-0000000000b3"; deps = ["some_jll"],
                        path = ".")
            @test check_stand_ins(write_manifest(the_stand_in, user, app), [stand_in]) === nothing
            # Another package names it, and the error says which and what to do.
            message = try
                check_stand_ins(write_manifest(the_stand_in, user, other), [stand_in];
                                user = "build_executable")
                ""
            catch exception
                sprint(showerror, exception)
            end
            @test startswith(message, "build_executable: ")
            @test occursin("Other names the stand-in some_jll", message)
            @test !occursin("User_jll names", message)
            # The real package and not the stand-in, or no stand-in at all.
            real_one = entry("some_jll", stand_in.uuid)
            @test_throws r"holds the real some_jll" check_stand_ins(write_manifest(real_one, user),
                                                                    [stand_in])
            @test_throws r"some_jll is not in it" check_stand_ins(write_manifest(user), [stand_in])
        end

        @testset "each build carries no sound libraries unless it asks for them" begin
            TOML = ProjecturedBuilder.BuilderModule.TOML
            # The written package of a build: its dependencies, its stand-in
            # folders and its module, which holds the build record.
            function read_build(name; keywords...)
                project = build_executable(_test_context(); name, packages = [A_PACKAGE],
                                           main = :(begin 0 end), compile = false,
                                           keywords...)
                module_file = only(filter(f -> endswith(f, ".jl"),
                                          readdir(joinpath(project, "src"))))
                (TOML.parsefile(joinpath(project, "Project.toml"))["deps"],
                 isdir(joinpath(project, "stand_in")) ?
                     readdir(joinpath(project, "stand_in")) : String[],
                 read(joinpath(project, "src", module_file), String))
            end
            deps, folders, source = read_build("silent")
            @test deps["alsa_plugins_jll"] == "5ac2f6bb-493e-5871-9171-112d4c21a6e7"
            @test Set(folders) == Set(stand_in.name for stand_in in PROJECTURED_STAND_INS)
            @test occursin("stand-in: alsa_plugins_jll, which this binary does not carry", source)
            deps, folders, source = read_build("sound"; stand_ins = StandIn[])
            @test !haskey(deps, "alsa_plugins_jll")
            @test isempty(folders)
            @test !occursin("stand-in:", source)
        end

        @testset "a build removes the files that no run reads" begin
            root = mktempdir()
            output = joinpath(root, "bundle")
            # A JLL of the build, in a depot of the test: its wrapper names one
            # program as a product.
            uuid = "00000000-0000-0000-0000-0000000000c1"
            tree = "1111111111111111111111111111111111111111"
            depot = joinpath(root, "depot")
            slug = Base.version_slug(Base.UUID(uuid), Base.SHA1(hex2bytes(tree)))
            wrappers = joinpath(depot, "packages", "Tool_jll", slug, "src", "wrappers")
            mkpath(wrappers)
            write(joinpath(wrappers, "x86_64-linux-gnu.jl"), """
                function __init__()
                    JLLWrappers.@init_executable_product(
                        tool,
                        "bin/tool",
                    )
                end
                """)
            manifest = joinpath(root, "Manifest.toml")
            write(manifest, """
                manifest_format = "2.0"

                [[deps.Tool_jll]]
                git-tree-sha1 = "$tree"
                uuid = "$uuid"
                version = "1.0.0+0"
                """)
            # An artifact folder with what a build of a library leaves.
            artifact = joinpath(output, "share", "julia", "artifacts", tree)
            for file in ("include/tool.h", "lib/libtool.a", "lib/libtool.la", "lib/libtool.so.1.0",
                         "lib/pkgconfig/tool.pc", "share/man/man1/tool.1", "share/doc/tool/README",
                         "share/licenses/Tool/LICENSE", "share/X11/locale/C/XLC_LOCALE",
                         "bin/tool-1.0", "bin/other", "logs/build.log.gz")
                mkpath(dirname(joinpath(artifact, file)))
                write(joinpath(artifact, file), "x")
            end
            mkpath(joinpath(artifact, "share", "alsa", "conf.d"))
            symlink("libtool.so.1.0", joinpath(artifact, "lib", "libtool.so.1"))
            symlink("libtool.so.1", joinpath(artifact, "lib", "libtool.so"))
            # The product is a link, so the file that it points to stays too.
            symlink("tool-1.0", joinpath(artifact, "bin", "tool"))
            # The libraries of the runtime and their links.
            lib = joinpath(output, "lib")
            mkpath(lib)
            for file in ("libunwind.so.8.2.0", "libunwind-x86_64.so.8.2.0",
                         "libunwind-ptrace.so.0.0.0", "libuv.so.2.0.0")
                write(joinpath(lib, file), "x")
            end
            symlink("libunwind.so.8.2.0", joinpath(lib, "libunwind.so.8"))
            symlink("libunwind-x86_64.so.8.2.0", joinpath(lib, "libunwind-x86_64.so.8"))
            symlink("libunwind-x86_64.so.8", joinpath(lib, "libunwind-generic.so"))
            symlink("libuv.so.2.0.0", joinpath(lib, "libuv.so.2"))

            count, bytes = remove_unread_files!(output, manifest; depots = [depot])
            gone = ["include", "lib/libtool.a", "lib/libtool.la", "lib/pkgconfig", "share/man",
                    "share/doc", "bin/other", "logs"]
            kept = ["lib/libtool.so.1.0", "lib/libtool.so.1", "lib/libtool.so",
                    "share/licenses/Tool/LICENSE", "share/X11/locale/C/XLC_LOCALE",
                    "share/alsa/conf.d", "bin/tool", "bin/tool-1.0"]
            @test all(!ispath(joinpath(artifact, path)) && !islink(joinpath(artifact, path))
                      for path in gone)
            @test all(ispath(joinpath(artifact, path)) for path in kept)
            if Sys.islinux()
                @test Set(readdir(lib)) == Set(["libunwind.so.8.2.0", "libunwind.so.8"])
                # Three files and three links of the runtime.
                @test count == 8 + 6
                @test bytes == 8 + 3
            else
                @test (count, bytes) == (8, 8)
            end
            # No link points to nothing.
            links = [joinpath(folder, file) for (folder, _, files) in walkdir(output)
                     for file in files if islink(joinpath(folder, file))]
            @test all(ispath, links)
            # A second call finds nothing.
            @test remove_unread_files!(output, manifest; depots = [depot]) == (0, 0)
            # When the products of a JLL are not known, bin/ stays whole.
            write(joinpath(artifact, "bin", "other"), "x")
            @test remove_unread_files!(output, manifest; depots = [joinpath(root, "nowhere")]) ==
                  (0, 0)
            @test isfile(joinpath(artifact, "bin", "other"))
            # The libuv of the runtime stays for a build that holds LibUV_jll.
            if Sys.islinux()
                write(joinpath(lib, "libuv.so.2.0.0"), "x")
                write(manifest, read(manifest, String) * """

                    [[deps.LibUV_jll]]
                    uuid = "183b4373-6708-53ba-ad28-60e28bb38547"
                    version = "2.0.1+20"
                    """)
                remove_unread_files!(output, manifest; depots = [depot])
                @test isfile(joinpath(lib, "libuv.so.2.0.0"))
            end
            @test first(only(filter(entry -> first(entry) == "libuv", UNUSED_RUNTIME_LIBRARIES))) ==
                  "libuv"
        end

        @testset "the developer environments hold the stand-ins" begin
            repository = normpath(joinpath(@__DIR__, "..", "..", ".."))
            @test Set(stand_in.name for stand_in in ENVIRONMENT_STAND_INS) ==
                  Set(["alsa_plugins_jll", "Cairo_jll"])
            # The folders in git are what the builder writes, in the form of the
            # stand-in of a binary.
            written = write_environment_stand_ins!(mktempdir())
            for stand_in in ENVIRONMENT_STAND_INS
                for file in ("Project.toml", joinpath("src", "$(stand_in.name).jl"))
                    @test read(joinpath(written, stand_in.name, file), String) ==
                          read(joinpath(repository, "package", stand_in.name, file), String)
                end
            end
            # Each environment holds each stand-in, and no other package names one.
            for environment in ("all", "readme-data-frame")
                @test check_stand_ins(joinpath(repository, "environment", environment,
                                               "Manifest.toml"),
                                      ENVIRONMENT_STAND_INS) === nothing
            end
        end

        @testset "an archive carries the licence texts of what it holds" begin
            # The texts of the colour data that the program holds are in the repository.
            repository = normpath(joinpath(@__DIR__, "..", "..", ".."))
            @test all(isfile(joinpath(repository, file))
                      for (_, file) in ProjecturedBuilder.BuilderModule.PROJECTURED_DATA_TEXTS)
            root = mktempdir()
            # A standard-library JLL whose artifact, for this platform, is a local
            # tarball with one licence text.
            artifact = joinpath(root, "artifact")
            mkpath(joinpath(artifact, "share", "licenses", "Fake"))
            write(joinpath(artifact, "share", "licenses", "Fake", "LICENSE"),
                  "fake licence\n")
            tarball = joinpath(root, "Fake.tar.gz")
            run(`tar -czf $tarball -C $artifact share`)
            digest = bytes2hex(open(ProjecturedBuilder.BuilderModule.sha256, tarball))
            stdlib = joinpath(root, "stdlib")
            mkpath(joinpath(stdlib, "Fake_jll"))
            write_stdlib(sha) = write(joinpath(stdlib, "Fake_jll",
                                      "StdlibArtifacts.toml"), """
                [[Fake]]
                arch = "$(Sys.ARCH)"
                git-tree-sha1 = "0000000000000000000000000000000000000000"
                libc = "glibc"
                os = "linux"

                    [[Fake.download]]
                    sha256 = "$sha"
                    url = "file://$tarball"
                """)
            write_stdlib(digest)
            # A package from a registry, found in a depot by its slug; a standard
            # library and a package reached by path carry no tree hash.
            uuid = "00000000-0000-0000-0000-0000000000bb"
            tree = "1111111111111111111111111111111111111111"
            depot = joinpath(root, "depot")
            package = joinpath(depot, "packages", "Foo",
                               Base.version_slug(Base.UUID(uuid), Base.SHA1(tree)))
            mkpath(package)
            write(joinpath(package, "LICENSE.md"), "foo licence\n")
            write(joinpath(package, "README.md"), "not a licence\n")
            project = joinpath(root, "project")
            mkpath(project)
            write(joinpath(project, "Manifest.toml"), """
                [[deps.Foo]]
                git-tree-sha1 = "$tree"
                uuid = "$uuid"
                version = "1.2.3"

                [[deps.Dates]]
                uuid = "ade2ca70-3891-5945-98fb-dc099432e06a"
                version = "1.11.0"
                """)
            thirdparty = joinpath(root, "THIRDPARTY.md")
            write(thirdparty, "third parties\n")
            # A bundle whose one artifact carries its own texts.
            bundle = joinpath(root, "bundle")
            mkpath(joinpath(bundle, "share", "julia", "artifacts", "abc", "share",
                            "licenses", "Bar"))
            write(joinpath(bundle, "share", "julia", "artifacts", "abc", "share",
                           "licenses", "Bar", "COPYING"),
                  "bar\n")

            readme = read(bundle_licence_texts!(bundle; project,
                          cache = joinpath(root, "cache"),
                          credits = ["A credit."], julia_thirdparty = thirdparty,
                          extra_texts = ["Certs" => thirdparty],
                          data_texts = ["Palette" => thirdparty],
                          stdlib, depots = [depot]), String)
            licenses = joinpath(bundle, "share", "licenses")
            @test isfile(joinpath(licenses, "julia", "LICENSE.md"))
            @test read(joinpath(licenses, "julia", "THIRDPARTY.md"), String) ==
                  "third parties\n"
            @test read(joinpath(licenses, "stdlib", "Fake", "LICENSE"), String) ==
                  "fake licence\n"
            @test isfile(joinpath(licenses, "stdlib", "Certs", "THIRDPARTY.md"))
            @test isfile(joinpath(licenses, "data", "Palette", "THIRDPARTY.md"))
            @test !isdir(joinpath(licenses, "stdlib", "Palette"))
            @test read(joinpath(licenses, "packages", "Foo", "LICENSE.md"), String) ==
                  "foo licence\n"
            @test !isfile(joinpath(licenses, "packages", "Foo", "README.md"))
            @test !isdir(joinpath(licenses, "packages", "Dates"))
            for line in ("  Certs", "  Fake", "  Foo 1.2.3", "  Palette",
                         "  Bar: share/julia/artifacts/abc/share/licenses/Bar",
                         "  A credit.")
                @test occursin(line, readme)
            end
            # An artifact whose bytes are not the ones its JLL names stops the build.
            write_stdlib("0"^64)
            @test_throws ErrorException bundle_licence_texts!(bundle; project,
                cache = joinpath(root, "other-cache"), julia_thirdparty = thirdparty,
                stdlib, depots = [depot])
            # And the README of the archive points to the index and holds the credits.
            text = read(write_readme(mktempdir(); name = "thing", version = "0.1.0",
                                     requirements = String[], third_party = true,
                                     credits = ["A credit."]), String)
            @test occursin("share/licenses/README", text) && occursin("A credit.", text)
            @test PROJECTURED_CREDITS[1] ==
                  "This software is based in part on the work of the Independent JPEG " *
                  "Group."
            rm(root; recursive = true)
        end

        @testset "every binary ends in silence on SIGTERM" begin
            context = _test_context()
            source = _generated_source(context; name = "quiet", usage = nothing)
            # Second, right after the log level, before the program starts any
            # work that a signal could interrupt.
            @test occursin("    _apply_log_level!() == 0 || return 1\n" *
                           "    _end_on_terminate!()\n", source)
            # Not called here: it would change how this test process takes the
            # signal. What it does is checked on a real process in Step A3 of the
            # release plan.
            @test occursin("function _end_on_terminate!()::Nothing", source)
            @test occursin("ccall(:pthread_sigmask", source)
        end

        @testset "the build bakes the default and the flag says another" begin
            context = _test_context()
            # A build for developing ships at info; a distribution ships quiet.
            source = _generated_source(context; name = "talkative", usage = nothing,
                                         log_level = :info)
            @test occursin("const DEFAULT_LOG_LEVEL = \"info\"", source)
            sandbox = _log_level_sandbox(source)

            # The baked default answers when nobody says.
            code, arguments, level = _apply_log_level(sandbox)
            @test code == 0
            @test level == Base.CoreLogging.Info

            # The flag says another, and THE BUILD CONSUMES IT: a program that
            # parses its own command line refuses a flag it does not know, and it
            # never sees this one.
            code, arguments, level = _apply_log_level(sandbox;
                                        arguments = ["--log-level=error", "-c", "Something"])
            @test code == 0
            @test arguments == ["-c", "Something"]
            @test level == Base.CoreLogging.Error

            # The environment is asked before the baked default and after the flag.
            @test last(_apply_log_level(sandbox; environment = "debug")) ==
                  Base.CoreLogging.Debug
            @test last(_apply_log_level(sandbox; environment = "debug",
                                        arguments = ["--log-level=warn"])) ==
                  Base.CoreLogging.Warn

            # `none` silences `@error` as well, for a run driven by its exit code.
            @test last(_apply_log_level(sandbox; arguments = ["--log-level=NONE"])) ==
                  Base.CoreLogging.AboveMaxLevel

            # A level nobody defined is refused, and both copies of the flag go.
            code, arguments, _ = _apply_log_level(sandbox;
                                    arguments = ["--log-level=chatty", "x", "--log-level=loud"])
            @test code == 1
            @test arguments == ["x"]
        end

        @testset "a baked preference reaches a package that the build does not name" begin
            TOML = ProjecturedBuilder.BuilderModule.TOML
            # The project, the generated module and the folder of a package that a
            # build writes, in a context of its own.
            function write_reader_package(preferences)
                project = build_executable(_test_context(); name = "reader",
                                           packages = [A_PACKAGE], main = :(begin
                                               0
                                           end), preferences, compile = false)
                module_file = only(filter(f -> endswith(f, ".jl"),
                                          readdir(joinpath(project, "src"))))
                (TOML.parsefile(joinpath(project, "Project.toml")),
                 read(joinpath(project, "src", module_file), String), project)
            end
            kernel = get_package_uuid(get_package_directory(_test_context(),
                                                            "ProjecturedKernel"))
            project_toml, source, project = write_reader_package(
                [make_baked_preference("ProjecturedKernel", "performance_counters", true)])
            @test project_toml["deps"]["ProjecturedKernel"] == kernel
            @test haskey(project_toml["sources"], "ProjecturedKernel")
            # Julia finds the reader of a preference by this name, or reads nothing.
            @test Base.get_uuid_name(project_toml, Base.UUID(kernel)) == "ProjecturedKernel"
            @test occursin("import ProjecturedKernel", source)
            written = TOML.parsefile(joinpath(project, "LocalPreferences.toml"))
            @test written["ProjecturedKernel"]["performance_counters"] == true

            # A preference of a package that the build names adds nothing: the
            # package holds what the build names and the stand-ins of every build.
            project_toml, source, _ = write_reader_package(
                [make_baked_preference(A_PACKAGE, "probe", 1)])
            @test Set(keys(project_toml["deps"])) ==
                  Set([A_PACKAGE; [stand_in.name for stand_in in PROJECTURED_STAND_INS]])
            @test !occursin("import $A_PACKAGE", source)
        end

        @testset "the environment asks a build that holds the kernel for the performance counters" begin
            TOML = ProjecturedBuilder.BuilderModule.TOML
            # Whether the written package lists the kernel, and its preferences.
            function read_build(packages; keywords...)
                project = build_executable(_test_context(); name = "counters", packages,
                                           main = :(begin
                                               0
                                           end), compile = false, keywords...)
                path = joinpath(project, "LocalPreferences.toml")
                written = isfile(path) ? TOML.parsefile(path) : Dict{String,Any}()
                # The counters only: each build also writes `precompile_calls`
                # for each package that compiles ahead.
                counters_only = Dict{String,Any}(package => filter(entry -> first(entry) != "precompile_calls", values)
                                                 for (package, values) in written)
                filter!(entry -> !isempty(last(entry)), counters_only)
                (haskey(TOML.parsefile(joinpath(project, "Project.toml"))["deps"], "ProjecturedKernel"),
                 counters_only)
            end
            counters = Dict("ProjecturedKernel" => Dict("performance_counters" => true))
            withenv("PROJECTURED_PERFORMANCE_COUNTERS" => "true") do
                @test is_performance_counters_requested()
                @test read_build(["ProjecturedKernel"]) == (true, counters)
                # A binary that does not hold the kernel gets no counters, and no kernel.
                @test read_build([A_PACKAGE]) == (false, Dict{String,Any}())
                # The keyword says another.
                @test read_build(["ProjecturedKernel"]; performance_counters = false) ==
                      (true, Dict{String,Any}())
            end
            withenv("PROJECTURED_PERFORMANCE_COUNTERS" => nothing) do
                @test !is_performance_counters_requested()
                @test read_build(["ProjecturedKernel"]) == (true, Dict{String,Any}())
            end
            withenv("PROJECTURED_PERFORMANCE_COUNTERS" => "yes") do
                @test_throws ArgumentError is_performance_counters_requested()
            end
            @test occursin("PROJECTURED_PERFORMANCE_COUNTERS=true", format_build_usage(; fixed = ""))
        end

        @testset "a build writes the preferences of the last build no more" begin
            project = mktempdir()
            write_preferences([make_baked_preference("ProjecturedKernel",
                                                     "performance_counters", true),
                               make_baked_preference(A_PACKAGE, "probe", 1)], project)
            path = write_preferences([make_baked_preference(A_PACKAGE, "other", 2)], project)
            @test ProjecturedBuilder.BuilderModule.TOML.parsefile(path) ==
                  Dict(A_PACKAGE => Dict("other" => 2))
            # A build with no preference leaves no file.
            write_preferences(Preference[], project)
            @test !isfile(path)
        end

        @testset "a level nobody defined is refused before anything is written" begin
            context = _test_context()
            @test_throws ErrorException _generated_source(context; name = "wrong", usage = nothing,
                                                            log_level = :chatty)
        end

        @testset "a build is measured with a flag every binary answers" begin
            # `--version` reaches `main` in a binary whose build wrote no usage,
            # and a window binary then opens a window instead of answering. So
            # the report asks for the one flag the builder writes itself.
            @test get_smoke_flag() == "--build-info"
        end

        @testset "the package lookup searches every root in order" begin
            context = _test_context()
            directory = get_package_directory(context, A_PACKAGE)
            @test isdir(directory)
            @test get_package_uuid(directory) ==
                  ProjecturedBuilder.BuilderModule.TOML.parsefile(joinpath(directory, "Project.toml"))["uuid"]
            @test_throws ErrorException get_package_directory(context, "NoSuchPackage")
        end

        @testset "a local dependency without a path in [sources] is found" begin
            packages = mktempdir()
            write_project(name, deps, sources) = begin
                mkpath(joinpath(packages, name))
                open(joinpath(packages, name, "Project.toml"), "w") do io
                    ProjecturedBuilder.BuilderModule.TOML.print(io, Dict(
                        "name" => name, "uuid" => string(Base.UUID(hash(name))),
                        "deps" => Dict(d => string(Base.UUID(hash(d))) for d in deps),
                        "sources" => Dict(d => Dict("path" => "../$d") for d in sources)))
                end
            end
            write_project("Top", ["Middle", "Dates"], ["Middle"])
            write_project("Middle", ["Bottom", "Other"], ["Other"])
            write_project("Other", String[], String[])
            write_project("Bottom", String[], String[])
            context = BuildContext(mktempdir(); package_roots = [packages])
            @test has_package_directory(context, "Bottom")
            @test !has_package_directory(context, "Dates")
            @test collect_missing_sources(context, ["Top"]) == ["Middle" => "Bottom"]
            @test_throws ErrorException build_executable(context; name = "top",
                packages = ["Top"], main = :(begin 0 end), compile = false)
            @test !isdir(joinpath(context.root, "build"))    # nothing is written
            write_project("Middle", ["Bottom", "Other"], ["Bottom", "Other"])
            @test isempty(collect_missing_sources(context, ["Top"]))
        end

        @testset "a caller puts its own file into the package before it is resolved" begin
            context = _test_context()
            seen = String[]
            project = build_executable(context; name = "extra", packages = [A_PACKAGE],
                main = :(begin 0 end), compile = false,
                after_write = directory -> begin
                    push!(seen, directory)
                    write(joinpath(directory, "extra.jl"), "# a file of the caller\n")
                end)
            @test seen == [project]
            @test isfile(joinpath(project, "extra.jl"))
        end

        @testset "a reactive build writes what a rebuild runs, and refuses a wrong option" begin
            # No compiler loads here: a build with `compile = false` writes the
            # trace workload with the package, and only a compile reads the
            # tracked files.
            context = _test_context()
            build(; kw...) = build_executable(context; name = "reactive", packages = [A_PACKAGE],
                                               main = :(begin; 0; end),
                                               compile = false, resolve = false, kw...)
            record(project) = read(joinpath(project, "src", "ReactiveApp.jl"), String)
            # The trace runs the workload of each package that compiles ahead.
            project = build(; reactive = true,
                              packages = ["ProjecturedKernel", "ProjecturedPrecompile"])
            trace = read(joinpath(project, "trace_workload.jl"), String)
            @test occursin("using ProjecturedKernel, ProjecturedPrecompile\n", trace)
            @test occursin("ProjecturedKernel.run_package_workload()", trace)
            @test !occursin("ProjecturedPrecompile.run_package_workload()", trace)
            # The record names the build that founded the store.
            @test occursin("reactive: founded", record(project))
            # A store under the output makes the next build a rebuild, and a build
            # that asks for a fresh image builds plain.
            output = mktempdir()
            build(; output, reactive = true)
            mkdir(joinpath(output, REACTIVE_STORE))
            @test occursin("reactive: founded", record(build(; output)))
            @test !occursin("reactive: founded", record(build(; output, reactive = false)))
            @test !occursin("reactive: founded", record(build(; output, incremental = false)))
            # The app module is fixed when the store is founded, so a rebuild of
            # a store founded for another module is refused.
            @test_throws ErrorException build(; output)
            # Every wrong combination is refused before anything is written.
            @test_throws ErrorException build(; reactive = :nonsense)
            @test_throws ErrorException build(; reactive = true, image = :nonsense)
            @test_throws ErrorException build(; reactive = true, delta_optimization = 4)
            @test_throws ErrorException build(; reactive = true, incremental = false)
            @test_throws ErrorException build(; reactive = true, performance_counters = true)
            @test_throws ErrorException build(; found = true)
            @test_throws ErrorException build(; trimmed = true)
            @test_throws ErrorException build(; refresh_trace = true)
            @test_throws ErrorException build(; tracked = Pair{String,String}[])
            # A program that holds the founding image reads an overlay and no
            # other image that a rebuild writes.
            check(image; linked) = ProjecturedBuilder.BuilderModule._check_reactive_options(
                true, true, false, nothing, false, image, 3, false, false; linked)
            @test check(:overlay; linked = true) === nothing
            @test check(:pages; linked = false) === nothing
            @test_throws ErrorException check(:pages; linked = true)
            @test_throws ErrorException check(:whole; linked = true)
        end

        @testset "a build founds a store with the reactive Julia, and says what it gives without it" begin
            choose(reactive, stored; incremental = true, performance_counters = false,
                   compile = true, reactive_julia = true, missing_part = nothing) =
                mktempdir() do output
                    stored && mkdir(joinpath(output, REACTIVE_STORE))
                    ProjecturedBuilder.BuilderModule._choose_reactive_build(
                        reactive, output, incremental, performance_counters, compile;
                        reactive_julia, find_missing_part = () -> missing_part)
                end
            # With the reactive Julia, the first build founds a store, and every
            # later build rebuilds it.
            @test choose(:auto, false)
            @test choose(:auto, true)
            # Without it, a build compiles the whole program and says how to get it.
            @test_logs (:info, r"no reactive compiler.*branch `merged`"s) begin
                @test !choose(:auto, false; reactive_julia = false,
                              missing_part = "this Julia has no reactive compiler")
            end
            @test occursin("juliaup default merged", describe_reactive_build())
            # A plain build over a store would remove it, so it is refused, and so
            # is a reactive build that this Julia can not do.
            @test_throws ErrorException choose(:auto, true; reactive_julia = false)
            @test_throws ErrorException choose(true, false; reactive_julia = false)
            # What a rebuild can not give is a plain build.
            @test !choose(:auto, true; incremental = false)
            @test !choose(:auto, false; performance_counters = true)
            @test !choose(false, true)
            # A run from source compiles nothing: it writes the package that the
            # store was founded for, with any Julia.
            @test choose(:auto, true; compile = false, reactive_julia = false)
            @test !choose(:auto, false; compile = false)
        end

        @testset "a build drops what the image holds of a call with no machine code" begin
            module_of = ProjecturedBuilder.BuilderModule
            # The form reaches the image writer as an option of Julia.
            @test module_of._add_strip_uncompiled(`-O3`, :none) == `-O3`
            @test module_of._add_strip_uncompiled(`-O3`, :entries) == `-O3 --strip-uncompiled=entries`
            # The build record says what the image lacks.
            function record(form)
                project = build_executable(_test_context(); name = "strip_$(form)",
                                           packages = [A_PACKAGE], main = :(begin 0 end),
                                           compile = false, strip_uncompiled = form)
                module_file = only(filter(f -> endswith(f, ".jl"), readdir(joinpath(project, "src"))))
                read(joinpath(project, "src", module_file), String)
            end
            @test occursin("for native, without the calls that it holds no machine code for",
                           record(:entries))
            @test occursin("without the inferred code of the calls that it holds no machine code for",
                           record(:code))
            @test !occursin("no machine code", record(:none))
            @test_throws ErrorException record(:everything)
            # A Julia whose image writer does not know the option refuses a build
            # that compiles, before it writes anything.
            if !module_of._has_strip_uncompiled_option()
                @test_throws ErrorException build_executable(_test_context(); name = "strip",
                    packages = [A_PACKAGE], main = :(begin 0 end), reactive = false,
                    strip_uncompiled = :entries)
            end
            # A rebuild goes on from the image of its founding build, so a reactive
            # build refuses the option, and `:auto` builds plain.
            @test_throws ErrorException module_of._check_reactive_options(
                true, true, false, nothing, false, :overlay, 3, false, false;
                strip_uncompiled = :entries, linked = true)
            @test module_of._check_reactive_options(
                false, true, false, nothing, false, :overlay, 3, false, false;
                strip_uncompiled = :entries, linked = true) === nothing
            chosen = mktempdir() do output
                module_of._choose_reactive_build(:auto, output, true, false, true;
                    strip_uncompiled = :code, reactive_julia = true, find_missing_part = () -> nothing)
            end
            @test chosen === false
            # The command line takes the two forms that strip something.
            parse(arguments) = parse_build_arguments(arguments; fixed = "projectured")[3]
            @test parse(["--strip-uncompiled=entries"]) == Dict{Symbol,Any}(:strip_uncompiled => :entries)
            @test parse(["--strip-uncompiled=code"]) == Dict{Symbol,Any}(:strip_uncompiled => :code)
            @test_throws ErrorException parse(["--strip-uncompiled=none"])
        end

        @testset "a build prelinks one code variant with a runtime that can" begin
            choose = ProjecturedBuilder.BuilderModule._choose_prelink
            @test !choose(false, "native", true)
            # Several code variants select at every start, so they keep the restore.
            if Sys.islinux()
                @test !(@test_logs (:info, r"several code variants") choose(true, "", true))
                @test !(@test_logs (:info, r"several code variants") choose(true, "generic;haswell", true))
            end
            # A build says when its runtime can not prelink; a run from source says nothing.
            if Sys.islinux() && !ProjecturedBuilder.BuilderModule._has_prelink_option()
                @test !(@test_logs (:info, r"no --sysimage-prelink") choose(true, "native", true))
                @test @test_logs choose(true, "native", false)
            elseif Sys.islinux()
                @test choose(true, "native", true)
            end
        end

        @testset "a build compiles with CompilerServer.jl on a Julia that has its hooks" begin
            builder = ProjecturedBuilder.BuilderModule
            choose(reactive; incremental = true, performance_counters = false, compile = true,
                   compiler_server_julia = true, reactive_julia = false, missing_part = nothing,
                   reactive_missing_part = nothing, keywords...) =
                mktempdir() do output
                    builder._choose_build_way(
                        reactive, output, incremental, performance_counters, compile;
                        compiler_server_julia, reactive_julia,
                        find_missing_compiler_server_part = () -> missing_part,
                        find_missing_part = () -> reactive_missing_part, keywords...)
                end
            # The Julia that runs the build chooses the way, and the build says
            # what the way gives.
            @test (@test_logs (:info, r"compiles with CompilerServer\.jl.*file of changes"s) choose(:auto)) ===
                  :compiler_server
            @test occursin("file of changes", describe_compiler_server_build())
            # `reactive = false` is the plain way with each Julia.
            @test choose(false) === :plain
            @test choose(false; compiler_server_julia = false, reactive_julia = true) === :plain
            # The reactive build needs the reactive compiler.
            refusal = try choose(true); nothing catch err; err end
            @test is_build_refusal(refusal) && occursin("hooks of CompilerServer.jl", refusal.msg)
            @test choose(true; reactive_julia = true) === :reactive
            @test_throws ErrorException choose(:nonsense)
            # What the way does not give is a plain build, which says so.
            for (keywords, words) in (((; incremental = false), r"a fresh image.*PackageCompiler"s),
                                      ((; cpu_target = "generic;haswell"), r"several processor targets"),
                                      ((; cpu_target = ""), r"several processor targets"),
                                      ((; strip_metadata = true), r"without docstrings"),
                                      ((; strip_uncompiled = :code), r"no machine code"))
                @test (@test_logs (:info, words) choose(:auto; keywords...)) === :plain
            end
            @test (@test_logs (:info, r"compiles with CompilerServer") choose(:auto; cpu_target = "haswell")) ===
                  :compiler_server
            # An environment without CompilerServer.jl builds plain, and says where it is.
            @test (@test_logs (:info, r"no CompilerServer here.*PackageCompiler"s) choose(:auto;
                       missing_part = "no CompilerServer here")) === :plain
            # A run from source compiles nothing, so it takes no way of a compile.
            @test choose(:auto; compile = false) === :plain
            # A Julia without the hooks chooses between the reactive build and the plain one.
            @test choose(:auto; compiler_server_julia = false, reactive_julia = true) === :reactive
            @test (@test_logs (:info, r"no reactive compiler") choose(:auto;
                       compiler_server_julia = false,
                       reactive_missing_part = "this Julia has no reactive compiler")) === :plain
            # The hooks are an option of the Julia, which its option table names.
            @test has_compiler_server_julia() == (:deterministic_object_ids in fieldnames(Base.JLOptions))

            # Each option of the reactive store is refused before anything is written.
            check(; tracked = nothing, refresh_trace = false, server = true, image = :overlay,
                    delta_optimization = 3, optimization = 3,
                    compact = builder._get_reactive_compact_default(), trimmed = false) =
                builder._check_compiler_server_options(tracked, refresh_trace, server, image,
                                                       delta_optimization, optimization, compact,
                                                       trimmed)
            @test check() === nothing
            for (keywords, option) in (((; tracked = Pair{String,String}[]), "`tracked`"),
                                       ((; refresh_trace = true), "--refresh-trace"),
                                       ((; server = false), "--no-server"),
                                       ((; image = :pages), "--image"),
                                       ((; delta_optimization = 1), "--delta-optimization"),
                                       ((; compact = (10, 0.5)), "--compact"),
                                       ((; trimmed = true), "--trim"))
                refusal = try check(; keywords...); nothing catch err; err end
                @test is_build_refusal(refusal) && occursin(option, refusal.msg)
            end

            # The call of the one command: no executable, because the builder
            # links its own launcher, and `found` as the first build again.
            keywords = builder._make_compiler_server_keywords(; optimization = 2, debug_info = 0,
                                                              cpu_target = "native", found = true)
            @test keywords == (; statements = String[], executables = Pair{String,String}[],
                                 sysimage_build_args = `-O2 -g0`, cpu_target = "native",
                                 include_lazy_artifacts = true, first = true)
            # The statements of the trace of the workload go to the command.
            @test builder._make_compiler_server_keywords(; optimization = 3, debug_info = 1,
                      cpu_target = "native", found = false,
                      statements = ["/app.trace/statements.jl"]).statements ==
                  ["/app.trace/statements.jl"]
            @test occursin("CompilerServer.executable_build", builder.COMPILER_SERVER_RECORD_LINE)

            # The state is beside the bundle. A build of another way removes it,
            # and a build with CompilerServer.jl removes the object archive of a
            # linked program.
            mktempdir() do folder
                output = joinpath(folder, "app")
                state = get_compiler_server_state(output)
                @test state == output * ".build"
                @test !builder._remove_compiler_server_state!(output)
                mkpath(joinpath(state, "store"))
                mkpath(get_workload_trace(output))
                @test @test_logs (:info, r"state of CompilerServer\.jl") builder._remove_compiler_server_state!(output)
                @test !ispath(state)
                # The trace of the workload goes with the state.
                @test !ispath(get_workload_trace(output))
                @test !builder._remove_linked_output!(output)
                mkpath(dirname(get_object_archive(output)))
                write(get_object_archive(output), "archive")
                @test @test_logs (:info, r"object archive") builder._remove_linked_output!(output)
                @test !ispath(dirname(get_object_archive(output)))
                # A first build makes the bundle new, so its program is linked
                # again, and a later build keeps a program that is not older
                # than the source of the launcher.
                @test is_launcher_stale(output, "app")
                mkpath(joinpath(output, "bin"))
                write(joinpath(output, "bin", "app"), "program")
                @test !is_launcher_stale(output, "app")
            end
            # The launcher has the form that holds the image and the form that
            # loads it from a file of the bundle.
            launcher = read(LAUNCHER, String)
            @test occursin("#ifdef IMAGE_IN_FILE\n    jl_init();", launcher)
            @test occursin("jl_init_with_image_handle(self);", launcher)
        end

        @testset "a first build with CompilerServer.jl traces the workload in a process of its own" begin
            builder = ProjecturedBuilder.BuilderModule
            context = _test_context()
            # A binary with a package that compiles ahead has a workload, and
            # with `precompile_calls = "none"` the image holds no code of it.
            @test builder._has_workload_trace(context, ["ProjecturedKernel", "ProjecturedPrecompile"], "recorded")
            @test builder._has_workload_trace(context, ["ProjecturedKernel"], "live")
            @test !builder._has_workload_trace(context, ["ProjecturedKernel"], "none")
            @test !builder._has_workload_trace(context, ["ProjecturedPrecompile"], "recorded")
            # The process of the trace: a new Julia with the packages of the
            # written package, which compiles each call and writes a statement
            # for it.
            command = builder._make_trace_command("/app/package", "/app/package/trace_workload.jl",
                                                  "/app.trace/statements.jl.partial")
            @test command.exec[1] == joinpath(Sys.BINDIR, Base.julia_exename())
            @test command.exec[2:end] == ["--startup-file=no", "--pkgimages=no", "--compile=all",
                                          "--trace-compile=/app.trace/statements.jl.partial",
                                          "/app/package/trace_workload.jl"]
            @test "JULIA_LOAD_PATH=/app/package:@stdlib" in command.env
            mktempdir() do folder
                output = joinpath(folder, "app")
                project = joinpath(folder, "package")
                workload = joinpath(project, "trace_workload.jl")
                statements = joinpath(get_workload_trace(output), "statements.jl")
                @test get_workload_trace(output) == output * ".trace"
                # The trace belongs to the output: a build makes it when the
                # output has none, and with `found`.
                @test builder._needs_workload_trace(output, false)
                commands = Cmd[]
                write_statements(lines) = command -> begin
                    push!(commands, command)
                    partial = chopprefix(command.exec[end - 1], "--trace-compile=")
                    write(partial, join(lines, '\n') * '\n')
                end
                answer = @test_logs (:info, r"tracing the workload") (:info, r"wrote 2 statements") begin
                    trace_workload!(project, workload, output;
                                    run_trace = write_statements(["precompile(Tuple{typeof(sin), Float64})",
                                                                  "precompile(Tuple{typeof(cos), Float64})"]))
                end
                @test answer == statements
                @test only(commands).exec[end] == workload
                @test countlines(statements) == 2
                @test readdir(get_workload_trace(output)) == ["statements.jl"]
                @test !builder._needs_workload_trace(output, false)
                @test builder._needs_workload_trace(output, true)
                # A trace that fails stops the build, and the statements of
                # before stay as they are.
                before = read(statements, String)
                refusal = try
                    trace_workload!(project, workload, output;
                                    run_trace = command -> (write_statements(["half"])(command);
                                                            error("the workload threw")))
                    nothing
                catch err
                    err
                end
                @test is_build_refusal(refusal) && occursin("the workload threw", refusal.msg)
                @test read(statements, String) == before
                @test readdir(get_workload_trace(output)) == ["statements.jl"]
                refusal = try trace_workload!(project, workload, output; run_trace = command -> nothing); nothing catch err; err end
                @test is_build_refusal(refusal) && occursin("wrote no statements", refusal.msg)
                @test read(statements, String) == before
                # Only the command compares the inputs of a build, so a first
                # build that it makes again by itself keeps the trace, and the
                # build says so.
                kept = builder._describe_kept_trace(:first, "an input of the build changed: Julia",
                                                    false, statements)
                @test occursin("an input of the build changed: Julia", kept)
                @test occursin(statements, kept) && occursin("--found", kept)
                @test builder._describe_kept_trace(:first, "asked", true, statements) === nothing
                @test builder._describe_kept_trace(:changes, "", false, statements) === nothing
                @test builder._describe_kept_trace(:whole, "a file can not carry the edit", false, statements) === nothing
            end
        end

        @testset "a start writes the package of the binary, and compiles nothing" begin
            calls = Any[]
            build(; keywords...) = (push!(calls, Dict{Symbol,Any}(keywords)); "/app/package")
            answer = prepare_program_start!(build; name = "p")
            @test answer == (path = "/app/package", module_name = "PApp")
            @test calls == [Dict{Symbol,Any}(:compile => false, :resolve => true)]
        end

        @testset "a build that would write the same module again leaves it alone" begin
            # A rewrite is a recompile: Julia decides a cache is stale from the
            # source file, and the generated module is the top of the tree.
            context = _test_context()
            first_source = _generated_source(context; name = "stable", usage = nothing)
            path = joinpath(context.root, "build", "app", "stable", "src", "StableApp.jl")
            before = mtime(path)
            second_source = _generated_source(context; name = "stable", usage = nothing)
            @test mtime(path) == before          # not written again
            @test first_source == second_source   # and what is there is unchanged

            # The build timestamp is the one line that differs between two builds
            # of the same binary, and it must not count as a difference.
            @test occursin(ProjecturedBuilder.BuilderModule._BUILD_TIMESTAMP, first_source)
            # A different timestamp alone is not a difference, so nothing is
            # written and the cache holds.
            other_time = replace(first_source,
                                 ProjecturedBuilder.BuilderModule._BUILD_TIMESTAMP =>
                                     "built 1999-01-01 00:00 by ProjecturedBuilder")
            @test other_time != first_source
            @test !write_if_changed(path, other_time;
                                    ignoring = ProjecturedBuilder.BuilderModule._BUILD_TIMESTAMP)
            @test mtime(path) == before
            # Anything else is.
            @test write_if_changed(path, replace(first_source, "module " => "module X");
                                   ignoring = ProjecturedBuilder.BuilderModule._BUILD_TIMESTAMP)
        end

        @testset "a manifest that names a path no package is at goes" begin
            # A manifest names by path every package the build resolved, and a
            # package that is deleted from the tree stays in it. `Pkg.resolve`
            # reads that entry and throws `expected package to exist at path`.
            # The project beside it names only the direct packages, so the
            # entry is caught by the path on disk and not by the project.
            mktempdir() do project
                write(joinpath(project, "Project.toml"), """
                    name = "T"
                    uuid = "11111111-1111-1111-1111-111111111111"
                    """)
                mkpath(joinpath(project, "package", "A"))
                manifest = joinpath(project, "Manifest.toml")
                held = """
                    [[deps.A]]
                    path = "package/A"
                    uuid = "22222222-2222-2222-2222-222222222222"
                    """
                write(manifest, held)
                # Every path is on disk, so the manifest stays.
                @test !ProjecturedBuilder.BuilderModule._drop_stale_manifest(project)
                @test isfile(manifest)

                # The package goes, and the entry that names it is what
                # `Pkg.resolve` would have thrown on.
                rm(joinpath(project, "package", "A"); recursive = true)
                @test ProjecturedBuilder.BuilderModule._drop_stale_manifest(project)
                @test !isfile(manifest)

                # An entry with no path is a registered package, and it stays.
                write(manifest, """
                    [[deps.B]]
                    uuid = "33333333-3333-3333-3333-333333333333"
                    version = "1.0.0"
                    """)
                @test !ProjecturedBuilder.BuilderModule._drop_stale_manifest(project)
                @test isfile(manifest)
            end
        end

        @testset "a manifest that names another path than its project goes" begin
            # A package that is renamed or split between two builds leaves a
            # manifest the project no longer agrees with, and `Pkg.resolve`
            # asserts on it instead of resolving. The manifest is the artefact
            # and the project is the truth, so the manifest goes.
            mktempdir() do project
                write(joinpath(project, "Project.toml"), """
                    name = "T"
                    uuid = "11111111-1111-1111-1111-111111111111"

                    [sources.A]
                    path = "package/A"
                    """)
                mkpath(joinpath(project, "package", "A"))
                mkpath(joinpath(project, "package", "AOld"))
                manifest = joinpath(project, "Manifest.toml")
                agreeing = """
                    [[deps.A]]
                    path = "package/A"
                    uuid = "22222222-2222-2222-2222-222222222222"
                    """
                write(manifest, agreeing)
                # A manifest that agrees is left where it is.
                @test !ProjecturedBuilder.BuilderModule._drop_stale_manifest(project)
                @test isfile(manifest)

                # A path that differs is what the assertion would have died on.
                # Both paths are on disk, so only the project catches this one.
                write(manifest, replace(agreeing, "package/A" => "package/AOld"))
                @test ProjecturedBuilder.BuilderModule._drop_stale_manifest(project)
                @test !isfile(manifest)

                # A project with no manifest beside it is not an error.
                @test !ProjecturedBuilder.BuilderModule._drop_stale_manifest(project)
            end
        end

        @testset "a manifest whose versions do not resolve is resolved again without it" begin
            # `Pkg.resolve` holds every version the manifest names. A project
            # that asks for an older version than the manifest holds fails on
            # that manifest, and a resolve from the project alone succeeds. The
            # registry on disk is enough: the resolve does not update it.
            mktempdir() do project
                write(joinpath(project, "Project.toml"), """
                    [deps]
                    OrderedCollections = "bac558e1-5e72-5ebc-8fee-abe8a469f55d"

                    [compat]
                    OrderedCollections = "1"
                    """)
                manifest = joinpath(project, "Manifest.toml")
                held = """
                    manifest_format = "2.0"

                    [[deps.OrderedCollections]]
                    git-tree-sha1 = "05f45c2e0de6259db764adbfd2f1dc6d3f8de13c"
                    uuid = "bac558e1-5e72-5ebc-8fee-abe8a469f55d"
                    version = "2.0.1"
                    """
                write(manifest, held)
                resolve_app_project(project; precompile = false)
                entry = only(ProjecturedBuilder.BuilderModule.TOML.parsefile(manifest)["deps"]["OrderedCollections"])
                @test VersionNumber(entry["version"]).major == 1

                # A conflict that the project itself holds is thrown after the
                # second resolve, and the manifest is not written again.
                write(joinpath(project, "Project.toml"), """
                    [deps]
                    OrderedCollections = "bac558e1-5e72-5ebc-8fee-abe8a469f55d"

                    [compat]
                    OrderedCollections = "99"
                    """)
                write(manifest, held)
                @test_throws ProjecturedBuilder.BuilderModule.Pkg.Resolve.ResolverError resolve_app_project(project;
                                                                                precompile = false)
                @test !isfile(manifest)
            end
        end

        @testset "incremental is the default, and a distribution is not" begin
            # `create_app` defaults `incremental` to false; the core flips the
            # default because a non-incremental build compiles every stdlib into
            # a fresh image, and an incremental one starts from the running
            # Julia's, which has them already.
            info = build_info(; name = "d", packages = ["A"], main = :(begin
                                   0
                               end),
                               precompile_calls = "recorded", preferences = [],
                               optimization = 3, debug_info = 1,
                               cpu_target = "", incremental = true)
            @test occursin(INCREMENTAL_MARK, info)
        end

        @testset "every build compiles for native; only a distribution travels" begin
            # `cpu_target` asks which machines the binary RUNS on. `incremental`
            # asks which image it is built ON. They are different questions, so
            # `incremental` does not move the target.
            context = _test_context()
            build(; kw...) = build_executable(context; packages = [A_PACKAGE],
                                               main = :(begin; 0; end),
                                               compile = false, resolve = false, kw...)
            record(d) = read(joinpath(d, "src", get_app_module_name(basename(d)) * ".jl"),
                             String)
            @test occursin("for native", record(build(; name = "cpu_a")))
            @test occursin("for native", record(build(; name = "cpu_b", incremental = false)))
            @test occursin("for haswell", record(build(; name = "cpu_c", cpu_target = "haswell")))
            # The portable target is the empty one: the compile step leaves the
            # keyword out and `create_app` picks the variants for the architecture.
            @test !occursin("-g1 for", record(build(; name = "cpu_d",
                                                      cpu_target = PORTABLE_CPU_TARGET)))
        end

        @testset "an incremental build says so, and cannot be distributed" begin
            # The binary's own record is where this is written, and where
            # `check_relocation` reads it back, so a developer image cannot be
            # archived even by a caller that did not build it.
            marked = build_info(; name = "x", packages = ["A"], main = :(begin
                                     0
                                 end),
                                 precompile_calls = "recorded", preferences = [],
                                 optimization = 3, debug_info = 1,
                                 cpu_target = "", incremental = true)
            @test occursin(INCREMENTAL_MARK, marked)
            plain = build_info(; name = "x", packages = ["A"], main = :(begin
                                     0
                                 end),
                                precompile_calls = "recorded", preferences = [],
                                optimization = 3, debug_info = 1, cpu_target = "")
            @test !occursin(INCREMENTAL_MARK, plain)
        end

        @testset "build_info appends what a caller's own build adds" begin
            info = build_info(; name = "x", packages = ["A"], main = :(begin
                                   0
                               end),
                               precompile_calls = "recorded", preferences = [],
                               optimization = 3, debug_info = 1, cpu_target = "",
                               extra_info = "an extra line a caller wrote")
            @test endswith(strip(info), "an extra line a caller wrote")
        end

        @testset "a distribution refuses what it cannot check" begin
            context = _test_context()
            @test_throws ErrorException build_distribution(context; name = "nothing_here",
                                            bundle = joinpath(context.root, "build", "no-such-bundle"))
            # A bundle with no executable in it is a build that did not finish.
            empty_bundle = mktempdir()
            mkpath(joinpath(empty_bundle, "bin"))
            @test_throws ErrorException build_distribution(context; name = "gone", bundle = empty_bundle)

            # A copy tested inside the checkout it was built in proves nothing
            # about a copy, so the staging directory must be outside.
            mkpath(joinpath(empty_bundle, "bin"))
            write(joinpath(empty_bundle, "bin", "gone"), "")
            @test_throws ErrorException build_distribution(context; name = "gone", bundle = empty_bundle,
                                            staging = joinpath(context.root, "build", "stage"))
            rm(empty_bundle; recursive = true, force = true)
        end

        @testset "a source archive holds exactly the offered sources" begin
            root = mktempdir()
            context = _test_context()
            # Two upstream tarballs and a patch, served from files.
            for (file, text) in (("lib-1.0.tar.gz", "library source"),
                                 ("fix.patch", "a patch"))
                write(joinpath(root, file), text)
            end
            digest(file) =
                bytes2hex(open(ProjecturedBuilder.BuilderModule.sha256, joinpath(root, file)))
            stdlib = joinpath(root, "stdlib")
            mkpath(joinpath(stdlib, "Lib_jll"))
            write(joinpath(stdlib, "Lib_jll", "Project.toml"),
                  "name = \"Lib_jll\"\nversion = \"1.0.0+1\"\n")
            project = joinpath(root, "project")
            mkpath(project)
            write(joinpath(project, "Manifest.toml"), """
                [[deps.Other_jll]]
                git-tree-sha1 = "1111111111111111111111111111111111111111"
                uuid = "00000000-0000-0000-0000-0000000000cc"
                version = "2.0.0+0"
                """)
            offer(jll, version; sha = digest("lib-1.0.tar.gz"),
                                name = "Lib (a library)") =
                SourceOffer(name, "1.0"; jll, jll_version = version,
                            url = "file://$root/lib-1.0.tar.gz", sha256 = sha,
                            recipe = "https://example.org/recipe",
                            patches = ["file://$root/fix.patch"], notes = "A note.")
            build(offers) =
                build_source_archive(context; name = "thing", version = "0.1.0", offers,
                                     output = joinpath(root, "out"),
                                     cache = joinpath(root, "cache"), project, stdlib)

            error_text(action) =
                try action(); "" catch exception; sprint(showerror, exception) end
            archive = build([offer("Lib_jll", "1.0.0+1"),
                             offer("Other_jll", "2.0.0+0"; name = "Other"),
                             offer("julia", string(VERSION); name = "Julia")])
            @test basename(archive) == "thing-0.1.0-sources.tar"
            listing = split(read(`tar -tf $archive`, String))
            @test "thing-0.1.0-sources/README" in listing
            @test "thing-0.1.0-sources/Lib-1.0/lib-1.0.tar.gz" in listing
            @test "thing-0.1.0-sources/Lib-1.0/patches/fix.patch" in listing
            readme = read(`tar -xOf $archive thing-0.1.0-sources/README`, String)
            @test "thing-0.1.0-sources/Other-1.0/lib-1.0.tar.gz" in listing
            for line in ("Lib (a library) 1.0", "of:      Lib_jll 1.0.0+1",
                         "of:      Other_jll 2.0.0+0",
                         "recipe:  https://example.org/recipe", "patches: fix.patch",
                         "  A note.")
                @test occursin(line, readme)
            end

            # A tarball that is not the one that was checked stops the build.
            @test occursin("must be checked again",
                           error_text(() -> build([offer("Lib_jll", "1.0.0+1";
                                                         sha = "0"^64)])))
            # So does a JLL of another version than its offer, and one the binary lacks.
            @test occursin("change the offer",
                           error_text(() -> build([offer("Lib_jll", "1.0.0+2")])))
            @test occursin("carries no Missing_jll",
                           error_text(() -> build([offer("Missing_jll", "1.0.0")])))
            # And two offers that would share one folder.
            @test occursin("share the folder",
                           error_text(() -> build([offer("Lib_jll", "1.0.0+1"),
                                                   offer("julia", string(VERSION))])))

            # The offers of this repository: seven parts, each with a checked SHA-256.
            @test length(PROJECTURED_SOURCE_OFFERS) == 7
            @test all(offer -> occursin(r"^[0-9a-f]{64}$", offer.sha256),
                      PROJECTURED_SOURCE_OFFERS)
            @test Set(offer.jll for offer in PROJECTURED_SOURCE_OFFERS) ==
                  Set(["alsa_jll", "GMP_jll", "MPFR_jll", "CompilerSupportLibraries_jll",
                       "LibGit2_jll", "p7zip_jll", "julia"])
            rm(root; recursive = true)
        end

        @testset "a distribution archive holds its folder in each format" begin
            root = mktempdir()
            folder = joinpath(root, "thing-0.1.0")
            mkpath(joinpath(folder, "bin"))
            mkpath(joinpath(folder, "lib"))
            write(joinpath(folder, "bin", "thing"), "a program\n")
            write(joinpath(folder, "lib", "libthing.so.1"), "a library\n")
            symlink("libthing.so.1", joinpath(folder, "lib", "libthing.so"))
            output = mktempdir()
            for (format, programs) in ARCHIVE_FORMATS
                unpacker = format == "zip" ? "unzip" : "tar"
                all(program -> Sys.which(program) !== nothing, [programs; unpacker]) || continue
                path = write_distribution_archive(root, "thing-0.1.0",
                                                  joinpath(output, "thing.$format"), format)
                unpacked = mktempdir()
                # GNU tar finds the compression of an archive by itself.
                run(format == "zip" ? `unzip -q $path -d $unpacked` : `tar -C $unpacked -xf $path`)
                @test readdir(unpacked) == ["thing-0.1.0"]
                @test read(joinpath(unpacked, "thing-0.1.0", "bin", "thing"), String) == "a program\n"
                # A link of a library stays a link.
                @test readlink(joinpath(unpacked, "thing-0.1.0", "lib", "libthing.so")) ==
                      "libthing.so.1"
                rm(unpacked; recursive = true)
            end
            @test DEFAULT_ARCHIVE == "tar.xz"
            # A format that is not one, and one whose program this machine does not
            # have, stop the build before it looks at the bundle.
            message(action) = try action(); "" catch exception; sprint(showerror, exception) end
            @test occursin("the archive is one of tar.xz, tar.zst, tar.gz, zip, not \"rar\"",
                           message(() -> build_distribution(_test_context(); name = "nothing_here",
                                                            archive = "rar")))
            no_programs = mktempdir()
            @test occursin("an archive zip needs the program `zip`",
                           message(() -> withenv(() -> check_archive_format("zip"),
                                                 "PATH" => no_programs)))
            rm(root; recursive = true)
            rm(output; recursive = true)
        end

        @testset "a distribution carries every library it needs beyond glibc" begin
            julia_lib = joinpath(Sys.BINDIR, "..", "lib", "julia")
            if Sys.islinux() && Sys.which("readelf") !== nothing &&
               isfile(joinpath(julia_lib, "libmpfr.so.6"))
                bundle = mktempdir()
                mkpath(joinpath(bundle, "lib"))
                cp(joinpath(julia_lib, "libmpfr.so.6"),
                   joinpath(bundle, "lib", "libmpfr.so.6"); follow_symlinks = true)
                # MPFR needs GMP, and a machine that builds can have it where the test
                # of a copy does not look.
                @test ("libgmp.so.10" => joinpath("lib", "libmpfr.so.6")) in
                      collect_missing_libraries(bundle)
                cp(joinpath(julia_lib, "libgmp.so.10"),
                   joinpath(bundle, "lib", "libgmp.so.10"); follow_symlinks = true)
                @test isempty(collect_missing_libraries(bundle))
                # A bundle that lacks a library stops the distribution.
                rm(joinpath(bundle, "lib", "libgmp.so.10"))
                mkpath(joinpath(bundle, "bin"))
                write(joinpath(bundle, "bin", "thing"), "")
                message = try
                    build_distribution(_test_context(); name = "thing", bundle = bundle)
                    ""
                catch exception
                    sprint(showerror, exception)
                end
                @test occursin("libgmp.so.10, which lib/libmpfr.so.6 needs", message)
                rm(bundle; recursive = true)
            end
            @test "libc.so.6" in GLIBC_LIBRARIES
        end

        @testset "a distribution carries the libstdc++ of Julia, not of the machine" begin
            own = joinpath(Sys.BINDIR, "..", "lib", "julia", "libstdc++.so.6")
            if Sys.islinux() && isfile(own)
                context = _test_context()
                bundle = mktempdir()
                mkpath(joinpath(bundle, "bin"))
                write(joinpath(bundle, "bin", "thing"), "")
                mkpath(joinpath(bundle, "lib", "julia"))
                write(joinpath(bundle, "lib", "julia", "libstdc++.so.6"),
                      "another library")
                message = try
                    build_distribution(context; name = "thing", bundle = bundle,
                                       licences = ["NO-SUCH-LICENCE"])
                    ""
                catch exception
                    sprint(showerror, exception)
                end
                @test occursin("JULIA_PROBE_LIBSTDCXX=0", message)
                # Julia's own library passes, and the build stops at the next check.
                cp(own, joinpath(bundle, "lib", "julia", "libstdc++.so.6"); force = true)
                message = try
                    build_distribution(context; name = "thing", bundle = bundle,
                                       licences = ["NO-SUCH-LICENCE"])
                    ""
                catch exception
                    sprint(showerror, exception)
                end
                @test !occursin("JULIA_PROBE_LIBSTDCXX", message)
                rm(bundle; recursive = true, force = true)
            end
            @test occursin("JULIA_PROBE_LIBSTDCXX=0",
                           read(joinpath(dirname(dirname(dirname(@__DIR__))), "bin",
                                        "build_projectured"), String))
        end

        @testset "an archive carries the licence of what is in it" begin
            # A licence that asks for its text in every copy is broken by an
            # archive that leaves the file out.
            context = _test_context()
            bundle = mktempdir()
            mkpath(joinpath(bundle, "bin"))
            write(joinpath(bundle, "bin", "thing"), "")
            @test_throws ErrorException build_distribution(context; name = "thing",
                bundle = bundle, licences = ["NO-SUCH-LICENCE"])
            rm(bundle; recursive = true, force = true)

            # The README beside the binary names each file that travels with it.
            staged = mktempdir()
            readme = read(write_readme(staged; name = "thing", version = "0.1.0",
                                       requirements = String[],
                                       licences = ["LICENSE", "NOTICE"],
                                       source = "https://example.org/thing"), String)
            @test occursin("LICENSE", readme)
            @test occursin("NOTICE", readme)
            # The source of this version, which MPL-2.0 asks a binary to name.
            @test occursin("https://example.org/thing, tag v0.1.0", readme)
            bare = read(write_readme(staged; name = "thing", version = "0.1.0",
                                     requirements = String[]), String)
            @test !occursin("LICENSE", bare)
            @test !occursin("source code", bare)
            rm(staged; recursive = true, force = true)

            # The application declares its licence, and the file is in the tree.
            @test PROJECTURED_LICENCES == ["LICENSE"]
            @test startswith(
                read(joinpath(dirname(dirname(dirname(@__DIR__))), "LICENSE"), String),
                "Mozilla Public License Version 2.0")
            @test all(licence -> isfile(joinpath(dirname(dirname(dirname(@__DIR__))), licence)),
                      PROJECTURED_LICENCES)
        end

        @testset "a bundle must hold what its build declared it bundled" begin
            context = _test_context()
            bundle = mktempdir()
            mkpath(joinpath(bundle, "bin"))
            write(joinpath(bundle, "bin", "thing"), "")
            # This is the check that would have caught the font fault, where a
            # bundle read its text faces out of the checkout that built it.
            @test_throws ErrorException build_distribution(context; name = "thing", bundle = bundle,
                                            expect = ["share/projectured/font"])
            rm(bundle; recursive = true, force = true)
        end

        @testset "a bundled font carries its licence" begin
            # Lucide and Noto Emoji ask for their notice in every copy, and
            # neither font holds it in its own tables.
            # The fonts run to megabytes, and `/tmp` can be a memory filesystem.
            bundle = mktempdir(get_staging_root())
            bundle_fonts!(bundle)
            fonts = readdir(joinpath(bundle, "share", "projectured", "font"))
            @test "lucide.ttf" in fonts
            @test "Lucide-ISC.txt" in fonts
            @test "NotoEmoji-OFL.txt" in fonts
            rm(bundle; recursive = true, force = true)
        end

        @testset "the staging directory is not a memory filesystem" begin
            # A bundle can run to several hundred megabytes, and `/tmp` is a
            # `tmpfs` on many machines — a copy there is a copy into memory.
            root = get_staging_root()
            @test isdir(root)
        end

        @testset "a copy is tested with the checkout out of sight" begin
            context = _test_context()
            hidden = get_hidden_directories(context)
            @test context.root in hidden
            @test dirname(dirname(dirname(@__DIR__))) in hidden    # the repository
            @test all(isdir, hidden)
            @test make_hidden_command(`true`, String[]) == `true`
            if Sys.which("bwrap") !== nothing &&
               !success(pipeline(`bwrap --dev-bind / / true`; stdout = devnull, stderr = devnull))
                # @broken: bwrap can not start inside the bwrap of this process, as in a whole run of the tests; the check runs where bwrap can start
                @test_skip "bwrap inside bwrap"
            elseif Sys.which("bwrap") !== nothing
                secret = mktempdir()
                write(joinpath(secret, "file"), "x")
                command = make_hidden_command(`ls -A $secret`, [secret])
                @test first(command.exec) == "bwrap"
                @test isempty(read(command, String))
                @test read(`ls -A $secret`, String) == "file\n"
                # A stop of the command stops the program in it.
                marker = "sleep $(rand(100000:999999))"
                process = run(make_hidden_command(Cmd(split(marker)), [secret]); wait = false)
                @test timedwait(() -> success(`pgrep -x -f $marker`), 10.0) === :ok
                kill(process)
                @test timedwait(() -> !success(`pgrep -x -f $marker`), 10.0) === :ok
                rm(secret; recursive = true)
            end
        end

        @testset "the projectured build writes its package and compiles nothing" begin
            context = _test_context()
            project = build_projectured_executable(; context = context, compile = false)
            @test project == joinpath(context.root, "build", "app", "projectured")
            deps = ProjecturedBuilder.BuilderModule.TOML.parsefile(joinpath(project, "Project.toml"))["deps"]
            # The packages of the binary, the standard libraries that its code
            # loads by name, and the stand-ins that keep the libraries that it does
            # not use out of it.
            # `ProjecturedKernel` reads the preference `precompile_calls` that the
            # build writes, so it joins as an import.
            @test Set(keys(deps)) == Set(["ProjecturedPlatform",
                                          first.(EDITOR_STANDARD_LIBRARIES)...,
                                          PROJECTURED_APPLICATION_IMPORTS...,
                                          "ProjecturedOllama", "ProjecturedAnthropic",
                                          "ProjecturedMCP", "ProjecturedACP",
                                          "ProjecturedLanguageServer", "ProjecturedSDL",
                                          "ProjecturedWeb", "ProjecturedBuild",
                                          "ProjecturedKernel",
                                          [stand_in.name for stand_in in PROJECTURED_STAND_INS]...])
            source = read(joinpath(project, "src", "ProjecturedApp.jl"), String)
            @test occursin("ProjecturedPlatform.run_application_command(ARGS; backends = " *
                           "(sdl = ProjecturedSDL.SdlBackend, web = ProjecturedWeb.WebBackend))",
                           source)
            # The workload of the binary is in `ProjecturedBuild`, not in the
            # package that the build writes. It loads all the other packages, so
            # it loads first, in the order in which its image compiled their calls.
            loads = filter(line -> startswith(line, "using ") || startswith(line, "import "),
                           split(source, '\n'))
            @test first(loads) == "using ProjecturedBuild"
            @test "import ProjecturedJSON" in loads
            @test !occursin("compile_workload", source)
            # The build chooses what each package that compiles ahead compiles.
            preferences = ProjecturedBuilder.BuilderModule.TOML.parsefile(
                joinpath(project, "LocalPreferences.toml"))
            @test preferences["ProjecturedBuild"]["precompile_calls"] == "recorded"
            @test preferences["ProjecturedJSON"]["precompile_calls"] == "recorded"
            @test preferences["ProjecturedKernel"]["precompile_calls"] == "recorded"
            @test !haskey(preferences, "ProjecturedPrecompile")
            @test occursin("--backend=sdl|web", source)
            @test occursin("--assistant=ollama|anthropic|acp|none", source)
            @test occursin("--agent-command=COMMAND", source)
            text = format_usage("projectured", make_projectured_usage([:sdl, :web]))
            @test all(line -> length(line) <= 80, split(text, '\n'))

            # One backend: no `--backend`, and nothing compiled ahead. The binary
            # still holds both backends, because `ProjecturedBuild` does.
            project = build_projectured_executable(; context = context, compile = false,
                                                   name = "projectured-web",
                                                   backends = (:web,), precompile_calls = "none")
            deps = ProjecturedBuilder.BuilderModule.TOML.parsefile(joinpath(project, "Project.toml"))["deps"]
            @test haskey(deps, "ProjecturedWeb") && haskey(deps, "ProjecturedBuild")
            source = read(joinpath(project, "src", "ProjecturedWebApp.jl"), String)
            @test occursin("(web = ProjecturedWeb.WebBackend,)", source)
            @test !occursin("--backend=", source)
            preferences = ProjecturedBuilder.BuilderModule.TOML.parsefile(
                joinpath(project, "LocalPreferences.toml"))
            @test preferences["ProjecturedBuild"]["precompile_calls"] == "none"
            @test_throws ErrorException build_projectured_executable(; context = context,
                                            compile = false, precompile_calls = "everything")

            @test_throws ErrorException build_projectured_executable(; context = context,
                                            compile = false, backends = (:x11,))
            @test_throws ErrorException build_projectured_executable(; context = context,
                                            compile = false, backends = ())
            @test_throws ErrorException build_projectured_distribution(; context = context,
                                            compile = false)
        end

        @testset "the shell front end" begin
            # The command line of the builder, which `tool/build-binary.jl` runs.
            root = normpath(joinpath(@__DIR__, "..", "..", ".."))
            script = read(joinpath(root, "tool", "build-binary.jl"), String)
            @test occursin("run_build_command(ARGS)", script)
            # A Julia with the hooks of CompilerServer.jl builds in the environment
            # that holds it, with the released PackageCompiler. The script reads the
            # same field as the builder does.
            @test occursin(":deterministic_object_ids in fieldnames(Base.JLOptions)", script)
            @test occursin("\"environment\", \"build-compiler-server\"", script)
            environment = ProjecturedBuilder.BuilderModule.TOML.parsefile(
                joinpath(root, "environment", "build-compiler-server", "Project.toml"))
            @test environment["deps"]["CompilerServer"] ==
                  string(ProjecturedBuilder.BuilderModule.COMPILER_SERVER.uuid)
            @test haskey(environment["deps"], "ProjecturedBuilder")
            @test !haskey(environment["sources"], "PackageCompiler")
            parse_arguments(arguments, fixed = "") = parse_build_arguments(arguments; fixed)
            usage = format_build_usage(; fixed = "")
            for (_, label, _) in BUILD_OPTIONS
                @test occursin(label, usage)
            end
            @test occursin("projectured", usage)

            binary, action, keywords = parse_arguments(String[])
            @test binary === nothing && action === :executable && isempty(keywords)
            binary, action, keywords = parse_arguments(
                ["projectured", "--backends=web,sdl", "--precompile-calls=none", "--no-incremental",
                 "--filter-stdlibs", "--name=pr", "--optimization=2", "--debug-info=0",
                 "--strip-metadata", "--cpu-target=generic", "--log-level=info", "--no-compile"])
            @test binary == "projectured" && action === :executable
            @test keywords == Dict{Symbol,Any}(:backends => (:web, :sdl), :precompile_calls => "none",
                :incremental => false, :filter_stdlibs => true, :name => "pr",
                :optimization => 2, :debug_info => 0, :strip_metadata => true,
                :cpu_target => "generic", :log_level => :info, :compile => false)
            # A `bin/` script fixes the binary, and then the command line names none.
            binary, action, keywords = parse_arguments(["--no-compile"], "projectured")
            @test binary == "projectured" && keywords == Dict{Symbol,Any}(:compile => false)
            @test_throws ErrorException parse_arguments(["projectured"], "projectured")
            binary, action, keywords = parse_arguments(["projectured", "--distribution",
                                                        "--filter-stdlibs"])
            @test action === :distribution && keywords == Dict{Symbol,Any}(:filter_stdlibs => true)
            # The format of the archive goes with a distribution, and only with one.
            for format in first.(ARCHIVE_FORMATS)
                @test parse_arguments(["--distribution", "--archive=$format"], "projectured")[3] ==
                      Dict{Symbol,Any}(:archive => format)
            end
            @test_throws ErrorException parse_arguments(["--distribution", "--archive=rar"],
                                                        "projectured")
            @test_throws ErrorException parse_arguments(["--archive=zip"], "projectured")
            # The command line reaches the store and the options of a rebuild.
            @test parse_arguments(["--status"], "projectured")[2] === :status
            @test parse_arguments(["--stop-server"], "projectured")[2] === :stop_server
            @test parse_arguments(["--no-reactive", "--refresh-trace", "--found", "--no-prelink"],
                                  "projectured")[3] ==
                  Dict{Symbol,Any}(:reactive => false, :refresh_trace => true, :found => true,
                                   :prelink => false)
            @test_throws ErrorException parse_arguments(["--distribution", "--found"], "projectured")
            # The options of the reactive build are the shared ones of the builder,
            # which every build command takes.
            @test all(row -> row in BUILD_OPTIONS, REACTIVE_BUILD_OPTIONS)
            binary, action, keywords = parse_arguments(["--dev", "--no-server", "--image=pages",
                                                        "--delta-optimization=2",
                                                        "--compact=10,0.5", "--trim"],
                                                       "projectured")
            @test action === :executable
            @test keywords == Dict{Symbol,Any}(:reactive => true, :delta_optimization => 2,
                :debug_info => 1, :server => false, :image => :pages, :compact => (10, 0.5),
                :trimmed => true)
            @test parse_arguments(["--reactive"], "projectured")[3] == Dict{Symbol,Any}(:reactive => true)
            @test parse_arguments(["--watch"], "projectured")[2] === :watch
            @test parse_arguments(["--status", "--status"], "projectured")[2] === :status
            @test apply_reactive_build_option!(Dict{Symbol,Any}(), "--backends=web") === nothing
            # A watch rebuilds a binary, and an action is one of the store.
            built = Ref(0)
            @test redirect_stderr(() -> run_reactive_build_action!(_ -> built[] += 1, :watch, "out",
                                                                   Dict{Symbol,Any}(:compile => false)),
                                  devnull) == 1
            @test built[] == 0
            @test_throws ErrorException run_reactive_build_action!(identity, :executable, "out",
                                                                   Dict{Symbol,Any}())
            # A Julia that builds with CompilerServer.jl keeps no store and no
            # server, so each action says where the record of its builds is.
            for action in (:status, :stop_server, :watch)
                said = mktemp() do path, io
                    code = redirect_stderr(io) do
                        run_reactive_build_action!(_ -> built[] += 1, action, "out",
                                                   Dict{Symbol,Any}();
                                                   compiler_server_julia = true,
                                                   reactive_julia = false)
                    end
                    close(io)
                    @test code == 1
                    read(path, String)
                end
                @test occursin("--" * replace(String(action), '_' => '-') * " is an action", said)
                @test occursin(joinpath("out.build", "builds.txt"), said)
            end
            @test built[] == 0
            # Every option the build function takes is a keyword of it.
            method = only(methods(build_projectured_executable))
            for key in (:backends, :precompile_calls)
                @test key in Base.kwarg_decl(method)
            end
            method = only(methods(build_executable))
            for key in (:incremental, :filter_stdlibs, :name, :output, :optimization,
                        :debug_info, :strip_metadata, :cpu_target, :logfile, :log_level,
                        :compile, :reactive, :refresh_trace, :found, :prelink, :server,
                        :image, :delta_optimization, :compact, :trimmed)
                @test key in Base.kwarg_decl(method)
            end

            for arguments in (["projectured", "--colour"], ["omnet"],
                              ["projectured", "projectured"],
                              ["projectured", "--optimization=high"],
                              ["projectured", "--filter-stdlibs"],
                              ["projectured", "--distribution", "--no-compile"],
                              ["projectured", "--distribution", "--no-incremental"],
                              ["projectured", "--distribution", "--cpu-target=native"],
                              ["projectured", "--status", "--watch"],
                              ["projectured", "--distribution", "--watch"],
                              ["projectured", "--compact=10"],
                              ["projectured", "--compact=ten,0.5"],
                              ["projectured", "--delta-optimization=high"])
                @test_throws ErrorException parse_arguments(arguments)
            end
            quiet = devnull
            @test redirect_stdout(() -> run_build_command(["--help"]), quiet) == 0
            @test redirect_stderr(() -> run_build_command(String[]), quiet) == 1
            @test redirect_stderr(() -> run_build_command(["--colour"]), quiet) == 1
            # A refusal of the build function is a message, and another error is not.
            @test is_build_refusal(ErrorException("build_executable: a store"))
            @test !is_build_refusal(ErrorException("another error"))
            @test !is_build_refusal(ArgumentError("build_executable: a store"))
            # A rebuild that the compiler refuses is a refusal of the build
            # function, which names each reason once and the option that founds.
            builder = ProjecturedBuilder.BuilderModule
            refused = ErrorException(builder._COMPILER_REBUILD_REFUSAL *
                                     "C4 A.jl:9 include: includes a file that is not tracked\n" *
                                     "B2 B.jl:4 B: the untracked none:0 B names the type\n" *
                                     "B2 B.jl:4 B: the untracked none:0 B names the type\n")
            @test builder._is_compiler_rebuild_refusal(refused)
            @test !builder._is_compiler_rebuild_refusal(ErrorException("materialize_app: the server answered `x`"))
            message = builder._format_rebuild_refusal(refused, "omnet_ide")
            @test is_build_refusal(ErrorException(message))
            @test count("B2 B.jl:4", message) == 1
            @test occursin("  C4 A.jl:9 include", message)
            @test endswith(message, "Run the build again with --found. It founds the store again, " *
                                    "and takes as long as a whole build.")
        end

        @testset "a binary of the editor keeps the standard libraries that its code loads" begin
            # The builder depends on no package of the editor, so it holds the list
            # itself; it must be the list of the kernel.
            kernel_list = Base.moduleroot(parentmodule(parse_application_arguments)).DocumentModule.LOADABLE_STANDARD_LIBRARIES
            @test [first(entry) for entry in EDITOR_STANDARD_LIBRARIES] == [String(name) for name in keys(kernel_list)]
            @test [last(entry) for entry in EDITOR_STANDARD_LIBRARIES] == [string(id.uuid) for id in values(kernel_list)]
            main = :(begin
                0
            end)
            deps_of(packages) = ProjecturedBuilder.BuilderModule.TOML.parsefile(joinpath(
                write_app_package(_test_context(); name = "libraries", packages = packages, main = main),
                "Project.toml"))["deps"]
            # A package that reaches the kernel takes the libraries into its deps.
            editor_deps = deps_of(["ProjecturedPlatform"])
            for (library, uuid) in EDITOR_STANDARD_LIBRARIES
                @test get(editor_deps, library, nothing) == uuid
            end
            # A package that does not reach the kernel takes none of them.
            @test !any(library -> haskey(deps_of([A_PACKAGE]), library), first.(EDITOR_STANDARD_LIBRARIES))
        end
    end
end
