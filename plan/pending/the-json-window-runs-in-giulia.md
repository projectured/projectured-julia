# The JSON window runs in Giulia

Status: DONE on 2026-12-26. The user approved the plan on 2026-12-25, with the seven proposals of section 5. All six steps
are done. No real window opened on the desktop: each test uses the driver `dummy`, and a real window needs the word of the user.

## 1. The goal

The converted JSON editor opens its window, draws the document, and takes keys and clicks from the window.

This plan is the window part of step 4 of [the editor moves to Giulia](the-editor-moves-to-giulia.md). The SDL backend of
the editor stays the one source: the converter translates `source/backend/sdl`. Nobody writes a second backend in Giulia.

The user started this work on 2026-12-25 as work that is independent of the key press.

## 2. What the window needs

Measured on 2026-12-25 with the driver `dummy` and the software renderer. The JSON example opened, drew, and took a click,
a text key, other keys, the wheel and a new size, and then it ended. The run had no fault. The script is
[EditorWindow.jl](../../tool/converter/rule/EditorWindow.jl). Giulia 5d3e31b6d gave the answers, for the program 9da314e38.

| | Smallest window | Window with all default wrappers |
|---|---:|---:|
| methods that run | 1,185 | 1,835 |
| methods that only the window needs, and not the key press | 622 | 1,272 |
| of these, Giulia accepts | 379 | 783 |
| of these, Giulia refuses | 243 | 489 |

The smallest window has only the wrapper of the window with the gestures. A wrapper is a layer around the document, such as
the command palette, the context menu and the tooltips.

The 243 refused methods of the smallest window have these reasons. A method can have more than one.

| Reason | Methods | With no other reason | Who builds it |
|---|---:|---:|---|
| functions of the library, such as `String(value)` and `append!` | 96 | 46 | on the way, for the key press |
| other forms, such as `@assert`, `@info` and `missing` | 58 | 10 | a part is in this plan, a part needs a session |
| calls of C, and values of the SDL package | 50 | 25 | **this plan** |
| `Dict`, `Pair`, `Set` | 49 | 16 | on the way, for the key press |
| `f(items...)`, a variable number of arguments, tuples | 40 | 15 | on the way, for the key press |
| types as values, `Val` | 37 | 12 | on `main` of Giulia in part, after the measure |
| ranges, own lists, lists from a rule | 26 | 7 | on the way, for the key press |
| own `getproperty`, values with an open type | 23 | 3 | on the way, for the key press |
| `ENV` and processes | 6 | 2 | not in the first window (section 5) |

The sorting reads the text of each reason. Nobody checked it against the branches on the way. The next daily record of the
converter gives newer numbers, because the list of the methods stays the same.

**C.** The smallest window calls 52 functions of SDL2, 9 functions of SDL2_ttf, `eglGetCurrentDisplay` and
`glXGetCurrentDisplay`. It uses the structs `SDL_Rect`, `SDL_Color`, `SDL_Surface`, `SDL_RendererInfo`, `SDL_version`
and `SDL_Event`. On Linux, C calls no function of the editor back.

## 3. What is proved

**Giulia can draw this picture.** A small program in Giulia 26a20f31f drew the first picture of the JSON editor with the same
library files as Julia. All 1,920,000 bytes are equal: 800 x 600 pixels with 895 colors, and 113 texts. The program is
in `probe/json-picture` on the branch `json-picture` of the Giulia repository. It is a test of the calls of C only. No part
of it goes into the editor.

**The arguments of C need a rule.** Julia converts each argument to the type of C. Giulia does not: it says
`C needs Int32, x gives Any`. Small programs showed what works:

| Form | Giulia |
|---|---|
| `Cint(x)` at the call, for an `Int`, an `Int32` and a `Float64` | works |
| a text for `Ptr{UInt8}` and `Ptr{Cchar}` | works |
| `C_NULL` for each address | works |
| one method for `Ref{SDL_Rect}` and one method for `Ptr{Cvoid}` | works |
| an array of structs | works |
| `unsafe_load(Ptr{SDL_KeyboardEvent}(address))` for one kind of event, when the address comes from C | works; "Giulia converter 2" tested it |
| the same read, when the address comes from a `Ref` of the program | refused, so the event must be in the memory of C |
| a parameter without a type, or with a union of `Ref` and `Ptr` | refused |
| a parameter with a type parameter of its own, as `draw(place::T) where {T}`, for an `Int`, a `Ref`, `C_NULL` and a value with an open type | works |
| a struct by its value, such as `SDL_Color` | refused; its 4 bytes go as a `UInt32` |

## 4. The steps

The plan has six steps. Steps 1 to 3 need no work of another session. The user added step 6 on 2026-12-25: "I'm more interested in
numbers, size, compilation speed, peak memory in compile, runtime, running speed, test time, etc. Compared to Julia".

- [x] **Step 1: the forms of C in the converter** (2026-12-25, section 7). *Needs nothing.*
  The converter writes `ccall`, `Ptr`, `Ref`, `C_NULL` and the reads of the memory of C, with the rules of section 5.
  *Done when* small Julia programs with each form of section 3 go through the converter and give the result of Julia.
- [x] **Step 2: the declarations of SDL** (2026-12-25, section 8). *Needs step 1.*
  The converter takes the used definitions of the package `SimpleDirectMediaLayer`: the 61 functions, the structs, and the
  enumerations as numbers.
  *Done when* a small Julia program opens a window, draws, sends one event of each kind through the queue of SDL and reads
  it. The converted program must give the same bytes and the same events.
- [x] **Step 3: the methods of the backend that only wait for C** (2026-12-26, section 9). *Needs step 2.*
  These are the 25 methods, and the replacements for the counters of time and memory, for `methods` and `which`, for the
  log lines, and for the six constants that change.
  *Done when* Giulia accepts them, and a new count replaces the tables of section 2.
