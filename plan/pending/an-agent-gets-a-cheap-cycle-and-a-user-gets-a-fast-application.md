# An agent gets a cheap cycle and a user gets a fast application

> **Status (2026-12-03): a collection of what is known, and a design of twelve decisions. No
> plan.** The owner asked for the collection on 2026-12-01: "let's just gather our knowledge and
> write it down, start with what we have so far and we will work from that". The owner made the
> twelve decisions of section 12 on 2026-12-01. Of the five proofs that the design stands on,
> P1 and P2 are done and hold (section 12.20). P4 holds on the test project of the compiler
> server, with two faults and five parts that are not proven (section 12.21). P3 holds on
> the 124 packages of projectured that load from source, with six parts that are not proven
> (section 12.22). P5 holds for an edit of function bodies, with three facts that the design
> must handle and seven parts that are not proven (section 12.23). The five proofs are done.
> A plan comes after them, on the word of the owner. On 2026-12-03 the owner added a statement
> on the peak memory of a compile (section 1, statement 3). On 2026-12-10 the owner asked for sources
> whose top level only declares, and gave five answers (section 13). Each number names what was measured, when, and by which session. A proposal
> is marked as a proposal. Add a fact with its date; do not remove a fact that a later one
> corrects, but mark it.

## 1. The requirements

The owner, 2026-12-01:

1. **The agent.** "the development cycle of the agents working in worktrees concurrently must
   be cheap and fast, so writing code, running probes, running tests, etc. in a cycle should not
   take a lot of time and memory to speed up development process"
2. **The user.** "the user running the application and using it should be fast, fast startup,
   fast reaction times on the UI, no compile while actually using to avoid waiting, when a new
   change lands in repo, the user should be able to quickly switch to use the new features"

"we could use any means to make these fast, binary executables, package binaries, Revise code
loading, incremental reactive compiler, compiler server, etc." And: "maybe we lost the big
picture here".

Two more statements of the owner from the same day:

- The aim is that the fast way works in most cases with no change of stock Julia.
- The owner does not like the way that defines a changed method a second time in a different
  module (section 5, fact 4).

A third statement of the owner, 2026-12-03, on the memory of a compile:

3. **The peak memory of a compile.** "can we reduce the peak memory usage of the compilation of
   omnet IDE with the new compiler server? With the first compile it's not only slow but also
   runs above 20GB which on my colleagues machine is simply too much." And, when asked for the
   memory of that machine: "It doesn't matter how much he has, we should bring this down,
   incremental or not, the compilation peak should be much smaller to be able to run multiple
   tests, ides, etc. on the same machine". The owner also said: "Yes, add the peak memory
   tracking". The requirement is for a build of an executable and for a build of package
   binaries. The owner gave no number.

What is measured (each number is the largest resident size of one process, unless the line
says "job"; the sessions of the compiler server measured them, file `STATUS.md` of
CompilerServer.jl):

| Build | Peak memory |
| --- | --- |
| The executable of the omnet IDE, stock build of the whole image | more than 20 GB: the kernel stopped the build in jobs of 19 and 20 GB, also with 2 image threads (2026-11-21) |
| The executable of projectured, stock build (PackageCompiler, one pass) | 16.2 GB (2026-11-23) |
| The executable of projectured, first build with the compiler server | 14.0 to 16.3 GB; the job needs 29 GB, because a copy of the process writes the image and the file cache counts (2026-11-25) |
| The package binaries of projectured, 149 files, 5 writers at the same time | 8.0 GB for the job (2026-11-23) |
| A process that has projectured loaded and compiles nothing | 1.0 GB from package binaries; 2.7 to 3.1 GB from an image |

So a compile holds 5 to 16 times the memory of the loaded program. Not known when this was
written: which phase of a build holds the peak for the omnet IDE (the typed code, the LLVM
work, the write of the image), and the largest writer of its package binaries. The measure
below answers it.

**The first build of the omnet IDE, by phase (measured 2026-12-03 by a subagent of the session
of that day).** omnet-julia `a874f01b3` and projectured-julia `f067d2a50`, each in a worktree;
the Julia of `merged-next` (1.13.4, `89bce12ae2`), which `julia` names in the omnet-julia
checkout; an empty compiled cache; Pkg offline; each job with 8 cores and a limit of 32 GiB with
no swap; the default count of precompile tasks (9 on 8 cores); PackageCompiler gave 8 image
threads, one for each core of the job. GiB is 2^30 bytes. "Process" is the resident size of one
process; "job anon" is the memory of the job with no file cache. The samples, the logs and the
tables are in `/var/tmp/ide-build-memory`.

- **The package binaries** (what `bin/omnet_ide` does before it starts the program): 506 s for
  134 packages; the job 8.7 GiB with the file cache, 7.5 GiB anon; 9 writers at most at once.
  The largest writer is ProjecturedPlatform, 7.26 GiB, and it runs alone for 134 s of its
  160 s, because the packages above it wait for it. The next largest: OmnetIde 5.4,
  OmnetIdeBuild 3.5, OmnetLegacyResultPresentation 3.5, OmnetLegacyFormat 3.4, ProjecturedJulia
  3.3 GiB. So one writer at a time still needs about 7.3 GiB and 0.5 GiB for Pkg.
- **The executable** (`bin/build_omnet_ide`, a whole first build): 2,086 s; the job anon
  29.9 GiB, and with the file cache it reached the limit of 32 GiB. Almost all of it is one
  process, the one that writes the system image (29.6 GiB at its peak):

  | Phase of the process that writes the image | Seconds | The process at the end of the phase |
  | --- | --- | --- |
  | Load of the packages | 80 | 2.4 GiB |
  | 28,646 statements of the trace | 20 | 2.4 GiB |
  | Type inference and the collection of 481,758 code instances | 502 | 6.7 GiB |
  | The LLVM code of the whole program (`jl_emit_native`) | 43 | 14.9 GiB |
  | The data of the image | 24 | 17.6 GiB |
  | The split of the LLVM module | 25 | 16.8 GiB |
  | **LLVM optimization, 8 threads** | 66 | **27.3 GiB** |
  | **The object files, 8 threads** | 94 | **29.5 GiB** |
  | The archive, the end | 5 | 20.0 GiB |

  Before the process that writes the image, a process that runs the workload of the IDE for
  the trace takes 853 s and 4.2 GiB, and the writers of the package files with no code take
  311 s and 7.7 GiB for the job. The link of `sys.so`, of the executable and the prelink take
  19 s and less than 2 GiB each.
- **What this means.** The peak is the last 2.7 minutes of one process: the 8 LLVM threads
  add 12.8 GiB to the 16.8 GiB that the process holds when they start. The 16.8 GiB are the
  typed code (6.7), the LLVM code of the whole program (+8.2) and the data of the image
  (+2.7). PackageCompiler gives one image thread for each processor that the process can use,
  so a build that no job limits to 8 cores asks for 32 threads on this machine. The cost of a
  thread is not measured; if it grows in a line, it is about 1.6 GiB (a reading of one build).
- Seen in the measure: some recorded calls on `main` no longer resolve, so their packages
  compile less ahead of time (ProjecturedJulia 652 of 3,560 calls, OmnetLegacyResultPresentation
  315 of 2,712, ProjecturedMarkdown 102 of 983). The workload of the trace printed "The agent
  did not stop" (a `MethodError` for `stop_agent_connection!(::Nothing)`), and the build went
  on.

A proposal of the session of 2026-12-03, not a decision: with one piece of machine code for one typed code in the store
(decision 5), a build can compile in batches, write each piece to its file and release the
memory, and link the executable from the files; then the peak is the loaded program and one
batch.

## 2. The picture

```
                                 an agent, in a worktree, many at the same time
                              ┌─ edit ──► a process that has the edit ──► a probe or a test
  the code of main,           │           (again and again)
  compiled one time  ─────────┤
                              │  the user, after a land
                              └─ land ──► the application with the change ──► start, use
```

| | The agent | The user |
| --- | --- | --- |
| What must be fast | edit, then a probe or a test, many times | the start, each reaction, the switch to a new version |
| A compile at the first call | acceptable: a test uses a small part of the code | not acceptable |
| What must be small | the memory of each worktree, because many agents work at the same time | the wait after a land |
| The result must equal a build from scratch | yes: a test result that a stale state gives is wrong | yes |

## 3. What exists today for the agent

| Means | What it does | Measured |
| --- | --- | --- |
| A seed depot and `julia-worktree` | a new worktree keeps the compiled files of `main`; only the changed package and each package above it compile | no change: 5.2 s, 0.5 GB. A change in one high package (JSON): 92.8 s, 1.1 GB. With no seed: 703 to 743 s. (2026-11-20, load of one test package) |
| The same, for a change in the lowest package | each package above the kernel compiles again | 5 min 23 s, peak 5.5 GB, before one test of 151 checks could run (2026-12-01, this session, 4 cores) |
| A test session that stays open, with Revise | the workers keep the loaded code; a change needs no new load | first edit of a session: 786 s and 841 s. Second edit: 29.4 s. Third: 11.6 s. A warm worker holds about 3 GB. (2026-11-21) |
| A map of what each test part runs | a change runs only the parts that execute a changed line | one changed line: 15 of 765 parts, 6 of them fast (2026-11-21) |
| A run of all the parts before a land | workers with a time and a memory limit | 1 h 31 min on 10 cores, 765 parts (2026-11-21). 2 h 49 min, peak 22.7 GB, 797 parts, on a full machine (2026-12-01) |
| `bounded-run` | one budget of memory and cores for all sessions | the caps of all jobs are 48 GB at most on a machine of 61 GB |

What the day of 2026-12-01 showed on a machine with several sessions:

- Small jobs of this session waited 30 to 45 minutes for room, three times.
- The memory guard of the machine (`earlyoom`) stopped five test workers of one run.
- The test session of a different worktree had a peak of 17 GB.
- In a run of all the parts, 81 % of the time of the parts was compile (2026-11-20, before the
  work on the runner).

