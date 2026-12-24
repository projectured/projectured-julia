# What Giulia accepts of the projectured editor

Made by `tool/converter` from the commit `f9d0c0a96` of the program and the commit `cfcf3a96` of Giulia.

- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.
- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.

## The definitions

| Definitions | All | Accepted | Share | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|---:|
| methods that a person wrote | 15802 | 6881 | 43.5 % | 1097 | 1594 |
| methods that a macro of the program made | 15106 | 7373 | 48.8 % | 37 | 37 |
| structs | 2980 | 2073 | 69.6 % | 610 | 610 |
| abstract types | 813 | 813 | 100.0 % | 813 | 813 |
| constants | 1012 | 252 | 24.9 % | 247 | 247 |
| functions without a method | 550 | 550 | 100.0 % | 550 | 550 |
| other code at the top level | 0 | 0 | - | 0 | 0 |

## The program in the store

- Definitions in the branch `editor`: 12306.
- Types that Giulia does not accept yet, with an abstract type in their place: 854. So Giulia can check the methods that name them. No value has such a type.
- Accepted definitions that stay out: 5636. A later definition has the same name and types, a method has the name of a type that Giulia does not accept, or the code asks a value for a type that is not there.

## The replacements

A replacement is a definition that Giulia has in a form of its own. An old one replaces a definition that changed. The converter does not use it, and refuses the definition. A person then compares both forms, and writes the hash of today into the replacement.

| Definition | State | Hash of today | Reason | Place |
|---|---|---|---|---|
| `ProjecturedKernel.CellModule._CELL_WRITER_CHECK_ENABLED` | used | `467c85e1d22899e3` | A program of Giulia has no preferences, so the check of the writer has its default, which is on. | `EditorReplacements.gl:3` |

## The plans of Giulia

The last two columns give the share of the written methods that are accepted when Giulia has this plan and each one above it. The last column does not count the missing functions, types, values and macros of Julia.

The plan *operations* is `an-operation-is-a-call-of-a-function.md`. Four rows are no plans. *The converter*: Giulia has a form for it, and the converter does not write it yet. *Another form*: the program gets another form at these places, or a replacement. *A rule of Giulia*: the plans say that the language refuses it, so the program or the rule must change. *No plan*: no plan names it.

| Plan | Methods that need it | Methods that need only it | Accepted after it | Without the library |
|---|---:|---:|---:|---:|
| today |  |  | 43.5 % | 62.8 % |
| A | 7015 | 4979 | 75.1 % | 75.1 % |
| B | 948 | 600 | 79.9 % | 79.9 % |
| C | 805 | 224 | 83.9 % | 83.9 % |
| D | 1125 | 506 | 90.5 % | 90.5 % |
| operations | 227 | 30 | 91.6 % | 91.6 % |
| macros | 408 | 90 | 94.1 % | 94.1 % |
| E | 455 | 108 | 96.8 % | 96.8 % |
| the converter | 53 | 8 | 97.1 % | 97.1 % |
| another form | 98 | 6 | 97.5 % | 97.5 % |
| a rule of Giulia | 93 | 19 | 98.1 % | 98.1 % |
| no plan | 308 | 218 | 100.0 % | 100.0 % |

## The reasons

The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.

