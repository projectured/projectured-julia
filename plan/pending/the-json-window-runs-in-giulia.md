# The JSON window runs in Giulia

Status: APPROVED by the user on 2026-12-25, with the seven proposals of section 5. Steps 1 and 2 are done on the local
branch `json-window`. A land and a push need their own word of the user.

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
- [ ] **Step 3: the methods of the backend that only wait for C.** *Needs step 2.*
  These are the 25 methods, and the replacements for the counters of time and memory, for `methods` and `which`, for the
  log lines, and for the six constants that change.
  *Done when* Giulia accepts them, and a new count replaces the tables of section 2.
- [ ] **Step 4: the converted backend draws and reads.** *Waits for* `Dict`, the functions of the library, the ranges and
  the calls with `items...`, which other sessions build for the key press. It also waits for the rest of the 58 other forms.
  *Done when* the converted backend draws the canvas of the JSON example with the same bytes as Julia, and 1,000 random events
  of SDL give the same inputs of the editor as in Julia.
- [ ] **Step 5: the JSON editor in its window.** *Waits for* the methods of the key press, and for tasks (`Channel` and
  atomic values).
  *Done when* 1,000 random keys, clicks, turns of the wheel and new sizes give the same document and the same pixels as
  in Julia. After that, a real window opens on the desktop, but only with the word of the user.
- [ ] **Step 6: the JSON editor as an executable.** *Needs step 5.* It starts only with the word of the user.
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

COUNT_HERE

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
| `font_search_path` | Giulia has neither `ENV` nor the folder of Julia. | It finds a font only at its path in the checkout. |
| `make_glyph_cursor_pixels` | Giulia has no matrix. | The pointer shows an arrow where the editor asks for an open or a closed hand. |
| `_read_x11_monitors` | The first window starts no process, so it does not ask `xrandr`. | SDL says which displays there are. |
| `_detect_display_density!` | The first window reads no `ENV` and does not ask `xrdb`. | The first window measures the density itself. |
| `_read_system_colors` | The first window starts no process. | The editor keeps its own appearance, light or dark. |
| `_wrap_list_value`, `_wrap_list_value_of`, `_wrap_list_value_of_kind` | TEMPORARY. Giulia has no call of a type that only the run knows. They call the added function `make_typed_list`, which has a method for `CellVector`, for `CellVector{T}` and for `ListDocument`. | nothing; a fourth kind of list gives an error |
| `_copy_unlinked_list_node` | Giulia has no `invoke` of a method with `Type{<:AbstractCell}`. It calls the added function `copy_fields_by_kind`, which has the body of `copy_document` for a document. | nothing |

One more definition stays outside of the converter until Giulia has the repair of fault 161: the key of the table of textures, `_TextTextureKey`, has an own
`isequal` and `hash`. Only the local trial of step 4 uses it.

The replacements that the cells and the documents need belong to the plan of the key press.

## 11. The report of step 4

**The proof.** The converted SDL backend draws the canvas of the JSON example with the same 1,920,000 bytes as Julia, also in a second draw. 1,000 random events of
SDL give the same 790 inputs of the editor. [WindowPicture.jl](../../tool/converter/rule/WindowPicture.jl) is the program, and
[window-picture-tests.jl](../../tool/converter/rule/window-picture-tests.jl) runs it in both languages. The program has 1,496 definitions, and the two tests reach
1,180 of them. No text was changed by hand.

**The state of Giulia for this proof** is on no `main` yet:

| Part | Where | State |
|---|---|---|
| entry 5 with 8 types inside each other | 5602603b6, local branch `type-depth-limit` | waits for its land |
| faults 159 and 160: a tuple as a key with an open value, and the exact type of `get(dictionary, key, default)` | 533e7e7b4, local branch `dictionary-headers` | the user approved the land |
| fault 161: `===` of a struct with a field of an open type | local branch `open-field-identity` | in work; the trial changed one line of `find_equal_key` in its own copy of the library |

**New rules of the converter:**

- A variable that gets another type in each branch of an `if` has a variable of its own in each branch, when only the branches name it.
- A declaration of C has the type of its result, and a second method for a text whose type only the run knows.
- The address of an own object has its type behind the call.
- `zip` of two texts takes the letters of the second one with their exact type.

**The first times.** One full draw of the 113 texts, with the driver `dummy` and the renderer in memory, on 2 cores. The program was compiled before.

| | Giulia, converted text | Julia, original packages |
|---|---:|---:|
| the first picture in a new process | 43 ms | 724 ms, with its compile |
| the first picture in a second window | 43 ms | 22 ms |
| a later full draw, median | 19 ms | 5.9 ms |

The original packages are only a control. The comparison of one text in both languages belongs to
[the plan of the measures](the-same-json-editor-is-measured-in-giulia-and-in-julia.md).

**The cost of the tables that are functions.** `_FONT_FACES` and `_FONT_FACE_PATHS` need 3.6 ms of the 19.1 ms of a later draw, because each search for a font makes both
lists again. The other 23 constants of this kind are single values, and the profile shows none of them. The user approved the present form on 2026-12-25, so
another form needs a new word. The assistant proposes (a):

| | Form | Measured, or its price |
|---|---|---|
| a | A scoped value that the program sets one time at its start, as for the constants that change. | 15.5 ms for a later draw, and 34 ms in place of 43 ms for the first picture. It needs no change of Giulia. Each start of the program computes each table, also one that it does not use. |
| b | A constant with a computed value in Giulia. | Not measured. It changes the rule "A constant has a literal value" in the invariants of Giulia. |
| c | The present form. | 19.1 ms |
