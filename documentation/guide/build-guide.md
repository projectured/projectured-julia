# Build a binary

> **Kind:** procedure · **For:** developer · **Status:** current · **Stands on:** [package-rules.md](../rule/package-rules.md)

A build makes a native binary of this repository: a directory that holds an
executable, a system image, the shared libraries and the files that the program
reads while it runs. A person who gets that directory needs no Julia and no
checkout.

This guide says how to start a build, what the options do, how a distribution is
tested, and how to add a binary of your own. For the other compiler, `juliac
--trim`, read [static-compilation-guide.md](static-compilation-guide.md). That
one is an experiment; the builder here is the path that ships.

## Warnings

- **A build uses much memory.** A plain build went past 20 GB. Run one build at
  a time, and run no large model beside it.
- **A build that compiles the whole program takes minutes.** About 8 minutes
  for a build on top of the image of this Julia, and about 25 minutes for a
  distribution. With the Julia for the compiler server, a later build of the
  same output compiles only the edit; see [The Julia for builds](#the-julia-for-builds).

## Run the application without a build

```bash
bin/projectured                       # the window, from this checkout
bin/projectured a.json --root=.
bin/projectured --help
```

`bin/projectured` runs the same program that a build compiles: the build
function writes the package of the binary, and asked to compile nothing it
stops there. The script then starts `julia_main` of that package. A change is
tried in the time that Julia needs to compile it, and not in the minutes that a
build costs.

The script loads the packages as Julia does. A change of a package makes Julia
compile that package and every package above it again, which takes minutes for
a change of the platform.

The first start after an install or an update installs and compiles the
packages of the program, which takes some minutes. When that preparation runs
longer than ten seconds, the script says why the wait comes and shows each
package as it installs and compiles. A normal start spends about five seconds
there and prints nothing, and a failure shows its output. A launcher of another
program that the builder writes does the same, with `run_with_slow_output` of
[LauncherOutput.jl](../../source/tool/builder/LauncherOutput.jl).

## The Julia for builds

A standard Julia 1.13 or 1.14 builds a binary: each build compiles the whole
program with PackageCompiler. The recommended Julia on Linux is the Julia for
the compiler server, because a build after an edit then compiles only the edit.
Build it once:

```bash
git clone -b compiler-server-1.14 https://github.com/levy/julia julia-compiler-server-1.14
cd julia-compiler-server-1.14
make -j8
juliaup link compiler-server $PWD/usr/bin/julia
juliaup default compiler-server
```

- **The build of that Julia needs** a C and a C++ compiler and the other build
  tools of Julia.
- **Do not move or rename the folder** after the build. The built Julia then does
  not find its own files.
- **`juliaup override set compiler-server`** inside a checkout selects that
  Julia for the checkout only.
- **It is tested on Linux x86-64 only.**

## Start a build

```bash
bin/build_projectured --help
bin/build_projectured
```

The bundle goes to `build/projectured/`, and the executable is
`build/projectured/bin/projectured`. The script is `tool/build-binary.jl` under
a name of its own; that front end calls `run_build_command`, which reads the
command line and calls a build function, and every decision about a build is in
the function.

Without the script:

```bash
julia --project=environment/build tool/build-binary.jl --help
julia --project=environment/build tool/build-binary.jl projectured
```

With a Julia that has the hooks of CompilerServer.jl, the front end builds in
`environment/build-compiler-server`, whichever project the command line names;
see [Build with CompilerServer.jl](#build-with-compilerserverjl). Each other
Julia builds in `environment/build`.

The options of the front end:

| Option | What it does |
| --- | --- |
| `--distribution` | build for other machines, test the copy, and write an archive |
| `--backends=<list>` | the backends in the binary (default: `sdl,web`). The first one is its default |
| `--precompile-calls=<value>` | what each package compiles ahead: `recorded` (default), `live` or `none` |
| `--no-incremental` | compile a fresh system image, not one on top of the image of this Julia |
| `--filter-stdlibs` | hold only the standard libraries that the program uses. Needs `--no-incremental` |
| `--name=<name>` | the name of the executable and of its directory under `build/` |
| `--output=<dir>` | where the bundle goes |
| `--optimization=N`, `--debug-info=N`, `--strip-metadata` | how the image is compiled |
| `--cpu-target=<target>` | the processors the binary runs on (default: this machine) |
| `--log=<file>` | write the output of the compiler to a file |
| `--log-level=<level>` | the level the binary logs from |
| `--no-compile` | write the package of the binary under `build/app/`, and compile nothing |
| `--found` | with CompilerServer.jl: make the first build again now |
| `--no-compiler-server` | compile the whole program with PackageCompiler, also with a Julia that has the hooks |

A build with CompilerServer.jl takes a part of these options; see
[its table](#build-with-compilerserverjl).

`--no-compile` is the fast way to see what a build would make. It writes the
package in a second and compiles nothing.

The same builds start from a Julia session:

```julia
using ProjecturedBuilder                      # julia --project=environment/build
build_projectured_executable()
build_projectured_executable(; compile = false, backends = (:sdl,))
build_projectured_distribution()
```

## Build with CompilerServer.jl

With a Julia that has the hooks of
[CompilerServer.jl](https://github.com/projectured/CompilerServer.jl), a build
after an edit writes a small file of changes beside the image. The commands are
the same as for each build:

```bash
bin/build_projectured                 # the first build: loads the sources, writes the image
# edit a file of a package of the binary
bin/build_projectured                 # a later build: a file of changes
```

The first build of an output loads the sources and writes the image,
`build/projectured/lib/julia/sys.so`. Each later build of the output starts a
process from that image, applies the sources of now, and writes a file of
changes into the folder `sys.so.changes` beside the image. The program loads
that file at its start. When a file can not carry the edit, the build writes
the whole image. No edit stops a build.

The Julia that runs the build chooses the way. A Julia with the hooks has the
field `deterministic_object_ids` in `Base.JLOptions`, and
`has_compiler_server_julia()` reads it.

- **A Julia with the hooks** builds through `CompilerServer.executable_build`,
  in `environment/build-compiler-server`. That environment holds
  CompilerServer.jl and PackageCompiler. `tool/build-binary.jl`
  chooses the environment by the Julia that runs it, whichever project the
  command line names.
- **Each other Julia** builds in `environment/build`, which holds PackageCompiler
  from the registry. Each build compiles the whole program with PackageCompiler
  (`create_app`). The build says in one line that it compiles the whole
  program, and that
  [CompilerServer.jl](https://github.com/projectured/CompilerServer.jl) says
  more.
- **`--no-compiler-server`** compiles the whole program with each Julia and says
  nothing. The state of the compiler server beside the output goes with the
  old output.
- **A build of a fresh image, of several processor targets or of an image
  with no metadata** compiles the whole program with PackageCompiler and prints
  that. A later build applies an edit to the image, so the image of a build
  with CompilerServer.jl starts from the image of the running Julia, holds code
  for one processor target, and keeps its metadata. The options are
  `--no-incremental`, `--distribution`, a `--cpu-target` of several processors
  and `--strip-metadata`.
- **The state is beside the bundle,** in `build/projectured.build/`: the machine
  code of each function, the image that a later build starts from, and
  `builds.txt`, the record of the builds. Do not delete it: without it, the
  next build is a first build.
- **A changed input gives the first build again, by itself.** The inputs are
  the manifest and the preferences of the package of the binary, the options
  of the build, the Julia, and CompilerServer.jl. So a change of
  `--optimization` or of `--precompile-calls`, or an update of Julia, needs
  nothing from you. `--found` makes the first build now.
- **A build of another way writes another image,** so it removes
  `build/projectured.build/`, and a build with CompilerServer.jl over the
  bundle of another way is a first build.
- **The program loads its image from a file.** On Linux each build links the
  launcher of the builder as `bin/projectured`, and `lib/julia/sys.so` stays in
  the bundle. On another system the build uses the launcher of PackageCompiler.
- **A newer CompilerServer.jl** comes from
  `julia --project=environment/build-compiler-server -e 'using Pkg; Pkg.update("CompilerServer")'`.

What each option does:

| Option | What it does |
| --- | --- |
| no option | build with CompilerServer.jl, with a Julia that has the hooks |
| `--optimization=N`, `--debug-info=N` | the levels of the image; with CompilerServer.jl a change gives the first build again |
| `--cpu-target=<target>` | one target: build with CompilerServer.jl. Several targets: compile the whole program with PackageCompiler |
| `--found` | make the first build again now |
| `--no-compiler-server` | compile the whole program with PackageCompiler |
| `--backends`, `--precompile-calls`, `--name`, `--output`, `--log`, `--log-level`, `--no-compile` | as in each build |
| `--no-incremental`, `--filter-stdlibs`, `--strip-metadata`, `--distribution`, `--archive` | compile the whole program with PackageCompiler: a later build can not apply an edit to such an image |

The list `package/ProjecturedBuilder/precompile/rebuild.txt` holds the calls
that the build process compiles in a build after an edit, so such a build
compiles none of them. `tool/record-rebuild-calls.jl` records it from a traced
build after an edit with the compiler server.

## The record of the builds

The file `builds.txt` in the state of the output, `build/projectured.build/`,
holds one line for each build, with the way and the reason of the build. A
build with CompilerServer.jl writes it. A build that compiles the whole program
with PackageCompiler writes none, because it removes the state.

## What a build makes

1. **A package for the binary**, under `build/app/<name>/`. It names the
   packages that go in, and its module holds the body of `julia_main`, the
   `--help` text and the build record. Its `LocalPreferences.toml` says what
   each package compiles ahead. A build that would write
   the same package again leaves it alone, so the compiler cache holds.
2. **The bundle**, under `build/<name>/`: `bin/`, `lib/`, `libexec/` and
   `share/`. PackageCompiler or CompilerServer.jl writes it, and the build adds
   the files that the program reads while it runs. On Linux, `bin/<name>` is the
   launcher of the builder, and the image stays in the bundle, as
   `lib/julia/sys.so`. A build with CompilerServer.jl keeps its state beside
   the bundle, in `build/<name>.build/`.

Every binary answers four flags that the builder writes itself: `--help`,
`--version`, `--build-info` and `--log-level=<level>`. `--build-info` prints
what went into the build.

## What a binary reads from its bundle

A package reads a file through a path that it computes from its own source
directory. That path is right in a checkout and wrong in a bundle, because the
checkout is not on the machine that gets the bundle. So the binary looks in
`share/projectured/` beside its `bin/` first, and a Julia session, which has no
such directory, reads the checkout as before.

| What | In the bundle | Who reads it |
| --- | --- | --- |
| the text faces | `share/projectured/font` | every backend, to measure and draw text |
| the web client | `share/projectured/web` | the web backend, for the browser |
| the guides | `share/projectured/documentation` | the assistant, to answer about the editor |

The assistant also writes: it keeps the vectors of its search index in
`$XDG_CACHE_HOME/projectured/meaning`, or in `~/.cache/projectured/meaning`. A
Julia session keeps them in `build/meaning/`.

**A new file that the program reads at run time needs two changes**: name it in
the `assets` of the build function, and make the reader look in the bundle
first. Miss one, and the binary works on the machine that built it and nowhere
else.

## Build a distribution

```bash
bin/build_projectured --distribution
```

A distribution is a fresh image for several processor families, so it runs on a
machine that did not build it. The build copies the bundle out of the checkout
and tests the copy before it writes the archive:

1. **The start test.** The copy answers `--build-info` with an empty depot.
2. **The program test.** The copy opens its web server and its MCP server, and
   it must serve the web client, a font, and the list of guides.

Both tests run under `bwrap`, which makes the checkout and the depot look empty
to the copy. **Install `bubblewrap`** (`bwrap`), or a distribution build stops.
The program test also needs `curl`, and the ports 8080 and 9876 free.

The archive lands beside the bundle, as
`build/<name>-<version>-linux-x86_64.tar.xz`, with a `README` that says what the
target machine still needs. `--archive=tar.zst`, `--archive=tar.gz` or
`--archive=zip` writes another format.

## Release the packages

The packages reach a Julia programmer through a registry, not as a binary.
[release-guide.md](release-guide.md) says how to make a release of them.

## The agent claude-code-acp

`claude-code-acp`, the agent of the Agent Client Protocol that runs Claude Code,
is built in its own repository,
[ClaudeCodeACP.jl](https://github.com/projectured/ClaudeCodeACP.jl). Its README
says how. ProjecturEd needs no binary of it, because it runs the same agent in
its own process.

## Add a binary

A binary is a function. `source/tool/builder/ProjecturedProgram.jl` holds the
ones of this repository; write the new one beside them, give the front end a row
in its `BUILD_BINARIES` table, and add the two scripts in `bin/`: one that runs
the program from the checkout, and one that builds it.

The function calls `build_executable(context; …)` with:

- `packages` — the packages the binary holds, as names. The build finds each one
  and writes it into the package of the binary. Nothing here loads them.
- `main` — an expression whose value is the exit code, the body of `julia_main`.
- `precompile_calls` — what each package of the binary compiles ahead, as the
  preference of that name says: `"recorded"`, `"live"` or `"none"`. The workload
  of a binary is in its own package, such as `ProjecturedBuild`.
- `usage` — a [`Usage`](../../source/tool/builder/Usage.jl): what the binary does,
  and the options it takes. **The options of the program live here**, and a test
  compares them with what the program parses.
- `fonts` and `assets` — what the bundle carries beside the code.

The generic half of the builder names no program and no repository: a
`BuildContext` says which repository a build writes into and where it finds a
package. That is what lets another repository use the same builder.

## Where the pieces are

| Path | What |
| --- | --- |
| [source/tool/builder/](../../source/tool/builder/) | the builder, `BuilderModule`: context, preferences, usage, app package, executable, launcher, build with CompilerServer.jl, distribution, release copy, and the command line (`BuildCommand.jl`) |
| [source/tool/builder/ProjecturedProgram.jl](../../source/tool/builder/ProjecturedProgram.jl) | the binaries of this repository, and what its release copy holds |
| [tool/build-binary.jl](../../tool/build-binary.jl) | the shell front end |
| [bin/](../../bin/) | one script to run a program, one to build it |
| [package/ProjecturedBuilder/](../../package/ProjecturedBuilder/) | the package that holds them |
| [environment/build/](../../environment/build/) | the environment of a build with each Julia that has no hooks: the builder and PackageCompiler from the registry |
| [environment/build-compiler-server/](../../environment/build-compiler-server/) | the environment of a build with CompilerServer.jl: the builder, CompilerServer.jl and PackageCompiler |
| [test/tool/builder/BuilderTest.jl](../../test/tool/builder/BuilderTest.jl) | `test_build_executable()`: what a build writes, and which inputs stop it |
| [test/tool/builder/PackageReleaseTest.jl](../../test/tool/builder/PackageReleaseTest.jl) | `test_package_release()`: the release copy, its versions and its scan |

The tests compile nothing. Their test package is `ProjecturedBuilderTest`, and
`test_builder()` runs both with the layering guard of the builder:

```julia
using ProjecturedBuilderTest     # julia --project=package/ProjecturedBuilderTest
test_builder()
```