| Reason | Plan | Methods that need it | Methods that need only it | Places |
|---|---|---:|---:|---:|
| a function of the library of Julia | A, step 5 | 4988 | 1857 | 12061 |
| a type of the library of Julia | A, step 5 | 1812 | 493 | 3841 |
| a list from a rule | A, step 4 | 1305 | 241 | 1900 |
| a field whose name is a value, or a question about the fields of a type | D | 1125 | 506 | 1929 |
| `f(items...)` | A, step 3 | 831 | 168 | 1281 |
| a dictionary or a set | C, step 4 | 742 | 162 | 1139 |
| an argument or a field with the type `Type{T}` | B, step 4 | 589 | 316 | 625 |
| a range as a value | A, step 4 | 541 | 44 | 800 |
| code as a value | macros | 408 | 90 | 935 |
| a file, a process or the network | E | 376 | 81 | 1109 |
| a question about a type, such as its name or the type above it | operations, step 6 | 227 | 30 | 289 |
| a method of a function of the library of Julia | A, step 5 | 226 | 44 | 226 |
| a variable number of arguments | A, step 3 | 211 | 16 | 214 |
| a union, a computed type, or a type without the types in its braces, as a value | B, step 4 | 201 | 119 | 209 |
| a value of the library of Julia | A, step 5 | 191 | 12 | 357 |
| the type of a tuple with any number of parts | A, step 3 | 191 | 38 | 227 |
| a macro of the library of Julia | A, step 5 | 150 | 17 | 201 |
| an operation that Giulia does not have for a value with an open type | no plan | 148 | 148 | 148 |
| a value with an open type in a call or a test that needs a type with parameters | B, step 4 | 147 | 147 | 147 |
| a regular expression | A, step 4 | 130 | 8 | 167 |
| a call with a point, `f.(items)` | A, step 4 | 107 | 13 | 162 |
| a question about the methods or the modules of the program | another form | 97 | 5 | 125 |
| a function of the library of Giulia with values that it does not take | A, step 5 | 84 | 40 | 104 |
| a text from a value with an open type | A, step 4 | 76 | 76 | 76 |
| an operation of texts, such as `*` | A, step 4 | 72 | 72 | 72 |
| a module as a value | a rule of Giulia | 71 | 8 | 92 |
| the type of a function, or a function of the language that is no value | no plan | 69 | 37 | 69 |
| a loop over a value with an open type | C, step 4 | 62 | 62 | 62 |
| a type parameter in a form that Giulia does not have | B, step 4 | 59 | 7 | 71 |
| a task, a lock or a timer | E | 57 | 17 | 81 |
| a `try` that gives a variable its value and has a jump out of it | the converter | 38 | 2 | 39 |
| a matrix | A, step 4 | 33 | 2 | 38 |
| a call of C | E | 28 | 9 | 48 |
| the call of a value with keywords | no plan | 25 | 3 | 53 |
| `eval` | no plan | 21 | 0 | 34 |
| an operation that Giulia does not have for these types | no plan | 20 | 20 | 20 |
| a text from a value such as a type or a list | A, step 4 | 19 | 19 | 19 |
| a closure or a local function in a form that Giulia does not have | no plan | 18 | 1 | 23 |
| a method of a function of the language that takes none | a rule of Giulia | 10 | 0 | 10 |
| another form of Julia | the converter | 10 | 6 | 16 |
| a variable with values of two types | a rule of Giulia | 7 | 7 | 7 |
| a list `[a, b]` of values with an open type | no plan | 6 | 6 | 6 |
| a global variable | a rule of Giulia | 5 | 4 | 7 |
| a scoped value in another form than `with(NAME => value)` and `NAME[]` | the converter | 4 | 0 | 4 |
| a call of the type of a named tuple | no plan | 3 | 3 | 3 |
| a call that selects its method by a tuple in a value with an open type | A, step 3 | 3 | 3 | 3 |
| a method with the name of an abstract type | no plan | 2 | 0 | 2 |
| `hasmethod` of a function or with types that only the run knows | no plan | 2 | 0 | 2 |
| a closure that reads a variable before it has a value | another form | 1 | 1 | 1 |
| a variable with a written type | the converter | 1 | 0 | 3 |
| a weak reference | C, step 4 | 1 | 0 | 1 |

## What stays when all plans are done

The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.

