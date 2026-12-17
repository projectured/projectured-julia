# The compile does less work

> **Status (2026-12-17):** written at the request of the owner. Not approved for implementation. No step started.

## 1. The goal

The owner, 2026-12-17: "the real problem is compilation latency, binary size, but of course speed should no be
completely sacrificed". After the measures of section 3, the owner asked for a plan for two changes:

1. **`-O1`:** a Julia process of a worktree compiles with the optimization level 1.
2. **One code for 50 methods:** each of them gets `@nospecialize` and `Base.@nospecializeinfer`, so Julia compiles it one
   time and not again for each list of argument types.

| | Gain | Loss |
|---|---|---|
| Tests and agents | about 67 % less compile work | about 7 % more instructions in code that is compiled |
| The user | a gesture that still compiles has less to compile; the image of the IDE is at most 71 MB of 1,150 MB smaller | about 5 % more instructions for a key press |

## 2. What is decided

| | Decision | Source |
|---|---|---|
| 1 | The plan has the two changes above, and not the option that strips a binary. | the owner, 2026-12-17: "yes, write the plan for -O1 and the 50 methods" |
| 2 | The work is counted in processor instructions, not in time. | the owner, 2026-12-17: "CPU instructions is fine" |
| 3 | `julia-worktree run` adds `-O1` when the command starts with `julia` and names no level, and the worktree belongs to projectured-julia. Binaries, the main checkout, CI and omnet-julia keep their level. | proposed by the assistant |
| 4 | An argument gets the mark only when it has no exact type and no type parameter. An argument that a type parameter names stays exact. | proposed by the assistant |
| 5 | The way to record and to compile the calls ahead does not change. Every list is recorded again after the marks. | proposed by the assistant; section 4 |
| 6 | The list of the methods comes from a count of the codes in an image and is fixed in section 5. Nobody adds a method during this plan. | proposed by the assistant |

**Rejected:**

- **`-O1` in the test supervisor** (`test/kernel/runner/TestSupervisor.jl`). omnet-julia uses the same supervisor, and its
  simulations are not measured at `-O1`. A package file that a process with `-O1` writes is also not valid for a
  process with `-O2`. So in the main checkout, a test would make the next REPL compile the packages again.
- **`-O1` only in the commands of the documentation.** An agent that forgets it compiles the changed packages two times,
  for the same reason.
- **`-O1` for the binaries.** An image build has one level for all its code (`src/aotcompile.cpp` of Julia reads only the
  option of the command line), so a simulation inside the IDE would get it too.
- **`@nospecialize` alone.** It saves 11 % of the compile work, against 41 % with both marks, because Julia still does the
  type inference for each list of types.
- **The marks on more methods.** With the first 100 methods, the compile work falls by 49 %, but later runs need 12 % more
  instructions. With the first 200 they need 2.8 times as many, because some of those methods run very often.

## 3. What the measures showed

Counted on 2026-12-17 with the sources of `8982cf753`, Julia 1.14.0-beta2.37, and no object cache
(`JULIA_OBJCACHE=0`). A new process defined all methods of the editor again, and then printed 20 example documents and
sent 5 keys to each one. "Later runs" is the sum of one more pass over each document.

| Configuration | Compile and first run | Later runs | Key press, JSON | New lists of types | Machine code |
|---|---|---|---|---|---|
| as today, `-O2` | 1,872 G | 2,567 M | 66.0 M | 136,294 | 55.3 MB |
| `-O1` | 1,045 G | 2,582 M | 66.2 M | 136,294 | 55.9 MB |
| 50 methods, both marks | 1,097 G | 2,717 M | 69.4 M | 79,170 | 40.6 MB |
| `-O1` and 50 methods | 626 G | 2,742 M | 70.0 M | 79,170 | 41.2 MB |

Two runs of the first row differ by 0.01 %. The loss of the 50 methods is 3 % for the document with the smallest loss and 12 % for the one
with the largest.

**The limits of these numbers:**

- The probe marked each argument of the 50 methods. The source can not do this: the named tuple of a call with keyword
  arguments can not have a mark, and decision 4 keeps some arguments exact. So step 2 counts again with the real source.
- The object cache of Julia is on in normal work. It skips the work of LLVM for code that it already holds, so `-O1` saves
  less there.
- An image build runs LLVM on many threads and also loads and writes data. No image was built with the marks.

## 4. The recorded calls

**Must the recording or the compile of the workload change? No. Must the lists be recorded again? Yes, all of them.**

The owner asked this on 2026-12-17. The test used 7 example documents and the 50 methods. "Old list" is recorded before
the marks, and "new list" after them.

| Code | List | Lines that do not resolve | Calls that compile while the program runs |
|---|---|---|---|
| without marks | old, 3,752 lines | 0 | 3 |
| with marks | old, 3,752 lines | 0 | **387** |
| with marks | new, 3,954 lines | 0 | 3 |

