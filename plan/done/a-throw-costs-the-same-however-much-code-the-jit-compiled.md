# A throw costs the same however much code the JIT compiled

A change of Julia, for JuliaLang/julia issue #65482. It goes to Julia `master` as a pull request
from the fork `levy/julia`, after the owner approves the push. The work is in a worktree of
`../julia` on the branch `unwind-regions`, from `upstream/master` `d1e406a112` (2026-12-04).

## 1. The problem

A caught exception, `backtrace()` and each sample of the profiler walk the stack with libunwind.
For each frame, libunwind first walks a list that holds one entry for each object that the JIT
linked. So the time of a frame grows with the number of compiled objects. Measured for the issue
(Linux x86-64, one thread, a throw through 200 frames): 0.54 ms with no extra compiled function,
128 ms after 40,000, and 518 ms after 80,000 on 1.13.1; 0.34 ms and 262 ms on `master`.

In this repository the problem made a click walk of the catalog 4 times slower in a worker that
compiled much code (plan `a-reference-that-does-not-reach-throws-nothing`, §3). That plan removed
the throws of the reference walks. A throw anywhere else keeps the cost.

## 2. The words of this plan

- **entry**: one `unw_dyn_info_t` in the list of libunwind (`_U_dyn_register`).
- **table**: the sorted array of `unw_table_entry` of an entry, one row for each function. A row
  holds the start of the function relative to the start of the entry, and the place of its FDE
  relative to `segbase`; both are 32-bit.
- **region**: an entry that holds the functions of many objects, which lie one after the other.

## 3. What exists (`upstream/master` `d1e406a112`)

- `register_eh_frames` (`src/debuginfo.cpp`, from line 1507) makes one entry for each object, with
  the format `UNW_INFO_FORMAT_IP_OFFSET`, and calls `_U_dyn_register` in `jl_profile_atomic`. No
  entry is ever removed: `deregister_eh_frames` removes only the frames of libgcc.
- JITLink is used on all platforms (`src/jitlayers.h:61`). Its memory manager
  (`src/cgmemmgr.cpp`, from line 52) reserves blocks of 2^20 bytes on 64-bit and places the
  objects in a block one after the other, the code and the read-only data (the `.eh_frame` too)
  in the RX part, until the block is full. An object larger than a block gets pages of its own.
- libunwind 1.8.3 (`LibUnwind_jll` 1.8.3+1; the same on libunwind `master` of 2026-12-03):
  - `local_find_proc_info` (`src/mi/Gfind_dynamic_proc_info.c`) walks the list from its head and
    uses the first entry whose range holds the address. It takes no lock.
  - `_U_dyn_register` puts a new entry at the head of the list, under a mutex.
  - `dwarf_search_unwind_table` reads `table_data`, then `table_len`, does a binary search, and
    answers `-UNW_ENOINFO` when no function of the table holds the address.
  - `fetch_proc_info` (`src/dwarf/Gparser.c:467`) then searches the loaded libraries. These do not
    hold JIT code. So when the first entry that holds a JIT address does not know its function,
    the backtrace stops at that frame.
- A walk of the stack on Linux takes no lock (`src/stackwalk.c`, only Windows takes
  `jl_lock_profile`). `jl_profile_atomic` stops the profiler and the signals of the thread that
  registers, but not a throw on another thread. So a reader can read an entry while another
  thread changes it.

## 4. Decisions proposed

- **P1. A region for objects that the memory manager placed one after the other.** An object
  whose code starts at or above the end of a region, and close to it, adds its rows at the end of
  that region's table, and the region's end grows to the end of the object. An object that fits
  in no region starts a new region.
- **P2. A region never moves its start and never reorders its table.** A row is written before
  `table_len` grows, and `table_len` grows before `end_ip`, each with a release store. A reader
  that sees the new end also sees the new rows; a reader that sees the old values sees a valid
  shorter table. Nothing is freed or reallocated, so no reader holds a freed pointer.
- **P3. A table has a fixed capacity.** A full region takes no more rows, and the next object
  starts a new region above it. A table that grows by a new array could be read with the old
  array and the new length.