| Reason | Why it stays | Methods that need it | Methods that need only it | Examples |
|---|---|---:|---:|---|
| an operation that Giulia does not have for a value with an open type | no plan | 148 | 148 | `source/kernel/document/DocumentSync.jl:147`, `source/kernel/document/DeclaredType.jl:353`, `source/kernel/reference/ReferenceStep.jl:235` |
| a question about the methods or the modules of the program | another form | 97 | 74 | `source/platform/help/HelpTree.jl:256`, `source/adapter/dataframes/DataFrameView.jl:170`, `source/adapter/dataframes/DataFrameView.jl:193` |
| a module as a value | a rule of Giulia | 71 | 41 | `source/kernel/tool/Tool.jl:133`, `source/kernel/tool/Tool.jl:145`, `source/kernel/tool/Documentation.jl:976` |
| the type of a function, or a function of the language that is no value | no plan | 69 | 63 | `source/kernel/editor/DocumentEdits.jl:231`, `source/kernel/editor/DocumentEdits.jl:267`, `source/platform/arrangement/ArrangementProgram.jl:320` |
| the call of a value with keywords | no plan | 25 | 18 | `source/platform/widget/WidgetDocument.jl:1236`, `source/platform/appearance/AppearanceToWidget.jl:539`, `source/platform/appearance/AppearanceToWidget.jl:606` |
| `eval` | no plan | 21 | 9 | `source/platform/conversation/Evaluator.jl:582`, `source/kernel/tool/CodeExecution.jl:245`, `source/adapter/dataframes/DataFrameExpression.jl:141` |
| an operation that Giulia does not have for these types | no plan | 20 | 20 | `source/kernel/editor/DocumentEdits.jl:226`, `source/kernel/editor/DocumentEdits.jl:261`, `source/platform/style/Color.jl:306` |
| a closure or a local function in a form that Giulia does not have | no plan | 18 | 13 | `source/platform/syntax/SyntaxToText.jl:1756`, `source/platform/domain/Domain.jl:572`, `source/platform/pane/PaneArrangement.jl:13` |
| a method of a function of the language that takes none | a rule of Giulia | 10 | 10 | `source/platform/style/Theme.jl:85`, `source/platform/style/Theme.jl:86`, `source/platform/style/Theme.jl:87` |
| a variable with values of two types | a rule of Giulia | 7 | 7 | `source/kernel/editor/FaultBarriers.jl:170`, `source/platform/widget/WidgetToGraphics.jl:3526`, `source/platform/widget/WidgetToGraphics.jl:3873` |
| a list `[a, b]` of values with an open type | no plan | 6 | 6 | `source/platform/serialization/FileSplice.jl:85`, `source/platform/arrangement/Arranging.jl:130`, `source/platform/syntax/SyntaxDocument.jl:57` |
| a global variable | a rule of Giulia | 5 | 5 | `source/platform/display/EditorDisplay.jl:81`, `source/platform/display/EditorDisplay.jl:124`, `source/adapter/adaptagrams/AdaptagramsLayout.jl:32` |
| a call of the type of a named tuple | no plan | 3 | 3 | `source/kernel/gesture/GesturePattern.jl:151`, `source/kernel/gesture/GesturePattern.jl:153`, `source/kernel/gesture/GesturePattern.jl:155` |
| a method with the name of an abstract type | no plan | 2 | 2 | `source/kernel/reference/ReferencePath.jl:80`, `source/platform/collection/CellVector.jl:126` |
| `hasmethod` of a function or with types that only the run knows | no plan | 2 | 1 | `source/platform/domain/Domain.jl:288`, `source/platform/serialization/PredFile.jl:244` |
| a closure that reads a variable before it has a value | another form | 1 | 1 | `source/platform/widget/WidgetChoiceList.jl:143` |

## Functions of Julia

488 names. The table has the 60 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `String` | 1186 | 267 | 1844 |
| `in` | 481 | 94 | 598 |
| `get` | 434 | 84 | 706 |
| `collect` | 430 | 54 | 509 |
| `first` | 413 | 53 | 501 |
| `something` | 343 | 100 | 422 |
| `enumerate` | 312 | 52 | 377 |
| `findfirst` | 234 | 29 | 259 |
| `any` | 231 | 55 | 262 |
| `last` | 218 | 22 | 268 |
| `print` | 185 | 9 | 435 |
| `haskey` | 183 | 15 | 239 |
| `repr` | 174 | 24 | 222 |
| `eachindex` | 161 | 18 | 178 |
| `vcat` | 147 | 23 | 191 |
| `strip` | 144 | 21 | 200 |
| `append!` | 141 | 15 | 176 |
| `all` | 132 | 11 | 147 |
| `split` | 124 | 3 | 142 |
| `sort!` | 107 | 1 | 114 |
| `==` | 82 | 0 | 97 |
| `foreach` | 79 | 18 | 95 |
| `sprint` | 77 | 0 | 85 |
| `get!` | 73 | 16 | 83 |
| `replace` | 72 | 0 | 79 |
| `keys` | 67 | 0 | 82 |
| `filter` | 66 | 4 | 76 |
| `sum` | 66 | 4 | 86 |
| `only` | 64 | 9 | 80 |
| `empty!` | 61 | 11 | 92 |
| `showerror` | 61 | 0 | 66 |
| `maximum` | 56 | 0 | 76 |
| `deleteat!` | 55 | 14 | 57 |
| `reverse` | 51 | 10 | 54 |
| `delete!` | 48 | 8 | 72 |
| `values` | 47 | 2 | 51 |
| `peek` | 46 | 6 | 59 |
| `isequal` | 45 | 13 | 55 |
| `zip` | 45 | 5 | 51 |
| `count` | 42 | 2 | 51 |
| `match` | 40 | 0 | 59 |
| `write` | 40 | 3 | 82 |
| `zeros` | 39 | 2 | 60 |
| `findlast` | 38 | 3 | 43 |
| `map` | 38 | 2 | 44 |
| `rstrip` | 38 | 2 | 47 |
| `invoke` | 36 | 27 | 38 |
| `isfinite` | 35 | 10 | 49 |
| `hash` | 33 | 3 | 65 |
| `catch_backtrace` | 31 | 10 | 32 |
| `round with keywords` | 31 | 9 | 35 |
| `eltype` | 28 | 1 | 29 |
| `filter!` | 28 | 3 | 28 |
| `show` | 28 | 0 | 33 |
| `minimum` | 26 | 0 | 38 |
| `typemax` | 26 | 7 | 35 |
| `lastindex` | 25 | 3 | 41 |
| `strftime` | 25 | 11 | 29 |
| `TOML.parsefile` | 24 | 0 | 27 |
| `insert!` | 24 | 3 | 26 |