- **Why an old list is not enough.** Without marks, the compile of `fire_gesture_bindings` for one document type also
  compiles the methods that it calls for this type. With marks, Julia finds these methods only when the call runs. So
  each one needs a line of its own, and the old list does not have it.
- **Nothing warns about this.** A marked method still resolves from a line with exact types. So the check for a stale list
  (`PRECOMPILE_STALE_SHARE`, 10 %) counts 0 lines.
- **The mechanism works as it is.** Julia writes the declared type for a marked argument, for example
  `Tuple{typeof(M.both_marks), Any, Int64}`, and such a line compiles.
- **The new list makes less.** It makes 7,076 machine codes and 48,423 lists of types, where the old one made 8,288 and
  83,602 without the marks.
- **`-O1` changes no list.** The level has no part in which calls compile.

## 5. The 50 methods

They are the first 50 in the image of `omnet_ide` of 2026-12-16, ordered by the size of the codes and data that one code
would save. 45 functions and constructors in the source make them, because Julia makes two or three methods for a function with keyword
arguments. The sizes are upper limits.

| File | Functions | Methods | Code, MB | Data, MB |
|---|---|---|---|---|
| `source/kernel/document/DeclaredType.jl` | `_record_declared_type_mismatch!`, `_check_constructed_value`, `_check_constructed_field`, `_admit_constructed_value!`, `_report_declared_type_mismatch`, `convert_assigned_value`, the constructors of `DeclaredTypeMismatchRecord` and `DeclaredTypeMismatchException` | 8 | 0.5 | 21.3 |
| `source/kernel/projection/ProjectionTemplate.jl` | `_conditional_print`, `_mixed_print`, `_node_print`, `_sections_print`, `_dispatch_print`, `_atomic_print`, `_fixed_print`, `_inline_print`, `_make_template_iomap`, the constructor of `TemplateIoMap` | 10 | 3.4 | 6.9 |
| `source/kernel/binding/GestureBinding.jl` | `fire_gesture_bindings`, `read_bound_gesture`, `read_gesture`, `_make_binding_operation` | 7 | 2.5 | 5.6 |
| 🔒 `source/kernel/cell/CellFaultScope.jl` | `_capture_fault_scope`, the constructor of `_FaultScopedComputation` | 2 | 0.0 | 6.9 |
| 🔒 `source/kernel/cell/CellComputation.jl` | the constructor of `Computation` | 1 | 0.0 | 4.6 |
| `source/kernel/projection/ProjectionGestureBindings.jl` | `read_gesture` of a `Projection`, `read_projection_gesture` | 3 | 0.8 | 2.3 |
| `source/kernel/projection/ProjectionDefaults.jl` | `_read_level`, `read_child_intent` | 2 | 1.2 | 1.3 |
| `source/kernel/cell/ReactiveCell.jl` | `ReactiveCell{T}(value)`, `run_without_cell_tracking`, `set_cell_computation!` | 3 | 0.6 | 1.8 |
| `source/kernel/iomap/IoMapReconcile.jl` | `make_reconciled_child_iomap_cell`, `make_reconciled_child_iomaps_cell` | 2 | 0.5 | 1.0 |
| `source/kernel/document/DocumentWalk.jl` | `_walk_document!` | 1 | 0.6 | 0.6 |
| `source/kernel/selection/SelectionDefaults.jl` | `map_selection_forward` | 1 | 0.2 | 0.4 |
| `source/platform/focus/OutputSelection.jl` | `_follow_output!` | 1 | 1.0 | 0.7 |
| `source/platform/projection/higherorder/ReferenceDispatching.jl` | `print_document` | 1 | 1.2 | 0.2 |
| `source/platform/projection/higherorder/FaultCatching.jl` | `print_document` | 1 | 0.6 | 0.2 |
| `source/platform/serialization/FileSplice.jl` | `_splice_walk!` | 1 | 0.7 | 0.3 |
| `source/platform/serialization/FileCut.jl` | `_child_slots` | 1 | 0.4 | 0.1 |
| `source/platform/style/Theme.jl` | `make_theme_cell` | 1 | 0.0 | 0.6 |
| `source/platform/widget/WidgetTheme.jl` | `_themed` | 1 | 0.0 | 0.6 |
| `source/platform/appearance/AppearanceToWidget.jl` | `_make_theme_card` | 1 | 0.5 | 0.1 |
| `source/domain/math/MathDocument.jl` | the constructor `MathFunction(name, argument; …)` | 2 | 0.0 | 1.2 |

**The form of the marks:**

```julia
Base.@nospecializeinfer function _read_level(@nospecialize(read), @nospecialize(answer), @nospecialize(gesture))
```

Three cases need care:

- **A struct with no inner constructor** gets one, because the constructor that Julia makes can not have a mark.
- **`TemplateIoMap`** gets its constructor from the macro `@iomap`. If a constructor by hand does not fit the macro, the
  method gets no mark, and `_make_template_iomap` keeps its own.
- **`_check_constructed_field`** gets the mark only on `document`. Its parameters `T` and `D` stay exact, because the
  compiler drops the whole call when `T <: D`.

## 6. The steps

The work is in a worktree of projectured-julia. Each step is one commit with its tests.

- [ ] **Step 1: `-O1` in a worktree.**
  - `make_command` of `tool/julia-worktree` adds `-O1` as decision 3 says. The workers of a test session take it from
    their supervisor, because `Base.julia_cmd()` keeps the level.
  - A command that names a level keeps it. `tool/measure-compile-ahead.jl` measures what a user gets, so its command in a
    worktree names `-O2`.
  - `compile-ahead.md` (Decision 12), the testing guide and `CLAUDE.md` say it in one sentence each.
  - *Done when* a test of the tool shows the level for three commands: with no level, with `-O2`, and in a worktree of
    omnet-julia. `test_kernel` and `test_platform` give 0 unmarked `Fail` and 0 `Error` at `-O1`. A test that needs `-O2`
    is named here with its reason.
- [ ] **Step 2: the tool that counts.** `tool/measure-method-codes.jl`, which a person starts by hand, gives two reports:
  - the methods with the most lists of types in the loaded packages, as in section 5;
  - the instructions of the 20 documents of section 3, for the compile and for the later runs, and of one key press.

  It uses the hardware counters of Linux as `probe/editor-codes.jl` of giulia does, so it needs
  `kernel.perf_event_paranoid=1`. It starts its process with `JULIA_OBJCACHE=0`, because the cache gave 1,458 G in one run
  and 359 G in the next one.
  - *Done when* two runs on the code before the marks differ by less than 1 %, and the numbers are in this plan.
- [ ] **Step 3: the marks in the files that are not sealed.** 47 methods in 18 files, one commit for the kernel and one for
  the packages above it. `compile-ahead.md` gets one decision: which methods have one code, and why a mark on a method that runs
  often is wrong.
  - *Done when* the suites of `ProjecturedKernelTest`, `ProjecturedPlatformTest` and `ProjecturedMathTest` pass, and the
    limits of section 7 hold.
- [ ] **Step 4: the marks in the two sealed files.** 3 methods, with 11.5 MB of the 56.7 MB of data. **This step needs the
  permission of the owner for `CellFaultScope.jl` and for `CellComputation.jl`.** Without it, the plan ends without this step.
  - *Done when* `test_cell()` passes and the limits of section 7 hold.
- [ ] **Step 5: the lists and the images.** On the branch, before the land:
  - `record_repository_calls!()`, and then `record_application_calls!("ProjecturedBuild", "projectured")`.
  - One whole build of the binary `projectured` from `main` and one from the branch, for the sizes.
  - *Done when* `test_first_window_compiles_little` and `test_gestures_compile_little` count no more calls than on `main`
    with its own lists, and the sizes of both binaries are in this plan.

  After the land, as `CLAUDE.md` says for the lists of tests: `tool/record-test-calls.jl` for **every** test package that has a list, not only
  for those with changed files, because the marks change which calls each test compiles.

**The lists of omnet-julia** also name calls of projectured. They are recorded again in omnet-julia after the land, as a commit of
that repository: its packages, and then `record_application_calls!("OmnetIdeBuild", "omnet_ide")`. Until then, the IDE
built from `main` compiles more calls while a person uses it. So the owner decides about both lands together.

## 7. The limits

Counted with the tool of step 2, against the code before the marks, at the same level.

| | Measure | Limit | The probe gave |
|---|---|---|---|
| 1 | compile and first run of the 20 documents | at most 70 % | 59 % |
| 2 | later runs, all documents | at most 8 % more | 6 % |
| 3 | later runs, the worst document | at most 15 % more | 12 % |
| 4 | a key press in the JSON example | at most 7 % more | 5 % |

**When a limit does not hold:** take the marks away from the method that costs the most, and count again. If limit 1 and
the limits 2 to 4 can not hold together, the work stops, and the owner decides with the numbers.

## 8. The risks

- **A mark on a method that runs often makes the editor slower, and no test fails.** Section 7 finds it in this plan. Later, a person
  runs the tool of step 2, as before a release.
- **The compiler knows less about the result of a marked method,** so a caller can need a dispatch at run time. The later
  runs count this cost.
- **A test can depend on `-O2`,** for example one that compares allocated bytes. Step 1 finds these tests.
- **A list that nobody recorded again gives no warning** (section 4).

## 9. Not in this plan

- The option that drops the data of calls with no machine code from a binary (27 % smaller on 2026-11-21).
- `-O1` for omnet-julia, for CI and for the binaries.
- A warning for a list that resolves but misses calls.