The plan of this work is [agents-work-fast.md](agents-work-fast.md). Its step "the tests start
from a compiled image" is open.

## 4. What exists today for the user

| Means | What it does | Measured |
| --- | --- | --- |
| A binary of the application, made by the builder | one image with all the compiled code | stock build of the projectured executable: 1,007 s, largest process 16.2 GB, image 805 MB (compiler server session, 2026-11) |
| The same for the IDE of omnet-julia | | the image build needs more than 20 GB (2026-11-21) |
| The start of the built executable | | it starts and answers in 0.9 to 1.2 s (compiler server session, 2026-12-01) |
| Compile ahead | a workload and a recorded list of calls decide what a package or a binary compiles before its use | the design is [compile-ahead.md](../../documentation/design/compile-ahead.md); example there: the first frame of a data frame takes 48.3 s with no precompilation |
| After a land | the user builds the binary again | the full build time above |
| **Since 2026-12-07:** a binary by the compiler server, the default of the builder | the first build writes the image; a later build writes a small file of changes beside it, or the whole image | first build: 513 to 525 s and 8.12 GiB for projectured, 725.9 s and 9.43 GiB for the IDE of omnet-julia. A build after an edit of a function body: 7.8 to 9.1 s, 1.62 GiB. A new global variable or a new module: 90 to 114 s. Start of the program: 313 ms. (the job of the build command, 8 cores; step 18 of the plan of the switch) |

The rows above the last one are from before the switch of the builds. The plan of the switch is
[projectured-and-the-omnet-ide-build-with-the-compiler-server.md](../done/projectured-and-the-omnet-ide-build-with-the-compiler-server.md).
A test run of a worktree still uses the Julia of before the switch: the tests move in a plan of
their own, which is not written (D25 of that plan).

## 5. What we know about stock Julia

| Fact | How we know | What follows |
| --- | --- | --- |
| 1. After an edit, Julia compiles again the edited package and each package above it, in each depot. | section 3 | the cost of an edit grows with how low the package is |
| 2. A compiled package file can not hold a new body for a function of a different package. | three tests on the nightly of 2026-11-30: two error messages of the precompile, and a file from a normal process whose method no call finds | an edit can not be given to a new process as one small compiled file, with stock Julia and no more work |
| 3. A normal process can write a compiled package file. | the same tests: the process sets fields of the options of Julia and then exits | the process that applied an edit can save its compiled code |
| 4. Two ways around fact 2 work on stock Julia 1.13.1 and on the nightly. | 17 of 17 test calls give the new result in a new process (2026-12-01, this session) | see below |
| 5. The stored code of a method names a global of its own module in a short form. | the source of Julia (`ircode.c`), and a test that failed in the expected way | the module of a method decides how its code reads; a change of that module field is not safe |
| 6. Revise changes one running session and writes no file. | its limits page, version 3.17.2 | see section 6 |
| 7. A process that starts from an image writes most pages of that image. | reported in JuliaLang/julia issue 63065 in 2026-09; not measured again | many processes from one image share little memory on stock Julia |
| 8. A function with more than 1,000 methods of the form `f(::Type{<:T})` makes one step of an image build take minutes. | JuliaLang/julia issue 65360; the merged fix does not help a function that also has a fallback method | one more method `f(::Type{Union{}})` removes it on the nightly: 0.005 s in place of 12.6 s for 400 methods |

The two ways of fact 4. In both, the edit is evaluated in its own module first, as today.

| Way | What it does | Price |
| --- | --- | --- |
| A second definition | the build defines each changed method again in the module of the small file, from its stored code (`jl_method_def`); stock Julia writes and loads it with its compiled code | the method reports the module of the small file as its module; a macro and a `@generated` function can not use this way; two numbers of the method need a direct write |
| The loader puts the method in place | the small file holds the method as data, and the loader makes it active (`jl_method_table_insert`) | each method keeps its module; the code of each caller compiles again in each new process |

The faults of stock Julia that this work found, each with its issue: 65360 (closed, one case
fixed by pull request 65364), 65362, 65363, 65366, a comment on 58630, and pull request 63147
for issue 62692 (rebased on 2026-12-01; the build of its test run no longer crashes).

## 6. Revise against the compiler server

| Kind of edit | Revise, in its running session | The compiler server, for a new process |
| --- | --- | --- |
| A function body, a new method, a deleted method | yes, at once | yes, in seconds |
| A changed `struct` | yes, on Julia 1.12 or newer | yes |
| A changed macro, or a function that macros call | the code that used the macro keeps the old result until a call of `revise(Module)` | evaluates again each top-level form that used it |
| Top-level code that depends on data, such as a loop that exports names | not followed, by design | found; the slow path today |
| A removed `export` | from Julia 1.14 | the slow path today |
| A new module, a new global variable | yes | the slow path |

- Revise gives nothing to a new process, compiles nothing ahead, and can go stale with no
  message.
- The compiler server gives a new process the edit with its compiled code, and takes the slow
  path when it can not prove the result of a build from scratch.

## 7. What the compiler server has

Measured by the session that builds it; the numbers are in its status file.

| Step | Time |
| --- | --- |
| The first build of projectured by its command | 1,677.5 s (6 cores) |
| An edit of a function body, to a new executable | 6.8 s to 15.9 s on projectured; 0.6 to 1.4 s on a small test project, where a stock build takes 72 s |
| An edit that the small file can not carry | 170 to 221 s from the image of before; 929 to 937 s by a load of the sources |
| A plain process that starts with the image of the projectured application | 0.44 to 0.94 s, 0.81 GB; with the stock image 0.08 s, 0.16 GB |
| **2026-12-07, through the builder of projectured-julia, 8 cores:** the first build | 513 to 525 s for projectured, 725.9 s for the IDE of omnet-julia |
| **2026-12-07:** an edit of a function body; a new `import` line | 7.8 to 9.1 s; 8.5 s, each by a file of changes |
| **2026-12-07:** an exported name comes; an exported name leaves | 26.3 s; 19.3 to 19.4 s, each by a file of changes |
| **2026-12-07:** a new global variable; a new module | 113.7 s; 90.0 s, the whole image from the image of before |

- Of the last 400 commits that change the sources of projectured, an exported name comes in
  121 and leaves in 23, and a new module comes in 4. These take the slow path today.
- It uses one change of Julia for the small file (24 lines), one for speed (93 lines), and
  about 960 lines for the slow path and the first build.
- Its work of 2026-12-01: a process that starts with the image of the project and loads the
  small file. The code is written and not yet checked.

## 8. The means against the requirements

A reading of the assistant, not a decision.

| Means | The agent | The user |
| --- | --- | --- |
| Package files of stock Julia | slow after an edit in a low package | not applicable |
| Revise in a session that stays open | fast, but much memory for each worktree, and stale after a macro edit | no: it compiles during the use |
| One image of `main`, and the edits of the worktree applied when a process starts | fits: a fast start, a compile only of what a test uses; not built, not measured | not applicable |
| A full build after each land | not applicable | fits, if a wait of about 20 minutes after a land is acceptable |
| A small compiled file on the image | not necessary | fits, if the new version must be ready in seconds; this part meets fact 2 |

One part is necessary for both: a correct apply of an edit to loaded code, also for a macro.

## 9. What we do not know

1. How long can the user wait after a land until the new version is ready: seconds, or about
   20 minutes with a build in the background? Asked on 2026-12-01, not answered.
2. What does a process of an agent cost in time and memory when it starts from one image of
   `main` and gets the edits of its worktree at its start?
3. How much memory do several processes share from one image on stock Julia (fact 7)?
4. Can a stock build write the first image that the small file needs?
5. How large is the compile at the first call after an edit in the lowest package, for the
   tests that the edit reaches?
6. Which version of Julia is the goal? The tests of projectured run on 1.13.1, and the
   compiler server is made on the master of Julia.
7. Which phase of a build holds the peak memory for the omnet IDE, and how large is the
   largest writer of its package binaries? Only the total is known (section 1, statement 3 of
   2026-12-03). **Answered 2026-12-03** in section 1: the LLVM optimization and the object
   files of the process that writes the image, 29.6 GiB with 8 threads; the largest writer of
   the package binaries is ProjecturedPlatform, 7.26 GiB.

## 10. Where the knowledge is

- The speed of the agents: [agents-work-fast.md](agents-work-fast.md),
  [a-change-runs-only-the-tests-that-it-reaches.md](a-change-runs-only-the-tests-that-it-reaches.md),
  the testing guide.
- Compile ahead: [compile-ahead.md](../../documentation/design/compile-ahead.md).
- The compiler server: `CompilerServer.jl-test-project/STATUS.md`, `documentation/design/architecture.md` and
  `documentation/design/julia-changes.md` in the workspace.
- The limits of Revise: `docs/src/limitations.md` of its package.
- The test scripts of facts 2 to 5 are in the scratchpad of the session of 2026-12-01, which
  is not a permanent place. Section 11 holds their method.

## 11. The method of the tests of fact 4

A small package `Target3` is loaded from its cache file. A normal process, with no option of a
build, does the work below. A new process then loads the file and runs the calls.