- [x] **Step 4: the converted backend draws and reads** (2026-12-26, section 11). *Waited for* `Dict`, the functions of the library, the ranges and
  the calls with `items...`, which other sessions built for the key press. It also waited for the rest of the 58 other forms.
  *Done when* the converted backend draws the canvas of the JSON example with the same bytes as Julia, and 1,000 random events
  of SDL give the same inputs of the editor as in Julia.
- [x] **Step 5: the JSON editor in its window** (2026-12-26, section 12). *Waited for* the methods of the key press, and for tasks (`Channel` and
  atomic values).
  *Done when* 1,000 random keys, clicks, turns of the wheel and new sizes give the same document and the same pixels as
  in Julia. After that, a real window opens on the desktop, but only with the word of the user.
- [x] **Step 6: the JSON editor as an executable** (2026-12-26, section 13). *Needs step 5.* The user approved its start on 2026-12-26 at 01:37, with no real window: "yes, I approve all
  of them for this night". The user approved the land and the push of the branch on 2026-12-26 at 08:37: "Yes to all questions".
  `giulia build` makes one file from the converted editor of step 5, with no new function: the file opens the JSON example of step 5.
  The fonts come with the file, so it finds them on another computer too.
  *Done when* the random keys, clicks and new sizes of step 5 give the same document and the same pixels in the executable as in Julia. A
  file name as an argument and a save of the document are work for later.

The numbers against Julia, such as the size, the compile time and the memory, are in a plan of their own:
[the same JSON editor is measured in Giulia and in Julia](the-same-json-editor-is-measured-in-giulia-and-in-julia.md). Its step 3 measures the program of
step 6 in both languages. Two points of this plan help it: the random keys, clicks and new sizes of step 5 stand in one file that both programs read, and
the converted text of the window program stays in a form that Julia can run too.

Each test runs with the driver `dummy`, so it needs no screen and no graphics card.

## 5. The choices

The user approved the seven proposals on 2026-12-25. Step 1 changed proposal 3 to a simpler form.

| | Proposal | Rejected |
|---|---|---|
| 1 | **The smallest window comes first.** The wrappers follow after step 5. | All default wrappers from the start: 489 refused methods in place of 243. |
| 2 | **A log line writes a text to the error output, as in Julia.** `@info` and `@warn` do this, and `@debug` does nothing. Giulia gets `println(stderr, …)` with step 4 of its plan of the processes. Until then, the converter leaves the line out, and the report counts these lines. | Always nothing: a warning of the editor is then lost. |
| 3 | **A declaration converts its arguments itself, and each parameter has a type parameter of its own** (changed on 2026-12-25 in step 1). The calls of the backend stay as they are, and one method takes a `Ref` and `C_NULL`. | The conversion at each call, with a method for `Ref` and one for `C_NULL`. The user approved this first form. A test showed later that Giulia compiles a method with type parameters for each exact type, so the simpler form works. |
| 4 | **A comparison uses the library files of the Julia packages** (SDL 2.32.10 and SDL2_ttf 2.24.0). Another version can draw a text in another way. | The files of the system: this machine has no SDL2_ttf there. |
| 5 | **The plan uses SDL 2,** which `main` uses. The work of step 1 stays useful for SDL 3. | Wait for the branches of SDL 3: nobody decided whether they land. |
| 6 | **The sources of the editor do not change.** What needs another form gets a replacement in the rules of the editor. | Change `source/backend/sdl` for the converter. |
| 7 | **A constant that changes becomes a scoped value,** because Giulia has no global value that can change. The backend has six such constants on this path, for example `_DISPLAY_DENSITY_PROBED`. | A field of the backend: it needs a change of the sources. |

**Limits of the first window.** It reads no `ENV` and starts no process. So it does not ask `xrdb` for the density of the
display, it does not read the colors of the system, and it has no clipboard of the system. It runs on Linux only. The measure used
the driver `dummy`, so the calls that only X11 makes are not in the lists. Step 5 finds them before the real window.

## 6. The work beside other sessions

- The branch of the converter for this plan starts on `converter-key-press-forms`, and it lands after that branch, with its
  own word of the user. The rules for C are in files of their own where possible.
- "Giulia converter 2" keeps the key press. A change of a shared rule file needs a question to that session first.
- When a step needs a new form of the language of Giulia, the coordinator finds the session for it. This plan changes no
  file of the compiler of Giulia.

## 7. The report of step 1

[ForeignCallText.jl](../../tool/converter/source/ForeignCallText.jl) has the rules, and the part "Calls of C" of the
[converter guide](../../documentation/guide/converter-guide.md) describes them.

**The proof.** A small program calls 16 functions of `libc` and `libm`. It uses each form of section 3. Its 14
checks give the same result in Julia and in Giulia 26a20f31f.

**The real backend.** The converter wrote each call of C in `source/backend/sdl` that runs on Linux, but one. Six methods of the
backend still have a call of C as a reason:

| Method | Cause | What happens |
|---|---|---|
| `_start_system_colors_query!` | `jl_generating_output` asks Julia itself | a replacement in step 3 |
| `_answer_key_window_question`, `_install_key_window_answer!` | macOS | not in this plan |
| `_read_windows_colors`, `_read_registry_number` | Windows | not in this plan |
| `send_workload_inputs!` | `@cfunction`, for the precompile of Julia only | not in this plan |

This says only that the calls have a text. Most of these methods still wait for the declarations of SDL, which are step 2.

**Facts for the next steps:**

- In Julia, the names of the SDL libraries are absolute paths in the artifacts. The text has `libSDL2-2.0.so.0` and
  `libSDL2_ttf-2.0.so.0`. A run of the converted program needs `LD_LIBRARY_PATH` to use the same files as Julia.
