# The program asks about itself

> **Status (2026-12-27): the owner approved steps 2 and 4, and step 2 is done.** The owner ordered this list on 2026-12-27 at 09:28. Steps 1 and 3 belong to the approved step 3 of the plan of the executable. Section 8 has the questions and the answers. Step 5 has no approval yet.

## 1. The question

The goal is the whole ProjecturEd as an executable of Giulia. The plan `projectured-is-an-executable-of-giulia.md` of the branch `whole-executable` has the steps. Giulia takes 93 % of the methods of the binary. Two causes of the rest had no plan:

| Cause | Methods in the binary | Run at the start | Run in the gestures |
|---|--:|--:|--:|
| questions about the modules, the methods and the memory of the program | 108 | 27 | 52 |
| code of Julia as a value: `Expr`, `eval`, the parser of Julia | 287 | 2 | 13 |

11 methods are in both rows. **What does each of these places want to know, and what is the best way to answer it?**

## 2. The answer

1. **For the first window, the first cause is already answered.** The count of the 108 used the converter 8c90976a5. The branch `whole-executable` is newer: Julia writes the lists into the program when the program is made. The start and all 27 gestures with a JSON file run in Giulia, and none of them reaches an open place of this cause.
2. **The next stop is the `.pred` file.** The chart, graph, book, workflow and research files are `.pred` files. That is 5 of the 15 types of files that step 3 of the executable opens. Their reader asks for a type by its name, and it uses the parser of Julia. Sections 3 and 4 have a way for both.
3. **The first program needs no new part of Giulia, and it changes no decision of Giulia.**
4. **Later, one new function of Giulia is useful:** the keys that select the methods of a function. It must come before the Julia sources go away, because Julia then writes no more lists.
5. **Most of the code as a value needs no work.** 150 of the 287 methods only write macros. 68 belong to the parser and the print of Julia code, and 27 run code of a person or of the assistant. The first program leaves these parts out.

## 3. The questions about the program

The four ways are: **(a)** Julia writes the answer into the program as a table, **(b)** Giulia gets a function, **(c)** the editor gets a form that is good in Julia too, **(d)** the first program does not need it.
The columns S and G count the methods that run at the start and in the gestures.

| | What the code wants to know | Methods | S | G | First program | Before the Julia sources go away |
|--:|---|--:|--:|--:|---|---|
| 1 | Which types or names have a method? | 13 | 6 | 7 | (a), built | (b) and (c) |
| 2 | Which types stand below a type? | 7 | 0 | 7 | (a), built for two types | (c) with `subtypes`, which Giulia has |
| 3 | Which type has this name? | 4 | 0 | 4 | (a), new | (c) |
| 4 | Where does a type come from: its module, its package, its version? | 11 | 3 | 7 | (a), 5 of 11 built | (c) |
| 5 | What does the documentation of a type say? | 9 | 3 | 5 | (a), built | (a), from the store of Giulia |
| 6 | What can the assistant call? | 14 | 5 | 6 | (a), built | the tools of Giulia |
| 7 | Does a method take this value? | 9 | 2 | 7 | (a) for 3, (c) for 3, (d) for 3 | (c) |
| 8 | What are the parts of a type? | 4 | 0 | 2 | (a) for 2, (c) for 1, (d) for 1 | the same |
| 9 | What does the memory hold? | 8 | 0 | 0 | (d) | a tool of Giulia |
| 10 | How did Julia start and build this program? | 12 | 4 | 3 | (d) | it goes away |
| 11 | Which program does the system have? | 4 | 1 | 0 | (d) | the branch `commands` of Giulia |
| 12 | Nothing: it is a function of the library of Julia | 8 | 3 | 4 | the converter | the same |
| 13 | Nothing: only macros call it | 5 | 0 | 0 | no work | the plan of the macros |
| | **All** | **108** | **27** | **52** | | |

Groups 11, 12 and 13 are in this cause only because of a name: `Sys.which` is a search for a program and not for a method, and `Base.inferencebarrier(x)` gives `x`.

### Group 1: which types or names have a method

Each package adds a method to a function of the platform, and the platform finds the package by this method:

```julia
get_setting_descriptions(::Type{PointerSettings}) = …      # a package adds a group of settings

function compute_loaded_settings_types()                   # the platform collects the groups
    types = Type[]
    for method in methods(get_setting_descriptions)
        …                                                  # eight lines that open the signature of the method
```