```julia
# The options of Julia are a C struct: a normal process can set a field.
function set_option!(name::Symbol, value)
    index = findfirst(==(name), fieldnames(Base.JLOptions))
    T = fieldtype(Base.JLOptions, index)
    p = Ptr{T}(cglobal(:jl_options, Base.JLOptions)) + fieldoffset(Base.JLOptions, index)
    unsafe_store!(p, value isa String ? pointer(value) : T(value))
end

# 1. The module of the small file, made as the module of a package build.
set_option!(:incremental, 1); set_option!(:outputji, header_file)
Changes = Core.eval(Base.__toplevel__, :(module SessionChanges; const methods = Any[]; end))
set_option!(:outputji, C_NULL); set_option!(:incremental, 0)

# 2. The edit, in its own module, as today.
Core.eval(Target3, :(greet(x::Int) = string("new ", helper(x) * 10, SUFFIX)))
m = which(Target3.greet, (Int,))

# 3a. The way "a second definition": the same signature and the same stored code,
#     as a method of the module of the small file. It takes the place of `m`.
parts, variables = signature_parts(m.sig)        # the parameters, and the type variables
argdata = Core.svec(parts, variables, LineNumberNode(Int(m.line), m.file))
twin = ccall(:jl_method_def, Any, (Any, Ptr{Cvoid}, Any, Any), argdata, C_NULL,
             Base.uncompressed_ir(m), Changes)
# `nospecialize` and `nkw` are not in the stored code: copy the two fields into `twin`.

# 3b. The way "the loader puts the method in place": keep `m` as data of the file.
push!(Changes.methods, m)

# 4. Run each call, give the new compiled code to the writer, and exit: Julia writes the file.
ccall(:jl_set_newly_inferred, Cvoid, (Any,), new_code)
ccall(:jl_tag_newly_inferred_enable, Cvoid, ())
ccall(:jl_push_newly_inferred, Cvoid, (Any,), code_instance)     # for each new one
ccall(:jl_tag_newly_inferred_disable, Cvoid, ())
set_option!(:incremental, 1); set_option!(:outputo, object_file); set_option!(:outputji, header_file)
exit(0)
```

The new process, after `using Target3`:

```julia
restored = ccall(:jl_restore_package_image_from_file, Any, (Cstring, Any, Cint, Cstring, Cint),
                 library_file, depmods, false, "SessionChanges", false)
Base.ReinferUtils.insert_backedges_typeinf(restored[3])          # the check of the code of the file
# Way 3b only, and after the check: before it, the check stops with an error.
ccall(:jl_method_table_insert, Cvoid, (Any, Any), Core.methodtable, m)   # 1.13: one more argument, C_NULL
```

The results, the same on stock 1.13.1 and on the nightly `d21b4df2e72`:

| | Calls with the new result in the new process |
| --- | --- |
| No way around: the edit only | 0 of 12 |
| Way 3a for each method | 11 of 12: the call of a `@generated` function fails. In a second set of calls, a changed macro fails too: the names of its result resolve in the module of the small file |
| Way 3a, and way 3b for a macro and a `@generated` function | 17 of 17 |

## 12. A design, in discussion

The owner, 2026-12-01: "let's think along these rules as if they were the rules when Julia was
designed to begin with: the system is incremental and reactive; the system keeps a compilation
database, the parts; the system also keeps which parts are to be used for what source files;
whenever the system is loading it reusing any cache it can." And: "think outside the box, don't
let the current Julia compiling and loading and package binaries limit your imagination", "I'm
done with half cooked solutions". The owner sees the whole as "a big reactive computation
system, which is driven by changes in the source code of worktrees", with a database that
tracks what depends on what, and whose results run processes, probes, tests and the
application.

The overview below is a proposal of the assistant. A line with "decided" has an explicit
answer of the owner.

### 12.1 What is stored

Two things only.

- **A value** is data that never changes. Its name is the hash of its content, so the same
  content has the same name in each worktree, for each agent and for the user.
- **An answer** is a question, the answers that it read, and the name of its value.

| Kind of value | What it is |
| --- | --- |
| file | the bytes of one source file |
| tree | the state of one worktree: each path, with the name of its file |
| form | one top-level piece of a file: one method, one type, one constant, one `using` |
| definition | what a form makes |
| program | all definitions of one tree, and what each name means |
| typed code | one method for given argument types, after the analysis of types |
| machine code | the compiled form of one typed code |
| saved objects | definitions in a form that a process maps into memory with no evaluation |

Only two things come from outside: a new tree, and the facts of the machine.

### 12.2 The questions, and what each one reads

| Question | It reads | It gives |
| --- | --- | --- |
| the forms of a file | the file | forms |
| the definition of a form | the form, each macro that it uses, and all that the macro reads when it runs | definitions |
| the program of a tree | the definitions, in their load order | a program |
| the typed code of a method | its body; for each call, which methods match; the layout of each type; each constant | typed code |
| the machine code | the typed code, the target CPU | machine code |
| the saved objects | the definitions | saved objects |

A function is written one time and knows nothing about a cache. The system records what it
reads.

### 12.3 The rule of reuse

An answer is valid when each answer that it read has the same name as before. So a change
stops where it changes nothing, each worktree shares each value with the others, and the rule
has no packages: an edit low in the stack costs what it reaches.

### 12.4 The composites, the load, and a goal

- A program is made of definitions. A change is the difference of two programs.
- A bundle is the machine code and the saved objects for a set of entry points, linked ahead.
  An executable and a package binary are bundles. A bundle is a speed-up, never a need.
- A process asks: the first call of a function asks for its machine code, and the first use
  of a type or a constant asks for its saved object. A process holds only what it used.
- A goal has a name, such as "the application at commit C" or "a process for this probe", and
  the system answers only the questions that are open for it.

### 12.5 The decisions

| | Decision | State |
| --- | --- | --- |
| 1 | The grain of a stored definition is one top-level form: one method, one type, one constant. | decided: the owner, 2026-12-01, "I agree with the proposal" |
| 2 | The result of a probe or of a test is not cached and not stored. | decided: the owner, 2026-12-01 |
| 3 | What the definition of a form holds: the three rules of 12.7 | decided: the owner, 2026-12-01, "I agree" |
| 4 | How a definition names a different one, and what a program is: the four rules of 12.8 | decided: the owner, 2026-12-01, "I agree" |
| 5 | The grain of compiled code, and who asks for it: the five rules of 12.9, read with 12.10 | decided: the owner, 2026-12-01, "I agree" |
| 6 | A process: one program for its life, or it follows a change: the four rules of 12.11 | decided: the owner, 2026-12-01, "I generally agree", with the change of rule 4 that 12.11 holds |
| 7 | The store: where it is, who shares it, when a value leaves it: the six rules of 12.12 | decided: the owner, 2026-12-01, "I agree" |
| 8 | The border between Julia and the system: rules 1 to 3 of 12.13 and rule 4 in the form of 12.14 | decided: the owner, 2026-12-01, "we want to reuse stock Julia as much as possible and not invent a new compiler with type inference, inlining, etc.", and "I agree" to the rules |
| 9 | Which code is under the system: the three rules of 12.15 | decided: the owner, 2026-12-01, "I agree" |
| 10 | How the system sees a change of a worktree: the five rules of 12.16 | decided: the owner, 2026-12-01, "I agree" |
| 11 | What an agent and the user can ask for, and the life of a loaded program: the five rules of 12.17 | decided: the owner, 2026-12-01, "I agree" |
| 12 | Which Julia the changes go on: the four rules of 12.18 | decided: the owner, 2026-12-01, "I agree" |

### 12.6 What is hard

These are facts of the language.

- A top-level form can run any code, in order. So the system must record what a form read and
  what it wrote when it ran.
- Some objects can not be saved, such as a handle of the operating system. A process makes
  them again at its start.
- Code can define code when it runs.

### 12.7 Decision 3: what the definition of a form holds

```julia
const REGISTRY = Symbol[]                          # form A
struct Point; x::Int; end                          # form B
area(p::Point) = p.x * 2                           # form C
push!(REGISTRY, :point)                            # form D
for n in names(Kernel); @eval export $n; end       # form E
```

| Form | What it makes | What it read |
| --- | --- | --- |
| A | the constant `REGISTRY`, with an empty list | nothing |
| B | the type `Point` | nothing |
| C | one method of `area` | that `Point` names a type |
| D | a change of the list of A: one more item | the list of A, as it was |
| E | an export mark on each name | the names of the module `Kernel` |

1. The definition of a form is all that it made and all that it changed, as one value. The
   system finds this when the form runs. It does not guess from the text.
2. A form that changes an object also reads that object. So when A changes, D runs again, and
   when an earlier form adds to the same list, D runs again too. This is always correct, and
   it is slow for a long chain of such forms.
3. The fast way is a declared table: each form adds its own item, and the system knows that
   the items do not depend on each other. The method table of a function is such a table. A
   list like `REGISTRY` can be one, if the code declares it.

Rule 2 is the base, and rule 3 is a choice of the code.

### 12.8 Decision 4: names, slots, and the program

1. A definition names a different thing by its name in a module, never by its content. So an
   edit of one function gives one new definition, and no user of that function gets a new one.
2. Each thing has a slot, its place in the program that stays the same across versions: the
   module and the name for a type, a constant or a function; the function and the signature
   for a method. A thing that a form makes with no name of its own, such as a closure or a
   helper of keyword arguments, gets its slot from its form: the slot of the form and a number
   inside the form.
3. A program is a map from each slot to its definition, with the relations of the modules. It
   is a value. Two programs share each equal entry, and their difference is the list of the
   slots that differ.
4. A meaning is asked, not stored. "What does this name mean in this module" and "which
   methods match this call" are questions with answers. The typed code, the machine code and
   the saved objects read these answers, so a change spreads only as far as an answer differs.
   A form reads the program as it is before the form; code that runs later reads the whole
   program.

### 12.9 Decision 5: the grain of compiled code, and who asks for it

```julia
helper(x) = x + 1                                        # the edit: x + 2
greet(x::Int) = helper(x) * 10
show_all(v) = for x in v; println(greet(x)); end
```

| Function | What it read of the function below | After the edit of `helper` |
| --- | --- | --- |
| `helper` | | new typed code, new machine code |
| `greet` | the body of `helper`, copied in because `helper` is small | new typed code, new machine code |
| `show_all` | the summary of `greet`: it returns an `Int` | nothing new |

1. Typed code is one answer for one method with one tuple of argument types. Methods that call
   each other in a circle are analysed together and give one answer with several members.
2. A caller reads a short summary of a callee, not its code: the return type and the effects.
   It reads the body only when it copies the body in. So a change goes up as far as code was
   copied in, and stops at the first real call.