- `pointer(values)` for an own array works only as an argument of C itself. The backend also gives it to a declaration of SDL, for
  example in `SDL_RenderGeometry`. Step 2 writes the array there.
- One test of the sample of the converter waits with Giulia on `main`: `test_forms_folds` needs `Dict`. It came with the
  branch below this one, and it is no fault of this step.

## 8. The report of step 2

[ForeignDeclaration.jl](../../tool/converter/source/ForeignDeclaration.jl) takes the declarations of C that a program names from a package,
and gives a struct with an array or a union the form that Giulia has. The part "The declarations of a library of C" of the
[converter guide](../../documentation/guide/converter-guide.md) describes the rules.

**The proof.** [SdlSample.jl](../../tool/converter/rule/SdlSample.jl) is a small Julia program with the forms of the backend. It opens a window with the
driver `dummy`, draws rectangles, a triangle and a text, asks the window its size and its display, and sends 11 events of different
kinds through the queue of SDL. The converted program in Giulia 26a20f31f gives the same check number over all 38,400 bytes of
the picture, the same answers of the window, and the same 11 events.

**The real backend.** The whole editor converts with 192 definitions of the SDL package, and none of them is refused by the table of the converter.

| Methods of the smallest window | Before | After step 2 |
|---|---:|---:|
| have a reason about C or SDL | 50 | 5 |
| have only such a reason | 25 | 1 |

The first column has the answers of Giulia, and the second has only the table of the converter. Step 3 asks Giulia. The 5 methods are
`_start_system_colors_query!`, `_find_native_window_handle` and `_set_x11_window_background!`, which read the bytes of an own array through an
address, and the constructor `SdlRenderer` and `_is_hashed_faithfully`, which name the type `Ptr` without its target.

**Decisions of the assistant in this step:**

| Decision | Rejected |
|---|---|
| `SDL_Event` is 7 numbers of 64 bits, and its `getproperty` computes each part from their bits. A read then has no effect, so Giulia can keep the result of a test. | A copy in the memory of C for each read. It works too, but each test that reads a field such as `key` would count as a test with an outside effect. |
| The rules are general: they know the forms of the packages Clang and CEnum, and not SDL. | A replacement by hand for each struct of SDL. |
| A value of an enumeration is its number. | A struct for each enumeration, as for `@enum`. C and the backend use the values as numbers. |

**Facts for the next steps:**

- **A declaration with one open argument.** Giulia then uses one compiled form for all types, and an address among the other arguments
  stops the run with `C needs Ptr{Int8}, title gives Any`. The converter now writes the type of each constant number, which was the cause in the
  sample. Step 4 must look for other open arguments, such as the parts of an event.
- **One check of this step was wrong, and step 3 corrected it.** A check in the sample program of step 1 had a wrong expected number, so it failed in Julia
  and in Giulia, and the comparison counted two equal results. Both sample tests now also ask that each test passes in Julia.
- `Bool(x)` of a number has a support function now. The range as an index, `events[1:4]`, waits for the work of another session.
- The whole editor converts in 2.5 minutes with 2.8 GB when nobody asks Giulia. This is enough to count the reasons of the table.

## 9. The report of step 3

**Constants that change.** A constant such as `const LIMIT = Ref(3)` becomes a scoped value, and each test starts in a `with` that gives it the
first value. A lock has the same form. So the six constants of the backend and `_FONT_LIBRARY_LOCK` have a text.
[ChangingConstant.jl](../../tool/converter/source/ChangingConstant.jl) has the rules.

**Calls that talk to Julia.** [JuliaProcess.jl](../../tool/converter/source/JuliaProcess.jl) gives them plain answers, because Giulia compiles before the
run and its run process gives a program no count of the memory:

| In Julia | In the converted text |
|---|---|
| the times of the compiler, the time and the bytes of the search for free memory | 0 |
| `@debug`, `@info`, `@warn`, `@error` | nothing, and the report counts the lines (proposal 2) |
| `@assert condition message` | `throw(AssertionError(message))` |
| `Sys.isapple() && action()` | nothing, because the converted program runs on the system that converted it |
| `Base.generating_output()` | `false` |

**Tables that never change.** `RADIX_PALETTE` and five other constants of the window hold a table or a list whose type is one of `ImmutableTable`,
`ImmutableList` and `TablePalette`. Julia can not prove that a second computation gives the same value. So the rules of the editor name these three
types in `fixed_types`. The converter computes the value two times, compares the content, and writes a function in place of the constant.

**Six replacements** in [EditorReplacements.gl](../../tool/converter/rule/EditorReplacements.gl): `_collect_wrapper_keywords` asks `methods`, and
its replacement gets the names from the converter. `_is_hashed_faithfully` and the constructor `SdlRenderer` name `Ptr` without its target.
`_read_x11_monitors`, `_detect_display_density!` and `_read_system_colors` ask `ENV` or start a process, and the first window does neither (section 5).

**Functions of Julia** that the library does not have yet: `round(x; digits)`, `~`, `zeros`, `fill`, `isfinite`, `filter` of a list, `floor(Int32, x)`,
`ceil(Int32, x)` and `typemax(UInt32)`. A test compares each one with Julia. The rounding is equal for 3,000,000 random numbers.

**The new count** (2026-12-26, json-window e32fd0f9d, Giulia 6c73b2d24 from section 11). The smallest window has 634 methods that the key press does not have. The list of
section 2 had 622, before the merge with newer sources of the editor.

| | Before, 2026-12-25 | Now |
|---|---:|---:|
| methods that only the window needs | 622 | 634 |
| the table of the converter accepts | not counted | 619 |
| Giulia takes them | 379 | 610 |
| refused | 243 | 24 |

