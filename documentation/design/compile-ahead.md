# Compile ahead

> **Kind:** decision · **For:** developer · **Status:** current; in design, not built yet · **Stands on:** [candidate-requirements.md](../requirement/candidate-requirements.md)

This document is the one design of the compilation ahead of time of the
packages of this repository, of their binaries, and of each repository that
builds on these packages. Each change to a workload, a recording, a preference
of precompilation or the build of a binary follows it. Each repository that
builds on these packages has the same design in its own documentation.

## The issue

Julia compiles a function at its first call, for the types of its arguments. It
keeps the compiled code only in memory, so the code is lost when the process
ends. So each new process waits at the first use of each action.

Example: with no precompilation, the first frame of a data frame takes 48.3 s.

## The requirements

- **U1** A binary loads quickly, and it runs with no compilation, or very
  little, during the load and the use.
- **U2** Packages loaded from source load and run with no compilation, or very
  little, during the load and the use.
- **U3** Packages load quickly, and they compile later, as needed.
- **U4** How much precompilation is done for a package is a preference of
  that package. It chooses between U2 and U3. The preference has three steps:
  1. `:none`: nothing.
  2. `:recorded`: everything recorded in the last run of the workload.
  3. `:live`: everything in the workload.

  The default is step 2, the recording.
- **U5** The recording is made again by hand when a person starts it, and
  automatically before each release. A recording by hand covers one package, all
  packages of a repository, or one application with the packages that it
  records for.
- **U6** The workload of a package does whatever that package needs, so that
  most compilation is avoided at the start and at run time. This is true
  especially for the binary `projectured` and for each binary that a
  repository builds on these packages.
- **U7** This is measured, and the measurements guard the performance:
  - The build time and the size of the image of each package.
  - The time of the `using` line.
  - The time of the first frame, and the part of it that compiles.
  - The calls that compile at the start and at each gesture, the gestures that
    compile more than 10 calls, and the calls that compile again.
  - The build time, the peak memory and the size of each binary.

  A person starts these measurements by hand, and they run automatically
  before each release.
- **U8** Ideally no code is compiled again because of a method invalidation, or
  very little.
- **U9** The build is fast and its result is small, with reasonable effort,
  because it avoids compilation and re-compilation that are not necessary.
- **U10** This design applies to this repository and to each repository that
  builds on its packages, with one mechanism that all of them share.
- **U11** This design is documented explicitly in the documentation of each of
  these repositories, not only in a plan.
- **U12** A preference of each package controls what happens when the
  precompilation of that package fails: when its workload fails, and when lines of its recorded list fail to
  compile. The control has three choices:
  1. Stop the build with an error.
  2. Continue, and show the failure when the session or the binary starts.
     This is the default.
  3. Continue, and show nothing.
- **U13** The build of a binary chooses how the binary is produced, also the
  step of U4 that its packages use.
- **U14** The recording runs with no display, but only if its result is the
  same as with a display. It records the code of the SDL backend too. A check
  compares the list of a run with no display with the list of a run with a
  display.
  - At `:live`, the package runs its workload, and a failure of the workload is
    shown.
  - At `:recorded`, the package does not run its workload. It compiles the
    stored list. The list fails when more than 10 % of its lines no longer
    resolve.

## The solution in principle

Compile the code before the person needs it, and save the compiled code in a
file that a new process loads. Two questions make the whole solution:

- **What** to compile: which functions, for which types of arguments.
- **Where** to save it, so that a new process finds it and can use it.

## What to compile

Julia cannot find by itself which calls a person will make, because most types
are known only at run time. Only a run of what a person does finds them. That
run is the **workload**.

**Decision 1.** Run the workload once, write the list of the compiled calls to
a file, and reuse that list (step 2 of U4). A run of the workload at the build
is step 3 of U4, which the preference chooses.

**Decision 3.** Each package gives its own workload. An application can record
more calls for each package when that is necessary, for example a call that its
own workload makes but the workload of the package does not.

**Decision 7.** A recording runs with `precompile_calls = "none"` for the
packages that it records. A call that an image already holds does not compile
again, so a trace does not see it, and a recording on top of recorded images
would write a shorter list each time.

## Where to save it

A binary saves everything in one system image, which the build of the binary
makes (U1, U13).

**Decision 2.** For packages loaded from source, the recorded calls of each
package go into the image of that package. The REPL package of a repository
can hold more compiled code, for any call. Examples are a call that joins
packages where neither depends on the other, and code that a package loaded
later made invalid. The examples have their own packages, and each one records its
own workload. The REPL package gets a workload of its own only if a measurement
shows that it needs one.