- **P4. An object that can not join a region gets its own entry, as today.** That is: its code
  starts below the end of the region it lies in (two threads linked out of order), its rows do
  not fit the 32-bit offsets of the region, or the region would grow over the start of another
  entry. Its entry is newer than each region that holds its addresses, so libunwind finds it
  first.
- **P5. A region never grows over another entry, and a new region never starts inside one.**
  This keeps the rule of §3: the first entry that holds a JIT address knows its function.
- **P6. The rows of one object are sorted by start before they are added.** The code of today
  assumes that the FDEs of an object come in order of address.
- **P7. The change stays in `src/debuginfo.cpp`.** It needs no change of libunwind and no change
  of the memory manager: the order of the addresses comes from the objects themselves.
- **P8. The PR text follows the rules for an upstream text:** the problem first, the numbers,
  the tests, 10 to 30 lines, one line per paragraph, and one line of AI disclosure.

## 5. Steps

Do the work in the worktree `../julia-unwind-regions`. Run each build and each test in a job of
`bounded-run`. Make one commit for each step that changes Julia.

- [x] 1. **The baseline.** Make the worktree from `upstream/master`, build it, and run the script
  of the issue. **Done when:** the build passes and the table of the script on this build is in
  this plan.

  **Done** 2026-12-04. The build took 7 min (the compiled files of `../julia-master` were in the
  cache). The script is `/var/tmp/julia-unwind-regions-scratch/measure.jl`: the script of the
  issue, plus the frames of each throw, the entries in the list of libunwind, and whether a
  backtrace through a function compiled before all others names it. One thread:

  | functions | ms per throw | frames | entries | early frame found |
  | --- | --- | --- | --- | --- |
  | 0 | 0.39 | 224 | 9 | yes |
  | 10,000 | 23.66 | 223 | 10,015 | yes |
  | 20,000 | 61.27 | 223 | 20,015 | yes |
  | 40,000 | 129.64 | 223 | 40,015 | yes |
  | 80,000 | 243.68 | 223 | 80,015 | yes |

  Each compiled function adds one entry: the JIT links one object for each.
- [x] 2. **The regions (P1-P7).** Change `register_eh_frames`, and add a test to
  `test/backtrace.jl`: after many compiled functions, a backtrace through a function that was
  compiled before them names that function. **Done when:** the build has no new warning,
  `test/backtrace.jl`, `test/stacktraces.jl`, `test/exceptions.jl` and the tests of `Profile`
  pass, and the static analysis of `src/` that the skill `c-static-analysis` names passes.

  **Done** 2026-12-04, commit `64c5238b3d` on `unwind-regions`, with no `Assisted-by` trailer
  (see §7). The design as built:
  - `register_eh_frames` collects one `EHFrameFunction {start, end, fde}` for each FDE, sorts
    them by start (P6), and calls `register_unwind_functions` in `jl_profile_atomic`.
  - `register_unwind_functions` keeps a `std::map` of **claims** under its own `std::mutex`,
    taken inside `jl_profile_atomic`. A claim is a range that holds one or more of our entries;
    no two claims overlap. A claim can hold a region that can grow at its end.
  - An object that lies in a claim, or overlaps one, gets an entry of its own (P4). If it is not
    fully in one claim, `claim_unwind_range` makes one claim of it and of each claim that it
    overlaps, and no region can grow at the end of that claim.
  - Else the object joins the region of the claim below it if the gap is at most 64 KiB
    (`unwind_region_max_gap`), the table has room (`unwind_region_rows` = 16,384 rows, 128 KiB),
    and the offsets fit in 32 bits. Else it starts a new region and a new claim.
  - An append writes the rows, then `__atomic_store_n(&table_len, …, __ATOMIC_RELEASE)`, then the
    same for `end_ip` (P2). libunwind reads `table_len` before the rows, and the index of each row
    that it reads comes from `table_len`, so the order holds on AArch64 too.
  - The `jl_profile_atomic` lock alone does not exclude a second writer: `jl_lock_profile_wr`
    returns 0 without a lock when the thread holds the read lock. So the claims have their own
    mutex.

  Results: the build has no warning. `make test-backtrace test-stacktraces test-exceptions
  test-Profile`: 57 pass and 8 broken (the 8 markers of the file on `master`), 193, 70, and
  20,429 pass and 2 broken; no fail, no error. `make -C src analyze-debuginfo` (clang-sa,
  clang-sagc, clang-safety, clang-tidy): no warning, no error.

  After the review (§7) the test asks libunwind directly, and the commit is amended. The same
  results again: 57 + 8 broken, 193, 70, 20,348 + 2 broken (the count of `Profile` changes from
  run to run: its checks come from samples); the new test alone on 4 threads, 12 pass; the
  analysis, nothing. The new test fails 12 of 12 on a build that registers nothing. The stress
  script (`/var/tmp/julia-unwind-regions-scratch/stress.jl`), which now also asks libunwind
  directly: 8 tasks compiled 32,000 functions on 10 threads while 2 tasks made 151,040 checks,
  and libunwind knew each frame.