3. Machine code is one piece for one typed code. It names each callee, type and constant by
   its slot, and the load fills these in. So new machine code of a callee does not change the
   machine code of a caller.
4. Two things ask. A process asks at the first call of a function. A goal asks ahead: the
   system keeps the list of what each kind of process asked before, such as the application or
   a test, and after a change it computes that list before a process waits for it.
5. The system computes, not the process that asks. One compiler serves each process of the
   machine. So a process holds no compiler, and two processes never compute the same answer.

### 12.10 What is the code of stock Julia, and what is new (proposed)

Each step that does the work of a compiler is the code of stock Julia. The system adds what is
around it.

| Step | Who does it | What is new |
| --- | --- | --- |
| Text into forms | the parser of Julia | nothing: Julia reads a file form by form |
| Macros and lowering | Julia | the record of what a form read and wrote |
| The analysis of types, with inlining | the compiler of Julia, with no change | the system gives it the method lookup and the cache, through the interface that Julia has for a driver from outside (`AbstractInterpreter`, `MethodTableView`) |
| The list of what the analysis read | Julia makes it for each compiled method (its edges) | the system stores the list with the names of slots |
| The check that a result is still valid | Julia has it for the load of a package file (`reinfer.jl`) | the system uses the same check on its records |
| Machine code | LLVM through Julia, with no change | a call stays a name; the Julia branch of the compiler server has this |
| The load of machine code into a process | | new; the Julia branch has it (`jl_install_objects`, 120 lines) |
| A process with no compiler | Julia has this mode: its interpreter runs what has no machine code | the question to the system at the first call of a function |

Two rules of decision 5 ask for more than stock Julia does today, with no new compiler code:

- Rule 2. Stock Julia marks each caller up the chain as invalid after an edit. The system
  runs the analysis of Julia again for the direct users, and compares each result with the
  stored one. An equal result stops the change.
- Rule 5. The compiler that serves is stock Julia in a process of the system.

One consequence of the reuse: the compiler of Julia reads live objects in the memory of its
own process. So the process that analyses must hold the program of that worktree as live
objects. The store keeps results; it does not replace a loaded program. So "the system
computes" needs one compiler process for each worktree that differs from the others. Such a
process is cheap when it is a copy of a base process that shares its memory.

### 12.11 Decision 6: what a process is

| Process | Its program | How it is made |
| --- | --- | --- |
| the loaded program of a worktree, one for each worktree in use | follows the worktree | from the nearest loaded program or bundle, and the difference |
| a probe or a test | one program for its life | a copy of the loaded program of its worktree |
| the application of the user | one program for its life | a bundle of `main`; after a land, the bundle and the change |

1. A process that runs code has one program for its whole life. A change gives a new process,
   not a changed process. So a process always equals a start from scratch.
2. The system keeps one loaded program for each worktree in use, and this one follows the
   worktree by the rules of decision 3. It holds no state of a user. Forms run there, and the
   compiler of Julia works there.
3. A process is made from the cheapest source that exists: a copy of the loaded program of its
   worktree, or a bundle, or the store by demand. A copy by `fork` of a process that holds
   projectured takes 32 to 33 ms and shares its memory (measured by the compiler server
   session, 2026-12-01). Its limit: a copy has one thread.
4. The user gets a new version by a new start of the application. The application saves and
   restores the state of the user, as today.

The owner changed the last part of rule 4 (2026-12-01): "on the long term I would also allow
for a process to follow when explicitly requested just like with Revise. It's not necessary to
rule this out, we should be aware of the limitations and if anything isn't guaranteed to be
correct then the user should explicitly allow that." So:

5. A process follows a change only when it is asked to, as with Revise. The system knows the
   limits of that, and it does a thing that is not sure to be correct only when the user
   allowed that thing.

### 12.12 Decision 7: the store

```
store/
  values     each value, by the hash of its content
  answers    a question ─► what it read ─► the name of its value
  pins       what must stay
```

1. The source is the truth, and the store is a cache. The store holds nothing that a tree can
   not give again. So each value can leave at any time, and the price is the time to compute
   it again.
2. A machine has one store, for each worktree, each agent and the user. Only the system
   writes, and a process reads. A value never changes, so a reader needs no lock, and two
   writers of one answer write the same content. Later, the stores of two machines can copy
   values from each other: the name of a value is its content, so a copy is safe.
3. Each question names what computes it: the build of Julia, the version of the system, the
   options, the target CPU. A new Julia asks new questions, and the old answers are used no
   more.
4. A value leaves by a size limit, the least recently used first. A pin holds what must not
   be slow, such as the bundle of the application in use.
5. A stored value is mapped, not copied. The machine code and the saved objects are files that
   each process maps, so many processes hold one copy in memory. This is a requirement on the
   formats of these two kinds of value.
6. Each answer can be checked: the system computes it again with no reuse and compares the
   names. This is the test of the system itself.

### 12.13 Decision 8: the border between Julia and the system

| Layer | What it holds |
| --- | --- |
| Stock Julia, with no change of an existing path | the parser, the macros, the lowering, the analysis of types with inlining, LLVM, the runtime, the image format and its writer and loader |
| Changes inside Julia | seven new entries or hooks, below |
| The system, outside Julia: a package and a process | the store, the names of slots, the record of what a form wrote, the choice of what runs again, the goals, the list of what was asked, the bundles, the pins, the checks |

| Change inside Julia | For which decision | Lines | State |
| --- | --- | --- | --- |
| A record of what running code read | 3: what a form read | 93 | exists in the Julia branch of the compiler server |
| A piece of machine code for one function, where a call stays a name | 5, rule 3 | about 470 | exists there |
| The load of such pieces into a running process | 5 and 6 | 120 | exists there, used by no product |
| The question to the system at the first call of a function | 5, rule 4 | small | new |
| The writer of an image takes machine code from pieces | a bundle is pieces linked ahead | about 440 | exists there |
| A package file holds a changed function of an image | the change beside the bundle of the user | 24 | exists there |
| A child of `fork` opens its own memory file | 6: a copy that loads code | 29 | a closed pull request of this account (63152) |

1. The code of stock Julia does each step of a compiler and of the runtime, and no existing
   path of it changes.
2. A change inside Julia is a new entry or a hook. Stock code does not reach it unless the
   system turns it on.
3. All the rest is outside Julia.
4. The definitions are saved in the image format of Julia, at the grain of a bundle. The
   system has a format of its own only for machine code.

Rule 4 changes two lines of the overview. The value "saved objects" of 12.1 is a bundle in the
format of Julia, not one value for each definition. And a process gets its definitions whole,
by a copy of a loaded program or by a bundle; only machine code comes by demand (12.4). The
reason: the writer and the loader of objects are the most intricate part of the runtime of
Julia, and a copy of a loaded program gives an agent its definitions with no file.

### 12.14 Rule 4 of decision 8, changed after the owner's objection

The owner, 2026-12-01, about rule 4 of 12.13: "I fear that letting rule 4 go we loose
performance again because writing a package is complicated and costly and barely support
incrementality. Perhaps we can have both?"

The new form of rule 4 has both, and the fine form is not an image of objects:

4a. Each definition is saved as its lowered form: the output of the lowering of Julia for one
    top-level form. It is one value for one form, and the unit of a change. A process makes
    the definition from it with the function that Julia uses to evaluate a form: no parse, no
    macro, no lowering, and no writer of Julia.
4b. A bundle holds many definitions as ready objects, in the image format of Julia. The system
    writes it whole, in the background, and never on the path of an edit. It is a speed-up for
    the bulk.
4c. A process gets its definitions from a copy of a loaded program or from a bundle, and from
    the lowered forms of each slot that differs. With no copy and no bundle it can start from
    lowered forms alone, which is slower.
4d. The system writes no image of objects of its own.

So a change never writes a package file or an image. The change "a package file holds a
changed function of an image" (24 lines) leaves the table of 12.13: six changes inside Julia
stay. Each method keeps its own module.

A test on stock Julia 1.13.1 with no change (2026-12-01, this session; `Meta.lower`, the
`Serialization` library, `Core.eval` of the stored value in a new process):

| What | Result |
| --- | --- |
| 8 forms: a method, keyword arguments, a closure, a `struct` with an inner constructor, a method with a type parameter and a macro call, a constant with a computed `Dict`, a method with `@nospecialize`, an `export` | 6,396 bytes stored; 11 of 11 checks in the new process equal those of the first process, also the mark of `@nospecialize`, the module of the method and the export |
| 2,000 small methods from stored lowered forms | read 51.3 ms, make the methods 43.7 ms |
| the same 2,000 methods from text, in the same process | 599.7 ms |

Not known: the time for all of projectured from lowered forms; how many forms hold an object
that a macro put into the code and that has no name (such a form takes the slow way, from its
text); the cost of a constant that top-level code computes, which runs again in each process
that makes it from its lowered form.

### 12.15 Decision 9: which code is under the system

1. The system tracks each package whose source is in a worktree. Each other package, the
   standard libraries and Julia itself are the given base.
2. The given base stays in the formats of stock Julia, and stock Julia loads it. One name
   stands for all of it: the build of Julia and the list of the package versions. A change of
   that list makes a new base. This is rare, and it takes the slow way.
3. Compiled code is one kind for both. When our code changes what a function of the base
   does, such as a new method for a function of `Base`, the system computes again the typed
   code and the machine code of each base function that this reaches, as for our own code.

### 12.16 Decision 10: how the system sees a change of a worktree

1. A worktree is read at one place and at one time: when a goal is asked. The system then
   makes the tree, and all work after that uses values only. One request sees one tree.
2. The tree holds the files that the program read. Julia records each file of an `include`.
   A file that code reads at load in a different way must be declared with
   `include_dependency`, as stock Julia needs today. A new file enters when a form includes
   it.
3. The check is cheap. A file whose size and time did not change is not read again; a file
   that changed is read and hashed. For a commit, git gives the name of each file with no
   read. Measured on projectured (2026-12-01, this session): 1,983 Julia files, 25 MB; the
   check of the size and the time of all of them takes 0.01 s or less; a read and a hash of
   all of them takes 0.23 s.