One more method has no answer. Of the 24, four read the colors of the system with `ENV` and processes, which the first window does not do (section 5). Four belong to the workload for the precompile of Julia,
which no user of the window calls. The other 16 wait for small forms of the converter, such as `append!` with one element, `first` of a dictionary and `join` of symbols.

**Decisions of the assistant in this step:**

| Decision | Rejected |
|---|---|
| Each test starts with the first values of the constants that change. | The value of the test before: Giulia keeps results of tests, so the order of the tests is not fixed. |
| The counters of time and memory are 0 in each program. | A replacement for each function of the editor that reads them: more text by hand, with the same result. |
| A constant whose computation can give another value later, such as a path or a preference, has the value of the load in Julia. | A refusal: the folder of the fonts is such a constant. |
| A constant of a type in `fixed_types` is a function that computes its value at each use. The types are `ImmutableTable`, `ImmutableList` and `TablePalette`. The user approved this on 2026-12-25 at 22:00 for the local branches, with this rule: the converter writes the computation when Giulia can run it, and the computed data only when it can not, and the report names each table that is data. "Giulia converter 2" writes the form with the data. The cost: one read of a palette takes 54 to 250 microseconds and 72 to 205 KB in Julia, and the color of a role reads the Radix palette up to two times (numbers of the coordinator, 2026-12-25). The first picture of the JSON example reads the Radix palette 56 times, and later draws read it 0 times. It also asks 1,266 times for the path of a font, which reads two lists. Together this is about 7 ms with the times of Julia. Nobody measured it in Giulia yet. Before a land, one full draw is measured with these functions. | A refusal: the constant and each method that names it then have no text. |

## 10. The replacements for the window

A replacement is a function of the editor that a person wrote again in Giulia. The key of its Julia code stands beside it, so the converter
reports a replacement whose Julia code changed. The user sees this list before the question about the land.

| Function | Why Giulia can not take the Julia code | What the window loses |
|---|---|---|
| `_collect_wrapper_keywords` | Giulia has no `methods`. | nothing; the converter writes the names |
| `SdlRenderer` (the constructor) | Giulia has no type `Ptr` without its target. | nothing |
| `_render_image!` | the same | nothing |
| `_is_hashed_faithfully` | the same, and Giulia finds a field only by its name | nothing; an array has one dimension |
| `_refuse_key_focus!` | It gives macOS a function of Julia, and Giulia has no `@cfunction`. | nothing on Linux, where it does nothing in Julia too |
| `wake_backend!` | An event of SDL is a struct of 7 numbers in Giulia. | nothing |
| `record_paint_fault!` | Giulia gives the waiting calls only inside of a `catch`. | The record of a fault has no calls between the paint and the place that threw. |
| `font_search_path` | Giulia has neither `ENV` nor the folder of Julia. It asks the library of C for `PROJECTURED_FONT_DIR` and for the file of the program. | nothing on Linux; it finds the fonts in `share/projectured/font` beside the folder of the executable, as the editor of Julia does |
| `make_glyph_cursor_pixels` | Giulia has no matrix. | The pointer shows an arrow where the editor asks for an open or a closed hand. |
| `_read_x11_monitors` | The first window starts no process, so it does not ask `xrandr`. | SDL says which displays there are. |
| `_detect_display_density!` | The first window reads no `ENV` and does not ask `xrdb`. | The first window measures the density itself. |
| `_read_system_colors` | The first window starts no process. | The editor keeps its own appearance, light or dark. |
| `_wrap_list_value`, `_wrap_list_value_of`, `_wrap_list_value_of_kind` | TEMPORARY. Giulia has no call of a type that only the run knows. They call the added function `make_typed_list`, which has a method for `CellVector`, for `CellVector{T}` and for `ListDocument`. | nothing; a fourth kind of list gives an error |
| `map_event_position` | TEMPORARY. Giulia has no `convert` to a type that only the run knows. | nothing; each position of an event is an `Int` |
| `_constrain_field` | Giulia makes no tuple with a name that only the run knows. | A pattern of a gesture can only constrain `char`, `key` or `button`. The editor has no other pattern, and another name gives an error. |
| `_make_limit` | TEMPORARY. Giulia has no call of a type parameter whose value only the run knows. | nothing; a limit is an `Int` or a `Float64` |
| `make_insertion_document` | TEMPORARY, the same. | An empty place takes only an insertion document of JSON. Another kind gives an error. |
| `_scan_atomic!` | TEMPORARY. Giulia gives no names of the fields of a struct without its braces. It takes them from the type of the value. | nothing |
| `_compute_frame_part_measures` | TEMPORARY. Giulia has no pair with a tuple whose type only the run knows. | nothing; it takes exactly six counts |
| `_copy_unlinked_list_node` | Giulia has no `invoke` of a method with `Type{<:AbstractCell}`. It calls the added function `copy_fields_by_kind`, which has the body of `copy_document` for a document. | nothing |

**One temporary form that is no replacement.** The start of the program computes three tables one time, in place of a computation at each use. It is only for these three. The other
constants with a computed value stay functions.

| Table | The word of the user on 2026-12-26 | What it saves |
|---|---|---|
| `_FONT_FACES` and `_FONT_FACE_PATHS`, the fonts and their files | 01:13: "yes, compute the font tables one time at the start" | 5.1 ms of 13.9 ms for a later draw |
| `_FRAME_PART_MEASUREMENT_NAMES`, the names of the measures of a frame | 08:37: "Yes to all questions". The fourth one was: "Shall the program make one more table only at its start? A mean key in the window then needs 1.1 ms in place of 1.7 ms." | 0.6 ms of 1.7 ms for a mean key |

The way back: when Giulia has constants with a computed value, the line `start_constants` in [EditorSettings.jl](../../tool/converter/rule/EditorSettings.jl) and
[StartConstant.jl](../../tool/converter/source/StartConstant.jl) go away.