- [x] 3. **The measure.** The script of the issue on the build of step 2, beside step 1, and the
  number of entries in the list of libunwind after 80,000 functions. **Done when:** a throw after
  80,000 functions takes no more than 2 times its time with none.

  **Done** 2026-12-04. The same script, one thread, `master` `d1e406a112` and the branch:

  | functions | ms per throw, master | ms per throw, branch | entries, master | entries, branch |
  | --- | --- | --- | --- | --- |
  | 0 | 0.39 | 0.37 | 9 | 1 |
  | 10,000 | 23.66 | 0.44 | 10,015 | 3 |
  | 20,000 | 61.27 | 0.34 | 20,015 | 6 |
  | 40,000 | 129.64 | 0.34 | 40,015 | 12 |
  | 80,000 | 243.68 | 0.35 | 80,015 | 23 |

  Each throw has 223 frames on both builds, and the frame compiled first is found on both. **These
  two columns prove nothing:** when libunwind does not know a JIT function, it falls back to the
  chain of frame pointers (`src/x86_64/Gstep.c:129`), and all JIT code keeps frame pointers. A
  build that registers nothing (a `return;` at the start of `register_unwind_functions`) also
  gives 223 frames and finds the early frame, with 0 entries and 0.13 ms per throw. The evidence
  is the count of entries, and `/var/tmp/julia-unwind-regions-scratch/proc-info.jl`, which asks
  `_ULx86_64_get_proc_info_by_ip` (no fallback) for each JIT frame of a throw: on the branch
  libunwind knows 11 of 11 before 40,000 functions and 13 of 13 after them; on the build that
  registers nothing, 8 of 11 and 8 of 13 (the 8 are frames of the system image). A region holds
  about 3,500 functions: one block of the memory manager.

  With threads that link at the same time (`stress.jl`, 8 × 500 functions for each thread, 2
  tasks that throw): 4 threads, 16,000 functions, 67 entries, 0.36 ms per throw; 10 threads,
  40,000 functions, 2,635 entries, 0.92 ms per throw. The objects that come out of the order of
  their addresses get entries of their own (P4), so many threads that compile at full speed keep
  part of the cost. That is still about 140 times less than `master` after 40,000 functions. The
  final stress run (8 compile tasks, 32,000 functions): 2,533 entries, 0.93 ms per throw.
