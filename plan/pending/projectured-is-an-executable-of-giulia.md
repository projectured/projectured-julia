# ProjecturEd is an executable of Giulia

> **Status (2026-12-28): the owner agreed to this way. Steps 1 and 2 are done. Step 3 has the files of all formats, and only the graph differs. The fifth test folder is with the owner.** The words of the owner on 2026-12-27:
>
> - at 01:31: "Don't develop the json editor any further. Our goal from now on is the projectured binary executable porting."
> - at 01:48: "yes to both", for this way with the lists that the converter writes, and for the start on a branch without a land
> - at 09:28: "yes to all questions, including the lands and the push", for decisions 7 and 8
> - at 10:16: "yes to both, typeof(f) in Giulia and the three messages", for decision 9
> - on 2026-12-28 at 01:57: "With aiming for projectured binary we should also aim for the test suite of projectured passing", for step 6
>
> Section 4 says which decision comes from the owner and which one is a proposal of the assistant.

## 1. The problem

The JSON editor runs as an executable of Giulia, and the owner used it in a window on 2026-12-27. But it holds one kind of document and no application around it. The program `projectured` has much more: the Files pane, tabs, dialogs,
the settings, the Help, and all kinds of documents. It exists only as a program of Julia, and the folder of its last build has 1.2 GB.

[The plan of the move](the-editor-moves-to-giulia.md) has two steps between the JSON editor and the switch: the rest of the code, and all its tests. It does not say when a person can use the whole program for the first time.
This plan answers that question.

**A first whole program does not need each method.** A store with the whole program has 25,149 definitions, and 909 of its methods only stop when something calls them (2026-12-27). So most of the program can run now.

## 2. The result

One folder, made by the same tool as the folder of the JSON editor. A person starts one file on a Linux computer that has no Julia and no Giulia:

```
projectured/bin/projectured a.json --root=.
```

The window of the application opens with the Files pane and the file. The person opens a file of each format, edits it, saves it, and closes the window.

**In the first program:** the kernel, the platform, the SDL window, and the 22 domains that the binary of Julia holds
([Project.toml](../../package/ProjecturedBuild/Project.toml)).

**Not in the first program:**

| Part | Reason | What the person sees |
|---|---|---|
| the agents and the models, the MCP server, the language server | only 36 % of the methods of the adapters can run, and they need three packages of Julia | the assistant and the server are off |
| the web window, the console and PDF | the SDL window comes first | a message |
| the parser of Julia | it is code of Julia itself | a file of Julia code opens as plain text |
| code that a person types and runs | an executable has no compiler. The owner decided on 2026-12-26 that such code is Giulia, that the server compiles it, and that the editor runs it | a message |
| tasks, the terminal and git | they start other programs, which Giulia gets with its branch `commands` | a message, until that branch is there |

## 3. What is missing

The source of this list is the code of `source/platform/application`. No run measured it yet; step 1 does this.

1. **The application finds its own parts when it runs.** It asks for all types and methods that are loaded: the backend, the domains, the renderers, the palettes and the file formats (`compute_loaded_subtypes`, `collect_method_keys`).
   An executable has no such tables.
2. **The size.** The JSON window has 7,725 definitions with its list of methods. Without the list it had 18,654, and the build stopped, because one question to the server of Giulia can use at most 4 GB. The application is larger.
3. **The start makes the text for the assistant,** also when no assistant runs. The text comes from the docstrings of all modules.
4. **The program starts itself again** to get a second thread for the window (`restart_with_window_threads!`). A program of Giulia has one thread, so this step goes away.
5. **Constants that the start computes.** Three tables have the word of the owner of 2026-12-26: `_FONT_FACES`, `_FONT_FACE_PATHS` and `_FRAME_PART_MEASUREMENT_NAMES`. The start needs five more, with the word of the owner of 2026-12-27 (decision 7).
6. **Two calls into Julia itself:** `jl_set_task_tid` in the loop of the editor, and `jl_value_ptr` in the graph of the memory.
7. **Files on disk:** `settings.toml`, `appearance.toml` and the content of the Explorer, which the program reads and writes; the fonts (14 MB). The folder `documentation` (4.1 MB) is only for the tools of the assistant, so the first program does not need it.

The C libraries are the same 16 files as those of the JSON editor.

## 4. The decisions