**The way back for the temporary replacements.** Each of them has `TEMPORARY` and its reason in [WindowReplacements.gl](../../tool/converter/rule/WindowReplacements.gl),
[JsonReplacements.gl](../../tool/converter/rule/JsonReplacements.gl) or [EditorReplacements.gl](../../tool/converter/rule/EditorReplacements.gl). When Giulia has the form, delete the replacement and convert the program again: the Julia code then has its own text.
The random inputs of step 5 say whether the result stays.

The replacements that the cells and the documents need belong to the plan of the key press.

## 11. The report of step 4

**The proof.** The converted SDL backend draws the canvas of the JSON example with the same 1,920,000 bytes as Julia, also in a second draw. 1,000 random events of
SDL give the same 790 inputs of the editor. [WindowPicture.jl](../../tool/converter/rule/WindowPicture.jl) is the program, and
[window-picture-tests.jl](../../tool/converter/rule/window-picture-tests.jl) runs it in both languages. The program has 1,496 definitions, and the two tests reach
1,180 of them. No text was changed by hand. The test file passes 4 of 4 in 3.5 minutes with 3.0 GB.

**The state of Giulia for this proof** is on no `main` yet. The tests ran with the local merge 6c73b2d24 of these three branches:

| Part | Where | State |
|---|---|---|
| entry 5 with 8 types inside each other | 5602603b6, local branch `type-depth-limit` | waits for its land |
| faults 159 and 160: a tuple as a key with an open value, and the exact type of `get(dictionary, key, default)` | 533e7e7b4, local branch `dictionary-headers` | the user approved the land |
| fault 161: `===` of a struct with a field of an open type | 2e7711384, local branch `open-field-identity` | lands with entry 6 |

**New rules of the converter:**

- A variable that gets another type in each branch of an `if` has a variable of its own in each branch, when only the branches name it.
- A declaration of C has the type of its result, and a second method for a text whose type only the run knows.
- The address of an own object has its type behind the call.
- `zip` of two texts takes the letters of the second one with their exact type.

**The first rough table.** The program is [WindowPicture.jl](../../tool/converter/rule/WindowPicture.jl): it draws the 113 texts of the JSON example with the driver `dummy`
and the renderer in memory. Both languages compile the same file `program.gl` with 17,421 lines, byte for byte. Only Giulia gets 602 more lines, the functions that Julia
has itself. Each job had 2 cores, and other jobs ran on the other cores. Measured on 2026-12-26 with Giulia 6c73b2d24 (local) and Julia 1.12.7.

| | Giulia | Julia, the same text | Giulia against Julia |
|---|---:|---:|---|
| a later full draw, middle value | 8.8 ms | 6.9 ms | 1.3 times the time |
| the first picture in a new process, compiled before | 28 ms | 46 ms | 0.6 times |
| the whole process with 2 draws | 0.07 s | 0.21 s | a third |
| memory of the process with 2 draws | 50 MB | 309 MB | a sixth |
| memory of the process with 101 draws | 337 MB | 407 MB | 0.8 times |
| check and compile of the whole program | 12 s | 12 s | the same |
| the executable after it | 2 s | not measured | |
| memory of the compile job | 800 MB | 730 MB | 1.1 times |
| size | 2.2 MB, the whole executable without SDL | 14 MB, the image of the package without Julia itself | a sixth |
| a small change of one method, with both tests | 0.2 to 0.4 s | not measured | |

- The middle values are those of 9 runs with 101 draws for each language, in turn on the same cores.
- "Check and compile" is `giulia set` with the whole program on the loaded library. It includes the two tests. For Julia, it is the precompile of a package with a
  workload of three draws.
- The control, the original packages in Julia 1.14, needs 6.1 to 6.8 ms for a later draw. So the converter does not make this program slower for Julia.

**The two font tables** were the largest cause. With a computation at each use, a later draw needed 13.9 ms in Giulia and 10.8 ms in Julia. The start of the program computes them
now (section 10), and this saves 5.1 ms and 3.9 ms.

**The largest functions of a later draw**, from `giulia profile` and the profile of Julia, for the same text. A share is a part of the whole run. The program also makes a new
document for each draw, and this work is in the shares, but not in the time of a draw.

| Function | Share in Giulia | Share in Julia | Cause |
|---|---:|---:|---|
| the functions of SDL | 42 % | about 66 % | the same C code in both |
| `compute_font_path`, with the calls below it | 28 % | 10 % | see the next rows |
| - `_is_same_family` | 16 % | 9 % | the text of the converter: `zip(a, collect(b))` makes a list for each comparison (3 %). The rest is code for arguments of the open type `AbstractString`. |
| - the loop over the list of the fonts, `iterate(AbstractVector, Tuple)` | 5 % | less than 1 % | the library of Giulia: the loop calls a method for each item of an own list |
| `make_json_screen`, a new document | 12 % | 1 % | structs with type parameters get their fields by `args...`, and only the run knows the types |
| the search for free memory | 11 % | 6 % | more new values, and the search itself |
| `get_field_at` | 3 % | 0 % | a support function of the converter: `getfield(value, place)` with a place that only the run knows |

The font search explains the difference of a later draw: about 2.5 ms in Giulia and 0.7 ms in Julia. The editor itself searches the same few fonts about 1,000 times in one draw.
The causes of `_is_same_family` and `make_json_screen` are a reading of the text and of the profile. No trial measured a repair yet. The user chooses which repair comes first.

**Fault 168:** the profile of a function that prints and gives `nothing` is empty. The smallest program is
`probe/json-picture/EmptyProfile.gl` in the worktree `giulia-json-picture` of Giulia. Nobody repairs it before the JSON editor.

## 12. The report of step 5