4. A watcher is a hint only. It lets the system start its work before the request. The
   request still reads the tree, and that tree decides.
5. Other things of the outside, such as an environment variable or the clock, are stored with
   the answer at the first evaluation, and they do not make the answer expire. This is what a
   precompiled package of stock Julia does today. Code that needs the value of each start
   reads it in `__init__`.

### 12.17 Decision 11: the goals, and the life of a loaded program

| Who asks | The goal | What comes back |
| --- | --- | --- |
| an agent | run this command with the program of my worktree | a process, and its output |
| an agent | does my worktree load | the errors of its forms, with no run |
| the user | start the application at a commit; the newest `main` when no commit is named | the process of the application |
| the system after a land, or a person | a bundle for a commit: an executable, or a package binary for delivery | a file |
| a person | check an answer | equal or not equal |

1. A goal names a worktree or a commit. It never names a thing of the store.
2. A machine has one system process. It starts at the first request, it serves each agent and
   the user, and it is the only writer of the store.
3. A loaded program never changes its tree. A change makes a new loaded program from a copy of
   the nearest one, and the old one stays while a request uses it. So an apply that fails
   harms nothing, and two agents at the same commit share one loaded program.
4. A loaded program is a cache. The system drops one that no request used for some time, or
   when memory is short, and makes it again when a request needs it. The one of `main` stays.
5. Each loaded program and each run has a limit of memory and of cores, in the one budget of
   the machine, as `bounded-run` gives today.

### 12.18 Decision 12: which Julia the changes go on

Today there are two: the tests run on stock Julia 1.13.1, and the application of the user is
built with a fork of 1.13.4. The changes of 12.13 are written on the master of Julia of
2026-11-20 (`2aa7c9fd5b`, 1.15.0-DEV), and the compiler server builds projectured there.

| Fixed point | The changes | Our code |
| --- | --- | --- |
| A release of today, 1.13.4 | must be written again: the files that they touch differ by 1,000 to 3,500 changed lines each between 1.13 and that master, and no source file of the series applies as it is (measured 2026-12-01, this session) | the tests run there today |
| The next release, 1.14 (beta 2 now) | a port back from that master; its size is not known | not tested |
| The master commit of the series | exist as they are | projectured builds and runs there; its tests are not run there |

1. One Julia runs the tests of the agents and the application of the user.
2. The changes are a short series of commits on one fixed point of Julia, one commit for each
   change. The fixed point moves only by a decision, and a move is a rebase of the series, a
   run of the checks of the system, and a run of the tests.
3. With its hooks off, this build behaves as stock Julia. So a fault that we find there is a
   fault of stock Julia, and the tests of Julia pass on it.
4. The first fixed point is the master commit of the series. It moves to a release of Julia
   when a release holds what the system needs and our tests are green on it.

### 12.19 What the design assumes and nobody measured (proposed order)

The twelve decisions are made. Each line below is a claim that the design stands on. A plan
comes after the proofs.

| | Claim | Why it matters | How to prove it | Known today |
| --- | --- | --- | --- | --- |
| P1 | A copy of a loaded program runs a real test correctly, with one thread, and shares most of its memory | the whole cycle of the agent (decision 6, rule 3) | load a test package of projectured in one process, run each fast test part in a copy made by `fork`, compare with a normal run, and measure the memory that each copy adds | a copy takes 32 to 33 ms; the compiler server uses copies to evaluate forms, not to run tests |
| P2 | Our tests are green on the fixed point of Julia | each other step runs there (decision 12) | run the fast parts of projectured and of omnet on the build of the series | projectured builds and runs there |
| P3 | The lowered form of each form of projectured can be stored, and the program made from lowered forms equals the program from text | the unit of a change (decision 8, rule 4a) | load projectured form by form, store each lowered form, make the program from them in a new process, compare, and time it | 8 kinds of form and 2,000 small methods work on stock 1.13.1 |
| P4 | A process with no compiler gets machine code from the store at the first call | no compile for the user, and small processes (decision 5) | the small test project of the compiler server: one process runs its workload with all code from pieces | the load of pieces exists and no product uses it; the question at the first call is not written |
| P5 | A change stops at the first real call, so an edit gives few new pieces of machine code | seconds after a land (decision 5, rule 2) | count the new typed code and the new machine code for some real edits of projectured | an edit of a function body takes 6.8 to 15.9 s with the compiler server of today |

### 12.20 The results of P1 and P2 (measured 2026-12-01)

#### P1: a copy of a loaded program runs a real test

The claim holds. One more fact came out of it: the time of a fast test part is compile time,
and a copy does not share it.

Measured on stock Julia 1.13.1, in the worktree of the branch `union-bottom-method`. One
process loads the test package with one thread (`--threads=1 --gcthreads=1,0`). Each fast
part then runs in a copy that `fork` makes from the state after the load. Then the same
process runs each part itself (the plain run).

| | Kernel suite | Platform suite |
| --- | --- | --- |
| Fast parts | 86 | 297 |
| Parts that ended in a copy | 86 | 297 |
| Parts with the same counts as the plain run | 86 of 86 | 297 of 297 (191 against the plain run of the same worktree, 106 against the stored record of `main`, because the plain run reached its time limit of 2 h) |
| Checks in the copies | 5,390 pass, 0 fail, 0 error | 20,863 pass, 0 fail, 0 error |
| The process after the load (resident) | 404 MB | 865 MB |
| The call of `fork`, median (largest) | 5.7 ms (13.9 ms) | 12.7 ms (27.8 ms) |
| Memory that a copy has of its own at its start | 0.2 MB | 0.2 MB |
| Memory that a copy wrote when its part ended, median (90 %, largest) | 50 MB (95 MB, 376 MB) | 271 MB (460 MB, 1,029 MB) |
| Time of the parts in copies (of that compile) | 163 s (27 s) | 5,801 s (5,655 s) |
| Time of the same parts in the plain run (of that compile) | 129 s (12 s) | 1,294 s (1,232 s) for the 189 parts that it reached; the copies of these took 3,131 s (3,077 s) |

1. A copy is correct for each of the 383 parts. A part that starts worker processes of its
   own (`test_supervised_runs`) works in a copy too.
2. A copy shares the whole loaded program. What it writes is the machine code that it
   compiles and the objects of its test.
3. 97 % of the time of a fast part of the platform is compile time. A plain run shares the
   compiled code between the parts that follow each other. A copy starts from the state
   after the load, so each copy compiles again: 2.5 times the compile time.
4. So copies alone make a run of many parts slower than the workers of today. The copies
   pay off when a copy gets its machine code from the store and compiles nothing. P4 is
   the proof that decides the speed of the cycle.

Method: `p1.jl` of this session. The child gives the JIT a memory descriptor of its own
(`open("/proc/self/mem")` and `dup3`), calls `prctl(PR_SET_PDEATHSIG)`, runs
`run_part`, writes its counts and the `Private_Dirty` of `/proc/self/smaps_rollup`, and
leaves by `_exit`. `uv_loop_fork` is no symbol of this Julia, and no part needed it.

#### P2: our tests on the fixed point of Julia

The claim does not hold yet. 5 of 964 fast parts differ. Each cause is a change of Julia
between 1.13 and master. No cause is in the changes of the series.

Measured on Julia 1.15.0-DEV.911, which is the master of 2026-11-20 (`2aa7c9fd5b`) with the
series. The fast parts ran in worker processes, with no network. The first compile of the
239 packages of projectured took 1,044 s on 8 cores.

| | projectured | omnet-julia |
| --- | --- | --- |
| Fast parts | 699 | 265 |
| Time of the run, peak of memory | 25 min 38 s, 11.8 GB | 48 min 47 s, 13.8 GB |
| Checks | 81,722 pass, 0 fail, 1 error | 43,025 pass, 0 fail, 6 error, 1 part at its time limit |
| Parts with the same counts as on 1.13.1 | 698 | 261 |
| Time of the parts with no compile and no collection, 1.13.1 against this Julia | 459 s against 407 s | 676 s against 1,612 s (264 parts) |

| Part that differs | What it shows | Cause in Julia master |
| --- | --- | --- |
| `test_simulator` (omnet), 5 errors | "`:dropper` ... is declared `::Type{<:AbstractDropper}` and cannot take the type ... as its value" | `Type{T}` is no `DataType` there (`TypeEq`). `compute_type_slot_bound` in `Provider.jl` asks `body isa DataType`. One place in the source |
| `test_assistant_documentation` (projectured), 1 error | `hasmethod(value, Tuple{types...})` gives `false` | the test asks with a tuple that holds a free type variable (`Type{K}`); 1.13 answers `true` and master `false`. Test code |
| `test_package_globals(OmnetPresentation)` (omnet), time limit of 600 s (54 s on 1.13.1) | the check of the global names asks `methods(f)` for each call in each method | `methods(f)` is about 20 times slower: 0.8 ms on 1.13.1 and 15.8 ms on master for a function with 1,201 methods |
| `test_statistical_task_document` (omnet), 1 error | `UndefRefError` in the walk `_collect_reached_cards` of the test | a `Task` has the new field `cached_cancel_entry`. The walk follows it to the wait entries, the methods and their tables, where a `Memory{Any}` has slots with no value. Test code |
| `test_task_group_pane` (omnet), 2 checks fewer, no failure | its checks are in a loop that waits for a task | none: the count depends on time |

1. The three small tests ran on 1.13.1, on the Julia of the series, and on a build of
   master of 2026-10-11 with no change of the series (1.14.0-DEV.3613). Both master
   builds give the same answers, and 1.13.1 gives the other answers. The field of `Task`
   is in the source of master at `2aa7c9fd5b`.
2. The higher time of the omnet parts is the same check of the global names, which the
   test packages of omnet run. `test_routing` alone took 76.1 s on the Julia of the series,
   and 85 % of the samples of a profile are in that check. A call that the compiler does
   not resolve costs the same on the two (0.047 s against 0.054 s for 800,000 calls).