- [x] 4. **The texts.** The commit message and the PR text (P8), in this plan. **Done when:** the
  owner has the text; nothing is pushed.

  **Done** 2026-12-04: the owner has the texts. Nothing is pushed; the push to `levy/julia`, the
  trailer and the PR are the owner's (§7).

  The commit message is that of `53cec10b02` (`git -C ../julia-unwind-regions log -1`). The PR
  title is its first line: "Share one libunwind entry between JIT objects that lie one after the
  other". The PR text:

  ````markdown
  Fixes #65482.

  A caught exception, `backtrace()` and each sample of the profiler unwind with libunwind, which walks its list of dynamic entries for each frame. `register_eh_frames` registered one entry for each object that the JIT linked, so each frame got slower with each compiled function.

  Now the objects that the memory manager placed one after the other share one entry, a region. A new object writes its rows after the last row of the region's table; then the region publishes the new length of its table and then its new end, with release stores. The start, the segbase and the table of a region never move, so a stack walk on another thread, which takes no lock, reads a valid table. libunwind reads the length before the rows and takes the index of each row from it, so this holds on weakly ordered CPUs too. Only a thread with an address in the new object needs the new end, and that thread ran the new code, which the JIT publishes after the registration.

  A region grows only over a gap of at most 64 KiB, and never over the range of another entry. An object that can not join a region gets its own entry, as before, for example when another thread linked an object at a higher address first. That entry is newer, so libunwind finds it first.

  The script of #65482 (Linux x86-64, one thread, a throw through 223 frames):

  | functions compiled | master d1e406a112 | this PR | entries, master | entries, this PR |
  | --- | --- | --- | --- | --- |
  | 0 | 0.39 ms | 0.37 ms | 9 | 1 |
  | 10,000 | 23.66 ms | 0.44 ms | 10,015 | 3 |
  | 20,000 | 61.27 ms | 0.34 ms | 20,015 | 6 |
  | 40,000 | 129.64 ms | 0.34 ms | 40,015 | 12 |
  | 80,000 | 243.68 ms | 0.35 ms | 80,015 | 23 |

  When many threads link at the same time, some objects come out of the order of their addresses and keep an entry of their own: 10 threads that compiled 40,000 functions left 2,635 entries and 0.92 ms per throw; 4 threads and 16,000 functions left 67 entries and 0.36 ms.

  `test/backtrace.jl` gets a test: libunwind knows the functions of the frames compiled before, between and after many other objects, also when tasks on other threads compile. The test asks `unw_get_proc_info_by_ip`, because a backtrace that misses a function falls back to the chain of frame pointers and still names the frames; on a build that registers nothing the test fails 12 of 12. `backtrace`, `stacktraces`, `exceptions` and `Profile` pass, and `make -C src analyze-debuginfo` reports nothing. A stress run compiled 32,000 functions on 8 threads while 2 threads asked libunwind 151,040 times for the function of a frame, and libunwind knew each one.

  Written with Claude Code (Claude Opus 5.5): the design, the code, the test and the measurements. I reviewed all changes before I opened this PR.
  ````

  **The answers of the owner, 2026-12-04:** no `Assisted-by:` trailer; push the branch
  `unwind-regions` (pushed to `levy/julia` the same day, `53cec10b02`); and "we should land this
  change on the julia branch we use for compilation and running", which is `merged-next` in
  `../julia-merged-next` (1.13.4; the juliaup channel `merged` of the main checkouts). Steps 5 and
  6 do that.

- [x] 5. **The fix on `merged-next`.** Make the worktree `../julia-merged-unwind-regions` (branch
  `merged-unwind-regions` from `merged-next` `d710312159`), cherry-pick `53cec10b02`, build it
  there, and run `backtrace`, `stacktraces`, `exceptions`, `Profile` and the script of the issue.
  **Done when:** the tests pass as on `master` and the script shows the few entries of step 3.

  The cherry-pick is `fe67982d06`. One part of `src/debuginfo.cpp` conflicted only in its context
  (`new unw_dyn_info_t;` on the fork), and the side of the fix was taken. `merged-next` has no
  change of `src/`, `base/` or `stdlib/` since its build of 2026-11-24, so the land changes only
  `libjulia-codegen`, which holds `debuginfo.cpp`. The system image and the caches of the
  standard libraries do not depend on it, so no store needs a new whole build.

  **Done** 2026-12-04. The build (8 min, 11.3 GB peak) gives no new warning. `backtrace`,
  `stacktraces`, `exceptions` and `Profile` give 20,437 pass, 9 broken, 0 fail, 0 error; the new
  test passes 12 of 12 on 4 threads. The script of the issue, on one thread:

  | functions | ms now | ms with the fix | entries now | entries with the fix |
  | --- | --- | --- | --- | --- |
  | 0 | 0.41 | 0.38 | 210 | 74 |
  | 10,000 | 15.71 | 0.37 | 10,217 | 75 |
  | 20,000 | 65.60 | 0.38 | 20,217 | 77 |
  | 40,000 | 125.27 | 0.39 | 40,217 | 80 |
  | 80,000 | 255.47 | 0.40 | 80,217 | 88 |

  The stress script on 10 threads: 32,000 functions, 108 entries, 0.38 ms per throw, 1,256,896
  checks, 0 misses.

  A fact of the fork: on 1.13, x86-64 links with RuntimeDyld (`RTDyldMemoryManagerJL`), not with
  JITLink as `master` does. Its allocator puts each section in the first free place of any block,
  so objects come out of the order of their addresses even on one thread; at the start, 2 entries
  lay inside the range of a third. This gives the 74 entries at the start, and the claims handle
  it: each such object gets its own, newer entry. The growth after 80,000 functions is 14
  entries.