**The result.** The converted JSON editor opens its window and takes all 1,000 random inputs. After each input it has the same document as in Julia, and each fifth picture
has the same pixels. The proof is from 2026-12-26, 07:11, with json-window d0d2a171b and Giulia cac7b0f92. The converter made the whole program from nothing, and no
text was changed by hand.

| | Count |
|---|---:|
| definitions of the program | 4,404 |
| Giulia takes them | 4,348 |
| methods that only stop, because Giulia does not take their own body | 14 |
| lines of the run that are equal to Julia | 1,040 of 1,040 |

The run calls none of the 14 methods. They compute colors in OKLCH, read a color from a text, make a matrix of cells or belong to a pane.
A complete run needs 17 minutes and 7.1 GB with 2 cores: 3 minutes for the conversion, 12 for the questions to Giulia, and 2 for the tests and the executable.

**The program.** [JsonWindow.jl](../../tool/converter/rule/JsonWindow.jl) opens the JSON example in the smallest window, with the driver `dummy` and the renderer in memory.
It reads [JsonWindowInputs.txt](../../tool/converter/rule/JsonWindowInputs.txt), which has 1,000 random inputs: 302 clicks, 397 keys, 206 letters, 69 turns of the
wheel and 26 new sizes. Each input goes through the queue of SDL, as from a real window. A new window opens for each 25 inputs, because one letter can put a number in the
place of the whole document, and the next inputs then test very little. The tests compare one number of all documents and pictures of the run:

- `test_first_picture`: the document and the picture of a window without inputs.
- `test_window_inputs`: the documents after each input and the pictures after each fifth input, for the first 50 inputs, because Giulia gives a test 1 s of the processor.
- The executable takes all 1,000 inputs and writes 1,040 lines, one for each input and one for each window. In Julia, the run has 112 different documents and 166 different pictures.

[json-window-tests.jl](../../tool/converter/rule/json-window-tests.jl) runs the two tests and the executable in both languages.

**In Julia**, two runs give the same numbers, and so does a run that loads the packages from their source.

**Only the methods that run.** The names in the program reach 18,906 definitions, and one answer of Giulia for them needs more than 4 minutes. So
the part has a list of the 4,312 methods that the 1,000 inputs run in Julia ([JsonWindowMethods.txt](../../tool/converter/rule/JsonWindowMethods.txt)). Each other method
keeps its head, and its body only stops with its name. Giulia then checks 4,404 definitions. This is a decision of the assistant.

**New rules of the converter.** [The guide](../../documentation/guide/converter-guide.md) has each of them in its table:

- A list with calls of two different structs is `collect_shared((a, b))`, and `narrow_list` gives a list the nearest type above its values.
- `collect` takes each value that a `for` takes, also a struct of the program with its own `iterate`.
- A dictionary whose keys or values have the open type `Tuple` or `NamedTuple` has `Any` in this place.
- `Ref{Any}()` starts with `nothing`.
- `write(io, value)` with a variable is `write_open_value(io, value)`, because a `Char` has no method of `write`.
- `tryparse(Int, text)` with an open text is `tryparse_integer(text)`, and the same for `Float64`.
- An own `hash` has the result type `UInt64`. Without it, Giulia refused an own `hash` whose body only stops, and then took its own `hash` for the struct. That is a silent difference.
- **A refused method gets its own body one more time after the last question.** An error of another method can be the reason of a refusal, and it is gone later. Without this
  rule, a run from nothing lost 3 correct methods, and the first picture did not come.
- `get(7, 1, nothing)` has a method for a number, as in Julia. The editor asks `hasmethod(get, …)`, so without this method a reference had no place.

**Faults of the editor.** 7 of 10 start numbers for the random inputs reach a `SelectionMismatchException` in Julia, in each case after a selection with Shift. The inputs of the
tests reach none of them, and this plan repairs none:

| What the user does | The selection that has no place |
|---|---|
| a selection with Shift in a value that is no text, and then a click | `JsonBool.value::Bool[5]`, `JsonBool.value::Bool{5:4}`, `JsonNumber.value::Int64[2]` |
| Shift with the right arrow in an empty key or in an empty number | `JsonObjectEntry.key::String[1]`, `JsonNumber.value::Nothing{0:17}` |
| Shift with Tab or with the arrow up, and then a click on an empty text | `JsonString.value::String{3:5}` |

The test program has no fault barrier, so it stops there. The editor of a user records the fault and goes on.

## 13. The report of step 6

**The result.** `giulia build` makes one executable from the converted editor of step 5. It takes all 1,000 inputs and writes the same 1,040 lines as Julia, with the documents and
the pictures. This is from 2026-12-26, 07:14, with json-window d0d2a171b and Giulia cac7b0f92, with the driver `dummy` and no real window.

**The fonts.** They stand beside the program, in `share/projectured/font`, as in the editor of Julia. Two runs show that it finds them on another computer too. In both, the
folder of the fonts in the checkout is empty for the program:

| The run | The result |
|---|---|
| with the fonts beside the program | 1,040 of 1,040 lines are equal to Julia |
| without them | it stops: `The font file "…/UbuntuMono-B.ttf" is not installed.` |

[json-window-tests.jl](../../tool/converter/rule/json-window-tests.jl) has the first run too. It needs the program `bwrap`, and it does not work inside `julia-worktree run`, which uses `bwrap` itself. There the
test skips this one check, and a run outside of it does the check.

**The search for the fonts was the last fault.** Julia never calls `font_search_path` when the checkout has the fonts, so the list of the methods that run did not have it, and
the executable stopped. The run for the list now also looks for a font that is not at its place.

**What the other computer needs.** The program opens these libraries by name: SDL2, SDL2_ttf, `libX11.so.6`, `libEGL.so.1`, `libGL.so.1` and `libm.so.6`. They do not come with it.