13 functions have such a loop, with small differences.

- **Now: (a).** The rule `list_functions` of the converter puts the list of Julia in the place of the call. The user decided this on 2026-12-27.
- **Before the Julia sources go away: (b) and (c).** The user decided on 2026-12-22 that one function takes the place of these loops, in Giulia and in the editor. Giulia has `list_argument_types(f, place)` since 2026-12-24, but **it does not answer the question of the editor.** It gives types, and most methods of these functions have a type or a name in braces, such as `::Type{PointerSettings}` or `::Val{:tabs}`. Giulia ends the run for such an item.
- **The proposal:** `list_argument_keys(f, place)` gives what stands in the braces: `PointerSettings`, or `:tabs`. For `::Type{<:Chart}` it gives `Chart`, because 18 of the 36 methods for the pictures and all 14 for the notations have this form. In Julia its body is the loop that `collect_method_keys` has today, so the editor gets one loop in place of 13.
- **Decisions of Giulia:** it adds to decision 216. It keeps decisions 227 and 228, by which `Type{Label}` and `Val{:dark}` are no types of their own. *Rejected:* `list_argument_types` with `Type{Label}` in its list, as section 9 of the plan of the operations wrote it. It needs a description for each such type, and decision 227 rejected this.

### Group 2: which types stand below a type

`compute_insertion_candidates(JsonDocument)` finds the documents that a person can insert. Its functions read each name of each loaded module.

- **Now: (a).** The replacement has the list for `JsonDocument` and for `Document`, and it stops for each other type. 13 domains are declared with `@domain`, so step 1 makes the list for the root of each of them.
- **Later: (c).** `subtypes(T)` of Giulia gives the same types, also when only the run knows `T`. The five functions that read the modules then go away. The order must be the one of the names, because Julia sorts by the text with the module.
- **The counter of the loaded code** (`get_world_counter`) says whether a kept list is old. An executable never changes. In a live program, the update is an explicit step, and this step empties the lists. *Rejected:* a number of the program as a value in Giulia. Each edit changes it, so each test that reads it runs again. This is against the reason of decision 14.

### Group 3: which type has this name

A `.pred` file names its types: `Chart(title = "a", …)`. The reader asks each loaded module for the name `Chart`.

- **Now: (a),** a table from the name to the type, for each type and function that a file can name. The converter must fill it with the answers of `get_pred_type` itself. Then a name with two meanings and a document with two layouts have the answer of Julia. "WORKING: Giulia projectured" had the same idea for step 3.
- **Later: (c).** The table comes from the lists of groups 1 and 2, in ordinary code. This is simpler in Julia too, because no code walks over the modules.
- *Rejected: (b),* a function of Giulia that finds a type by a text. Each text could then name each type, so an executable must keep all types, and a rename must run each test that uses the function. It is also a step to a module system, which decision 87 rejected.

### Group 4: where does a type come from

| Place | Way |
|---|---|
| the version of the package, the About page, the tree of the Help (5 methods) | (a). Four are built. |
| the group of a theme in the page of the appearance (`get_theme_place`) | (a), built. Later (c): the platform names its own themes, as it does for seven of them today. |
| the error "two formats have this extension", two places | (c). The text has the name of the type without its module. One is built as a replacement. |
| `default_backend` | (d). The program has one backend, and nothing calls it. |
| a date in a `.pred` file, `Dates.Date("2026-11-24")`, two places | (c), a method for each of the two types, when Giulia has dates. Until then such a file gives an error. |

### Group 5: what does the documentation say

The Help shows the docstring of a type and of its fields. `HelpTable.jl` of the branch has these texts as constants, and it is built.
When the Julia sources go away, a docstring is a comment in the store of Giulia (decision 39). **The same table then comes from the store, when the program is made.** So a running program needs no function for comments, and decision 99 stays: an executable carries only what its run needs.

### Group 6: what can the assistant call

Five of the 14 methods run at the start, because the start makes the text for the assistant. The user decided on 2026-12-28 that the program has the names, the modules and the docstrings as a table, which Julia writes when the program is written. This decision takes the place of the one of 2026-12-27, which left the text out. Later, the code of the assistant is Giulia (the user, 2026-12-26), and the tools of Giulia give its lists.

### Group 7: does a method take this value