3. To be green on this fixed point, our code needs four changes: `Base.isType` in
   `compute_type_slot_bound`, a walk of the test that does not enter a `Task`, a
   `hasmethod` question with no free type variable, and a check of the global names that
   asks `methods(f)` one time for each function.
4. The series changes the code of the method lookup only by a test of one flag
   (`jl_use_record_on`), and the sort of the methods, where the time goes, is as in master.

#### P2 again, after four changes in our code (measured 2026-12-02)

The claim holds now. The owner agreed to keep the master commit of the series as the fixed
point and to make the four changes. Each one gives the same counts on Julia 1.13.1. They are
on `main` since 2026-12-02: projectured-julia 56b217851, with the methods for `Union{}` of
c5fc4b6cb, and omnet-julia fa364c804.

| Change | Where |
| --- | --- |
| `compute_type_slot_bound` asks `Base.isType` | omnet-julia, `source/simulator/configuration/Provider.jl` |
| The check of the global names asks the methods of each function one time | omnet-julia, `test/globals.jl` |
| The walk of the test follows only the function, the result and the storage of a `Task` | omnet-julia, `test/legacy/simulation/LegacyScalarComparisonTest.jl` |
| The `hasmethod` question is the tuple type under the type variables of the method | projectured-julia, `test/projectured/editor/AssistantVerbsTest.jl` |

The fast parts on Julia 1.15.0-DEV.911, in worker processes, with no network:

| | projectured | omnet-julia |
| --- | --- | --- |
| Parts that ended | 699 of 699 | 265 of 265 |
| Checks | 81,726 pass, 0 fail, 0 error | 43,034 pass, 0 fail, 0 error |
| Parts with the same counts as on 1.13.1 | 699 | 264; the other one counts its checks in a loop that waits for a task |
| Time of the run, peak of memory | 17 min 11 s, 14.0 GB | 23 min 38 s, 11.4 GB |
| Time of the parts, 1.13.1 against this Julia | 3,533 s against 3,450 s | 3,281 s against 2,158 s |

1. The first compile on this Julia took about 22 min for the 316 packages of the projectured
   environment (8 cores; the last large packages need a cap of 22 GB with three at a time)
   and 610 s for the 238 packages of omnet.
2. The check of the global names of `OmnetPresentation` takes 11.5 s on this Julia and 35 s
   on 1.13.1, where it took 54 s before the change.
3. The slower `methods(f)` of the master of Julia is JuliaLang/julia issue 65399, posted by
   the owner on 2026-12-01. It is a regression of 1.14: 1.13.1 is fast, 1.14.0-beta2 and the
   nightly are slow, and only a function with a fallback method shows it.

### 12.21 The result of P4 (measured 2026-12-02)

The claim holds on the test project: a process that has the definitions and no machine
code runs its workload with machine code from the store and compiles no function of the
workload. Two faults came out of it, and five parts of the claim are not proven.

Measured on Julia 1.15.0-DEV.911 with the series (`d7634dd080`) and CompilerServer.jl
`74d817a` of the branch `test-project-builds`, with one change of mine: `install_apart`
can install a part of the pieces of a store. The project is the generated test project of
the compiler server at the size `medium`: three packages, 7,118 lines. The workload is the
three reports and one run of the application. Each kind of process is new, has one thread,
and ran three times. A time is the median of the three.

| | Package files with the code (stock) | The process compiles | Each piece at the start | A piece at the first call |
| --- | --- | --- | --- | --- |
| Functions of the workload that the process compiles | 5 | 4,548 | 0 | 0 |
| Pieces that the process takes from the store | none | none | 5,168 of 5,168 | 840 of 5,168 |
| Time before the workload | 0 | 0 | 1.13 s | 0.38 s |
| Time of the workload | 0.053 s | 6.12 s | 0.046 s | 0.457 s |
| Memory that the process wrote after the load and keeps after a collection | 18 MB | 351 MB | 150 MB | 109 MB |
| Checksums of the output | the reference | the same | the same | the same |
| Stack trace in the output | the reference | the same | 3 frames are absent | 3 frames are absent |

1. The question at the first call needs no change of Julia. The runtime calls a Julia
   function when a method instance has no code (`jl_type_infer`), and it takes a code
   instance with code as the answer (`jl_compile_method_very_internal`).
   `jl_set_typeinf_func` replaces that function. The test function looks in the store,
   installs the piece and each piece that it calls directly, and answers. The runtime asked
   223 times and got 223 answers.
2. The runtime asks with the exact argument types when the caller knows the callee, and
   the store holds that form. A lookup must try the exact method instance first and the
   wider one of dynamic dispatch second.
3. A process that asks at the first call takes 16 % of the pieces. The process that
   compiles makes code for 4,548 functions for the same workload. The cause is not checked.
4. A piece costs less than a compile and more than a package file. A compile costs 1.35 ms
   for each function. A piece costs 0.22 ms when the process installs all at the start,
   and 0.49 ms at a first call (1.8 ms for each question, 70 ms for the largest). A package
   file with the same code adds 0.04 s to the load of the three packages.
5. Of the 1.13 s for all pieces at the start, the link of the machine code is 0.22 s. The
   read of the records and the make of the code instances are 0.89 s.
6. The 0.38 s before the workload of the last column is the read of each record, because
   the test has no index from a method instance to a piece. An index removes it.
7. The process that asks at the first call compiles 8 small functions of the code that
   answers (4 ms). They are no functions of the workload. In a product that code is in an
   image.
8. The store of this workload: 5,168 pieces, 34.4 MB of machine code, 88 MB on disk. The
   compile of the pieces took 15.4 s in one process.
9. The small size of the project gives the same result: 1,039 functions and 1.60 s in the
   process that compiles; 0 functions, 0.085 s and 0.16 s with 249 of 1,236 pieces at the
   first call.

Two faults:

1. **A stack trace has no frame of code from a piece.** The frames of `trace`,
   `trace_thrower` and the inlined `parse` are absent, and the frames of the system image
   are there. A throw and a catch through that code work. `jl_install_objects` gives each
   object to the JIT with no linker information, so the JIT does not register the debug
   information of the object (`JLDebuginfoPlugin::notifyEmitted` in `src/jitlayers.cpp`).
   A test failure then shows a stack trace with holes.
2. **The check of an install stops for code that the process defined itself.** The check
   of Julia for loaded code (`scan_new_method!`) fails with the assertion
   `!image_backedges_only` for a method that no inference of this process read and that
   reads a global made after the world of the system image. So the pieces work for the
   code of a package file. For definitions that a process makes from text or from lowered
   forms, the compiler server has a way for its file of changes: it sets the first world of
   each such global back. This test did not use that way.

One more fact, on the generator of the test project: `GEN_WORKLOAD=no` does not give a
package file with no code of the workload. The writer of a package file infers the
top-level block of the workload as a whole, also when its condition is false, and it
compiles what the C entry calls: 362 of 378 functions of `GenLow` stay (size `small`). The
test used a copy of the project with no workload block and no C entry.

Not proven:

1. A process with no compiler library. The install uses the JIT linker of LLVM
   (`jl_install_objects` is in the codegen library). The claim holds as "compiles
   nothing", not as "has no LLVM".
2. A question that the store can not answer. The test function then calls the compiler of
   the process. A question to the system is not written.
3. Real code. The functions of the generated project are small. The ratio of a piece to a
   compile on projectured is not measured.
4. Pieces and copies together. A copy by `fork` shares the pieces that the loaded process
   installed before the copy. A piece that a copy installs is its own. Neither is measured.
5. Pieces for code that the process defined itself (fault 2), which P3 needs.

What this means for the design (a proposal of the session, not decided):

1. The cycle of an agent needs the pieces in the loaded process before it makes a copy, or
   each copy pays 0.49 ms for each piece that its part calls.
2. The start of the application for the user needs an image made from pieces (section
   12.4). With pieces alone, the workload ends 0.84 s to 1.17 s after the load. With a
   package file that holds the same code, it ends after 0.053 s.

Method: `docs/probe/first_call.jl` on the local branch `p4-code-from-the-store` of
CompilerServer.jl (commit `a5a8ff0`, on top of `74d817a`; not pushed). Run it with
`julia --startup-file=no --threads=1 --project=<CompilerServer.jl> docs/probe/first_call.jl <work folder> medium 3`.

### 12.22 The result of P3 (measured 2026-12-02)

The claim holds: each top-level form of projectured can be stored as its lowered form, and
a new process that evaluates the stored forms has the same program as a load from text.
Of the 260,809 lines that describe the program, 15 differ, of three kinds, and no kind
changes what the program does. The stored forms remove the lowering and not the compile.
Six parts are not proven.

Measured on Julia 1.15.0-DEV.911 with the series (`d7634dd080`), on projectured-julia
`ca9328393`, with the environment `environment/all` and one thread. The manifest names 126
packages by a path. The probe loads 124 of them from source, in three ways, each in a new
process:

- **Text.** Julia evaluates the entry file of each package (`Base.include`).
- **Record.** The probe reads each top-level form, lowers it with `Core._lower`, stores the
  result with the `Serialization` library, and evaluates it.
- **Stored forms.** A new process reads each stored form and evaluates it. It parses no
  text and lowers no stored form.

The other 2 packages (`Cairo_jll`, `alsa_plugins_jll`) are below a package that the
manifest names with no path. Julia loads them from a package file in each way.

The description of a program has one line for each module, each global name with its kind
and its value, each type with its fields, each method with its signature, its place and a
hash of its code, and each docstring: 298 modules, 127,952 global names, 45,564 types,
80,800 methods and 6,195 docstrings for the 124 packages.