## Values that the library of Giulia does not take

19 names. The table has the 19 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `ceil with 2 values` | 28 | 5 | 35 |
| `floor with 2 values` | 23 | 3 | 29 |
| `isempty(Vector{Any})` | 10 | 10 | 10 |
| `timedwait with keywords` | 7 | 1 | 7 |
| `isempty(Vector{Int})` | 6 | 6 | 6 |
| `isempty(Vector{Event_EventModule})` | 2 | 2 | 2 |
| `isempty(Vector{String})` | 2 | 2 | 2 |
| `max with 4 values` | 2 | 1 | 2 |
| `isempty(Vector{NamedTuple})` | 1 | 1 | 1 |
| `isempty(Vector{ReferenceRule})` | 1 | 1 | 1 |
| `isempty(Vector{SearchTerm})` | 1 | 1 | 1 |
| `isempty(Vector{SqlStatement})` | 1 | 1 | 1 |
| `isempty(Vector{TaskFeedEntry})` | 1 | 1 | 1 |
| `isempty(Vector{Tuple{Int,Int,Int,Int}})` | 1 | 1 | 1 |
| `isempty(Vector{Vector{PatStep}})` | 1 | 1 | 1 |
| `isempty(Vector{WindowInput})` | 1 | 1 | 1 |
| `lpad(Int, Int, Char)` | 1 | 1 | 1 |
| `min with 4 values` | 1 | 0 | 1 |
| `min(Spacing, Int)` | 1 | 1 | 1 |

## Types of Julia

172 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `Pair` | 677 | 138 | 2073 |
| `Val` | 382 | 176 | 405 |
| `AbstractArray` | 267 | 54 | 312 |
| `IO` | 179 | 13 | 182 |
| `Ref` | 99 | 7 | 171 |
| `GenericIOBuffer` | 55 | 1 | 59 |
| `Some` | 39 | 1 | 53 |
| `Ptr` | 34 | 0 | 49 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Rect` | 21 | 3 | 32 |
| `Union{}` | 21 | 0 | 22 |
| `SubString` | 18 | 3 | 36 |
| `IOError` | 14 | 1 | 14 |
| `Array` | 13 | 2 | 13 |
| `RefValue` | 13 | 8 | 15 |
| `DataFrames.AbstractDataFrame` | 10 | 4 | 10 |
| `Dates.DateTime` | 10 | 1 | 21 |
| `GenericMemory` | 10 | 1 | 10 |
| `AgentClientProtocol.ProtocolException` | 8 | 1 | 10 |
| `Binding` | 7 | 0 | 8 |
| `Missing` | 7 | 4 | 8 |
| `Pipe` | 7 | 0 | 9 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Color` | 7 | 0 | 7 |
| `Dates.Date` | 6 | 0 | 10 |
| `IndexLinear` | 6 | 0 | 6 |
| `VersionNumber` | 6 | 0 | 13 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_FRect` | 5 | 0 | 9 |
| `Union` | 5 | 0 | 5 |
| `FileWatching.FolderMonitor` | 4 | 1 | 4 |
| `IOContext` | 4 | 0 | 4 |
| `JSON3.Object` | 4 | 0 | 5 |
| `Returns` | 4 | 2 | 5 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Event` | 4 | 0 | 4 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_FPoint` | 4 | 0 | 14 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Vertex` | 4 | 0 | 14 |
| `UUID` | 4 | 0 | 4 |
| `CartesianIndices` | 3 | 0 | 4 |
| `DataFrames.DataFrame` | 3 | 0 | 3 |
| `TTY` | 3 | 0 | 3 |
| `` | 2 | 2 | 2 |
| `AbstractCmd` | 2 | 0 | 2 |