- [x] 6. **The land.** Fast-forward `merged-next` to the commit of step 5. Replace
  `usr/lib/libjulia-codegen.so.1.13.4` of `../julia-merged-next` with the built one by a copy and
  an atomic rename, never a `make` there: a process can start from that tree at any time. Check
  that `julia +merged` starts, loads `REPL`, `Pkg` and `Test` with no precompile, and gives the
  few entries. **Done when:** `julia +merged` holds the fix; the push of `merged-next` to
  `origin merged` and `origin merged-next` waits for the owner.

  **Done** 2026-12-04 14:19. `merged-next` is `fe67982d06`. The land replaced
  `usr/lib/libjulia-codegen.so.1.13.4` and `src/debuginfo.o` with those of the built worktree, each
  by a copy and a rename, so `make -n -C src release` builds nothing. `julia +merged` gives 1.13.4,
  loads `REPL`, `Pkg` and `Test` in 0.47 s with no precompile, passes the new test 12 of 12 on 4
  threads, and holds 4 entries at the start. A process that ran before the land keeps the old
  library until it stops. The worktree `../julia-merged-unwind-regions` and its branch are
  removed. Not pushed: `merged-next` is 1 commit ahead of `origin/merged-next` (`d710312159`) and
  77 commits ahead of `origin/merged` (`89bce12ae2`); the other 76 are plan commits of the work on
  the test project builds, which touch only plan files. Both pushes are fast-forwards. On the
  word of the owner ("push both"), `merged-next` went to `origin merged-next`
  (`d710312159..fe67982d06`) and to `origin merged` (`89bce12ae2..fe67982d06`) on 2026-12-04.

  The owner, after the push: "you should also put this fix on the branch where the other agent
  works on the compiler server so it doesn't bite us there". Step 7 does that.