**After the merge with ae26b40e9** (json-window f5f0a8c38), all checks passed again with Giulia cac7b0f92, and a complete run with Giulia 1633555c4 also gives 1,040 equal lines. The complete
run needs 6 to 9 minutes now, because each question sends only what changed.

**The rough numbers.** Both languages compile the same converted text. The compiles had 8 cores and the runs one processor, 2026-12-26, other jobs on the other cores. "Giulia" is 1633555c4 with
`build --small`, and "Julia" is 1.14.0-beta2.37 with a package that is compiled ahead. The rows of Giulia and the two rows of a key are from the text f3a0d5f4 of d37ba61ac. The session
"Giuia optimization" measured the other rows of Julia with the text 390b931d, which makes the third table of section 10 again for each frame.

| | Giulia | Julia |
|---|---:|---:|
| compile of the whole program | 19.7 s | 27 to 38 s |
| the executable after it | 15.5 s | not measured |
| size of the executable, without SDL | 8.8 MB | not measured |
| the same as an archive | 1.1 MB | not measured |
| a process with one window and one input | 0.11 s, 75 MB | 0.24 s, 285 MB |
| a process with all 1,000 inputs | 7.2 s, 280 MB | 7.1 s, 321 MB |
| - open 40 windows | 3.4 s | 2.8 s |
| - take 1,000 inputs | 2.5 s | 2.3 s |
| - check the documents and 240 pictures, which only the test needs | 1.5 s | 1.5 to 1.8 s |
| one key with its picture, the mean of 1,001 | 1.06 ms | 0.84 ms |
| one key with its picture, the middle one | 0.44 ms | 0.25 ms |

**Where the time of a key went before the third table of section 10**, from the profile of 1,000 keys. A share times the time of the run gives a rough number for each key:

| Part | Giulia | Julia |
|---|---:|---:|
| draw the changed part of the window, almost all in SDL | 0.79 ms | 0.63 ms |
| make the table `_FRAME_PART_MEASUREMENT_NAMES` | 0.69 ms | 0.10 ms |
| read the key and find its operation | 0.32 ms | 0.34 ms |

`_FRAME_PART_MEASUREMENT_NAMES` is a constant in the editor and a function in the converted text, so each frame made it again. The user approved at 08:37 that the start of the
program makes it one time (section 10). The table is in the text since a7d76df4d. The two texts differ only in the three starts that name it:

| One key with its picture | Giulia | Julia |
|---|---:|---:|
| without the table at the start (698365e10, text 97d0da34), the mean of 1,001 | 1.64 ms | 1.00 ms |
| with it (d37ba61ac, text f3a0d5f4), the mean of 1,001 | 1.06 ms | 0.84 ms |
| without it, the middle key | 0.99 ms | 0.34 ms |
| with it, the middle key | 0.44 ms | 0.25 ms |

Each number is the middle of 12 runs on one processor, 2026-12-26, 10:04. The runs of the two texts alternate in Giulia. The editor is the same process for all runs of Julia, and a new
process for each run of Giulia.

**The commit 9c6c77007 named the table, and nothing changed.** Giulia can not compute this constant, so its function gives the value of Julia as written data. The converter writes this
text after it looks for the starts that reach a constant, and a definition without a text did not count there. So no start gave the table its value. Now such a constant counts.

**The last checks**, on d37ba61ac with Giulia 1633555c4. This commit has the smaller daily run of the plan [the editor moves to Giulia](the-editor-moves-to-giulia.md):

| Check | Result |
|---|---|
| the tests of the converter, without Giulia, with Giulia, and the calls of C | 1,381, 1,406 and 63 pass |
| [json-window-tests.jl](../../tool/converter/rule/json-window-tests.jl) | 4 pass, 1 skips, 7 min 27 s, 4.6 GB |
| the executable with the hidden fonts, by hand | 1,040 of 1,040 lines are equal to Julia |
| [window-picture-tests.jl](../../tool/converter/rule/window-picture-tests.jl) | 4 pass |
| `sdl-sample-tests.jl` | 10 pass |

## 14. The forms that Giulia does not have yet

No form of this list stops steps 5 and 6: each one has a rule of the converter or a replacement of section 10. The coordinator puts the list into the plan of the
types, after the JSON editor. Each program below is complete, and `test_open` gives `true` in Julia 1.14.0-beta2. The answers are of Giulia 1633555c4, 2026-12-26.

**Giulia accepts the program, and the run stops.** This is the worst kind for a user, because the check says nothing. Numbers 1 to 5 are together **fault 182** of Giulia: `set` shows no
error, and the run stops with "is not in the language yet". Number 7 is **fault 181**, a wrong result: Julia gives an empty reference. Numbers 3 and 1 come first, as the coordinator asked.

**Number 3: a call of a type that only the run knows.**

```julia
struct Empty
end

function make_empty(::Type{T}) where {T}
    return T()
end

function make_limit(::Type{T}, limit::Real) where {T}
    return T(limit)
end

function find_type(types, place::Int)
    return types[place]
end

function test_open()::Bool
    return make_empty(find_type(Any[Empty, Int], 1)) isa Empty && make_limit(find_type(Any[Empty, Int], 2), 3.0) === 3
end
```

- Giulia: `set` shows no error. The run stops: "the type T in a call that selects its method in the run is not in the language yet".
- In the program: `_make_limit`, `make_insertion_document` and the three functions that make a list for a document have a temporary replacement.

**Number 1: a type parameter whose value is the open type `NamedTuple` or `Tuple`.**

```julia
struct Kind
    size::Int
end

function make_table(::Type{V}) where {V}
    return IdDict{Any,V}()
end

function count_open(items)
    table = make_table(NamedTuple)
    for item in items
        table[item] = (count = 1,)
    end
    return length(table)
end

function test_open()::Bool
    return count_open(Any[Kind(1), "b"]) == 2
end
```