## Macros, values and methods of Julia

137 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `show` | 63 | 0 | 63 |
| `C_NULL` | 52 | 0 | 97 |
| `@warn` | 50 | 12 | 57 |
| `missing` | 39 | 8 | 59 |
| `@info` | 27 | 2 | 43 |
| `ENV` | 24 | 0 | 33 |
| `hash` | 23 | 3 | 23 |
| `showerror` | 19 | 0 | 19 |
| `iterate` | 18 | 5 | 18 |
| `get` | 15 | 12 | 15 |
| `size` | 13 | 6 | 13 |
| `@view` | 12 | 0 | 17 |
| `@error` | 11 | 2 | 11 |
| `@preserve` | 11 | 0 | 11 |
| `convert` | 10 | 0 | 10 |
| `@__MODULE__` | 9 | 0 | 9 |
| `@assert` | 8 | 0 | 9 |
| `AgentClientProtocol.answer_request` | 7 | 0 | 7 |
| `MergeSort` | 7 | 0 | 7 |
| `undef` | 7 | 0 | 7 |
| `@debug` | 6 | 1 | 8 |
| `BINDIR` | 6 | 0 | 6 |
| `IndexStyle` | 6 | 0 | 6 |
| `devnull` | 6 | 0 | 6 |
| `loaded_modules` | 6 | 0 | 6 |
| `stderr` | 6 | 1 | 14 |
| `stdout` | 6 | 1 | 7 |
| `@__DIR__` | 5 | 0 | 6 |
| `DEPOT_PATH` | 5 | 0 | 5 |
| `eltype` | 5 | 0 | 5 |
| `pi` | 5 | 1 | 13 |
| `@K_str` | 4 | 0 | 10 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_BLENDMODE_BLEND` | 4 | 0 | 4 |
| `VERSION` | 4 | 1 | 5 |
| `keys` | 4 | 0 | 4 |
| `modules` | 4 | 0 | 4 |
| `peek` | 4 | 4 | 4 |
| `@MIME_str` | 3 | 0 | 4 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_KEYDOWN` | 3 | 0 | 3 |
| `deleteat!` | 3 | 0 | 3 |

## The parts of the program