- [x] 7. **The fix on the Julia branch of the compiler server.** The branch is
  `pr-linked-products` in `../julia-compiler-server` (`d7634dd080`, on master `2aa7c9fd5b`), by
  the status file of CompilerServer.jl; the session "compiler redesign" works on it now, and I
  asked it which branch it uses and when its tree is free. `git merge-tree` applies `53cec10b02`
  with no conflict. That branch links with JITLink, but with the memory manager of before
  upstream #60915, so the order of the code can differ from the `master` of step 3; its frames
  come to `register_eh_frames` by the `EHFrameRegistrationPlugin`, when JITLink finalizes the
  memory, before the code can run. Build the branch with the fix in the worktree
  `../julia-cs-unwind-regions`, run the tests and the script of step 5, and then put the commit on
  the branch in the way that the other session agrees to. **Done when:** the branch of the
  compiler server holds the fix and its tests pass; the push of that branch waits for the owner.

  The other session answered: `pr-linked-products` is the only branch; the plan of the switch is
  not written; no job of it ran from the tree; I rebuild `libjulia-codegen` there myself; its
  check is `test/runtests.jl` of CompilerServer.jl with the depot
  `/var/tmp/julia-compiler-server-depot` (325 checks passed on 2026-12-01); it names the commit in
  its plan, whose first step updates `docs/julia-changes.md`.

  The pick is `122a8d4d33`. The build of the worktree `../julia-cs-unwind-regions` (6 min) gives no
  warning. `backtrace`, `stacktraces`, `exceptions` and `Profile`: 20,751 pass, 3 broken, 0 fail,
  0 error; the new test 12 of 12 on 4 threads. The script of the issue, on one thread:

  | functions | ms now | ms with the fix | entries now | entries with the fix |
  | --- | --- | --- | --- | --- |
  | 0 | 0.38 | 0.37 | 9 | 1 |
  | 10,000 | 15.16 | 0.37 | 10,015 | 2 |
  | 20,000 | 59.93 | 0.36 | 20,015 | 3 |
  | 40,000 | 121.97 | 0.38 | 40,015 | 6 |
  | 80,000 | 269.86 | 0.37 | 80,015 | 12 |

  The stress script on 10 threads: 32,000 functions, 2,437 entries, 1.1 ms per throw, 198,208
  checks, 0 misses.

  The land, 14:54: `pr-linked-products` fast-forwarded to `122a8d4d33` in `../julia-compiler-server`,
  and `make -C src` there built `debuginfo.o`, `jl_codegen_hash.inc` and `objcache.o` and linked
  `libjulia-codegen`. The hash of the codegen sources is part of the key of the object cache of
  upstream #62944 (JIT code in `<depot>/cache`), so the depot of the compiler server fills that
  cache again in its first run.

  **Done** 2026-12-04 14:57. The check of CompilerServer.jl on the tree with the fix: 325 of 325
  pass (2 min 36 s, peak 2.1 GB), as on 2026-12-01. The other session has the hash. The worktree
  `../julia-cs-unwind-regions` and its branch are removed. On the word of the owner ("Yes, push
  both branches"), `pr-linked-products` went to `levy/julia` (`d7634dd080..122a8d4d33`) on
  2026-12-04, and `main` of this repository with it.

## 6. Not in this plan

- A change of libunwind, so that its list is fast for any program. Its `master` still walks the
  list. That is a change for the developers of libunwind.
- The frames that libgcc registers (`__register_frame`). The libgcc of GCC 13 and later keeps them
  in a tree.
- 32-bit ARM, which registers `.ARM.exidx` and not `.eh_frame`.
- The text of issue #65482. It suggests a fix and has no AI disclosure, against the rules for an
  issue; a corrected text goes to the owner apart from this plan.

## 7. What the work found

- **The trailer of the commit.** Julia's `AGENTS.md` asks for an `Assisted-by: <tool> (<model>)`
  trailer on each commit that an agent makes, and says that the human opens the PR. The global
  rule of the owner forbids each attribution trailer. So `53cec10b02` has no trailer, and the
  owner decides before the push whether it gets `Assisted-by: Claude Code (Claude Opus 5.5)`.
- **The order of the two release stores.** libunwind reads `end_ip` and `table_len` with no
  order between them, so "a reader that sees the new end sees the new length" is not true on
  AArch64 by itself. What holds: the index of each row that libunwind reads comes from
  `table_len`, so a reader that sees the new length sees the new rows; and only a thread with an
  address in the new object needs the new end, and that thread ran the new code, which the JIT
  publishes after the registration. The comment in the code says this.
- **Threads that link at the same time.** Objects that come out of the order of their addresses
  get entries of their own (P4). With 10 threads that compile small functions at full speed,
  about 7 % of the objects did (2,635 entries for 40,000 functions). An append-only table can
  not take them; a fix would need a change of libunwind or of the memory manager (P7).
- **The text of issue #65482.** The posted text suggests a fix ("A possible direction"), has
  hard-wrapped lines and no AI disclosure. A corrected body is in
  `/var/tmp/julia-unwind-regions-scratch/issue-65482-corrected-body.md`, for the owner.
- **The review (a code-reviewer agent, 2026-12-04).** It found no fault in the registration: the
  lock-free readers, the rule that no region hides an older entry, the 32-bit limits and the locks.
  Its findings, and what the work did:
  - The first test proved nothing. libunwind falls back to the chain of frame pointers, so a
    backtrace names the JIT frames also when libunwind knows none of them (§5, step 3). The test
    now asks `unw_get_proc_info_by_ip` (`_UL<arch>_get_proc_info_by_ip` of the libunwind that the
    process loaded, `RTLD_NOLOAD`), on Linux x86-64 and AArch64. On a build that registers
    nothing it fails 12 of 12. The stress script asks the same function.
  - The `std::map` of the claims was a static object, which `exit()` destroys while another
    thread can still link code. It is now allocated and never freed, as the registry of the file.
  - The comment "the pages of a table that no row reached are not touched" depended on the
    allocator. It now gives the size of the table.
  - Not changed: the memory that a registration allocates is now allocated with the profile write
    lock held (before, outside it). The profiler takes no profile lock between the suspension
    and the resumption of a thread, so this can not deadlock.
