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

- [ ] 1. **The baseline.** Make the worktree from `upstream/master`, build it, and run the script
  of the issue. **Done when:** the build passes and the table of the script on this build is in
  this plan.
- [ ] 2. **The regions (P1-P7).** Change `register_eh_frames`, and add a test to
  `test/backtrace.jl`: after many compiled functions, a backtrace through a function that was
  compiled before them names that function. **Done when:** the build has no new warning,
  `test/backtrace.jl`, `test/stacktraces.jl`, `test/exceptions.jl` and the tests of `Profile`
  pass, and the static analysis of `src/` that the skill `c-static-analysis` names passes.
- [ ] 3. **The measure.** The script of the issue on the build of step 2, beside step 1, and the
  number of entries in the list of libunwind after 80,000 functions. **Done when:** a throw after
  80,000 functions takes no more than 2 times its time with none.
- [ ] 4. **The texts.** The commit message and the PR text (P8), in this plan. **Done when:** the
  owner has the text; nothing is pushed.

## 6. Not in this plan

- A change of libunwind, so that its list is fast for any program. Its `master` still walks the
  list. That is a change for the developers of libunwind.
- The frames that libgcc registers (`__register_frame`). The libgcc of GCC 13 and later keeps them
  in a tree.
- 32-bit ARM, which registers `.ARM.exidx` and not `.eh_frame`.
- The text of issue #65482. It suggests a fix and has no AI disclosure, against the rules for an
  issue; a corrected text goes to the owner apart from this plan.

## 7. What the work found