- Giulia: `set` shows no error. The run stops: "a type parameter as a type, when its value is a tuple in the place of an open type, is not in the language yet".
- In the program: the converter writes `Any` in the place of `NamedTuple` or `Tuple` as the type of the keys or the values of a dictionary.

**Number 2: a pair with a tuple whose type only the run knows.**

```julia
function measure(place::Int, parts)
    return parts[place]
end

function name_part(parts)
    part = measure(1, parts)
    return :reader => part
end

function test_open()::Bool
    return name_part(Any[(1, 2), "b"]).second == (1, 2)
end
```

- Giulia: `set` shows no error. The run stops with the same message as number 1.
- In the program: `_compute_frame_part_measures` has a temporary replacement, in which the type of the tuple is exact.

**Number 4: a list of values of different structs, whose types only the run knows.**

```julia
struct Note
    size::Int
end

struct Envelope
    name::String
end

function list_both(first, second)
    return [first, second]
end

function test_open()::Bool
    return length(list_both(Note(1), Envelope("a"))) == 2
end
```

- Giulia: `set` shows no error. The run stops: "an array of values with different types, whose types only the run knows, is not in the language yet". When the check knows both types, `set` refuses the list: "this array needs Note, Envelope gives Envelope".
- In the program: the converter writes `make_value_list` or `collect_shared` of its support functions.

**Number 5: the names of the fields of a struct without its type parameters.**

```julia
struct Pair2{A,B}
    left::A
    right::B
end

function count_names(type::Type)
    return length(fieldnames(type))
end

function test_open()::Bool
    types = Any[Pair2, Int]
    return count_names(types[1]) == 2
end
```

- Giulia: `set` shows no error. The run stops: "the language does not find the fields of Pair2, which leaves a type parameter open". When the text names the struct, `set` refuses it: "`fieldnames` takes no Pair2 without a type for each type parameter yet".
- In the program: `_scan_atomic!` has a temporary replacement, which takes the names from the type of the value.

**Number 7: an empty reference of the type `Ref{Any}`.**

```julia
function find_last(items)
    found = Ref{Any}()
    for item in items
        found[] = item
    end
    return found[]
end

function test_open()::Bool
    return find_last(Any[1, "b"]) == "b"
end
```

- Giulia: `set` shows no error. The run stops with an `UndefRefError` at `Ref{Any}()`, before the first write.
- In the program: the converter writes `Ref{Any}(nothing)`.

**Giulia refuses the program at the check.**

**Number 6: a method for tuples of each length, and `map` over two tuples.**

```julia
function subtract(whole::NTuple{N,Int}, part::NTuple{N,Int}) where {N}
    return map((a, b) -> max(0, a - b), whole, part)
end

function test_open()::Bool
    return subtract((3, 2), (1, 4)) == (2, 0)
end
```

- Giulia: `set` refuses `NTuple{N,Int}`: "write the number of the parts as a number from 0 to 100". With `Tuple{Int,Int}` in its place, it refuses `map`: "map exists as map(Any, Tuple)".
- In the program: the replacement of number 2 has both forms written out.

**Number 8, first part: `<` of two texts.**

```julia
function is_first(left::String, right::String)
    return left < right
end

function test_open()::Bool
    return is_first("a", "b")
end
```

- Giulia: `set` refuses it: "`<` needs two numbers, it gets String and String".
- In the program: the converter writes `is_before` of its support functions.

**Number 8, second part: `convert` to a type that only the run knows.**

```julia
function find_type(types, place::Int)
    return types[place]
end

function change_type(types, value)
    return convert(find_type(types, 1), value)
end

function test_open()::Bool
    return change_type(Any[Float64], 3) === 3.0
end
```

- Giulia: `set` refuses it: "there is no function or struct convert".
- In the program: `map_event_position` has a temporary replacement.

**Number 8, third part: a tuple with a name that only the run knows.**

```julia
function name_value(name::Symbol, value)
    return NamedTuple{(name,)}((value,))
end

function test_open()::Bool
    return name_value(:size, 3) == (size = 3,)
end
```

- Giulia: `set` refuses it: "a call of its type is not in the language".
- In the program: `_constrain_field` has a replacement with the three names that the editor uses.

**A slow place of the library.** This is no missing form, but it is the reason why the table of section 13 is so expensive. `Dict{K,V}(table)` copies a dictionary with 56 entries:

```julia
function make_names()::Dict{Tuple{Symbol,Symbol},Symbol}
    names = Dict{Tuple{Symbol,Symbol},Symbol}()
    for part in (:evaluate, :print, :paint, :reader, :frame, :feed, :input, :rest)
        for measure in (:time, :reads, :checks, :computes, :stops, :invalidations, :writes)
            names[(part, measure)] = measure
        end
    end
    return names
end

function copy_table(::Type{K}, ::Type{V}, table::AbstractDict)::Int where {K, V}
    return length(Dict{K,V}(table))
end

function run_copies()::Int
    names = make_names()
    total = 0
    for round in 1:20000
        total = total + copy_table(Tuple{Symbol,Symbol}, Symbol, names)
    end
    return total
end
```

| One processor, Giulia 1633555c4, 2026-12-26 | Giulia | Julia 1.14.0-beta2.37 |
|---|---:|---:|
| one copy, `copy_table` | 36.5 to 36.9 µs | 0.6 to 0.9 µs |
| fill the dictionary one time, `make_names` | 2.4 µs | 1.3 µs |

So the fill with known types is fast, and the copy is 15 times slower than the fill. The profile of `run_copies` has all its time in `merge!` of two dictionaries. This method first makes a list
of all pairs, and then gives each pair to `setindex!`, `hash` and `take_key` in the form for open types. Of the time, 86 % is in functions of the machine and not in the code of the methods.