| | The kernel set: 4 packages | All: 124 packages |
| --- | --- | --- |
| Top-level forms | 4,862 | 36,279 |
| Forms that the store holds as text | 0 | 0 |
| Size of the store | 26.3 MB | 229 MB; 29 MB after `zstd -3` |
| Load from text | 19.2 s | 199 s and 205 s (two runs) |
| Lowering in the load from text | 17.9 s in 6,077 calls | 171 s and 175 s in 89,598 calls |
| Load with the record | 26.7 s | 205 s and 211 s (two runs) |
| Load from stored forms | 2.5 s | 39.5 s, 44.3 s and 36.9 s (three runs) |
| Lowering in the load from stored forms | 0.24 s in 1,358 calls | 9.4 s in 54,628 calls |
| Lines of the description | 27,637 | 260,809 |
| Lines that differ, text against record, with no number of a generated name | 0 | 0 |
| Lines that differ, record against stored forms | 0 | 15 |
| Fast test parts with equal counts, stored forms against text | 85 of 85: 5,326 pass, 5 broken | 23 of 23 of the JSON suite: 1,443 pass |

The source of the 124 packages is 22.8 MB of text in 2,011 files (465,978 lines).

1. No form needs its text. The 36,279 lowered forms are 34,638 pieces of code, 1,533
   `export` expressions, 1 `public` expression and 107 strings. `using` and `import` lower
   to code. A `module` expression and a block of forms from a macro come back not lowered,
   and the probe takes them part by part.
2. The lowering is 86 % of a load from text on this build of Julia (175 s of 205 s). The
   time has the macro expansion in it. The parse is 2.2 s and the compile is 18 s.
3. A form can lower more code when it runs: `@eval` and `eval` in a loop, `include_string`,
   and the default constructors of a `struct`. 2,958 forms do it, in 54,628 calls. The
   stored form does not hold that code, so the load from stored forms lowers for 9.4 s.
4. The load from stored forms of all packages, in the run of 39.5 s, is: 3.9 s for the
   read of the store, 9.4 s for the lowering of fact 3, 16.6 s of compile, and the rest for
   the evaluation. One run before the three of the table took 76 s. It was the first load
   from stored forms of all packages, with no measure of the compile time, and its cause is
   not known.
5. The stored forms give no machine code. The 23 fast parts of the JSON suite take 202 s
   (185 s of compile) in the process from stored forms and 176 s (161 s of compile) in the
   process from text. The same parts take 13 s in the record of `main`, which is of Julia
   1.13.1 with package files. The 85 fast parts of the kernel suite take 210 s (189 s of
   compile) from stored forms, against 34 s in that record.
6. The three ways use the same memory: 1.7 to 1.8 GB resident after the load of all
   packages.
7. 1,187 forms hold an object that has an identity: an `Array` (21,626 times), a `Regex`
   (404), an `Atomic` (334) or a `RefValue` (3). A stored form gives a new object with the
   same content. The description and the tests show no difference from it.

The 15 lines that differ between the record and the stored forms:

1. **12 lines: 6 methods differ only in the number in the name of a local variable.** A
   macro expansion gives a local variable a name as `#361#_m`, with a number from a counter
   of the lowering code that no process can read or set. The 6 methods come from an `@eval`
   loop that expands the macro `@reference_case` when the form runs
   (`source/domain/markdown/MarkdownToSyntax.jl:515`, `source/domain/rst/RstToSyntax.jl:972`).
   With that number left out, the lines are equal.
2. **2 lines: one method holds a `Dict` that lists its items in another order.** It is
   `Base.Enums.namemap` of the `@enum` `SqlTokenKind` (`source/domain/sql/SqlParser.jl:75`).
   The macro puts the `Dict` into the code. After the store and the read it has the same
   items in another order of slots.
3. **1 line: the global name `#__main_is_entrypoint__#` of `ClaudeCodeACP` is absent with
   stored forms.** The macro `Base.@main` evaluates code in the module while it expands.
   The stored form is the result of the expansion, so the side effect does not occur
   again. A macro with a side effect at expansion time is not safe to store this way.

What a process must do beside the evaluation of the stored forms. Each line is a fact that
the probe needed for an equal program:

1. Set two counters before each form: the counter of the module for the names of anonymous
   functions and closures, and the counter of `gensym`. With no set, a form that makes
   code when it runs takes a name that a later stored form holds. The module counter is a
   field of the module object with no function to set it. The probe writes the memory.
2. Do what the load of Julia does around a package: give the module that holds the root
   modules the identity of the package, set the path of the package, make the root module,
   and run the package callbacks after it.
3. Run `__init__` of each module when the outermost module ends, in the order in which the
   modules ended.
4. Evaluate each step in the newest world, because a global name has a world age.
5. Keep the nest of `include`: a form that calls `include` when it runs reads the forms of
   the next file from the store.
6. Load the umbrella package `Projectured` after each other package. When it loads, its
   package callback loads each package of the environment that is not loaded.

Not proven:

1. A change of one form in a loaded program. The test makes a whole program from stored
   forms. It does not replace one form.
2. The six extension modules of `ProjecturedIntegrations`. No way of the probe loads them.
3. The other test suites. Only the fast parts of the kernel suite and of the JSON suite ran
   in a process from stored forms, and `test_supervised_runs` did not run.
4. A store that another worktree or another build of Julia reads. The record and the read
   were in the same worktree on the same build.
5. An object with an identity that two forms share (fact 7).
6. The cause of the time of the lowering (fact 2). A load from text on stock Julia 1.13.1
   is not measured with the same probe.

One more fact, on a test run in the process of the probe: `test_editor_held_frames` has 18
checks and `test_kernel_frame_guards` has 10, against 56 and 13 in the record of `main`.
The counts are the same from text and from stored forms, with no failure, so the cause is
the run in one process and not the stored forms.

What this means for the design (a proposal of the session, not decided):

1. The lowered form can be the stored unit of a top-level form (decision 8, rule 4a).
2. The equality of two lowered forms must not read the number in the name of a local
   variable of a macro, or the system must own that counter too.
3. A form whose macro has a side effect at expansion time, and a form that lowers code
   when it runs, need a rule. The first kind is 1 form of 36,279. The second kind is 8 % of
   the forms.
4. A load from stored forms is not a start for the user or for an agent: 37 s to 44 s for
   all packages, and no machine code. It is a way to make the loaded program once, which a
   copy or an image then keeps.

Method: `tool/probe-lowered-forms.jl` of projectured-julia. Run it with
`julia --startup-file=no --threads=1 --project=environment/all tool/probe-lowered-forms.jl record <folder> --dump --late Projectured <packages>`,
then `replay <folder> --dump --test ProjecturedJSONTest test_json`, then
`compare <folder>/record.dump <folder>/replay.dump --locals`.

### 12.23 The result of P5 (measured 2026-12-03)

The claim holds for an edit of function bodies: Julia ends the typed code of each caller
above the edit, and almost each of these callers gets the same typed code again. In 17 of
the 18 commits that reach code of the workload, the probe finds 0 to 7 callers with new
typed code, where Julia ends the typed code of 2 to 41,164 callers. Three facts came out
that the design must handle, and seven parts are not proven.

Measured on Julia 1.15.0-DEV.911 with the series (`d7634dd080`), on projectured-julia
`f06ac5df7`, with the environment `environment/all` and one thread. One process loads the
124 packages from text (200 s to 250 s) and runs a workload, so that it holds typed code and
machine code: the fast parts of the suites of the kernel (86 parts), JSON (23), Markdown
(12), reStructuredText (8), math (4), pivot (11), sequence chart (9) and chart (8), and 25
chosen parts of the platform suite. That is 196 parts and 10,789 checks, with no failure.
The process holds 6.1 GB to 6.4 GB before the first edit.

The edits are commits of the history. Of the last 400 commits that change a file under
`source`:

| Commits | What the commit changes |
| --- | --- |
| 204 | a form that defines no function, such as a type, a constant or an `export` |
| 125 | a function comes or goes, or its signature changes |
| 54 | only the code of function bodies; 21 of them have the same functions at the tested commit, and 33 changed again later |
| 15 | a source file comes or goes |
| 2 | only a docstring, or a file that is gone at the tested commit |

For each of the 21 commits, the probe makes three edits in the process. **Back** evaluates
the functions of before the commit. **Forward** evaluates the functions of the commit: this
is the real edit. **Control** evaluates the functions of the commit again, which changes no
code. The **cone** of an edit is each method instance whose typed code Julia ends: the
instances of the edited functions, and each caller above them. For each caller, the probe
infers the typed code after optimization in the world before the edit and in the world after
it, and compares the two texts with no line number. After each edit it gives each member of
the cone its typed code again.

The forward edit of each commit, in the order of the size of the cone:

| Commit | Functions | Cone | Callers | New | New in a name only | New in the control | With machine code | Of these new |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `87867bd46` | 2 | 41,735 | 41,164, of which 10,000 compared | 7 | 0 | 0 | 14,424 | 177 |
| `c675b7aec` | 1 | 1,646 | 1,643 | 0 | 0 | 0 | 581 | 2 |
| `71376740f` | 6 | 526 | 520 | 3 | 0 | 3 | 269 | 6 |
| `3d224f547` | 6 | 288 | 7 | 0 | 0 | 0 | 34 | 30 |
| `88d5a916d` | 2 | 214 | 171 | 57 | 34 | 0 | 82 | 25 |
| `b86d5551c` | 2 | 124 | 118 | 1 | 0 | 0 | 81 | 4 |
| `f002fcf3f` | 2 | 105 | 105 | 0 | 0 | 0 | 72 | 0 |
| `62a0f2121` | 2 | 53 | 41 | 0 | 0 | 0 | 34 | 9 |
| `5d973238a` | 1 | 42 | 39 | 0 | 7 | 0 | 24 | 2 |
| `6ce00c76e` | 4 | 39 | 7 | 0 | 0 | 0 | 27 | 22 |
| `bffbff7ac` | 2 | 35 | 21 | 0 | 0 | 0 | 21 | 7 |
| `35bbdc09f` | 1 | 29 | 22 | 0 | 0 | 0 | 8 | 3 |
| `447a39704` | 8 | 29 | 21 | 0 | 0 | 0 | 11 | 4 |
| `513426395` | 1 | 19 | 15 | 3 | 0 | 0 | 6 | 4 |
| `59627a4ad` | 1 | 17 | 14 | 0 | 0 | 0 | 6 | 1 |
| `e50f0b7be` | 1 | 9 | 6 | 0 | 0 | 0 | 6 | 3 |
| `1c3521931` | 2 | 4 | 0 | 0 | 0 | 0 | 4 | 4 |
| `e2f67864e` | 2 | 2 | 2 | 0 | 0 | 0 | 2 | 0 |
| `9b0fc31e4`, `ecd1b8985`, `8f570904e` | 1 each | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