| Place | Way |
|---|---|
| `is_settings_target`: does a target have its own `apply_settings!`? | (a), built with `method_questions`. |
| `insertable`, `_zero_arg_constructible`: can an empty tab make this document? Today the code makes one of each type and catches the error. | (a) now, because the list of group 2 has the answer. Later (c): `@document` knows whether a field needs a value, and writes the answer as a method. |
| an action that takes the editor or takes nothing, two places | (c). Each action takes the editor. A search in the text finds 48 actions with this form and 5 without. One place is built as a replacement. |
| `make_pred_document`: does the constructor take these names? | (c). See below. |
| the hint "`f` takes a part there" behind a `MethodError`, three methods | (d). The error of Giulia has no such line. |

`make_pred_document` calls `T` at four places, with a type and with names that only the run knows: with positions, with positions and names, with names, and with the fields in their order. The five files need the last two. **Way:** one function `make_from_names(T, values)`, with a method for each document that a file can hold. The converter writes these methods now, as it writes `make_from_values`. Before the Julia sources go away, `@document` writes them.
*Rejected: (b),* `hasmethod` and `applicable` for a type or a value that only the run knows. It extends decision 111 for three places, and the call behind the question still needs a list of keywords for such a type.

### Groups 8 to 12

- **8, the parts of a type:** the Help prints `Union{Nothing, Chart}` in parts. The table of group 5 has this text. `x isa Enum` needs another test. `Fix2` in the filter of a table is a form of the assistant.
- **9, the memory:** the memory page reads the objects of Julia by their addresses. It shows a message in the first program.
- **10, the start of Julia:** the precompile, the second thread and the load of a package do not exist in Giulia.
- **11, programs of the system:** the clipboard and the colors of the system. Both have a way of SDL or a replacement now.
- **12, functions of the library:** five need one line each in the converter or in a support file: `inferencebarrier`, `structdiff`, `show_default`, `_readdirx` (built) and `memset`. The other three belong to the log, to the agents, and to a workload that only a build runs.

## 4. Code of Julia as a value

| | What the code does with it | Methods | S | G | First program |
|--:|---|--:|--:|--:|---|
| 1 | It writes a macro. | 150 | 0 | 0 | no work, because the converter expands the macros |
| 2 | It reads and prints a file of Julia code. | 68 | 0 | 5 | (d): the file opens as plain text. Section 2 of the plan of the executable says so. |
| 3 | It reads and writes a `.pred` file. | 23 | 0 | 1 | **(c): a reader of the editor's own** |
| 4 | It reads a path such as `entries[2].value`. | 4 | 0 | 0 | (c), with the reader of row 3 |
| 5 | It runs code of a person or of the assistant. | 22 | 0 | 2 | (d): a message. The user decided the later form on 2026-12-26. |
| 6 | It computes a formula. | 5 | 0 | 0 | (d): a message in the place of the value |
| 7 | It evaluates `@reference_rules`. | 4 | 0 | 0 | no work: only its tests use it |
| 8 | It reads a docstring or a mark for the assistant. | 4 | 2 | 3 | groups 5 and 6 of section 3 |
| 9 | It builds the packages of Julia. | 4 | 0 | 0 | no work |
| 10 | Nothing: a constant from `gensym` | 3 | 0 | 2 | built on `whole-executable` |
| | **All** | **287** | **2** | **13** | |

A search with the parser of Julia found the 150: it asks which functions only macros reach. It reads names and not types, so the number can be wrong by a few methods.

### The reader of a `.pred` file

A `.pred` file is data that looks like a call of Julia:

```julia
Chart(title = "a", series = [ChartSeries("b", [1, 2.5])], theme = nothing)
```

Today `Meta.parse` makes an `Expr` from the whole text. Then the code refuses each form that is no data. The small language that stays has only these forms: a call with positions and names, a list, a tuple, a text, a text with a tag such as `json"…"`, a number, a character, a `Bool`, `nothing`, a symbol, and a name.