**Decision 4.** The recorded list of a package is a file in the folder of the
package, under version control, so that a release ships it with the package.
Each file has the name of the workload that recorded it:
`precompile/workload.txt` for the workload of the package itself, and
`precompile/<application>.txt` for the calls that an application records for
the package, for example `precompile/projectured.txt`.

**Decision 5.** An application of another repository keeps the calls that it
records for a package of this repository in a package of its own repository
that depends on that package. That image can hold them, because it sees the
types of the package. No repository writes files into another.

**Decision 8.** When an application records, each call goes to the package of
the repository of the recording that sees all the types of the call and that is
lowest in the graph of the dependencies. That package loads in the most
sessions, so the call helps the most sessions. When no package of the repository sees all the types
of a call, the call goes to the package of the application itself, which loads
all the others.

**Decision 9.** Each application with a workload of its own has a real package
under version control, and the build of its binary uses that package. So the
lists that an application records for itself have a folder under version
control, as Decision 4 needs. An application whose workload is only the
workloads of the packages that it holds has no package of its own, and its
build only chooses `precompile_calls`. In this repository `projectured` has the
package `ProjecturedBuild`, because its workload drives the window of the
platform on SDL with every domain loaded.

## The preferences

**Decision 6.** Each package has two preferences, in `LocalPreferences.toml`:

```toml
[ProjecturedPlatform]
precompile_calls = "recorded"      # "none", "recorded" or "live" (U4)
precompile_failure = "warning"     # "error", "warning" or "silent" (U12)
```

The values shown are the defaults. The name `precompile_workload` stays free,
because PrecompileTools reads a preference of that name from the same section.

## The shared code

**Decision 10.** The code that every package runs when it precompiles reads the
two preferences of the package, and then compiles its lists, runs its workload,
or does nothing. This code is in `ProjecturedPrecompile`, a small package of
its own whose code is in `source/tool/precompile/` of projectured-julia. It is
at the bottom of the graph of the dependencies, and it depends only on
PrecompileTools, Preferences and the standard library TOML. So each package of
each repository can depend on it.

## The tests

**Decision 11.** Each test package keeps the recorded calls of its own parts in
`precompile/workload.txt` in its folder, as Decision 4 says for the workload of
any package, so the image of the test package holds the compiled code of its
tests. A call of a lower package that a part makes stays in the list of the test
package: Decision 8 does not apply to the recording of the tests, so the images
of the packages that a person loads do not grow with the calls of the tests.
The workload of a test package is all of its parts, fast and slow, except in
`ProjecturedPlatformTest` and `ProjecturedTest`, whose lists of all parts were
too large to build (an image of 988 MB in about 20 minutes, and an image that
did not build in 24 GB): they record their fast parts, and a test package whose
image still takes more than about 5 minutes or 8 GB has no list.
CI compiles each test package at `precompile_calls = "none"`: its runs take
the coverage of the files of this repository, which leaves the compiled code of
their images out, so a list would only make the precompile longer.
`ProjecturedPlatformTest` and `ProjecturedTest` have no list: the lists of their
fast parts hold 42,064 and 24,650 calls, and their images did not build in 20 GB
and in 10 GB. A test
package records again as U5 says, and after each land, in the background, for
each test package whose files the land changed. A
run of `test_json` in a new process took 124 s, of which 111 s was compile; with
the recorded calls of its parts in an image, it took 13 s, of which 0.5 s was
compile (2026-11-21). The cost is a longer precompile of the test package after
a change below it, and a list to record again.

**Decision 12.** In a worktree, each package of the repository compiles with
`precompile_calls = "none"` (U3). The environment `environment/worktree` names each
package with that preference, and `tool/julia-worktree run` puts it last on the load path
of each process of a worktree, so a preference that the project of the worktree sets
wins. After an edit in a low package each package above it compiles again: a new
process that loads `ProjecturedTest` waited 22 minutes in the middle case of the test
sessions with the recorded calls (2026-12-03, Julia 1.13). With `"none"`, its 104
packages of the repository compile again, and it is ready in 2 min 8 s to 2 min 35 s,
with a peak of at most 3.1 GB (2026-12-08, Julia 1.14.0-beta2.37, 8 cores, no other
job on the machine). Each part then compiles the
code that it uses: the parts of `test_json` take 197 s in a new process, where their
list gives 7.6 s. The main checkout, CI and a binary keep their preferences: the
builder writes the preference of each package of a build into the project of the
build. A recording and a measure of compile ahead start their processes with the
default load path of Julia, `DEFAULT_JULIA_LOAD_PATH`, so that a list and a measure
are the same in a worktree and in the main checkout (Decision 7). The seed depot of `julia-worktree` holds the compiled files of both
values, so a new worktree with no change compiles nothing.