| Part | Methods | Accepted | Share | Can run, lower limit | Can run, upper limit | Most frequent reason |
|---|---:|---:|---:|---:|---:|---|
| `adapter/acp` | 124 | 14 | 11.3 % | 4 | 4 | a function of the library of Julia (92) |
| `adapter/adaptagrams` | 10 | 5 | 50.0 % | 2 | 2 | a function of the library of Julia (3) |
| `adapter/anthropic` | 22 | 2 | 9.1 % | 1 | 2 | a type of the library of Julia (18) |
| `adapter/dataframes` | 266 | 104 | 39.1 % | 4 | 7 | a function of the library of Julia (100) |
| `adapter/languageserver` | 54 | 13 | 24.1 % | 1 | 3 | a type of the library of Julia (26) |
| `adapter/mcp` | 24 | 5 | 20.8 % | 0 | 0 | a function of the library of Julia (14) |
| `adapter/odbc` | 47 | 8 | 17.0 % | 0 | 0 | a function of the library of Julia (23) |
| `adapter/ollama` | 25 | 3 | 12.0 % | 1 | 1 | a function of the library of Julia (18) |
| `adapter/openrouter` | 5 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (4) |
| `adapter/tulip` | 5 | 1 | 20.0 % | 1 | 1 | a type of the library of Julia (4) |
| `backend/console` | 43 | 16 | 37.2 % | 8 | 10 | a function of the library of Julia (16) |
| `backend/pdf` | 44 | 10 | 22.7 % | 0 | 0 | a function of the library of Julia (27) |
| `backend/sdl` | 360 | 101 | 28.1 % | 24 | 36 | a function of the library of Julia (199) |
| `backend/video` | 34 | 19 | 55.9 % | 0 | 0 | a function of the library of Julia (10) |
| `backend/web` | 61 | 15 | 24.6 % | 1 | 2 | a function of the library of Julia (26) |
| `domain/book` | 26 | 9 | 34.6 % | 0 | 0 | a function of the library of Julia (10) |
| `domain/chart` | 293 | 151 | 51.5 % | 24 | 31 | a function of the library of Julia (89) |
| `domain/database` | 18 | 0 | 0.0 % | 0 | 0 | a text from a value such as a type or a list (10) |
| `domain/dbcatalog` | 55 | 39 | 70.9 % | 10 | 10 | a function of the library of Julia (10) |
| `domain/formula` | 219 | 93 | 42.5 % | 2 | 8 | a function of the library of Julia (58) |
| `domain/fsm` | 61 | 24 | 39.3 % | 0 | 1 | a function of the library of Julia (20) |
| `domain/git` | 161 | 47 | 29.2 % | 5 | 7 | a function of the library of Julia (58) |
| `domain/graph` | 194 | 61 | 31.4 % | 20 | 28 | a function of the library of Julia (91) |
| `domain/json` | 62 | 35 | 56.5 % | 8 | 8 | a function of the library of Julia (13) |
| `domain/julia` | 201 | 68 | 33.8 % | 14 | 15 | code as a value (63) |
| `domain/markdown` | 131 | 60 | 45.8 % | 12 | 12 | a function of the library of Julia (41) |
| `domain/math` | 199 | 121 | 60.8 % | 12 | 15 | a function of the library of Julia (59) |
| `domain/mermaid` | 70 | 16 | 22.9 % | 5 | 6 | a function of the library of Julia (33) |
| `domain/pivot` | 196 | 66 | 33.7 % | 11 | 15 | a function of the library of Julia (77) |
| `domain/process` | 74 | 34 | 45.9 % | 4 | 7 | a function of the library of Julia (18) |
| `domain/research` | 233 | 66 | 28.3 % | 10 | 24 | a function of the library of Julia (79) |
| `domain/rst` | 180 | 61 | 33.9 % | 8 | 10 | a function of the library of Julia (81) |
| `domain/sequencechart` | 288 | 139 | 48.3 % | 23 | 44 | a function of the library of Julia (81) |
| `domain/sql` | 247 | 133 | 53.8 % | 5 | 5 | a function of the library of Julia (78) |
| `domain/workflow` | 180 | 80 | 44.4 % | 2 | 8 | a function of the library of Julia (47) |
| `domain/xml` | 45 | 17 | 37.8 % | 7 | 7 | a function of the library of Julia (15) |
| `domain/yaml` | 61 | 30 | 49.2 % | 10 | 12 | a function of the library of Julia (19) |
| `kernel/agent` | 43 | 19 | 44.2 % | 13 | 16 | a function of the library of Julia (17) |
| `kernel/backend` | 11 | 11 | 100.0 % | 11 | 11 | - |
| `kernel/binding` | 37 | 13 | 35.1 % | 3 | 6 | code as a value (13) |
| `kernel/cell` | 101 | 58 | 57.4 % | 12 | 21 | a function of the library of Julia (30) |
| `kernel/clock` | 6 | 2 | 33.3 % | 0 | 0 | a field whose name is a value, or a question about the fields of a type (3) |
| `kernel/device` | 4 | 4 | 100.0 % | 2 | 2 | - |
| `kernel/document` | 185 | 69 | 37.3 % | 35 | 47 | a function of the library of Julia (42) |
| `kernel/editor` | 155 | 53 | 34.2 % | 5 | 10 | a function of the library of Julia (59) |
| `kernel/event` | 36 | 35 | 97.2 % | 28 | 33 | a function of the library of Julia (1) |
| `kernel/fault` | 55 | 29 | 52.7 % | 20 | 20 | a function of the library of Julia (17) |
| `kernel/feed` | 2 | 2 | 100.0 % | 2 | 2 | - |
| `kernel/gesture` | 110 | 62 | 56.4 % | 34 | 46 | an argument or a field with the type `Type{T}` (16) |
| `kernel/immutable` | 29 | 5 | 17.2 % | 0 | 0 | a function of the library of Julia (13) |
| `kernel/intent` | 13 | 8 | 61.5 % | 7 | 8 | a function of the library of Julia (3) |
| `kernel/iomap` | 7 | 3 | 42.9 % | 0 | 3 | a function of the library of Julia (3) |
| `kernel/llm` | 15 | 7 | 46.7 % | 3 | 4 | a type of the library of Julia (5) |
| `kernel/operation` | 157 | 94 | 59.9 % | 40 | 68 | a function of the library of Julia (23) |
| `kernel/performance` | 19 | 5 | 26.3 % | 0 | 0 | a function of the library of Julia (10) |
| `kernel/playback` | 5 | 3 | 60.0 % | 0 | 0 | the type of a tuple with any number of parts (2) |
| `kernel/projection` | 203 | 111 | 54.7 % | 28 | 39 | a function of the library of Julia (52) |
| `kernel/reference` | 442 | 172 | 38.9 % | 49 | 76 | a function of the library of Julia (142) |
| `kernel/selection` | 31 | 15 | 48.4 % | 4 | 4 | a field whose name is a value, or a question about the fields of a type (13) |
| `kernel/struct` | 50 | 7 | 14.0 % | 5 | 5 | code as a value (22) |
| `kernel/tool` | 303 | 47 | 15.5 % | 9 | 10 | a function of the library of Julia (199) |
| `package` | 2 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (2) |
| `platform/appearance` | 180 | 94 | 52.2 % | 14 | 17 | a function of the library of Julia (37) |
| `platform/application` | 77 | 26 | 33.8 % | 3 | 5 | a function of the library of Julia (31) |
| `platform/arrangement` | 244 | 96 | 39.3 % | 11 | 18 | a function of the library of Julia (85) |
| `platform/assistant` | 491 | 195 | 39.7 % | 10 | 17 | a function of the library of Julia (212) |
| `platform/backgroundwork` | 26 | 7 | 26.9 % | 1 | 1 | a field whose name is a value, or a question about the fields of a type (5) |
| `platform/clipboard` | 129 | 74 | 57.4 % | 11 | 13 | a function of the library of Julia (30) |
| `platform/collection` | 181 | 68 | 37.6 % | 5 | 16 | a function of the library of Julia (51) |
| `platform/component` | 1 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (1) |
| `platform/conversation` | 365 | 188 | 51.5 % | 22 | 27 | a function of the library of Julia (113) |
| `platform/display` | 34 | 14 | 41.2 % | 4 | 6 | a function of the library of Julia (9) |
| `platform/domain` | 130 | 35 | 26.9 % | 15 | 19 | an argument or a field with the type `Type{T}` (42) |
| `platform/dragging` | 15 | 10 | 66.7 % | 0 | 1 | a list from a rule (2) |
| `platform/dragtracking` | 30 | 22 | 73.3 % | 6 | 7 | a value with an open type in a call or a test that needs a type with parameters (4) |
| `platform/explorer` | 210 | 63 | 30.0 % | 2 | 6 | a function of the library of Julia (57) |
| `platform/fault` | 53 | 31 | 58.5 % | 3 | 3 | a type of the library of Julia (7) |
| `platform/filechange` | 32 | 12 | 37.5 % | 1 | 1 | a function of the library of Julia (13) |
| `platform/fileformat` | 143 | 67 | 46.9 % | 14 | 24 | a function of the library of Julia (36) |
| `platform/filesystem` | 209 | 76 | 36.4 % | 1 | 2 | a function of the library of Julia (69) |
| `platform/focus` | 92 | 46 | 50.0 % | 10 | 18 | a function of the library of Julia (25) |
| `platform/gesturehelp` | 52 | 32 | 61.5 % | 12 | 14 | a function of the library of Julia (12) |
| `platform/gesturelog` | 57 | 26 | 45.6 % | 4 | 5 | a function of the library of Julia (14) |
| `platform/gesturetracking` | 19 | 12 | 63.2 % | 1 | 2 | a list from a rule (4) |
| `platform/graphics` | 151 | 96 | 63.6 % | 16 | 23 | a function of the library of Julia (23) |
| `platform/help` | 72 | 23 | 31.9 % | 0 | 0 | a function of the library of Julia (27) |
| `platform/inspector` | 27 | 20 | 74.1 % | 4 | 4 | a type of the library of Julia (3) |
| `platform/layout` | 297 | 149 | 50.2 % | 16 | 25 | a function of the library of Julia (71) |
| `platform/link` | 69 | 43 | 62.3 % | 5 | 10 | a function of the library of Julia (11) |
| `platform/log` | 37 | 10 | 27.0 % | 0 | 0 | a function of the library of Julia (13) |
| `platform/mcplog` | 30 | 9 | 30.0 % | 0 | 0 | a function of the library of Julia (7) |
| `platform/memory` | 40 | 3 | 7.5 % | 1 | 1 | a function of the library of Julia (27) |
| `platform/natural` | 84 | 34 | 40.5 % | 6 | 9 | a function of the library of Julia (29) |
| `platform/navigator` | 128 | 53 | 41.4 % | 1 | 3 | a function of the library of Julia (41) |
| `platform/outline` | 53 | 15 | 28.3 % | 1 | 1 | a function of the library of Julia (23) |
| `platform/pane` | 422 | 206 | 48.8 % | 23 | 32 | a function of the library of Julia (109) |
| `platform/plot` | 51 | 12 | 23.5 % | 8 | 8 | a function of the library of Julia (25) |
| `platform/primitive` | 68 | 20 | 29.4 % | 6 | 10 | a function of the library of Julia (21) |
| `platform/projection` | 269 | 152 | 56.5 % | 27 | 50 | a function of the library of Julia (48) |
| `platform/reflection` | 74 | 32 | 43.2 % | 8 | 14 | a function of the library of Julia (16) |
| `platform/roster` | 151 | 53 | 35.1 % | 9 | 12 | a function of the library of Julia (58) |
| `platform/screen` | 161 | 92 | 57.1 % | 16 | 32 | a function of the library of Julia (33) |
| `platform/serialization` | 187 | 45 | 24.1 % | 20 | 26 | a function of the library of Julia (103) |
| `platform/settings` | 72 | 18 | 25.0 % | 5 | 5 | a function of the library of Julia (25) |
| `platform/settingsmanaging` | 58 | 31 | 53.4 % | 1 | 2 | a function of the library of Julia (12) |
| `platform/shell` | 52 | 22 | 42.3 % | 4 | 5 | a function of the library of Julia (18) |
| `platform/statistics` | 79 | 21 | 26.6 % | 1 | 1 | a function of the library of Julia (25) |
| `platform/style` | 331 | 146 | 44.1 % | 27 | 34 | a function of the library of Julia (93) |
| `platform/syntax` | 336 | 170 | 50.6 % | 29 | 34 | a function of the library of Julia (85) |
| `platform/systemprocess` | 70 | 17 | 24.3 % | 1 | 2 | a function of the library of Julia (28) |
| `platform/task` | 634 | 217 | 34.2 % | 36 | 56 | a function of the library of Julia (203) |
| `platform/terminal` | 46 | 14 | 30.4 % | 0 | 1 | a function of the library of Julia (18) |
| `platform/text` | 568 | 357 | 62.9 % | 26 | 30 | a function of the library of Julia (147) |
| `platform/tooltip` | 48 | 29 | 60.4 % | 4 | 8 | a function of the library of Julia (11) |
| `platform/tree` | 62 | 19 | 30.6 % | 1 | 3 | a function of the library of Julia (24) |
| `platform/undo` | 82 | 57 | 69.5 % | 4 | 5 | a function of the library of Julia (12) |
| `platform/versioning` | 20 | 15 | 75.0 % | 0 | 5 | a function of the library of Julia (3) |
| `platform/widget` | 1624 | 953 | 58.7 % | 83 | 138 | a function of the library of Julia (309) |
| `platform/workplan` | 51 | 23 | 45.1 % | 2 | 3 | a function of the library of Julia (17) |
| `tool/builder` | 150 | 10 | 6.7 % | 7 | 8 | a function of the library of Julia (114) |
| `tool/precompile` | 39 | 1 | 2.6 % | 0 | 0 | a function of the library of Julia (31) |

## The table against Giulia

The converter gives to Giulia each definition that the table accepts, and also the refused methods.

| Definitions | Sent | Accepted by Giulia | Blocked by an error of another definition | Refused by Giulia | Refused because another definition is not there |
|---|---:|---:|---:|---:|---:|
| accepted by the table | 13296 | 5610 | 1718 | 990 | 4978 |
| refused by the table | 14336 | 11 | 97 | 12216 | 2012 |

Differences without a cause: 0.

## What the converter could not read

Forms of the sources: 0. Errors of Giulia without a definition: 0.