| Way | |
|---|---|
| **(c), the proposal** | The editor gets a reader for these forms, `MarkerParser.jl`, and one small struct for each form in the place of `Expr` and `QuoteNode`. It takes the place of `Meta.parse` at 4 places. The checks of the shape of an `Expr` go away, because the tree can hold no other form. The change is good in Julia too: a later version of the parser of Julia can not change the format, and an error can name its place in the text. |
| (a) | Not possible. Only the run knows the text. |
| (b), the parser of Julia in Giulia | *Rejected.* It has 11,137 lines, and these files use a small part of the language. |
| (b), the parser of Giulia as a function of the library | **Later, with the macros (the owner).** It is a program of Giulia, and an executable has it only when the program calls it. Today it refuses `[]` without a type, which four of the five files have, and a text with a tag. It also gives the internal tree of the compiler. The plan of the macros has the type `Code` for code as a value, and the function gives this type. |

**The proof** is in Julia: the new reader and `Meta.parse` give equal results for each `.pred` file of the repository and for random documents that `print_pred_text` writes. Both refuse the same broken texts.
The repository has only 10 such files, two for each of the five formats, and none of them has a call with positions. **So the random documents carry the proof,** and they must have each form of the small language.

**The differences that stay.** The new reader takes no text to which Julia gives another value. It refuses some texts that `Meta.parse` takes, and no writer of the editor writes one of them:

- a string that continues on the next line behind a `\`, and a `\` before a carriage return
- `:(+)`, because `repr` prints `:+`
- a number in the octal or the binary form, `0x0_0`, `+0x05`, and a number that is too small for a `Float64`, such as `1e-999`
- an assignment as a value, `f((a = 1))`: the check of the code before let it pass, and the reader then made a reference to a call `a(1)` of it

It takes some texts that `Meta.parse` refuses:

- nine new operators as symbols, such as `:+%`, and `public` as the name of a module
- a tag with a letter that is not ASCII, for which the code before raised an error
- empty lines behind the call

**The comparison** (2026-12-27, 26 s) has the 10 files of the repository, about 40,000 random calls, 40,000 broken ones, and all short numbers, strings, characters, operators and tagged texts of a small alphabet: no text has another value.

**One fault of the code before goes away.** `(;)` is the empty mapping of names to values. The code before read it as the empty tuple `()`. The editor writes this form: a table of records with an empty record is saved as `RecordTable("Ledger", columns = ["number"], records = [(number = 1,), (;)])`, and `main` reads the second record as `()`.

**The time of one parse** is 2.4 to 4.1 times shorter than with `Meta.parse`: 5.9 to 43.7 µs for the five files of the workload, which have 400 to 1,807 bytes. This is the text to the tree only, without the check of the shape that the code before also needed.

**The canonical text of a marker** has the positions first and then the keywords. The code before kept the order of the text.

**The parser of Giulia on the five files of the workload** (Giulia of 2026-12-27, for the later step of the macros): it refuses four of them because of `[]`, and it takes all five when `[]` is `Any[]`. It also refuses `:end`, `:+`, `0x05`, `"\e"`, `"\0"`, a text with a tag and a number that is too large. It takes `Dates.Date(…)`, tuples with and without names, characters and text that is not ASCII. This check does not compare the values.

### Formulas

A formula such as `2 * width` runs as code of Julia, also when a person writes it in the notation of mathematics. No gesture of the workload computes one. In the first program the cell shows a message. A formula in the notation of mathematics can later get its value from a walk over its tree, without a compiler. A formula in code then waits for the way of row 5.

## 5. The steps

The number of steps is fixed. Steps 1 to 3 belong to step 3 of the plan of the executable, "a file of each format".
The sessions agreed on 2026-12-27 who does what: "WORKING: Giulia converter 2" takes the table of the names of step 1 and step 3, "WORKING: Giulia projectured" takes the lists for each domain of step 1 and step 4, and "WORKING: Giulia cells test" takes step 2. 
- [ ] **Step 1: the tables.** The names of group 3 with the answers of `get_pred_type`, and the list of group 2 for the root of each domain. Work in the converter, on `whole-executable`.
  *Done when* each name and each root gives in Giulia the answer of Julia, compared one by one.
- [x] **Step 2: the reader of a `.pred` file,** in the source of the editor.
  *Done when* the proof of section 4 has no difference, and the suite of the platform passes.
  *Done on 2026-12-27.* The suite of the platform has 311 parts with 242,005 passes, no `Fail` and no `Error`. Five parts of the package above it, which open and save files with markers in each format, have 673 passes, no `Fail` and no `Error`.
- [ ] **Step 3: `make_from_names`,** written by the converter.
  *Done when* the five `.pred` files of the workload load and save in Giulia with the text of Julia.
- [ ] **Step 4: the messages.** The memory page, a formula and code that a person runs show a text that says what is missing. No gesture ends in a fault.
- [ ] **Step 5: before the Julia sources go away.** `list_argument_keys` in Giulia and in the kernel of the editor, `subtypes` for group 2, and the table of the Help from the store. It gets its own word of the user, because it lands in Giulia and changes the kernel.
  *Done when* the converter needs no `list_functions` and no `TYPE_NAMES` for these groups, and the lists are equal to those of Julia.

## 6. What this plan does not change

- **No module in Giulia.** No method of the 108 needs a module for itself. The code asks a module for a text for a person, a list for the assistant, a type by its name, or the start of Julia.
- **No `methods` and no `which` in Giulia.** They give methods as values, and no place needs the method itself.
- **No `eval` in an executable.** Decision 99 and the decision of the user of 2026-12-26 stay.

## 7. The risks

| Risk | What we do |
|---|---|
| A table is old, because a package got a new type. | Julia makes it again for each program. No person writes a table. |
| Another reader of `.pred` files takes a text that Julia refuses, or the other way round. | The comparison of step 2 has broken texts too. |
| The numbers of G are lower than in a normal use, because the 27 gestures have one JSON file. | Step 3 of the executable runs a file of each format and reports each method that only stops. |

## 8. The questions and the answers

1. **The reader of `.pred` files. The owner: "small reader now, parser of Giulia later with the macros".** The editor gets a small reader now (step 2). The parser of Giulia becomes a function of the library that gives `Code`, after or with the plan `the-macros-are-a-program-of-their-own.md` of Giulia, and this is no step of this plan. An editor for code of Giulia, a formula and code that a person types can use it.
2. **The messages of the first program. The owner: yes, on 2026-12-27 at 10:16.** The memory page, each formula and code that a person runs show a message (step 4).
3. **The later function of Giulia, `list_argument_keys(f, place)`:** open. The question comes before step 5. The recommendation is yes.

## 9. The places

The count is from 2026-12-27 with Giulia 80c05cd08, from the list of the methods of the binary that the converter can not take. S and G stand behind a method that runs at the start or in the gestures.

| Group | Places |
|--:|---|
| 1 | `collect_pivot_cell_views` PivotMenu.jl:17, `_collect_val_kinds` AgentDefaults.jl:32, `collect_backend_types` BackendChoice.jl:32, `get_llm_backend_names` Llm.jl:33, `collect_method_keys` MethodKeys.jl:20 S G, `_collect_session_explorer_entry_types` ApplicationExplorer.jl:70 S G, `collect_workload_file_types` DisplayWorkload.jl:239, `_collect_syntax_projection_types` NaturalNotation.jl:90 S G, `_collect_source_types` RosterProgram.jl:144, `collect_file_formats` FileFormat.jl:303 S G, `_collect_pred_functions` PredName.jl:93 G, `compute_loaded_settings_types` Settings.jl:39 S G, `collect_graphics_projection_types` DocumentComposition.jl:37 S G |
| 2 | `_collect_module_names` Domain.jl:68 G, `_collect_named_types` Domain.jl:77 G, `_compute_subtypes` Domain.jl:100 G, `compute_loaded_subtypes` Domain.jl:121 G, `_collect_concrete!` Domain.jl:318 G, `compute_concrete_subtypes` Domain.jl:341 G, `get_insertion_candidates` Domain.jl:419 G |
| 3 | `_find_pred_type` PredName.jl:58 G, `_collect_pred_values` PredName.jl:77 G, `_collect_named_modules` PredName.jl:106 G, `_get_schema_type` PredName.jl:127 G |
| 4 | `default_backend` DefaultBackend.jl:28, `_make_about_lines` AboutPageToSyntax.jl:42 G, `_get_package_version` HelpDocument.jl:79 S G, `_make_help_entry_parts` HelpEntryToWidget.jl:58, `update_help_groups!` HelpTree.jl:36 G, `acquire_document!` HelpTree.jl:256 G, `find_fence_file_format` NaturalNotation.jl:152 G, `_find_extension_format` FileFormat.jl:347 S G, `_is_text_value` FileProject.jl:353, `_print_text_value` PredFile.jl:569, `get_theme_place` Appearance.jl:100 S G |
| 5 | `collect_field_docstrings` DocstringSummary.jl:52 G, `_find_docstring_texts` DocstringSummary.jl:74 G, `_find_docstring_texts` DocstringSummary.jl:82 S G, `_find_docstring_texts` DocstringSummary.jl:84 S G, `_render_doc` Documentation.jl:239 S G, `_collect_binding_docs` Documentation.jl:255, `_collect_docs_of_binding` Documentation.jl:268, `_doc_string` Documentation.jl:320, `_get_type_docstring` RosterProgram.jl:135 |
| 6 | `collect_marked_api` AssistantMark.jl:48 S G, `_add_marked_subtypes!` AssistantMark.jl:71 S G, `_collect_loaded_modules` AssistantMark.jl:89 S G, `_collect_surface_packages` CodeExecution.jl:10, `_is_aggregate_module` CodeExecution.jl:21, `_collect_package_submodules` CodeExecution.jl:34, `showerror` CodeExecution.jl:566, `_suggest_standard_library` CodeExecution.jl:835, `_projectured` Documentation.jl:174, `_struct_types` Documentation.jl:481 G, `_module_functions` Documentation.jl:498, `list_functions` Documentation.jl:587, `get_api_entry_bindings` Tool.jl:122 S G, `_refuse_helper_names` ToolSet.jl:242 S G |
| 7 | `__init__` ReferenceModule.jl:157 S G, `_is_part_taken` ReferencedDocument.jl:86, `_print_part_hint` ReferencedDocument.jl:100 G, `_zero_arg_constructible` Domain.jl:288 G, `insertable` Domain.jl:309 G, `make_pred_document` PredFile.jl:244 G, `is_settings_target` ApplySettingOperation.jl:23 S G, `_make_action_button` TaskGroupToWidget.jl:408, `evaluate_operation` WidgetDocument.jl:4212 G |
| 8 | `_get_comparison` ArrangementProgram.jl:549, `_collect_cell_layout_names` HelpTree.jl:194 G, `_build_help_type_text` HelpTree.jl:210 G, `is_reflection_leaf` DocumentReflection.jl:83 |
| 9 | `_describe_step` HeldMemory.jl:202, `_find_field_step` HeldMemory.jl:217, `_describe_memory_step` HeldMemory.jl:236, `_is_pointed_by` HeldMemory.jl:269, `_make_memory_places` HeldMemory.jl:276, `_add_graph_object!` MemoryGraph.jl:69, `_visit_pointed_objects` MemoryGraph.jl:103, `_visit_memory_elements` MemoryGraph.jl:118 |
| 10 | `load_standard_library!` StandardLibrary.jl:31, `_make_code_unit_task` HeldFrames.jl:117, `restart_with_window_threads!` Application.jl:781 S, `run_module_initializers!` DisplayWorkload.jl:194, `report_precompile_failure!` PrecompileFailure.jl:11 S G, `_report_loaded_package_failure!` PrecompileFailure.jl:20 S G, `__init__` PrecompileFailure.jl:29 S G, `measure_package_images` PrecompileMeasurement.jl:43, `compile_recorded_calls` PrecompilePackage.jl:110, `_compile_recorded_call` PrecompilePackage.jl:138, `find_repository_root` PrecompileRecording.jl:11, `_get_default_root` PrecompileRecording.jl:21 |
| 11 | `_open_language_server_streams!` LanguageServerConnection.jl:171, `_read_linux_colors` SystemColorQuery.jl:84 S, `_default_read` Clipboard.jl:68, `_default_write` Clipboard.jl:78 |
| 12 | `start_agent_connection!` AcpConnection.jl:122, `_push_sdl_event!` SdlWorkload.jl:98 S, `show` ProjectionReferenceStep.jl:173, `_read_folder_listing` FileSystemDocument.jl:483 G, `catch_exceptions` MessageLogCapture.jl:45, `_find_domain_format` PredFile.jl:105 S G, `build_task_graphics_entry` TaskGroupToWidget.jl:1643 S G, `_push_icon_mark!` WidgetDecoration.jl:98 G |
| 13 | `_find_event_type` GesturePattern.jl:9, `parse_gesture_pattern_rule` GesturePattern.jl:353, `make_template_builder` ProjectionTemplate.jl:41, `_evaluate_answer` ReferenceRules.jl:641, `_make_content_view_declaration` ContentViewDeclaration.jl:114 |