"New" is a caller whose typed code differs in more than a generated name. "New in a name
only" is a caller whose typed code differs only in the number of a generated name (fact 6).
"Of these new" counts the instances of the edited functions and the new callers that had
machine code.

1. Julia ends the typed code of 43,916 callers in the 18 commits that reach code of the
   workload. The probe compared 12,752 of them. 68 have new typed code because of the edit,
   and 57 of the 68 are in one commit. 41 more differ only in a generated name.
2. A new caller is at the first or the second call above the edited function. This holds
   for each of the 68. The cone goes up to 50 calls.
3. The largest cone is the edit of two functions of the kernel (`87867bd46`, in
   `DocumentMacro.jl` and `ReferencedDocument.jl`): 571 instances of the two functions and
   41,164 callers, of which 14,424 instances had machine code. Of 10,000 callers taken at
   random, 7 have new typed code, and 0 in the control. Three more runs gave 11, 10 and 17
   of 10,000. That is 30 to 70 of the 41,164 callers.
4. The time for that edit, on this build. The inference of each member of the cone again
   takes 47.6 s (47 s to 59 s in five runs). The inference of the 578 instances that are
   new takes 0.04 s. The machine code of the 177 new instances that had machine code takes
   0.09 s. The machine code of 3,405 callers with the same typed code takes 165 s and makes
   5,653 pieces, because a compile of a function also compiles what it calls: 29 ms for a
   piece. For all 14,424 pieces that gives about 420 s. The last number is a calculation.
5. One commit does not fit the low numbers (`88d5a916d`): 57 of its 171 callers have new
   typed code. It edits a function with keyword arguments that Julia copies into its
   callers. The 57 are at the first call (46) and at the second call (11). This is what
   the claim says: a change goes up as far as the body was copied.
6. A function that Julia makes by itself gets a new identity at each evaluation of the
   form, also when the text is the same. Three forms of this came out. The body function of
   keyword arguments gets a new name from the counter of the module (`#f#12`). A closure in
   a named function gets the first free name (`#f##8`, then `#f##12`), and its type is a new
   type. The typed code of a caller holds the worlds of the name of such a function. So a
   caller that holds a copy of the code differs in the control too: 98 callers in two
   commits. With the counter of the module set back before the evaluation, as P3 does, the
   body function keeps its name; the closure does not.
7. The typed code of a caller is not a function of the program alone. In
   `_start_editor_task` the call `Task(::Any, ::Int64)` is a copy of the body in one
   inference and a call in the next, with no change of the program. Julia makes the copy
   only when its cache holds the source of the callee at that time. This gives 3 callers
   with new typed code in the control of `71376740f`, and 1 of 10,000 in one run of the
   kernel commit.
8. A caller can be in the cone with no instance of the edited function below it. For
   `f002fcf3f` Julia ends the typed code of 105 callers and the edited functions have no
   instance: the callers asked the method table for a call that the new method can match.
   Each of the 105 has the same typed code.
9. Where the callers have the same typed code, the compile is the cost that the claim
   removes: 72.8 s for 263 instances against 0.05 s for the 6 new ones (`71376740f`), and
   11.1 s for 579 against 0.004 s for 2 (`c675b7aec`). Where a large function holds a copy
   of the edit, the new code is the cost: 29.4 s for 4 instances of `513426395`, one of
   which is the test function `test_external_agent_turn`.
10. The master of Julia has a store of machine code on disk since 2026-11: the JIT keeps
    each compiled object in the depot under the content of its LLVM code (`src/objcache.cpp`,
    on by default, off with `JULIA_OBJCACHE=0`). It is not a part of the series. With the
    store off, the workload takes 1,103 s and with a filled store 478 s. For the kernel
    commit, the machine code of the callers with the same typed code takes 251 s for 5,765
    pieces with the store off (43.5 ms for a piece, about 630 s for all 14,424).
    With the log of the store, the load and the workload ask the store 40,971 times and
    each answer is a hit. The compile after the forward edit asks 3,961 times, with 1,840
    hits and 2,121 misses. The misses are the larger objects (51 MB against 15 MB), and
    their compile takes 144 s of the 173 s. Each compiled caller has the same typed code,
    so the LLVM code of a caller holds a thing that the edit changes. The cause is not
    checked.
11. Three of the 21 commits have an empty cone: the workload does not use the function. The
    size of a cone is the typed code that the process holds, so each number here is for
    this workload.
12. Each edit adds code to the process. The three edits of the kernel commit, with the
    compile, bring it from 6.2 GB to 12.9 GB.

Not proven:

1. An edit that is no edit of function bodies. 346 of the 400 commits add or remove a
   function, or change a type, a constant, a macro or an export.
2. The application and the whole test suite. The workload is 196 fast parts, so a cone here
   is smaller than the cone for all that the system must keep ready.
3. That equal typed code gives equal machine code. The probe compares the text of typed
   code. It did not compare machine code, and it did not use the store of the compiler
   server. The JIT of Julia does not give equal LLVM code for 54 % of the compiles of
   callers with equal typed code (fact 10).
4. The time of the system. The times are those of the inference and of the JIT of Julia in
   this process, for the instances that are new.
5. Which callers hold a copy. The edges that Julia keeps do not tell a copy from a call, so
   the probe infers each member of the cone to find the new ones. A system that infers only
   where a copy was made needs that fact, and no part of this test gives it.
6. A function that a macro calls. One of the two functions of the kernel commit is in
   `DocumentMacro.jl`. The probe does not expand again the forms that used the macro.
7. Stock Julia 1.13.1.

What this means for the design (a proposal of the session, not decided):

1. Rule 2 of decision 5 holds on real code: the equality of typed code removes more than
   99.9 % of the cone of the kernel commit.
2. The system must own each name and each type that a form makes by itself, and not only
   the counter of the module (decision 4). If not, an evaluation of a function with
   keyword arguments or a closure gives new typed code in each caller that holds a copy.
3. The key of typed code must not hold the worlds of a name, and the inference of the
   system must not depend on what its cache holds (fact 7).
4. The system must record which bodies a typed code copied (not proven 5). With that, an
   edit of the kernel commit needs under 1 s of inference and compile for what is new,
   against 48 s of inference and 420 s to 630 s of compile for the whole cone.

Method: `tool/probe-edit-cone.jl` of projectured-julia, which takes the load from
`tool/probe-lowered-forms.jl`. Run it with
`julia --startup-file=no --threads=1 --project=environment/all tool/probe-edit-cone.jl measure <folder> --commits 400 --compile 100000 --late Projectured --test ProjecturedKernelTest test_kernel --skip test_supervised_runs <more suites> <packages>`,
and with `--compare 10000 --commit 87867bd46` for the kernel commit.
`tool/probe-edit-cone.jl list --commits 400` gives the table of the commits.

## 13. The sources follow the design (2026-12-10)

The first hard fact of 12.6 is a fact of the language: a top-level form can run any code. It
is not a need of our programs. On 2026-12-10 the owner asked what the sources of projectured
and of omnet must change so that the incremental compile gets much simpler and always
succeeds. The plans are `plan/pending/the-top-level-of-the-sources-only-declares.md` here and
in omnet-julia, and the sections 3.13 and 3.14 of
`plan/pending/the-compiler-server-meets-its-requirements.md` in CompilerServer.jl.

The answers of the owner, 2026-12-10:

- **A table that parts fill:** "way 2, a method for each part". The question was whether the
  function that makes a table names each entry itself, or each part adds a method that the
  function reads. This is the declared table of rule 3 of decision 3, for each table of our
  code.
- **Global state:** "What if we move all global state into data structures filled in by
  functions and used by the editor, etc. so no global state at all?"
- **The outside packages:** "we can assume the base image contains all external dependencies
  which are not developed as part of projectured or omnet. We don't have to support following
  the changes in these packages and can simply rely on the base image." This is decision 9.
- **The modules:** "I'm not even sure having the modules are useful for an AI, I kinda feel
  like it's for the human to read and write code efficiently". Then, to the question whether
  the modules inside a package go in the plan of the sources: "they stay until the linked
  document exists".
- **A global value that holds only data:** "a type that can not change". So a global value of
  a type that can change in place is state, and a guard can find it with no guess.
- **Git:** "The code would still be in a git repository and changes would still be tracked
  there."

What this changes in the design, as a proposal of the assistant:

1. With such sources, rule 2 of decision 3 has no case in our code: no form changes an object
   that a form before it made. The definition of a form is then what the form declares, and
   the record of what a running form wrote is needed only for the sources of other people.
2. The program of decision 4, a map from each slot to its definition, can have a second form
   for a person and for an assistant: a document of the editor, with the packages, their
   declarations, and in each declaration the bound code of
   `bound-julia-code-stores-each-name-once.md`, where each use holds its definition. The owner,
   2026-12-10: "I like your idea of the projectured document structure". One declaration of
   that document is one form and one slot.
3. Git holds the plain `.jl` files. The reader and the bind make the document from them, and
   the printer writes a changed declaration back into its file. An assistant changes the
   program by operations on the document: it finds a declaration, lists the users of one,
   replaces one with new Julia text, renames one at its one place. A person can still edit a
   file, and the system reads the tree at each request (decision 10).
4. This document has no plan yet. It stands on the plan of bound Julia code, and it comes
   after the plans of the sources.