| | Decision | Source |
|---|---|---|
| 1 | The whole program is the goal, and the JSON editor gets no more features. | the owner, 2026-12-27 |
| 2 | The converter writes the lists of the parts when it makes the program: the backends, the domains, the renderers, the palettes and the file formats. The Julia source does not change, and the lists come from the same functions that Julia runs. | the owner, 2026-12-27 |
| 3 | The first program has the content of section 2. | proposal of the assistant; the owner saw it before the answer of 01:48 and named no change |
| 4 | A method that Giulia does not take gets a body that stops. The error shows in the program, and the program goes on. | the owner, 2026-12-26, for the JSON editor; here a proposal of the assistant |
| 5 | The program has each method that the start of the window or a test can reach. The first three trials held only the methods that a run in Julia used, and the window showed that this is not enough ([section 11](#what-the-window-of-the-third-trial-can-do)). | decision of the assistant |
| 6 | The gestures of `warm_application` are the proof. The Julia build runs them already, so both languages run the same list. | proposal of the assistant |
| 7 | The start computes `RADIX_PALETTE`, `TAILWIND_PALETTE`, `SOLARIZED_PALETTE`, `OKLCH_PALETTE` and `_IMAGE_SIZE_SOURCE` one time. This list is only a way until the branch `computed-constants` of Giulia is on its `main` and in the fixed commit of the converter. Another constant needs a new word of the owner. | the owner, 2026-12-27 |
| 8 | The first program has no text and no names of functions for the assistant. | the owner, 2026-12-27 |
| 9 | Three parts of the first program give a message such as "this part is not available yet": the memory report, formulas, and code that a person runs. All other parts work without them. Another part with a message needs a new word of the owner. | the owner, 2026-12-27 |

**Rejected:**

- **Wait until all methods can run.** Then a fault in the start of the application shows late, and nobody can use the program for a long time.
- **Lists that a person writes by hand.** They get old when a domain or a format comes.
- **A change of the Julia source for the lists.** The application must also find a package that a user loads later, and only the reflection of Julia does this.

## 5. The steps

The number of steps is fixed. Each step works on a branch. Each land needs a word of the owner.

- [x] **Step 1: the measure, only in Julia.** Done on 2026-12-27; [section 9](#9-the-facts-of-step-1) has the facts. One run of `run_application` with one JSON file, the SDL window with its driver `dummy`, no assistant, no MCP and no settings file. A second run uses the gestures of `run_window_workload`.
  *Done when* this plan has: the number of the methods for each package, each place that needs a list of section 3, each constant that the start computes, and each program of the system that the start calls.
  *Stop:* the new constants go to the owner in one list, before step 2 uses them.
- [x] **Step 2: the window without a screen.** Done on 2026-12-28 with the sixth complete trial. The converter writes the lists of decision 2. The application starts in Giulia with `WorkloadBackend`, which has no screen, and runs the gestures of `run_window_workload`.
  The work has this order, a decision of the assistant: the window opens and closes; then the gestures come one after the other, because all of them together are near the limit of 4 GB.
  *Done when* the pictures and the documents after each gesture are equal in both languages.
  *Stop:* when the build needs more than the 4 GB of one question also with the list of methods.
- [ ] **Step 3: a file of each format.** 15 types of files have a list of gestures (`make_workload_file`): open the file, click a text, type a key, save, undo, and open a new tab.
  *Done when* 14 formats give the same pictures, the same documents and the same saved files in both languages. The file of Julia code opens as plain text.
  *Stop:* a format that needs a decision about the language goes to the owner, and the others go on.
- [ ] **Step 4: one folder for a person.** The tool of the JSON editor makes the folder with the SDL window. This step also takes over the open step 4 of [the plan of the JSON editor](a-person-gets-the-json-editor-in-one-folder.md), the test of a real window at GitHub, because the JSON editor gets no more work of its own (a decision of the assistant). It also has the file of settings, the file of the appearance and the content of the Explorer. The Help needs no file, because [its texts are in the program](../../tool/converter/rule/HelpTable.jl).
  *Done when* the real keys and clicks of a virtual screen give the pictures of Julia, the program runs in a system with only the C library, and the owner tried it.
- [ ] **Step 5: the numbers.** Both programs do the same work on the same computer: size, start, memory after the first picture, the time of a key press, and the time of the build with all processors.
  *Done when* [the numbers of the JSON editor](../../documentation/evidence/json-editor-in-giulia-and-julia.md) have a table for the whole program. An exact run needs a word of the owner.
- [ ] **Step 6: the test suite of ProjecturEd passes in Giulia.** It starts after the fifth folder. The suite runs in Julia today, so it does not show that the converted code does the same. The tests of the kernel and of the platform stay with their two sessions, and this plan takes the tests of the domains: JSON first, then the other formats that the program opens. For each package, a count comes first: the test sets that pass, that fail, and that do not run. Then the cause with the most test sets gets its repair first.
  *Done when* each test set of the packages in the program passes in Giulia, or has its reason in the table.

  The table is the measure for the owner, and each run brings it up to date:

  | Tests of | Pass in Giulia | All test sets | State of |
  |---|---|---|---|
  | kernel | 479 | 656 | 2026-12-27, 46599d030 |
  | platform | 1,183 | 1,474 | 2026-12-28, 5b34b3526, Giulia 41dedcc6d |
  | JSON | 39 | 42 | 2026-12-29, 38e186df7, Giulia 30e2e582a, as each row below |
  | YAML | 10 | 10 | |
  | XML | 6 | 6 | |
  | Markdown | 27 | 29 | |
  | reStructuredText | 12 | 16 | |
  | SQL | 8 | 8 | |
  | Math | 8 | 11 | |
  | book | 2 | 2 | |
  | graph | 78 | 82 | |
  | chart | 47 | 62 | |
  | sequence chart | 44 | 47 | |
  | Mermaid | 20 | 22 | |
  | workflow | 45 | 47 | |
  | research | 57 | 63 | |
  | formula | 14 | 58 | |
  | Julia code | 41 | 87 | |
  | **the 16 formats together** | **458** | **592** | 369 on 2026-12-28; all pass in Julia |
  | SDL backend | no count yet | | |

  **The count of 2026-12-29 of the 16 formats** has the same converter (38e186df7) and the same Giulia (30e2e582a) as the counts of the kernel and of the platform. 458 of 592 sets pass, and no set that passed on 2026-12-28 fails. 11 sets need more than 1 s, and the longest needs 2.7 s. The coordinator gave the five groups. A set with more than one cause stands at the first one, so one repair does not always make its whole row pass.

  | Group | Test sets | Causes |
  |---|---|---|
  | a repair of the converter | 35, and 16 of them pass since then | 8 an empty list or dictionary whose type only Julia finds; 6 a method such as `min`, `abs` or `vcat` for these types is not in the support files; 5 `CompoundOperation(list)`; 5 a helper of the tests has no text; 5 a module as a value; 3 single causes; 3 a `.jl` file has no format in the test program |
  | on a branch of Giulia | 10 | Julia code with more than one statement (`statements-in-a-text`) |
  | no branch of Giulia | 29 | 9 comments and docstrings in Julia code; 7 a form such as `f.(xs)` or `let`; 5 a type parameter in a call that selects its method in the run; 3 dates; 2 `randn`; 1 each: a matrix, a function without a name with a variable number of arguments, the name of a field of an open type |
  | new code in the running program | 48 | 44 a formula computes its value; 2 `eval`; 2 `eval` of a method and the list of the methods. The plan is `new-code-in-a-program` of Giulia |
  | can never pass as it is | 12 | 6 the text has `module`, `using` or `import`, which the parser does not get; 6 the test compares with the parser of Julia. No set measures the memory or the layout of Julia |

  **The 29 sets whose gap has no branch in Giulia,** sorted by the number of sets (read in the plans of Giulia on 2026-12-29). Three gaps have no plan that names them.

  | Sets | Gap, with an example | Plan of Giulia |
  |---|---|---|
  | 9 | comments and docstrings in the text of code: `# c` above `x = 1` | `parse-code-gives-the-text-as-it-was-written`, step 3; approved, no code yet |
  | 5 | a type parameter in a call that selects its method in the run: "the type T in a call …" | `a-call-selects-its-method-when-the-program-runs`, step 4; approved |
  | 4 | a call and an operator with a dot: `f.(xs)`, `a .+ b` (3 sets), and a matrix (1 set) | `a-matrix-is-a-type-of-the-library`, the matrix itself and step 5; the design is approved, the build is not. One of these sets also has the operators `∈` and `∉`, for which no plan was found |
  | 3 | the time as a value: `DateTime`, `Date`, `Dates.year(t)` | only a sentence in `a-program-has-tasks-files-and-processes`, whose step 3 is to bring `DateTime` for `now()`. Nothing names `Date` or the functions of a date |
  | 2 | random numbers of the normal distribution: `randn` | the same plan: `randn` waits until a program needs it. "Giulia converter 2" writes it as a support function, so no work in Giulia is necessary for these sets |
  | 1 | a limit in the braces of a call: `Vector{<:Real}()` in a text for `parse_code` | **none** |
  | 1 | a function without a name with a variable number of arguments: `part(steps...) = …` in a function | **none** found; the plan of the values has `f(items...)` for methods only |
  | 1 | the name of a field from a value of an open type: `getproperty(study, kind.field)` | `a-field-is-found-by-its-name` is done for names of an exact type; **none** found for an open name |
  | 1 | a list from a rule without brackets: `sum(f(i) for i in 1:3)` in a text for `parse_code` | `the-language-gets-the-values-of-julia`, part 4.3.2 |
  | 1 | a short method with a `where` in a text for `parse_code`: `f(x::T) where {T} = x` | read by `parse_written_code` of the branch `written-tree`; the editor must use it (step 4 of the first plan) |
  | 1 | `let t = A + 1, u = t; u * B end` | `a-program-keeps-the-simple-forms-of-julia`, step 3; approved. The set also has a local function with a `where`, which stays refused by a decision |

  **474 of 592 sets pass with the repairs after the count** (2026-12-29, 13:34), and no set was lost. A trial put only the new texts into the store of the count and ran all its tests: the constructor for a list, `vcat` of two lists with other items, and a function of a module by its name (converter-constants 3f4e3e47e), and the rule for `.jl` files, the replacement for `_take!` of RST and the comparison of two Math trees (this branch). The next complete count must confirm the number.

  - **An RST directive without options ended the parser,** also in the program itself. The dictionary of its options is empty, and the converter does not know the types of an empty dictionary. Julia gives a `Dict{Any,Any}` there (measured), so the replacement gives it too. The converter gets no general rule: in another place, the answer of Julia can be another one, and "Giulia converter 2" asks the user first.
  - **A document of the wrong kind gives the error of Julia.** The replacement for `_convert_losslessly` stopped with an error of its own when a document had no conversion into the kind of its place. So `is_admitted_by_declared_type` stopped too, and Julia says `false` there. Now the replacement says that there is no conversion. Only a `ReferencedDocument` has one, into its document.
  - **The three single causes** (a probe in the store of the count): a list of Julia code takes a document of the wrong kind (the repair above; the set then stops at `insertable(T::Type)`, which asks for the methods of the program); `walk_part_clicks` of the platform tests has no text, because `catch_backtrace()` stands outside of the `catch` block; and a long function with keywords comes back in the short form. The short form is the decision for the formulas, and only `parse_written_code` of the branch `written-tree` knows how a person wrote the function.
  - **Three more modules have a table of their names for the tests** (a decision of the assistant): `JuliaModule`, `ResearchModule` and `WorkflowModule`. No run has them yet.

  **The 7 sets with a form that `parse_code` refuses** (tried by "Giulia macro" on 2026-12-29 with the texts of the tests): none of them passes with the branch `simple-spellings` alone. One passes with `parse_written_code` of the branch `written-tree` (a short method with `where`). Three need a call or an operator with a dot, such as `f.(xs)` and `a .+ b`, in step 5 of the plan of the matrices. One needs a list from a rule without brackets, `sum(f(i) for i in 1:3)`. One has `Vector{<:Real}()`, which has no plan. The one with `let` also has a local function with a `where`, which stays refused.

  `test_markdown_to_syntax` counts as a set that does not pass. It gives `nothing`, and a test of Giulia must give a `Bool`, so it left the program, and the run says 591 sets.

  **The second count of the 16 formats** (2026-12-28, 14:40) has a limit of 40 s for each set. No set that passed before fails now. 4 of the 369 sets need more than 1 s of processor time, and the longest one needs 2.4 s. The causes of the 222 others:

  | Test sets | Cause | Repair |
  |---|---|---|
  | 122 | the parser of Julia code | `parse_code` of Giulia, when it is on its `main` |
  | 18 | `append!(items, others)` with an own list such as `CellVector` | the library of Giulia, or a function of the converter |
  | 11 | numbers of the type `Float64` in `range` and the keyword `length` with two numbers | the library of Giulia |
  | 71 | 44 other causes with 1 to 7 sets each | in `/var/tmp/re-format-tests/count-2/causes.txt` |

  **The first count of JSON** has 40 test sets. `test_json_layering` is not one of them: it reads the source files as Julia code, so it runs only in Julia. The 14 test sets that do not pass have these causes:

  | Test sets | Cause | Repair |
  |---|---|---|
  | 5 | a list such as `[JsonString("ab"), JsonNumber(42)]`: its values have types that only the run knows | converter |
  | 2 | no text for `get_insertion_candidates` | the rules of the JSON tests take `WindowReplacements.gl` |
  | 2 | no text for `explore_position_selections`, because a test reads the constant `POSITION_NAVIGATION_KEYS` | the rules of the JSON tests name the constant |
  | 2 | the time limit of 1 second. `test_json_view_natural_row` passes in 1.3 seconds. `test_json_view_part_without_view` then stops at `get_insertion_candidates` | the test gets more test sets, or the program gets faster |
  | 1 | `make_file_tab(path, UndoBuffer)` calls the type `UndoBuffer` with one value | the rules of the editor give the count (`find_editor_counts`) |
  | 2 | `fieldnames` and `hasfield` for a type in a variable that leaves a type parameter open | Giulia: a known gap, not planned yet |

  **The first count of the 16 formats** has 590 test sets, and 260 do not pass:

  | Test sets | Cause | Repair |
  |---|---|---|
  | 120 | `parse_julia` calls the parser of Julia, and Giulia has no such parser: 44 in formula, 41 in Julia code, 35 in research | open, needs a decision |
  | 38 | the converter refuses the test itself: `range`, `joinpath` with 7 values, `names`, `exp`, `rand`, dates, a matrix | converter and rules |
  | 23 | the names of the fields of a type in a variable that leaves a type parameter open, 18 of them in research | Giulia, a known gap |
  | 17 | the time limit of 1 second | the limit is 40 seconds from the next count on, because stock Julia has none. The count names the test sets that need more than 1 second |
  | 10 | an index on the pair that `only` gives, in the tests of the themes | the support library of the converter has a method `getindex` for a pair since the merge of 862fbc91d. The form `pair_place` (a571f586d) did the same work, so it went away again. The next count shows the result |
  | 9 | checks of the Julia domain that give a wrong value. The missing parser is probably the cause | look at them after the first row |
  | 43 | 33 other causes, each with one to three test sets | one after the other |

  **The parser of Julia: three ways.** 120 test sets need it. The numbers are from 2026-12-28. The user decides.

  | Way | What it covers | What is missing |
  |---|---|---|
  | a. The package JuliaSyntax goes with the program | all 120 test sets, also the colors of the Julia code | the parser does not run yet. The trial of the session "Giulia macro" of 2026-12-27 has the numbers: Giulia accepts 434 of 555 methods (branch `julia-syntax-trial`, 731b5b44c). The assistant did not know this trial and made a second probe on 2026-12-28, with 460 of 586 definitions and the same causes |
  | b. The program calls the parser of Giulia, `parse_code` | at most the 79 of formula and research, whose texts are mostly one short expression | the branch `macro-forms` (bfbe83cc2) has `parse_code`, and it is not on `main` of Giulia. A replacement for `parse_julia` must make the document from a `Code`; nobody tried it. For whole Julia code, `parse_code` reads another language: over 24,121 definitions and statements of the editor it gives the tree of Julia for 31 %, another tree without an error for 24 %, and an error for 45 %. It drops the comments |
  | c. The small reader of the program learns numbers, names, calls and operators | at most the 79 of formula and research | the Julia code. It is one more parser, and b makes it unnecessary |

  A formula also computes with `Core.eval`, which an executable does not have. So in each way, a test set that computes a formula stops after the parse. The assistant recommends b, first for formula and research, and later for the Julia code too.

  **The formulas fit (2026-12-28).** The session "Giulia macro" gave 52 formula texts of the tests to `parse_code` (c1fc40429 on `macro-forms-land`): 51 give a tree. Only `V .* A` is an error, because Giulia has no operator with a dot. A few tests make their text while they run, so the 52 are not all texts. The replacement for `parse_julia` changes a `Code` into the document of the editor. It must know that `a + b + c` is two calls there, and that `Code` has no `QuoteNode`.

  **Most limits of b are work of other sessions** (read on 2026-12-28 in the plans and branches of Giulia; none of the three branches is on `main`):

  | Limit | State |
  |---|---|
  | `parse_code` for a program, `quote`, macro calls | built, branch `macro-forms`; the branch `macro-forms-land` prepares the land |
  | `x += 1`, `f(x) = x`, `0x1f`, `a <= b < c`; the parser keeps the written form beside the tree | built, branch `simple-spellings`; the seed and the complete tests are open |
  | `[f(x) for x in items if test]` | in work, branch `lists-in-brackets` |
  | the last value without `return`; `if`, `let` and `begin` as a value | steps 2 and 3 of the plan "a program keeps the simple forms of Julia", not started |
  | comments and the written form in the result of `parse_code` | the parser keeps both in a list beside the tree, but a `Code` does not have them. No plan found |
  | a text with more than one definition | "not in this step" in the plan of the macros |
  | `module`, `using`, `import`, `export` in a text that the program parses | **never. The user, 2026-12-28:** "I don't want module, export, imort and using in the giulia parser, that is not part of the language". The source files of the editor do not need it, because the converter reads them with the parser of Julia before the program exists. 6 of the 120 test sets give such a text to `parse_julia`, all in the Julia domain. They stay in the count as not passed, with this decision as the cause |
  | names such as `α` | "no plan" in the plan of the simple forms. None of the 41 test sets of the Julia domain has one, only the operators `∈` and `∉` |

  The user agreed on 2026-12-28 to most of this, and asked if the tests really parse modules and imports. So the plan in Giulia for the missing parts starts with the comments, which 8 test sets have in their texts, and with a text of more than one definition. The counts come from a search in the test files, not from a run.

  So the count over the code of the editor (31 %, 24 %, 45 %) must run again after these lands. JuliaSyntax stays only as the way back.

  One more fault of Giulia: it writes the type `Val{Symbol("test-book")}` into the file `numbers` of a saved program, and it does not read it again. The run renamed the symbol in the saved folder. This is fault 268.

  **One program has the tests of all the formats** (`FormatTestRules.jl`, a decision of the assistant). A program for each package needs about 55 minutes for each run, and most of this time goes into the kernel and the platform, which each of them has. The tests of the SDL backend get their own run, because they call the library.

  **A try with `append!` and `range` of Giulia** (2026-12-28, 16:38; the local branch `own-append-and-float-ranges` 3501078c3 of Giulia, in a copy of the store of the second count): **394 of the 591 sets pass.** All 18 sets with `append!` pass, and 7 of the 10 sets with `range`. The 3 others stop at an empty list without a known type (2) and at `randn` (1). No set that passed before fails.

  - **The new `:` must not fit `1:n` with an open `n`.** The branch has a method for `Union{Float64,Int}`, so the index of each such loop can be a `Float64`, and the element of a list loses its type. Ten functions stopped, and the server then ended with wrong machine code for `_al_build`. This is fault 281 of Giulia, which is on its `main` too, and "Giulia server faults" has the cause. The try has methods only for a start or a step that is a `Float64`. The branch has these methods since a65156555. So `1:2.5` has no method, and `1:step:9` with an open `step` has an open type. Seven functions had texts by hand in the try, so the next conversion must show that their first texts work.
  - **The converter writes the keyword `length` as `length_2`,** also for a function of the library. The commit dafd65b0d of `converter-constants` repairs it, and the next build takes it with the merge. The try has these texts by hand.

- [ ] **Step 7: the source of the editor has its own text again.** The branch changes 24 source files for gaps of Giulia, and some of these gaps are closed now. The session "Giulia converter" tested the first form of each file in a small program on 2026-12-28, with the converter f458ba081 and Giulia 046972585. A change whose gap is closed goes back.
  *Done when* the branch changes no source file for a gap of Giulia, or the table names the gap that is still open.

  | Files | Gap | Next |
  |---|---|---|
  | SdlBackend, DashboardToWidget, LayoutToGraphics, TextBlockToScrollLayout, TextGutterToGraphics, WidgetToGraphics, XmlToSyntax, Chaining, PartPicture, WindowPlacement, FileCut, ObjectToSyntax, PrimitiveToSyntax, PrimitiveToText | closed | done on 2026-12-28: each of the 14 files is equal to the one on `main` |
  | AboutPageToSyntax, HelpDocument, HelpEntryToWidget, HelpGroupToWidget | `VERSION` and `fullname(parentmodule(T))` | a replacement for the complete method |
  | DocumentTreeToWidgetTree | a pair in a list of values with an open tuple | a branch of Giulia has it |
  | AppearanceToWidget, AppearancePartToWidget | functions with keywords in a tuple with names | a branch of Giulia, and a form of the converter |
  | ExplorerRowMenu | `push!(items, separator, commands...)` | a form of the converter |
  | FileSystemToWidget | a type as the default value of a keyword that the program calls | Giulia |
  | TooltipNoteToLayout | a method for a tuple beside a method for a pair | Giulia |

  The branch has the join of the converter since the merge of `kernel-names-trial` 862fbc91d on 2026-12-28, with 12 repairs of the rules that the session "Giulia converter 2" tested. The converter, its support library and its tests are equal to that commit. The commit after it needs a Giulia with `Fix1`, so it is not in the merge.

  **The window has the size of the usable screen (2026-12-28).** The user tried the fifth folder: "the program works very nicely, it doesn't start maximized as the Julia version does though". The rules gave the window a fixed size. Now the program asks SDL and `xrandr`, as in Julia (86a6e147e). In four virtual screens, the window has the same size in Julia and in the program. The sixth folder brings it to the user.

**Beside these steps** go two works of the plan of the move, and they do not wait for this plan: the next fixed commit of Giulia with a new count for each package of the binary, and the tests of the platform and of the domains.
The methods that a start reaches come first in both.

## 6. The proof

- **Each step compares with Julia.** No picture and no text is written by hand.
- **The tests use no real window.** They use a backend without a screen, the driver `dummy` or a virtual screen.
- **The gestures wait for no fixed time.** On 2026-12-26 a test of the JSON editor failed, because two clicks at one place counted as a double click only on a fast computer. A gesture of this plan must not depend on the speed.
- **The parts that only stop are in the report.** The daily run names each one that a gesture of steps 2 and 3 reaches. The number can only go down.

## 7. The risks

| Risk | What we do |
|---|---|
| The program is too large for one question to the server of Giulia. | Decision 5. If this is not enough, the owner decides between a higher limit and a build in parts. |
| Many methods that only stop stand on the way of one gesture. | Step 1 counts them first. The causes go into the order of [the plan of the move](the-editor-moves-to-giulia.md#the-order-that-i-propose). |
| The source of the editor changes each day, and the list of methods gets old. | The run of Julia that makes the list is a part of the daily run. |
| A fault of ProjecturEd shows for the first time in this work. | It gets a test and a repair in Julia. The repair needs a word of the owner when a person can see the change. |

## 8. Not in this plan

- The parts of the second table of section 2. Each one gets its own step in the plan of the move, or a plan of its own.
- An update of the program while it runs, and the development of the editor from within.
- The switch, after which the Julia sources go.

## 9. The facts of step 1

The run was in Julia on 2026-12-27: `run_application_command` with one JSON file, the SDL window with the driver `dummy`, no assistant, and empty folders for the settings. The second run used the gestures of `run_window_workload` with the
backend without a screen. The packages of the environment are the 34 packages of the repository, with 917 source files. The start runs code of 664 files, and the gestures run code of 778.

### The methods of each package

"Sure" counts a method that has a line of its own that ran. "At most" adds each method that shares its line with others, such as the 25 methods that one `@document` writes: the record of the lines does not say which of them ran.

| Package | Start: sure | Start: at most | Gestures: sure | Gestures: at most |
|---|---|---|---|---|
| Platform | 1,817 | 5,249 | 3,578 | 10,021 |
| Kernel | 541 | 617 | 802 | 909 |
| SDL | 181 | 181 | 0 | 0 |
| Julia | 9 | 224 | 29 | 1,355 |
| RST | 9 | 181 | 10 | 1,137 |
| SQL | 7 | 147 | 10 | 813 |
| Chart | 6 | 76 | 93 | 588 |
| Markdown | 30 | 211 | 35 | 567 |
| Math | 9 | 101 | 9 | 526 |
| Mermaid | 7 | 105 | 8 | 470 |
| JSON | 24 | 262 | 7 | 390 |
| Sequence chart | 2 | 72 | 2 | 350 |
| Process | 0 | 45 | 4 | 329 |
| Pivot | 8 | 59 | 8 | 295 |
| Research | 5 | 14 | 12 | 263 |
| FSM | 0 | 45 | 1 | 260 |
| Graph | 10 | 35 | 10 | 255 |
| YAML | 5 | 93 | 5 | 221 |
| Book | 2 | 47 | 3 | 196 |
| Workflow | 15 | 68 | 23 | 166 |
| Git | 9 | 46 | 9 | 158 |
| XML | 5 | 84 | 5 | 142 |
| Database catalog | 0 | 0 | 0 | 113 |
| Formula | 7 | 7 | 7 | 92 |
| Database | 0 | 0 | 1 | 63 |
| Language server | 9 | 9 | 9 | 59 |
| Precompile | 3 | 3 | 3 | 3 |
| **All** | **2,720** | **7,981** | **4,683** | **19,741** |

- The JSON window has 7,725 definitions, and the build of 18,654 stopped at the 4 GB. So the start alone fits, and the gestures are near the limit. Step 2 opens the window first, and then takes the gestures one after the other.
- At most 191 of the sure methods of the start only stop in Giulia, and at most 341 of the gestures. The real numbers are lower: in the count of 2026-12-26 a method with an error made correct callers wrong too. A new count comes. The most frequent causes are the lists of the next section, a type as a value, the environment and the files of the system, `match` with a regular expression, and the log of Julia.

### The places that need a list

No person writes a list. The converter gets each one from the function that Julia runs at the start.

| Place | What it gives | Used by |
|---|---|---|
| `collect_method_keys` | the renderers, the fallback rows, the palettes, the root of the Help, the texts of the assistant | the start |
| `collect_file_formats` | the file formats | the start |
| `collect_graphics_projection_types`, `_collect_syntax_projection_types` | the projections of each type | the start |
| `_collect_wrapper_keywords` | the wrappers of the editor | the start |
| `compute_loaded_settings_types` | the groups of settings | the start |
| `_collect_session_explorer_entry_types` | the entries of the Explorer | the start |
| `compute_document_types` | the list of the Help | the gestures |
| `compute_insertion_candidates` | the types that a person can insert, one list for each domain | the start |

Other places ask whether a function has a method for a value, such as `get_palette(Val(name))` or `get_icon_renderer(Val(name))`. The converter has a form for such a question.

### The constants

100 constants with a computed value are on a line that the start runs, and 49 more only on a line of the gestures. The converter makes a function of such a constant, so each use computes it again. This is wrong or slow for these:

| Constant | Problem | What we do |
|---|---|---|
| `RADIX_PALETTE`, `TAILWIND_PALETTE`, `SOLARIZED_PALETTE`, `OKLCH_PALETTE` | one computation takes 64, 240, 83 and 87 µs in Julia, and each colour of a theme reads the palette of the appearance. The start reads `RADIX_PALETTE` 96,082 times until the window is quiet, which is 6 s of computation. The other three cost the same when a person selects them. All four together take 0.5 ms at the start. | the start computes them, with the word of the owner of 2026-12-27 |
| `_FONT_FACES`, `_FONT_FACE_PATHS`, `_FRAME_PART_MEASUREMENT_NAMES` | each frame reads them often | the start computes them, with the word of the owner of 2026-12-26 |
| `_NO_NODE`, `_NO_PART` | `gensym` gives another name each time, and the code compares with `===` | the two constants get a type of their own, as `_NOT_REACHED` in 12 files of the source. This changes two files of the Julia source, and no person sees it. |
| `CODE_FORMATS`, `BINARY_OPERATORS`, `UNARY_OPERATORS`, `_NON_TYPING_KEYS`, `COMMAND_PALETTE_GESTURE`, `WINDOW_LAYER_MORE_KEY`, `WINDOW_LAYER_FEWER_KEY`, `_DRAFT_CARD_PRESS` | the value holds a set, a list or a function, so Julia can not prove that a second computation gives the same value | the rules of the program name the types `ImmutableSet`, `GesturePattern` and `GestureBinding` as types with a fixed content, as `ImmutableTable` |
| `_SOURCE_FILE_EXTENSIONS` | the same, for a `Tuple` | it belongs to the language server, which is not in the first program |

Each other constant takes less than 2 µs. The constants that change, such as `_SESSION` and those of the display density, have a form already.

### The programs of the system

| Program | Who starts it | When |
|---|---|---|
| `xrdb -query` | [SdlBackend.jl](../../source/backend/sdl/SdlBackend.jl), the display density | when `DISPLAY` is set and no other source has the density |
| `gsettings get`, or `gdbus call` | [SystemColorQuery.jl](../../source/backend/sdl/SystemColorQuery.jl), the light or the dark colours | at the start, and at each focus of the window |
| `xrandr --listmonitors` | [SdlBackend.jl](../../source/backend/sdl/SdlBackend.jl), the monitors | only with a real X screen; the run with `dummy` did not use it |
| `projectured` itself | `restart_with_window_threads!` | not in Giulia, which has one thread |

The JSON editor has replacements for the density and for the colours, which start no program. The first whole program uses the same ones. The calls into Julia itself are `jl_generating_output` at the start, `jl_set_task_tid` only in the gestures, and `jl_value_ptr` in neither of the two runs.

### The text of the assistant

The start makes the text for the assistant two times, also with `--assistant=none`. It comes from the docstrings of all modules. A program of Giulia has no docstrings.

### The time of the gestures

No gesture depends on the speed of the computer. The driver of the workload waits until no timer of the window waits, so two clicks do not join. Only the limit for a wait is a time.

## 10. The facts of step 2

**The first picture is equal.** On 2026-12-27 the start of the whole application ran in Giulia: the settings, the file `a.json`, all projections, all 31 wrappers, the editor, its complete first print and ten frames, with the fault barriers on. The picture has 492 texts with their places, sizes and colours, and none differs from Julia. This run was in an open store with about 45 corrections. The step is done when a complete conversion gives the same without the store.

- **One question is enough.** With the list of the methods, the program of the start has about 10,100 definitions, and Giulia takes them in one question below 4 GB. But the server of a store reaches 4 GB after about 24 questions about the whole program (fault 200 of Giulia). A new start of the server on the same store repairs it.
- **How a stop is corrected.** One complete trial needs about 12 minutes and gives an open store. In the store, a changed method and one run of the start need 0.6 to 2 seconds. So each stop is corrected in the store first. Then each correction goes to its right place: a form of the converter, a replacement of the application, or the source of the editor.
- **The number of the methods that only stop** went from 96 to 51, 46 and 17. The start calls none of the 17.
- **`RADIX_PALETTE` needs about 1.6 seconds of a start,** because Giulia computes a constant again at each use. As a constant of the start it is computed one time.
- **The gestures are 27 cases** in [application-window-tests.jl](../../tool/converter/rule/application-window-tests.jl). Each number stands for the picture before the first step and after each step, because a gesture such as "open and close" has the first picture again at its end. Two runs in one process and a run in a second process gave the same numbers.
- **All 27 gestures run in Giulia, and 25 are equal to Julia** (2026-12-27, in the open store, with the fault barriers on; no run records a fault). A gesture has 676 to 2,128 texts.
- **One known difference: the printed name of a command in the gesture log.** Julia prints `ProjecturedPlatform.ShellModule.ReachPaneToolCommand(ProjecturedPlatform.SettingsModule.Settings, ProjecturedPlatform.ShellModule._find_tool_settings)`, and Giulia prints `ReachPaneToolCommand(Settings, _find_tool_settings)`. The text beside it moves with the width. So the two gestures of the gesture log accept one number of each language. The editor and Giulia do not change for it now.
- **The clock of a gesture counts whole seconds.** The caret blinks one time in a second. With 0.05 seconds for a frame, its color depended on the count of the frames, and "edit a.json" differed only there. With one second for a frame, the caret has the same color in each picture.
- **The complete trial of 2026-12-27, 08:50** (converter bd2be0881, Giulia 80c05cd08): 13,340 definitions, no failure, and 11 methods that only stop. Julia needs 40 seconds for the conversion and Giulia about 7 minutes for the answers. The start stopped at two forms, and the converter gets both: `File{F}(name, content)` when only the run knows `F`, and `push!(list, a => b)` for a list of pairs. With these two corrections in the store, the start is equal to Julia.
- **All 27 gestures run in the store of this complete trial, and 25 are equal to Julia.** The other two have the known difference above. They needed two more corrections, and both belong to the converter: a local function with the name `value` got a question for a type, and `items...` did not take a `CellVector`. The fault barriers were off in this run.
- **The first window as an executable is equal to Julia in all 1,024,000 pixels** (2026-12-27, 09:34, 1280 x 800). `write_application_picture` opens the window with SDL and its driver `offscreen`, runs ten frames and writes the pixels; Julia runs the same function with one thread. The program came from the store of the fifth complete trial with four corrections, which all belong to the converter.
- **The time of this executable** (before the five constants of decision 7): 2.3 seconds until the first picture is complete, 0.5 ms for each of the next nine frames, and 7 ms for the end. The computation of the palettes needs about 1.6 of the 2.3 seconds.
- **The memory of this executable** is 386 MB after the first picture. 292 MB are the values of the program, 58 MB are the libraries LLVM and Mesa of the graphics driver, 22 MB are the program file, and SDL and the fonts need 2 MB.
- **The build** needs 5 minutes and 13 seconds for a file of 30.9 MB. A second build after a change of one function needs 4 minutes and 8 seconds, so most of this time is the link.
- **The largest question** of the program with four packages needs 3.69 GB of the 4 GB.
- **The Giulia of all numbers above is 80c05cd08.**
- **A wrong type name gave no error.** `Event` in a replacement was the type of the library, so a pointer went to a button that was 140 pixels away. Only the comparison of the texts showed it.
- **Small changes of the source** that do nothing in Julia (a decision of the assistant): a read of the width or the height of a canvas has no `[]` behind the number, and the keywords of `PrimitiveToText` and `PrimitiveToSyntax` have the default value `(;)` in place of `()`.

### What a complete conversion needs

Three things stand beside the general converter. They stay apart, because each one goes away in another way.

**1. Rules of the converter.** The base is 8c90976a5. Four newer commits of the converter are in the branch, because the trial needs a rule of each one:

| Commit | The rule that the trial needs | Without it |
|---|---|---|
| b11d1f74f | a struct with a type that only the run knows gets a small method, so `ACStyleText`, `MCWidgetLabel` and the others can be made; a list takes the type of the items of another list | the start stops at the first styled text |
| bd2be0881 | a replacement can name a type as Julia does | the pointer goes to a wrong button: `Event` in a replacement was the type of the library, and not the event of the editor, and no error showed it |
| bd2be0881 | `item in list` and `sum(function, list)` for a list of the program, such as `CellVector` | the pages of the appearance and of the Help stop |
| bd2be0881 | `Any[list...]` with a field that holds a list of the program | the page of the appearance stops |
| bd2be0881 | the texts of the Help are functions of parts of 100 constants | one method is larger than the limit |
| 339986616 | `push!` of a pair into a list of pairs, and `Pair{Any,Any}[list...]` | the list of the commands stops |
| 339986616 | `findfirst` for a list of the program | the views that a window keeps stop |
| 339986616 | `find_type(x)(a, b)`, a call of a type that only the run knows, with fewer values than fields | the start stops at `File{F}(name, content)` |
| 339986616 | a local function with the name `value` stays a function | the first text of a page stops |
| 339986616 | `list...` for a list of the program in a field | two pages of the appearance stop |
| faea41d5f | the number of the rounds with Giulia has no fixed limit | the first trial with 18 packages needed more than 20 rounds, and then a correct method that waited got a body that stops |
| faea41d5f | `eltype`, `only` and `eachindex` for a list of the program | one path of the formats stops for each |

**2. Replacements for Giulia.** [ApplicationReplacements.gl](../../tool/converter/rule/ApplicationReplacements.gl) has 49. Each one has its reason above its text. The groups:

| Group | Count | When it goes away |
|---|---|---|
| Giulia has no docstrings, no names of modules, no list of its types and no question about its methods: the Help, the About page and the checks of the tools | 15 | never; [HelpTable.jl](../../tool/converter/rule/HelpTable.jl) has the texts that Julia gives |
| Giulia has no `Regex` | 9 | when Giulia has it |
| A type or a tuple with names that only the run knows | 10 | with the plan of Giulia about calls that select when the program runs |
| No folder monitor, no log, no store of a task, no `_readdirx`, and only Linux | 6 | never, or with a library function of Giulia |
| A range of numbers of the type `Float64` | 2 | when Giulia has it; [FloatRange.jl](../../tool/converter/rule/FloatRange.jl) stands for it |
| Small forms: a comparison of tuples, a list with a tuple with names, `findfirst` for a list of the program, `[list...]` | 7 | two of them with the next commit of the converter |

**3. Changes in the source of the editor.** Each one does the same in Julia. The narrow tests of Julia ran after each change; the complete platform suite runs before a land.

| Place | Change | Reason |
|---|---|---|
| [WidgetToGraphics.jl](../../source/platform/widget/WidgetToGraphics.jl), [LayoutToGraphics.jl](../../source/platform/layout/LayoutToGraphics.jl), [SdlBackend.jl](../../source/backend/sdl/SdlBackend.jl) and 4 more | a read of the width or the height of a canvas has no `[]` behind the number | Giulia has no `x[]` of a number |
| [PrimitiveToText.jl](../../source/platform/text/PrimitiveToText.jl), [PrimitiveToSyntax.jl](../../source/platform/syntax/PrimitiveToSyntax.jl) | the keywords have the default value `(;)` in place of `()` | both are empty; only the first one is a tuple with names |
| [Chaining.jl](../../source/platform/projection/higherorder/Chaining.jl), [PartPicture.jl](../../source/platform/screen/PartPicture.jl), [WindowPlacement.jl](../../source/platform/screen/WindowPlacement.jl) | a walk that reaches no place gives a value of its own type | `gensym` gives another name at each call |
| [AppearanceToWidget.jl](../../source/platform/appearance/AppearanceToWidget.jl), [AppearancePartToWidget.jl](../../source/platform/appearance/AppearancePartToWidget.jl) | the controls of the appearance are a struct with functions, in place of a tuple of closures | closures with keywords |
| [HelpDocument.jl](../../source/platform/help/HelpDocument.jl) and 3 more | the Help asks for the type of an entry in one place | the replacement of the Help then needs one function |
| [FileCut.jl](../../source/platform/serialization/FileCut.jl), [ObjectToSyntax.jl](../../source/platform/syntax/ObjectToSyntax.jl), [DocumentTreeToWidgetTree.jl](../../source/platform/tree/DocumentTreeToWidgetTree.jl), [ExplorerRowMenu.jl](../../source/platform/explorer/ExplorerRowMenu.jl), [TooltipNoteToLayout.jl](../../source/platform/natural/TooltipNoteToLayout.jl) | a dictionary, a list or a pair names its types | the types come from values that only the run knows |
| [FileSystemToWidget.jl](../../source/platform/filesystem/FileSystemToWidget.jl) | the default of `open_file` is `path -> OpenFileOperation(path)` | Giulia calls no type that only the run knows |

**Small questions about the look,** which the owner answers later. Three texts name Julia, and the program is no Julia program:

- the About page, which now names the Julia of the conversion
- the status bar: "A tool call runs on the thread of the window and holds it. Start Julia with --threads=auto,2."
- the gesture log, which prints the plain name of a command

### The forms that Giulia does not have yet

| Form | Way around now | Number in Giulia |
|---|---|---|
| a struct with a dictionary of itself: `_SearchEntry`, `_FolderEntries` | the parts only stop | 193 |
| `Val` with a symbol of other signs, in the links to git | the parts only stop | 194 |
| a tuple that only the run knows, as the value of `T{NamedTuple}(value)`, `a => b` or `Some(value)` | `Pair{Any,Any}(a, b)`, `Some{Any}(value)`, one function for the cells | 197 |
| `x[]` of a number in a call that only the run knows | the source has no such read now | 198 |
| `keys` of a tuple with names that has a part of the type `Any` | a replacement | 199 |
| a type as the default value of a keyword that is a function | the source has a closure | |
| a type as a value, for the types of the files and for `ObjectToSyntax` | replacements | step 4.4 and 4.5 of the plan of Giulia about calls |

## 11. The facts of step 3

**The program has 18 packages now:** the kernel, the platform, SDL, and 15 domains (JSON, YAML, XML, Markdown, RST, SQL, book, math, graph, chart, sequence chart, Mermaid, workflow, formula, research). The converter also loads the package of the Julia domain, because the platform names its file format. The four other domains of the binary (pivot, FSM, process, git) come after the first formats.

### The tests

- **13 files have a case each** in [application-window-tests.jl](../../tool/converter/rule/application-window-tests.jl): text, YAML, XML, Markdown, RST, SQL, math, Mermaid, book, chart, graph, workflow and research. JSON has the gesture "edit a.json". The steps open the file, type a key, save, undo, open a new tab, look for a kind of document, and close the tab. The number of a test stands for the picture after each step and for the saved file.
- **The numbers of the 27 gestures changed,** because the lists of the Help and of the kinds have more rows with all domains.
- **Two tests give a value in Julia and a message in the program** (decision 9): "run code" types `1+1` into an evaluator, and `compute_example_formula` lets the editor compute a formula. The program must not record a fault in them.
- **The memory report has no page in the editor.** Only code that a person or the assistant runs can reach it. So the message for code covers it.
- **A formula sheet with a formula** can come only from a `.pred` file or from code. So its test calls the editor directly until the reader of `.pred` files works.

### The first complete trial with 18 packages

2026-12-27, 10:02 to 10:22, converter 339986616, Giulia f54642e4d (a trial version with a limit of 8 GB for the server; the land of it waits).

| What | Value |
|---|---|
| methods in the list | 7,815, against 6,341 with 4 packages |
| definitions | 21,753; no failure of the converter |
| accepted / refused / unknown | 21,607 / 66 / 12 |
| methods that only stop | 75 |
| largest process of Giulia | 3.37 GB, below the 4 GB of one question |
| time | 378 s for the conversion with the list, 854 s for the answers, 126 s for the store, 249 s for the tests |
| tests | 41 of 41 pass in Julia; none passes in Giulia |

**All 41 tests stopped at one place.** The start page is a Markdown text. The reader of Markdown uses regular expressions, so it stopped. The editor caught this error and showed the text without a style, with a method that was not in the list. Three results:

- [LinePatterns.jl](../../tool/converter/rule/LinePatterns.jl) has a small function in the place of each of the 17 patterns of the text formats, and [FormatReplacements.gl](../../tool/converter/rule/FormatReplacements.gl) calls them. 200,000 random lines for each pattern gave the captures of Julia. One pattern differs for a label of only spaces, which its reader never gives. The engine for regular expressions of Giulia takes both files away when it comes.
- The run that makes the list also uses the path of an error, because an error of one page must not stop the window. A test makes one part fail and looks at the rest of the window.
- The start uses more of the program with all domains than with JSON alone, so a trial with few packages does not prove the start.

### The methods that only stop

| Group | Count | Who gets it |
|---|---|---|
| the reader and the printer of `.pred` files: names of types, `Expr`, `Meta.parse` | 12 | the converter writes a table of the names; "Giulia cells test" writes the reader |
| regular expressions | 14 | done, with LinePatterns.jl |
| a symbol such as `:in`, which stopped the reader of math | 6 | the converter |
| a tuple or a pair with an open part into a list with an exact type: graph, chart, sequence chart, research, XML | 15 | the converter |
| functions of the library: `sin`, `cos`, `pi`, `hypot`, `eps`, `floatmin`, `copyto!`, `splice!`, `empty`, `show_default`, `CapturedException` | 11 | the library of Giulia; replacements for the three of the sequence chart until then |
| dates and `strftime`: chart, workflow, research | 9 | open; the library of Giulia has no dates |
| other: `CellMatrix`, the terminal, the folder monitor, questions about modules | 8 | small replacements when a gesture reaches them |

### The second complete trial, and the corrections in its open store

2026-12-27, 11:00 to 11:30, converter 1f2d5aafa, Giulia f54642e4d. The conversion needed 418 s, and the answers came after 1,364 s, the store after 1,401 s and the tests after 1,763 s. 63 methods only stopped. Then the assistant corrected method after method in the open store, 6 to 13 s for each try, until 12:47. Each correction then went to its right place.

| Work | Result against Julia, all with corrections by hand |
|---|---|
| start page | equal |
| 28 gestures | 21 equal. "Gesture log" and "menu Gesture log" show the printed form of a command, and each language has its own. "Appearance", "menu Appearance", "name a buffer" and "run code" need the longer list of methods. "Frame times" needs the axes of the chart. |
| files opened, typed, saved, undone, with a new tab | text, YAML, Markdown, RST, SQL and XML equal, 3,448 to 3,528 texts each |
| math, Mermaid | stop in their readers; the converter 341daeb65 has the repairs |
| book, chart, graph, workflow, research | did not run yet |

**Where each correction went:**

| Place | What |
|---|---|
| rules of the converter, from other sessions | points 35 to 43: a tuple with an open part, `x .+= …`, `isvalid`, the reader of `.pred` files. The branch took two merges for them (the reader, and 341daeb65), because no `main` had them. |
| [DateTexts.jl](../../tool/converter/rule/DateTexts.jl) | dates and times as texts. 54,022 texts that are a time give the values of `Dates`, but for the hour 24, which this reader does not take. |
| [CellMethods.jl](../../tool/converter/rule/CellMethods.jl) | a read of a cell that holds a named tuple, and a list of the same kind as another list |
| [ApplicationReplacements.gl](../../tool/converter/rule/ApplicationReplacements.gl) and [FormatReplacements.gl](../../tool/converter/rule/FormatReplacements.gl) | one text for each method that Giulia can not take yet, with the reason |
| source of the editor | one line of `XmlToSyntax.jl` names the type of its list |

**A file of Julia code opens as plain text,** because the program has no parser of Julia.

**A fault of the editor in Julia:** the kind "MCP log" in a new tab fails when the server is off ("The editor has no part of type …McpLog").

**How much of the whole binary can run:** 29,502 of its 31,803 methods, 93 % (2026-12-27).

### The window for a quick test of the owner

The owner asked on 2026-12-27 at 12:44: "How far are we from me starting projectured?" and "For a quick test". So the third complete trial also makes the real window, before step 4. These are decisions of the assistant:

- `run_projectured(paths)` of [ApplicationWindow.jl](../../tool/converter/rule/ApplicationWindow.jl) starts the window on the folder of the person. It reads no settings file and no content of the Explorer of an earlier window. The assistant and the server are off, as in decision 8.
- The list of the methods is the union of two lists: the gestures of steps 2 and 3, and the methods of the window of the JSON editor.
- Each module that gives the window its parts is whole (`WINDOW_MODULES`), because a person can press what no gesture has. The domains have only the methods of their gestures.
- The folder uses the libraries and the fonts of the folder of the JSON editor. Step 4 makes its own tool for them.

The user tested the window on a real desktop on 2026-12-27 at about 14:39, and it works there.

### The third complete trial and its three builds

2026-12-27, 13:20 to 15:16, converter 341daeb65, Giulia f54642e4d.

| Step | Number |
|---|---|
| definitions of the program | 27,862 |
| time to the last answer, about 110 rounds | 2,061 s |
| time to the store | 2,337 s |
| accepted | 27,602 |
| methods that only stop | 144, of which 41 are in the list of the methods |
| largest process of Giulia / largest size of the whole job | 4 GB / 14.2 GB |
| build 1, build 2, build 3, each with one processor | 28 min 28 s, 23 min 0 s, 19 min 58 s |
| size of the program | 107,009 functions |

Build 3 compiled only 12 functions, and it still needed 20 minutes. So the compiler of single functions is not the reason for the time.

**How a program comes from the source to an executable:**

1. The converter makes the program from [ApplicationRules.jl](../../tool/converter/rule/ApplicationRules.jl), and Giulia answers in rounds until it takes each definition. A method that it refuses only stops.
2. After the last round, each method that stopped gets its own text again, first all of them together and then one after the other. Only a method that Giulia refuses alone still stops.
3. `giulia save` writes the program into a folder. A new server loads this folder into a new store.
4. `giulia build application "run_projectured(Vector{String})" <file> --processor x86-64 --small` writes the executable. A client that ends also ends the build, so the command has no time limit.
5. The folder for a person has the executable, the libraries of SDL, the fonts, the icons, the examples and a README.

**The corrections by hand of the third trial, and where each one is now:**

| Correction | Now |
|---|---|
| about 20 methods that Giulia refused only because of another method, such as the titles, a new text in a cell, and the rows of a table | a rule of the converter (step 2 of the list above) |
| five functions of the gestures that were lost, because the lines of their file had moved | the program has no list of methods any more |
| methods for the end of the program, and those of the tabs that showed a red line | the same |

### What the window of the third trial can do

The assistant tested build 3 with real keys and clicks in a virtual screen of 1500 x 940. The start needs 1.5 s and about 500 MB. After the close, the exit code is 0.

| Result | What | Cause |
|---|---|---|
| works | JSON, YAML, XML and plain text: open, type, save, undo | |
| works | the menus File, View and Help; a new tab; the list of the keys; the tabs Explorer, Files, Assistant, Evaluator, Log, Gestures, Faults, Selection, Appearance, Settings | |
| a red line in the tab | Frame statistics, Frame times, the list of the assistants | methods that were not in the list, and `@sprintf` |
| no reaction | Ctrl+O, Ctrl+P | methods that were not in the list |
| ends the program | a click into most of the tool tabs, on an arrow of the Explorer, and on the "+" of a new tab | fault 197 of Giulia, which its `main` has repaired |
| ends the program | a start with a Markdown, RST or SQL file with lists or numbers | methods that were not in the list |
| ends the program | a start with a Math, a Mermaid or a `.pred` file | the reader needs a table of names, and math needs a conversion of a tuple |

**A list of methods from runs is not enough for a window.** Each of the three groups with this cause was a method that no run of the assistant called. A first try with
all modules of the window and of the formats left only 80 methods outside, and two of them run at each close of the window. So the program has no list any more (a decision of
the assistant): it has each method that `run_projectured` or a test can reach. The file `ApplicationMethods.txt` and the script that wrote it are gone, and a new build needs no
run in Julia.

**The first press on a menu after the start opens nothing.** The second press opens it. The window in Julia does the same in the virtual screen, so it is no fault of the executable.

**Open question about the editor:** a close of the window does not ask about unsaved edits, and they are lost. The code of the editor in Julia is the same: the close button, "Exit", Ctrl+Q and Escape quit, and none of them looks for unsaved edits. The README of the folder says so.

**The answer of the user (2026-12-30):** the editor asks before it quits. The branch `ask-before-close` has it, in the source of the editor, so both editors get it.

- **The quit.** The close button of the last window, Exit, Ctrl+Q and Escape open a question that names the files, with the buttons Cancel, Discard and Save all.
- **A tab.** The user chose the way with no question: the tab closes at once. The file stays in "Open files" with its mark "unsaved edits", an open of the file shows the edits again, and the question before the quit names the file. The same holds for a file that a person edits on its page in the Explorer and then leaves.
- **How a person discards the edits of one file.** "Reload file from disk" in the menu of its row below "Open files", or F5 on the file. The command exists, so the branch adds no new one (decision of the assistant). The file then leaves "Open files", when no tab and no page shows it. A save has the same effect.
- **Tests:** `test_quit_asking` (the tab, "Close others" with two such files, a refused save of a file with no tab) and one part of `test_explorer` (the page of the Explorer and the command that discards). They run on GitHub.

### The fourth complete trial

2026-12-27. It is the first trial without a list of methods, with the reader of `.pred` files, and with the rule for the methods that come back. It uses no correction by hand.

- **The conversion** gives 31,277 definitions after 711 s in a new session, and no definition fails in the converter.
- **The first answers stopped at the library of Giulia** at commit 804b17cf3: `setindex!(items::SubArray{T,P,I}, item::S, place::Int)` in its file `library/view.gl` has no written result type, and Giulia
  reads it as a call of itself when a program adds its own `setindex!` for a list (fault 235). The old commit f54642e4d has no views, but also no `sin` and no `strftime`. The commit 408321fd8 of the branch `view-result-type` repairs the library, and the trial uses it.
- **The second answers gave a program with holes, and then the rule for the methods that come back stopped them.** They needed 28 minutes and up to 13 GB. The causes and the repairs:

  | Cause | Repair |
  |---|---|
  | The rule put the short body of `Base.push!(x::ReferencedDocument, values...)` back into the trial program after a refused try, and Giulia then refused this body, which it took before. | The rule tries each method in a branch of its own, and the trial program takes it only without an error. The cause in Giulia is open. |
  | The new library has `ENV`, and the converter had only its own `EnvDict` for it. So `read_settings_environment!` had no text at all, and `make_application_settings` stopped, which the start of the window calls. | The commit 6551bf173 of `converter-newer-giulia`, which also writes regular expressions. And a method whose default value the converter refuses now gets a body that stops too. |
  | Five replacements had a form that Giulia does not take: an `if` that gives a value, a number with hexadecimal digits, a value without an exact type in `*` and in `error`. | The replacements have other forms now. |
  | `FileSystemModule` uses `find_evaluation_editor` and does not import it. This is a fault of the editor: `get_session_workspace_file_list()` without an editor fails in Julia too. | One word in the import and a test, in a commit of its own (c7dec5a8b). The one caller gives the editor, so no person can see the fault. |

- **The limit of 12 GB was too low for the values of the constants.** Linux stopped six processes. Giulia reports this as a fault in the server, and the converter asks again with fewer constants. A constant that has this fault alone gets the value of Julia. So the answers need 16 GB.
- **A new check comes before each conversion of the whole program:** a small job asks only for the library and the support functions of the converter. It finds a refusal of this kind in minutes, and not after the conversion.
- **The third answers worked, without a correction by hand** (17:51 to 18:38, Giulia 408321fd8). The conversion needed 461 s, and the largest memory of the server was 15.0 GB.

  | What | Count |
  |---|---|
  | definitions | 31,277 |
  | accepted by Giulia | 31,009 |
  | refused | 167 |
  | unknown, because of a refused one | 10 |
  | without a text | 91 |
  | methods that can run | 26,510 of 26,772 (99.0 %) |
  | methods that only stop | 177 |

  The methods are those that the start or a test can reach in the 18 packages, and not all methods of the binary in Julia. The rule for the methods that come back needs about 23 s for each method.
- **One replacement was wrong and got its repair in the open store:** `_make_research_row!`, for the row of a research list. The repair is in the repository too, so the next trial needs no correction for it.
- **The load into the store of Giulia** needed 402 s and gave no error.

**The texts of Giulia against Julia.** A test in Giulia has 1 s of processor time, which is too short for a gesture. So a branch of the store, which goes into no program, has tests that make this limit longer and write the texts of each gesture into a file. A script compares the files.

| Result | Count | What |
|---|---|---|
| equal | 35 | the start, 25 gestures, the message for a formula, the part that fails, and the files text, YAML, XML, Markdown, RST, SQL and Math |
| different, and expected | 3 | "Gesture log" from the menu and from its button: Julia prints the modules of a type, and the program of Giulia has none. "Run code" shows the message that this part is not available. |
| different | 1 | the kinds of a new tab: 240 open, and Julia opens 248 |
| stops | 6 | the files Mermaid, book, chart, graph, workflow and research |

The causes of the differences:

| What | Cause |
|---|---|
| book, graph, workflow, research | the reader of `.pred` files asks for the fields of a type such as `TextString` without its type parameters. The text of the language of Giulia names this limit: "A struct without its type parameters gives no fields yet". Repaired in the rules after this trial: Julia writes a table with the fields of each of the 656 types that a file can name (`collect_pred_fields`), and the reader takes them from it. |
| chart | `typeof` of a value that is a tuple, in the place of an open type. The text of the language names this limit too. |
| graph, also after a repair of the reader | five methods of `GraphModule` put the tuple that a call gives into a list of `Tuple{Int,Int}`, and only the run knows the types in this tuple. Giulia changes such a tuple itself on its branch `own-convert` (0092aeff4), so the converter gets no form for it, and these methods stop until a trial uses a Giulia with this branch. |
| Mermaid | the replacement of `_span_insert!` made a list longer with `resize!`, which the library of Giulia does not do. The replacement has another form now, and the file opens, takes clicks and saves in the store. |
| six kinds of Julia code in a new tab | they need the parser of Julia, which is a question for the owner |
| "Cell matrix" | a matrix, which has a plan of its own in Giulia |
| "Cell vector" | the list constructor of the converter writes no `make_from_values` for `CellVector` |

### The folder of the fourth trial

2026-12-27, 20:09. `giulia build` with `--small` needed 41 minutes with one processor and 6.5 GB at most. The executable has 78 MB and 129,770 functions, and the folder has 99 MB.
So a runner of GitHub with 16 GB can probably make the build, but not the answers, which need 15 GB. The window comes after 0.5 to 1.0 s in a virtual screen, and after 1.5 s in the third trial.

The assistant tested it with real keys and clicks. The files JSON, YAML, XML, Markdown, SQL and text open, take a letter and save. The program ends in four cases:

| Stop | Where | Cause |
|---|---|---|
| A: a type parameter whose value is a tuple in an open place | each click that no inner part of a tab takes, and a click on an arrow of the Explorer | one line: `push!(result, group => rectangle)` in [PaneGeometry.jl](../../source/platform/pane/PaneGeometry.jl), where `rectangle` is a tuple with names |
| B: `typeof` of a tuple in an open place | the button Frame times, a chart, an RST file at a move of the mouse, the open menu File | `collect(bounds)` in the chart, and `get_document_cell_type` for a tuple in a document |
| fault 245 of Giulia | Ctrl+O, and a Math file | the file has no code for a method that the program selected. The same step passes as a test in the store. |
| the four `.pred` files | the start | the table with the fields of the types came after this trial |

The owner approved the exact type of a tuple in an open place in Giulia on 2026-12-27 at 20:39, as the coordinator reported. "Giulia executable" makes it together with fault 245.

**What comes behind A and B.** The assistant took both away in a copy of the program in the store, and wrote 28 tests: each of the 13 buttons, 9 formats, 5 kinds of a new tab and the tree of the Explorer.
Each test opens, clicks at 3 to 5 places and types, and a file test also saves and undoes. Two more stops came:

- `Base.typename` of a tuple type has no form in Giulia yet. The RST file needs it.
- a `Vector{Tuple{Any,Any}}` does not change into a `Vector{Tuple{Int,Int}}`. The chart needs it. The branch `own-convert` of Giulia does it.

With these two taken away too, no test stops. Seven parts show a red line, because Giulia refused a method: the arrow in the tree, the pages "Open files" and "Tasks", two kinds of a new tab,
a click beside the table of the assistants, and the two tabs with the times of the frames. The branch `converter-editor-forms` has repairs for most of them.

**How the assistant found the functions.** A stop at a limit of the language has no list of calls in Giulia. A private build with a change of a few lines writes the list, also at the time limit. It keeps the
version of the original, so the store keeps its machine code, and a question needs 10 to 60 s. A debugger on the executable shows no names, because `--small` leaves them out.

### The fifth complete trial

It ran on 2026-12-27 from 20:49 to 22:39 with Giulia 9a744b3c4. This Giulia has the methods of `convert` that a program writes by itself.

| | Fourth trial | Fifth trial |
|---|---|---|
| Definitions of the converter | about 31,300 | 31,336 |
| Definitions in the program | | 31,246 |
| Methods that only stop | 177 | 113: 83 by the converter, 30 by Giulia |
| Time of the conversion and of the answers | 8 min and 45 min | 8 min and 102 min |
| Largest memory | 15 GB | 12 to 13.4 GB in the programs, 16 GB with file pages |

- **The answers have 57 common rounds, and then one question for each method that Giulia refuses.** These 30 questions needed 34 minutes, and no method came back.
- **77 methods do not stop any more, and 14 are new.** 9 of the 14 matter: `Base.iterate` of a fixed table and of a fixed set (4), `_count_wtree_rows_before`, `_print_vector_column_parts`, `layout_graph` and two of Mermaid. Their text did not change. The Giulia of this trial changes the type of a value with `convert` at more places, so it refuses a result type that does not fit. The arrow of the explorer tree calls `_count_wtree_rows_before`. So the folder waits for the forms of the converter for these 9.
- **The load of the program into a store ran for 10 minutes and did not end,** because it also checks the 45 tests, and each test starts the whole editor. The assistant stopped it. The next folder loads the program without the tests, and the tests run after it.
- **Three general forms replaced three replacements:** `get_file_format`, `make_insertion_document` and `insert_document_operation`.

**Before a person gets a folder, these gestures must pass in a window:** a click on three free places and a letter after it, each of the 13 tool buttons with a click into its tab, an arrow of the explorer tree, the open menu File with moves of the mouse, Ctrl+O, and a Math file. Each of them ended the folder of the fourth trial or was near such a stop.

**The 45 tests left the program after this folder** (a decision of the assistant with the coordinator). 40 of them exceeded the limit of 1 s, because each one starts the whole editor.

- **Each gesture is now a case** in [application-window-tests.jl](../../tool/converter/rule/application-window-tests.jl), with a number from Julia for all its texts. The 34 wide tests of the store are cases too. They only ask that no code stops, so they have no number.
- **The checks of the window stay small,** because the user asked on 2026-12-28 if so many graphical checks are worth their time. The test suite covers the logic of the editor and the SDL backend is short. The cases run one time for each build, without a hand. In a real window, only the start, the menu File and one saved file get a check. No more pictures of Julia and of the program are compared by eye.
- **The cases run against a second executable** of the same store, `projectured-cases`. Its start function `write_window_case` runs one case and writes the texts into a file. The executable for a person has no test function in it.
- **Only the two tests of the TOML texts stay in the program.** They start no window.
- **One difference is known in both languages:** the kind "Mcp log" of a new tab fails, because these windows have no server for the assistant.

### The folder of the fifth trial, with corrections in its store

`projectured-trial-4` of 2026-12-27 (23:33) has the program of the fifth trial without the tests, with 58 changed texts that the assistant gave into the open store in 8 rounds. The language is the joined commit ed57a2ff6.

| | Third trial | This folder |
|---|---|---|
| Functions in the executable | 129,770 | 132,212 |
| Bytes of the executable | 78,117,793 | 80,269,985 |
| Time of the build | 40 min 44 s | 6 min 43 s |
| Load of the program into a store | | 11 min 43 s, peak 5.1 GB |

**The window tests (a display without a screen):** each click of the list above goes through, and each start ends with exit code 0. The window comes after 0.34 to 0.73 s, and the program takes about 0.5 GB.

| File | Opens | Takes a letter | Saves |
|---|---|---|---|
| JSON, YAML, XML, Markdown, SQL, Math, text, workflow, research list | yes | yes | yes |
| chart, Mermaid sequence chart | yes | not tested | not tested |
| reStructuredText | yes | yes | **the program ends** |
| graph | **no, a fault in the list "Faults"** | | |
| book | **the program ends at the start** | | |

**The wide tests in the store:** 31 of 34 pass. The three others are the book, the graph and reStructuredText. The causes, and the state of their repair:

| What stops | Cause | Repair |
|---|---|---|
| the book, at its read | the replacement of `_admit_constructed_value!` threw, where the `convert` of the editor changes a list into a `CellVector` | the replacement is deleted, and `_convert_losslessly` knows this conversion |
| the book, and each other copy of a text with fixed cells | Giulia does not select between the constructor of `ImmutableCell{T}` and the method `ImmutableCell{T}(::Computation)` when only the run knows `T` | a replacement of `make_similar_cell` |
| the save of reStructuredText | Giulia has no `^` of a text that only the run knows | two replacements with `repeat` |
| the pages "Open files" and "Workflows" | `nonmissingtype` | two replacements, until the library has it |
| the page "Tasks" | `applicable` of a value | two replacements: each action takes the editor |
| the graph | the converter lost the type of a list with two `for` | the commit 1b6d67fed of the converter |

With these repairs, all 34 wide tests pass in the store (2026-12-28, 00:37).

**The second row is fault 263 of the language.** Its smallest program:

```julia
struct Marker
    number::Int
end

struct Box{T}
    value::T
end

function Box{T}(marker::Marker) where {T}
    error("a box takes no marker")
end

function make_similar_box(box::Box{T}, value) where {T}
    return Box{T}(value)        # stops when only the run knows T
end
```

The message is "a method of Box{T} in a call that selects its method in the run is not in the language yet". Without the method for the marker, the call works.

**A quick way for corrections.** A program in an open store takes a changed method in 5 to 20 s, with the tests that reach it. So the assistant looks for the cause with small tests there, and writes the replacement into the rules after its test passes.

**The menu File behaves as in Julia.** The first click after the start only marks "File", the second one opens the menu, and the menu closes when the pointer goes from its first to its second row. The same steps in the window of Julia give the same pictures. The older picture `tools-1-menu-file.png` of the third trial shows an open menu because its steps clicked "File" two times. The display of the tests has no window manager, so this says nothing about a real desktop. Because of this too, the driver of the steps gives the keyboard focus back to the top window after a popup closed.

### The complete trial without a correction by hand, and the fifth folder

The sixth complete trial (2026-12-28, 01:12 to 02:18) took the rules of the commit c45f82bd2 and the language ed57a2ff6. **Nothing was corrected by hand, and the program went into its store with no error.** This is the last proof of step 2.

| | Fifth trial | This trial |
|---|---|---|
| Definitions in the program | 31,246 | 31,209 |
| Methods that only stop | 113 | 97: 87 by the converter, 10 by Giulia |
| Conversion and answers | 110 min | 60 min |
| Load into the store | 11 min 43 s | 6 min 30 s |
| Largest memory | 16 GB | 15.9 GB with file pages |

- **The repairs of the library for faults 260 and 257 came on top as a normal edit:** 40 definitions in 3 min 14 s with the 2 tests of the program (02:20). A change of three functions took 6 s (02:23).
- **The build for a person took 77 s** (132,658 functions, 80,203,233 bytes), and the build of the program for the window cases then took 24 s, because only 252 functions were new.
- **76 of the 79 window cases are right,** in a run of 2 minutes. A case takes 0.3 s for the start and 2 to 9 s for its steps. The three others are in `BROKEN_CASES` of the script: two need a matrix, and in the third the boxes of a graph move by 6 pixels at a save in Julia and stay in Giulia.
- **36 more kinds of a new tab** opened with no end of the program. Two faults come: the matrix again, and `WidgetAccordionStyle has no field tooltip` for the kind of the widget styles. Julia was not asked about the second one.
- **The window check of the fifth folder** `/var/tmp/projectured-trial-5` had six starts in a display without a screen, and all ended with code 0: a save of reStructuredText, the 11 pages of the Explorer with an empty list of faults, a graph, a book, the menu File, and a save of Markdown. The window comes after 0.32 to 0.55 s.
- **A Julia source file stops the start** with "no file format of the session has the extension ".jl"". The editor in Julia has this format.
- The steps of the click cases stood in constant lists first, and such a constant has no text in the program. They stand in functions now.

### The sixth folder

The eighth complete conversion (2026-12-28, 10:35 to 10:55) took the converter of 7029b8228, which has the joined converter 862fbc91d, and the language 32ba3d406 with the fast build.

| | Folder 5 | Folder 6 |
|---|---|---|
| Definitions in the program | 31,209 | 31,265 |
| Definitions that only stop | 97 | 82 |
| Conversion and answers | 60 min | 18 min |
| Load into the store | 6 min 30 s | 3 min |
| Largest memory | 15.9 GB | 14.1 GB |
| Build for a person | 77 s with 8 cores | 115 s with 4 cores, 22 s after a change of one definition |
| Size of the file | 80,203,233 bytes | 79,950,945 bytes |
| First window, four programs at the same time | 0.32 to 0.55 s | 0.27 to 0.45 s |

- **The window has the size of the usable screen, as in Julia.** The application rules give no size any more (86a6e147e). Four cases in a virtual screen give the same size and place in both languages.
- **An error shows its calls.** `giulia explain-fault` names them from the store that built the file, so the store `/var/tmp/re-trial-8/store` stays as long as the owner has the folder.
- **Two replacements called a constant as a function,** `Fill()` and `SDL_WINDOWPOS_CENTERED()`. The joined converter writes such a constant as a value. The check of the replacements does not see this, but the list of the definitions that stop does (e06949aed).
- **One definition is corrected by hand in the store: `record_gesture!`.** The script of the trial read two tables of known forms, and the second one replaced the entries of the first. So the definition lost the form for a product of texts, and the program ended at the first letter that a person typed. The script joins the two tables now.
- **The gap behind it:** `a * b` of two texts with open types compiles in Giulia and ends the run. With known types Giulia refuses it, and only then the converter writes `multiply_or_join`. The coordinator knows it.
- **The check of the folder** (`check-folder.sh`) opens each of the 14 example files, then types a letter and saves in each of them, and reads the text of an error. It compares only texts and exit codes.

### The seventh folder, with the names for the assistant

The tenth complete conversion (2026-12-28, 15:22 to 15:49) took the merge of `kernel-names-trial` d66479f37 and the trial version 8544676dd of Giulia. **Nothing was corrected by hand.** It has 31,300 definitions, and 73 of them only stop.

- **The merge has two reasons:** a document that holds a type printed the type as an object with all its fields, and the tools of the assistant had no names of modules and functions. The owner approved the table of names on 2026-12-28.
- **The table costs 3.4 MB, and 16 ms of work at the start.** The program has 79,609,377 bytes without the text of the table and without its two callers in the application, and 83,049,249 bytes with it. The program of the folder has 83,547,233 bytes.
- **The checks:** 76 of the 79 window cases are right in 47 s, and the three others are those of `BROKEN_CASES`. The check of the folder and the four window sizes are right too.
- **A form from an earlier run can stop a definition.** The ninth conversion took broken entries from the table of known forms, and four definitions stopped because of it. The table now comes from the last run and leaves out each form of a stop.
- Giulia does not take `string` as a value, so `collect_marked_api` asks it in a closure.
- **More than half of the 16 ms is `make_tool_module`,** which takes the record of one module apart. `collect_marked_api` runs it two times for each module: `list_tool_modules` makes the rows, and `list_tool_names` searches the module by its name again. `find_tool_module` searches one record only, also in the seventh folder, so it needs no repair. A `list_tool_names` that takes the row can save about a third of the 16 ms, by estimate. This is not worth a step now.
- **The next build merges `kernel-names-trial` e8effcfcb** for `main` ad35dfb06 and for the loop over `fieldnames(typeof(value))`. The files of the table are the same there.
- **The 4 test sets above 1 s are no loss for a person.** They are tests of the workflow view, which search the window with up to 46,000 clicks. Giulia needs 1.6 to 2.4 times the time of Julia there, and the profile has no method that stands out.
- **Three quarters of that time is in the functions of the run process,** and not in the code of the editor. `perf` of three of these sets gives, with the functions below: a property or a field by its name 19 %, the selection of a method 18 %, `make_struct` with types that the compiler does not know 14 %, operations with open values 11 %, memory 7.5 %. The groups overlap. The largest function is `find_selection_row`, with 15 % of the time. So the gap to Julia comes mostly from types that the compiler does not know.

### The parser of Giulia reads the formulas (2026-12-29)

`parse_julia` of the program calls `parse_code` of Giulia, as the user decided on 2026-12-28. Only this function has a replacement. The 50 functions that make the document from an `Expr` come from their Julia text.

- **The texts.** A run of the tests of formula and research in Julia wrote each text that they give to `parse_julia`: 1,092 different texts. For 1,085 of them, the document is equal to the one of Julia. Giulia refuses five: `s += i * A` in a loop, `let …`, `h(x::T) where {T <: Real} = x`, `V .* A` and `(sleep(1.0); 2)`. "Giulia macro" has them for a later plan. Two have another form with the same meaning, because the parser of Giulia does not say how a person wrote it: `function g(x) x * A end` becomes `g(x) = x * A`, and `map(V) do v; v + A end` becomes `map(v -> v + A, V)`.
- **Decision of the assistant:** a function with a body of one statement gets the short form, because a formula is one line.
- **The types.** The support file `CodeFunctions.gl` of the converter has `Expr`, `QuoteNode`, `isexpr`, `isoperator` and `operator_precedence`. The last two agree with Julia for 7,314 names.
- **The library.** The parser is on a branch of its own in Giulia. The field `branch_functions` of the rules names the branch and its functions, and the converter makes the library with them one time for a commit of Giulia, in 35 seconds. A thing of the parser whose name the library or a support function has gets the name of its branch before its own one, such as `giulia_parser_peek`.
- **A fault of Giulia:** a store has no files of the parser, so `giulia merge giulia-parser` fails there (fault 285, repaired on a branch of "Giulia macro"). Until it lands, the converter puts two links into the store (`link_program_files`).
- **What it does not read:** a text with several definitions, comments, and Julia code with the forms of a module.

### The parser of Giulia reads Julia code as a person wrote it (2026-12-29)

The branch `written-tree` of Giulia (5e77c60df, not landed) has `parse_written_code`. It gives the tree of `Meta.parseall`, the comments, and a part with the text of each statement that Giulia does not know. This is step 4 of the plan `parse-code-gives-the-text-as-it-was-written` of Giulia. The work is on the branch `written-code`, so the seventh folder and the counts before it have the older reader.

- **The adapter is small.** A comment becomes the marker that the reader of the editor writes into the text in Julia. All other functions between the tree and the document come from their Julia text. The short form of a function is no longer a decision here, because the tree says how a person wrote it.
- **A statement that Giulia does not know becomes a `JuliaInsertion`,** the document for code that nobody read yet, as the plan of Giulia says. **Decision of the assistant:** a text whose statements are all refused is an error, as a text that Julia can not read. So typed text stays as a person typed it.
- **The texts of the tests:** 1,388 texts of the tests of formula, research and Julia code. 1,313 documents are equal to those of Julia, and none is wrong. Giulia refuses 65 texts, and 9 texts have a refused statement. One text is refused by both.
- **A later repair of the parser changes no result.** The commit 4c1f79696 of `written-tree` repairs a comment inside a loop behind `@async`, such as `@async for x in # a`. No file of the editor has this form. With it and without it, the trees of all 1,388 texts and of all 935 source files of the editor are equal.
- **The refused texts stay as their text.** The session of the parser gave the reasons on 2026-12-29:
  - `Base.:(==)(a, b) = 1`, `(::Type{T})(a) = 1` and `(r = f(x)) !== nothing`: the parser reads each one as another tree than Julia. A check refuses them, so that no wrong document appears without a message.
  - `@show x`, the operators `//`, `\`, `∈`, `∉` and `≡`, `s = :(=)`, `f = Base.:+` and a text above a macro call: each one is a new form of the language. The parser takes only the forms that the language has, so each one is a question of the plan of the simple forms.
- **The tests in Julia with the reader of Giulia behind them:** 20 test sets of these three formats fail. All others pass, so the new reader can bring at most about 18 of the 134 sets of the count. A conversion must confirm this.
- **85 files of the editor:** Giulia refuses 614 of their 1,728 statements, most of them for `a ? b : c`. Each refused statement keeps its letters in the printed text. 64 files give the same document after a print and a new read. The others have a statement that the reader of the editor refuses too, a file that is one refused statement, such as a module, or a letter such as `'\n'`, which the printer of the editor writes without its escape sign. This last fault is in Julia too, and it has a task of its own.
- **The largest file** (`WidgetToGraphics.jl`, 915 kB) needs 0.07 s and 85 MB in Giulia.

### The faults that the common count of 2026-12-29 found

The count of the formats uses the converter that also the kernel and the platform use, so their numbers fit together.

- **A constructor lost its wrapper for a plain list.** `MarkdownRoot(elements = [a, b])` puts the list into a `CellVector`. `@document` asks a function of the program for each field, and the reader gives this function its methods one after the other. A call in compiled code kept its old answer, so 64 of 66 documents had no wrapper. During the read, the function now has one method that never changes, and it asks a new function with the methods found so far (38e186df7). Why Julia keeps the old answer is open. It is not a part of this plan.
- **A call with a list selects another constructor.** `CompoundOperation(list)` selects `CompoundOperation(operations...)`, and Julia selects the constructor with one value. The older converter wrote an own method for this. "Giulia converter 2" has the rule.
- **The rounds ended too early.** A method that Giulia refuses gets another form, and some methods need three forms, one after the other. The scripts of the count allow 150 rounds now, and they allowed 45 before.
- **Decision of the assistant:** `test_formula_frame_guards` has a replacement that only stops. The test waits for the value of a formula in each frame, and the limit of a test counts only the time of the processor. So the test would never end.
- **Decision of the assistant:** three modules have a table of their names for the tests: `ProjecturedMathExample`, `ProjecturedJuliaExample` and `GraphModule`.


### The eighth folder (2026-12-29)

The conversion of 16:36 to 16:57 took 3fd6f9066 of this branch and 944808ff0 of Giulia. It has 31,400 definitions, 47 of them only stop, and no definition is lost. The question to Giulia needed 15.8 GB at most, the build 111 s, and the program has 83,918,113 bytes. The folder is `/var/tmp/projectured-trial-8`, and its store `/var/tmp/re-trial-11/store` stays as long as the owner has the folder.

- **The checks:** each of the 14 example files opens, and a letter with a save changes the same 8 files as in the seventh folder. Four window sizes fill the screen. The RST file with directives without options opens now, where the seventh folder ended.
- **The parser of Giulia is missing in this program.** The script read the library without the rules, so `parse_julia` and `_make_parsed_expression` only stop. The script gives the rules now, and `make.sh` ends when one of the two is in the list of the stops. A person sees no difference in this folder, because a formula has no value in this program anyway.
- **A save of a large JSON file needs much memory.** The table shows the size of the process:

| File | Before the tab | Tab open | Save 1 | Memory after save 1 | Memory after save 2 |
|---|---|---|---|---|---|
| 26 kB | 511 MB | 831 MB | 8.3 s | 1.9 GB | 2.8 GB |
| 52 kB | 511 MB | 1.4 GB | 13.9 s | 3.2 GB | 5.6 GB |
| 104 kB | 512 MB | 2.5 GB | ended at the limit of 6 GB after 17.7 s | | |

The seventh folder has the same numbers within 10 %, and its save of 104 kB ended with 6.2 GB. One letter needs 0.04 to 0.15 s in the most cases.

- **The 79 window cases of this program:** 75 pass, 3 are known (`documents of a new tab`, `file graph`, `new tab cell vector`), and `Message log` failed because the test switched the log off in Julia and the program shows it. The test writes no lines of the log now, and it passes in Julia.
- **Some options open as files:** `--help`, `--log-level=warn` and other options of the command line do nothing else in this program. `run_projectured` does not read them. `parse_application_arguments` exists in the editor, and its use is a later step.

**The cause of the slow save is in the editor, so Julia has it too.** The watch of the folder reports the own save of the editor as a change. `receive_file_change!` then raises `read_count`, and the text of the file is not final until a background read ends. The layout of the page depends on this text, so it makes its picture again two times: once for "not final" and once for "final". Each time takes 515 MB for a file of 26 kB. After it, the editor sees the same hash and changes nothing.

**A repair of one line works.** `receive_file_change!` in [DocumentFile.jl](../../source/platform/fileformat/DocumentFile.jl) returns `false` for a file that is not stale, before it raises the count. A change by another program still shows, also beside an unsaved edit. The owner approved the change of the source on 2026-12-29. It is the branch `own-save-is-no-change` (5005eb1a7), and this branch has it. It is on `main` since 2026-12-29 (416617f7d), after a green suite of the platform on GitHub. One save, the second of three, on a computer with other work:

| File | Program | Today | With the repair |
|---|---|---|---|
| 26 kB | Julia | 6 to 13 s, 1,247 MB taken | 0.36 s, 216 MB taken |
| 26 kB | Giulia | 5 to 6.6 s, at most 2.1 GB | about 1.1 s, at most 0.86 GB |
| 104 kB | Julia | 56 s, 5,067 MB taken | 1.9 s, 878 MB taken |
| 104 kB | Giulia | 21 s, at most 7.0 GB | 5.5 s, at most 3.5 GB |

- The times of Giulia contain the letter before the save and the wait until the window is quiet.
- **Nothing leaks in Giulia.** After a full search the process has the same size after save 1, 2 and 3. The memory that the first table shows waits for the next search.
- **Where the time of Giulia goes:** the search for free memory has 54 % of the samples of a save, and the code of the program has 14 %. This cost belongs to Giulia, and this plan does not change it.

### The ninth folder (2026-12-29)

"Giulia converter" built `/var/tmp/projectured-trial-9` from `assistant-chat-build`, which has this branch with the repair of the slow save and the chat with an agent. The program has 88,368,993 bytes. The same steps as in the eighth folder, on a computer with other work:

| File | Program | Save 1 | Save 2 | Memory after save 2 | Largest memory |
|---|---|---|---|---|---|
| 26 kB | folder 8 | 8.3 s | | 2.8 GB | |
| 26 kB | folder 9 | 2.0 s | 2.0 s | 1.0 GB | 1.1 GB |
| 104 kB | folder 8 | ended at the limit of 6 GB after 17.7 s | | | |
| 104 kB | folder 9 | 5.2 s | 6.8 s | 3.0 GB | 3.2 GB |

Each save writes the letters into the file, and the program ends without an error. The tab with the file of 104 kB still needs 11.6 s to open.

### What the next folder gets (2026-12-30)

- **The options.** [ProgramOptions.jl](../../tool/converter/rule/ProgramOptions.jl) reads those of the program of Julia that this program can serve. Each other word with `--` ends the program with a text. Folder 9 ignored an unknown option without a word.
- **The agent.** The program starts the command that the person set, else `claude-code-acp/bin/claude-code-acp` in its folder, else `claude-code-acp` in the `PATH`. `copy_agent_program` puts the native build of the agent into the folder. When the agent does not start, the chat shows the name, the reason and what to do, and no variable of the environment.
- **The texts for a program without Julia** are in [ProgramReplacements.gl](../../tool/converter/rule/ProgramReplacements.gl) and [HelpTable.jl](../../tool/converter/rule/HelpTable.jl). The page About says `Giulia` and the commit, and the status bar does not ask for `--threads`. The user approved both on 2026-12-30.
- **The text for the agent says that it has no tools of the editor.** The text of Julia names the tools of the server, and the program has no server, so an agent looks for them and finds nothing. This is a decision of the assistant for the time without a server. **When the tool server comes into the program (step 2 of [the plan for the assistant](the-assistant-works-in-the-executable-of-giulia.md)), delete the replacements of `DEFAULT_AGENT_INSTRUCTIONS` and `make_assistant_system`,** so that the agent gets the text of Julia again.

### One command for the folder

[build-program-folder.jl](../../tool/converter/rule/build-program-folder.jl) with the word `json-editor` or `projectured` makes the program and the folder for a person. Its constants name the start function, the README and the examples of each program. The command for the whole program did not run yet.

**The suite of XML ran,** because the branch changes one line of [XmlToSyntax.jl](../../source/domain/xml/XmlToSyntax.jl): 7 parts, 94 checks pass, 0 fail.

The branch also has the commit 0406866a4 of `theme-value-type`: a style of a theme takes the type of its default value and does not compute the value, so the start is faster. The owner approved this change of the editor and its trial on 2026-12-27.

**The texts of Julia come from the same source.** One run in Julia writes the texts of all gestures and files again before the comparison, and it checks each number. On 2026-12-27 at 17:00 all 28 gestures, 13 files, the start and the part that fails gave the numbers of the tests, also with the faster start.

### The replacements

156 definitions of the editor have another text in the program. Each one has the hash of its Julia text, so a change of the Julia text stops the conversion.

| Reason | Count |
|---|---|
| a form of the language that the converter can not write yet, such as a call of a type that only the run knows | 77 |
| regular expressions | 24 |
| lists of types, methods and modules, and docstrings | 17 |
| dates and times | 16 |
| a small function of the library, such as `splice!` or `eps` | 11 |
| a part that the first program does not have: the assistant, code of a person, formulas, Julia code | 8 |
| the watch of a folder | 3 |

**The library of Giulia now has regular expressions and `strftime`.** So the 24 replacements for regular expressions and a part of the 16 for dates can go. This is a step of its own after the fourth trial, because it changes many texts, and the converter must first write `r"…"` for Giulia.

"Giulia converter 2" tried this for the program of the platform tests on 2026-12-28 with Giulia bbde8e26e: 31 of 163 replacements can go, and the same 1,334 sets pass. 21 of the 31 are in `ApplicationReplacements.gl` (17) and `WindowReplacements.gl` (4). `FormatReplacements.gl` was not in that trial. It has 14 replacements for regular expressions, and [LinePatterns.jl](../../tool/converter/rule/LinePatterns.jl) exists only for them. The scripts for a trial of the formats are `replaced-texts.jl`, `replaced-loop.py` and `new-problems.py` in `/var/tmp/conv-scratch`. Before a replacement goes, a person or an agent must read the new text, because Giulia can accept a text that is wrong.

## 12. The facts of step 4

### The files that the program reads and writes

`run_application` in Julia reads three files at the start, and the first program did not read them (a decision of the assistant for the quick test):

| File | What it holds | Form |
|---|---|---|
| `~/.config/projectured/settings.toml` | the settings that a person saved | TOML |
| `~/.config/projectured/appearance.toml` | the zoom, the sizes, the colours and the fonts | TOML |
| `~/.local/state/projectured/explorer/<folder>.pred` | what the Explorer showed at the last close of the window | `.pred` |

- **The library of Giulia has no TOML.** Four methods of the editor read or write it, and each has one call. [TomlTexts.jl](../../tool/converter/rule/TomlTexts.jl) has a reader and a printer for the values that such a file has: tables, lists, texts, numbers and yes or no. It refuses dates and numbers with another base, and its error names the line.
- **Against TOML of Julia** (2026-12-27): 100,000 random tables give the same text and the same values, and all 162 files of the source of Julia, of this repository and of the folder of settings of this computer give the same values.
- **The program has this part since the trial after the fourth one.** `run_projectured` reads the settings and the appearance before the window opens, restores the content of the Explorer in the first frame, and writes this content at the close. Four replacements call the reader and the printer of TOML.
- **One test writes each of the three files, reads it and writes it again.** In Julia, both texts of each file are equal (2026-12-27), and the test has their number.
- **Both editors use the same three files.** So a person who starts the program sees the look of the Julia editor. The program writes `settings.toml` and `appearance.toml` only when a person presses the button for it, and the content of the Explorer at each close, as Julia does.
