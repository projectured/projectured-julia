# What Giulia accepts of the projectured editor

Made by `tool/converter` from the commit `b33771239` of the program and the commit `7ac756d4` of Giulia.

- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.
- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.

## The definitions

| Definitions | All | Accepted | Share | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|---:|
| methods that a person wrote | 15812 | 5143 | 32.5 % | 1119 | 1265 |
| methods that a macro of the program made | 15055 | 3544 | 23.5 % | 14 | 14 |
| structs | 2980 | 1278 | 42.9 % | 556 | 556 |
| abstract types | 814 | 813 | 99.9 % | 813 | 813 |
| constants | 1012 | 238 | 23.5 % | 238 | 238 |
| functions without a method | 550 | 550 | 100.0 % | 550 | 550 |
| other code at the top level | 158 | 0 | 0.0 % | 0 | 0 |

## The program in the store

- Definitions in the branch `editor`: 9259.
- Types that Giulia does not accept yet, with an abstract type in their place: 1502. So Giulia can check the methods that name them. No value has such a type.
- Accepted definitions that stay out: 2307. A later definition has the same name and types, a method has the name of a type that Giulia does not accept, or the code asks a value for a type that is not there.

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
| today |  |  | 32.5 % | 42.9 % |
| A | 6972 | 2257 | 46.8 % | 46.8 % |
| B | 2008 | 607 | 52.1 % | 52.1 % |
| C | 786 | 137 | 53.9 % | 53.9 % |
| D | 1129 | 273 | 56.5 % | 56.5 % |
| operations | 228 | 25 | 57.2 % | 57.2 % |
| macros | 408 | 64 | 58.1 % | 58.1 % |
| E | 520 | 83 | 59.6 % | 59.6 % |
| the converter | 6189 | 1631 | 98.0 % | 98.0 % |
| another form | 96 | 2 | 98.5 % | 98.5 % |
| a rule of Giulia | 114 | 40 | 99.2 % | 99.2 % |
| no plan | 134 | 79 | 100.0 % | 100.0 % |

## The reasons

The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.

| Reason | Plan | Methods that need it | Methods that need only it | Places |
|---|---|---:|---:|---:|
| a function of the library of Julia | A, step 5 | 5031 | 870 | 12310 |
| a closure or a local function | the converter | 2477 | 316 | 6020 |
| a tuple | the converter | 2452 | 397 | 4905 |
| a type of the library of Julia | A, step 5 | 2007 | 328 | 4062 |
| an assignment to several names | the converter | 1810 | 161 | 3042 |
| a type parameter | B, step 4 | 1429 | 316 | 5683 |
| a list from a rule | A, step 4 | 1309 | 103 | 1912 |
| a field whose name is a value, or a question about the fields of a type | D | 1129 | 273 | 1938 |
| an `if` inside a value | the converter | 935 | 126 | 1297 |
| `f(items...)` | A, step 3 | 831 | 65 | 1328 |
| a dictionary or a set | C, step 4 | 745 | 97 | 1144 |
| an argument or a field with the type `Type{T}` | B, step 4 | 589 | 268 | 622 |
| a range as a value | A, step 4 | 537 | 8 | 769 |
| a text with values inside | the converter | 429 | 78 | 727 |
| a named tuple | the converter | 410 | 22 | 611 |
| code as a value | macros | 408 | 64 | 935 |
| a file, a process or the network | E | 376 | 53 | 1109 |
| `end` in an index | the converter | 374 | 13 | 516 |
| a value of the library of Julia | A, step 5 | 239 | 8 | 453 |
| a question about a type, such as its name or the type above it | operations, step 6 | 228 | 25 | 290 |
| a method of a function of the library of Julia | A, step 5 | 226 | 35 | 226 |
| a `let` block | the converter | 211 | 34 | 2605 |
| a variable number of arguments | A, step 3 | 211 | 15 | 214 |
| a macro of the library of Julia | A, step 5 | 153 | 9 | 204 |
| a task, a lock or a timer | E | 132 | 22 | 209 |
| a regular expression | A, step 4 | 130 | 5 | 167 |
| a `try` that gives a variable its value | the converter | 108 | 7 | 112 |
| a call with a point, `f.(items)` | A, step 4 | 107 | 3 | 162 |
| a union or a computed type as a value | B, step 4 | 100 | 5 | 107 |
| a question about the methods or the modules of the program | another form | 96 | 2 | 124 |
| a method that calls itself, without a written result type | the converter | 90 | 90 | 90 |
| a module as a value | a rule of Giulia | 71 | 7 | 92 |
| a function of the library of Giulia with values that it does not take | A, step 5 | 68 | 19 | 88 |
| a loop over a range with a step | the converter | 68 | 7 | 71 |
| an operation that Giulia does not have for a value with an open type | no plan | 64 | 64 | 64 |
| a text from a value with an open type | A, step 4 | 44 | 44 | 44 |
| an index with several parts | the converter | 42 | 5 | 76 |
| a loop over a value with an open type | C, step 4 | 40 | 40 | 40 |
| an operation of texts, such as `*` | A, step 4 | 37 | 37 | 37 |
| a matrix | A, step 4 | 33 | 1 | 38 |
| a call of C | E | 28 | 7 | 48 |
| the call of a value with keywords | no plan | 25 | 0 | 53 |
| a variable or a result with values of two types | a rule of Giulia | 23 | 23 | 23 |
| a chained comparison with a call in the middle | the converter | 21 | 4 | 23 |
| `eval` | no plan | 21 | 0 | 34 |
| a scoped value | the converter | 18 | 0 | 18 |
| a block, a `let` or a `try` inside a value | the converter | 17 | 0 | 21 |
| `hasmethod` | the converter | 17 | 0 | 18 |
| a method of a value, `(object::Type)(...)` | the converter | 16 | 7 | 16 |
| an assignment inside a value | the converter | 11 | 2 | 12 |
| the type of a function, or a function of the language that is no value | no plan | 10 | 3 | 10 |
| a method of a function of the language that takes none | a rule of Giulia | 10 | 0 | 10 |
| another form of Julia | the converter | 10 | 3 | 10 |
| the value of a function that gives none | a rule of Giulia | 7 | 7 | 7 |
| an operation that Giulia does not have for these types | no plan | 6 | 6 | 6 |
| a list `[a, b]` of values with an open type | no plan | 5 | 5 | 5 |
| a global variable | a rule of Giulia | 3 | 3 | 3 |
| `+=` with a call on its left side | the converter | 2 | 0 | 3 |
| a method with the name of an abstract type | no plan | 2 | 0 | 2 |
| a value that does not fit the type of its place | no plan | 1 | 1 | 1 |
| a variable with a written type | the converter | 1 | 0 | 3 |
| a weak reference | C, step 4 | 1 | 0 | 1 |

## What stays when all plans are done

The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.

| Reason | Why it stays | Methods that need it | Methods that need only it | Examples |
|---|---|---:|---:|---|
| a question about the methods or the modules of the program | another form | 96 | 75 | `source/platform/help/HelpTree.jl:256`, `source/adapter/dataframes/DataFrameView.jl:193`, `source/kernel/cell/ReactiveCell.jl:425` |
| a module as a value | a rule of Giulia | 71 | 41 | `source/kernel/tool/Tool.jl:133`, `source/kernel/tool/Documentation.jl:976`, `source/platform/display/DisplayWorkload.jl:180` |
| an operation that Giulia does not have for a value with an open type | no plan | 64 | 64 | `source/kernel/document/DocumentSync.jl:147`, `source/kernel/document/DeclaredType.jl:353`, `source/kernel/reference/ReferenceStep.jl:235` |
| the call of a value with keywords | no plan | 25 | 24 | `source/platform/widget/WidgetDocument.jl:1236`, `source/platform/appearance/AppearanceToWidget.jl:539`, `source/platform/appearance/AppearanceToWidget.jl:606` |
| a variable or a result with values of two types | a rule of Giulia | 23 | 23 | `source/kernel/reference/ReferenceCase.jl:262`, `source/kernel/reference/ReferenceCase.jl:290`, `source/kernel/operation/Inversion.jl:77` |
| `eval` | no plan | 21 | 9 | `source/kernel/tool/CodeExecution.jl:245`, `source/platform/conversation/Evaluator.jl:582`, `source/domain/formula/FormulaDocument.jl:583` |
| the type of a function, or a function of the language that is no value | no plan | 10 | 6 | `source/platform/statistics/FrameStatisticsFeed.jl:44`, `source/platform/backgroundwork/BackgroundWorkFeed.jl:29`, `source/platform/task/TaskFeed.jl:176` |
| a method of a function of the language that takes none | a rule of Giulia | 10 | 10 | `source/platform/style/Theme.jl:85`, `source/platform/style/Theme.jl:86`, `source/platform/style/Theme.jl:87` |
| the value of a function that gives none | a rule of Giulia | 7 | 7 | `source/domain/formula/MathToJulia.jl:168`, `source/domain/formula/MathToJulia.jl:169`, `source/domain/formula/MathToJulia.jl:170` |
| an operation that Giulia does not have for these types | no plan | 6 | 6 | `source/platform/widget/WidgetToGraphics.jl:1515`, `source/platform/widget/FindBarViewGestures.jl:69`, `source/platform/widget/WidgetChoiceList.jl:297` |
| a list `[a, b]` of values with an open type | no plan | 5 | 5 | `source/platform/serialization/FileSplice.jl:85`, `source/platform/arrangement/Arranging.jl:130`, `source/platform/syntax/SyntaxDocument.jl:57` |
| a global variable | a rule of Giulia | 3 | 3 | `source/platform/display/EditorDisplay.jl:124`, `source/adapter/adaptagrams/AdaptagramsLayout.jl:32`, `source/backend/sdl/SdlBackend.jl:903` |
| a method with the name of an abstract type | no plan | 2 | 2 | `source/platform/collection/CellVector.jl:126`, `source/kernel/reference/ReferencePath.jl:80` |
| a value that does not fit the type of its place | no plan | 1 | 1 | `source/platform/widget/WidgetDocument.jl:1562` |

## Functions of Julia

493 names. The table has the 60 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `String` | 1188 | 157 | 1846 |
| `in` | 482 | 32 | 599 |
| `get` | 436 | 54 | 709 |
| `collect` | 433 | 41 | 512 |
| `first` | 411 | 23 | 500 |
| `something` | 343 | 68 | 422 |
| `enumerate` | 312 | 0 | 377 |
| `findfirst` | 233 | 1 | 258 |
| `any` | 231 | 10 | 262 |
| `last` | 216 | 14 | 266 |
| `print` | 185 | 3 | 435 |
| `haskey` | 183 | 12 | 239 |
| `repr` | 175 | 12 | 224 |
| `eachindex` | 161 | 8 | 178 |
| `vcat` | 147 | 13 | 191 |
| `strip` | 144 | 15 | 200 |
| `append!` | 141 | 7 | 176 |
| `all` | 132 | 3 | 147 |
| `split` | 124 | 3 | 142 |
| `sort!` | 107 | 0 | 114 |
| `==` | 82 | 0 | 97 |
| `foreach` | 79 | 3 | 95 |
| `sprint` | 77 | 0 | 85 |
| `get!` | 74 | 3 | 84 |
| `replace` | 72 | 0 | 79 |
| `keys` | 67 | 0 | 82 |
| `sum` | 67 | 0 | 87 |
| `error with several values` | 66 | 9 | 89 |
| `filter` | 66 | 4 | 76 |
| `only` | 64 | 1 | 80 |
| `empty!` | 61 | 7 | 92 |
| `showerror` | 61 | 0 | 66 |
| `maximum` | 58 | 0 | 79 |
| `deleteat!` | 55 | 12 | 57 |
| `Vector{T}` | 54 | 1 | 79 |
| `reverse` | 51 | 8 | 54 |
| `values` | 50 | 1 | 54 |
| `delete!` | 48 | 2 | 72 |
| `peek` | 46 | 2 | 59 |
| `isequal` | 45 | 9 | 55 |
| `zip` | 45 | 0 | 51 |
| `count` | 43 | 0 | 53 |
| `match` | 40 | 0 | 59 |
| `write` | 39 | 3 | 80 |
| `zeros` | 39 | 0 | 60 |
| `findlast` | 38 | 1 | 43 |
| `map` | 38 | 0 | 44 |
| `rstrip` | 38 | 2 | 47 |
| `invoke` | 36 | 0 | 38 |
| `isfinite` | 35 | 5 | 49 |
| `hash` | 33 | 2 | 65 |
| `round with keywords` | 33 | 6 | 37 |
| `catch_backtrace` | 31 | 8 | 32 |
| `eltype` | 28 | 0 | 29 |
| `filter!` | 28 | 0 | 28 |
| `show` | 28 | 0 | 33 |
| `minimum` | 27 | 0 | 40 |
| `println` | 26 | 0 | 130 |
| `typemax` | 26 | 4 | 35 |
| `lastindex` | 25 | 1 | 41 |

## Values that the library of Giulia does not take

12 names. The table has the 12 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `ceil with 2 values` | 29 | 4 | 36 |
| `floor with 2 values` | 23 | 2 | 29 |
| `timedwait with keywords` | 7 | 0 | 7 |
| `isempty(Vector{Any})` | 5 | 5 | 5 |
| `isempty(Vector{Int})` | 3 | 3 | 3 |
| `max with 4 values` | 2 | 0 | 2 |
| `isempty(Vector{ReferenceRule})` | 1 | 1 | 1 |
| `isempty(Vector{SearchTerm})` | 1 | 1 | 1 |
| `isempty(Vector{SqlStatement})` | 1 | 1 | 1 |
| `isempty(Vector{Vector{PatStep}})` | 1 | 1 | 1 |
| `lpad(Int, Int, Char)` | 1 | 1 | 1 |
| `min with 4 values` | 1 | 0 | 1 |

## Types of Julia

173 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `Pair` | 693 | 66 | 2092 |
| `Val` | 381 | 151 | 404 |
| `AbstractArray` | 267 | 35 | 311 |
| `Array` | 204 | 13 | 225 |
| `IO` | 179 | 10 | 180 |
| `Ref` | 99 | 2 | 171 |
| `GenericIOBuffer` | 55 | 0 | 59 |
| `Some` | 39 | 0 | 53 |
| `Ptr` | 32 | 0 | 47 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Rect` | 21 | 1 | 32 |
| `SubString` | 18 | 2 | 36 |
| `IOError` | 14 | 1 | 14 |
| `RefValue` | 13 | 0 | 15 |
| `DataFrames.AbstractDataFrame` | 10 | 2 | 10 |
| `Dates.DateTime` | 10 | 1 | 21 |
| `GenericMemory` | 10 | 1 | 10 |
| `AgentClientProtocol.ProtocolException` | 8 | 1 | 10 |
| `InvalidStateException` | 8 | 2 | 8 |
| `Binding` | 7 | 0 | 8 |
| `EOFError` | 7 | 0 | 7 |
| `Missing` | 7 | 4 | 8 |
| `Pipe` | 7 | 0 | 9 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Color` | 7 | 0 | 7 |
| `Dates.Date` | 6 | 0 | 10 |
| `IndexLinear` | 6 | 0 | 6 |
| `Union` | 6 | 0 | 6 |
| `VersionNumber` | 6 | 0 | 12 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_FRect` | 5 | 0 | 9 |
| `TaskFailedException` | 5 | 1 | 5 |
| `FileWatching.FolderMonitor` | 4 | 0 | 4 |
| `IOContext` | 4 | 0 | 4 |
| `JSON3.Object` | 4 | 0 | 5 |
| `Returns` | 4 | 1 | 5 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Event` | 4 | 0 | 4 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_FPoint` | 4 | 0 | 14 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Vertex` | 4 | 0 | 14 |
| `UUID` | 4 | 0 | 4 |
| `CartesianIndices` | 3 | 0 | 4 |
| `DataFrames.DataFrame` | 3 | 0 | 3 |
| `TTY` | 3 | 0 | 3 |

## Macros, values and methods of Julia

139 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `show` | 63 | 0 | 63 |
| `C_NULL` | 52 | 0 | 97 |
| `undef` | 52 | 0 | 77 |
| `@warn` | 50 | 7 | 57 |
| `missing` | 39 | 6 | 59 |
| `@info` | 27 | 0 | 43 |
| `ENV` | 24 | 0 | 33 |
| `hash` | 23 | 3 | 23 |
| `showerror` | 19 | 0 | 19 |
| `iterate` | 18 | 2 | 18 |
| `get` | 15 | 12 | 15 |
| `size` | 13 | 0 | 13 |
| `@view` | 12 | 0 | 17 |
| `:` | 11 | 0 | 25 |
| `@error` | 11 | 1 | 11 |
| `@preserve` | 11 | 0 | 11 |
| `@__MODULE__` | 10 | 0 | 10 |
| `convert` | 10 | 0 | 10 |
| `stdout` | 9 | 0 | 10 |
| `@assert` | 8 | 0 | 9 |
| `AgentClientProtocol.answer_request` | 7 | 0 | 7 |
| `MergeSort` | 7 | 0 | 7 |
| `@debug` | 6 | 1 | 8 |
| `BINDIR` | 6 | 0 | 6 |
| `IndexStyle` | 6 | 0 | 6 |
| `devnull` | 6 | 0 | 6 |
| `loaded_modules` | 6 | 0 | 6 |
| `stderr` | 6 | 1 | 14 |
| `@__DIR__` | 5 | 0 | 6 |
| `DEPOT_PATH` | 5 | 0 | 5 |
| `eltype` | 5 | 0 | 5 |
| `pi` | 5 | 0 | 13 |
| `@K_str` | 4 | 0 | 10 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_BLENDMODE_BLEND` | 4 | 0 | 4 |
| `VERSION` | 4 | 1 | 5 |
| `keys` | 4 | 0 | 4 |
| `modules` | 4 | 0 | 4 |
| `peek` | 4 | 4 | 4 |
| `@MIME_str` | 3 | 0 | 4 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_KEYDOWN` | 3 | 0 | 3 |

## The parts of the program

| Part | Methods | Accepted | Share | Can run, lower limit | Can run, upper limit | Most frequent reason |
|---|---:|---:|---:|---:|---:|---|
| `adapter/acp` | 124 | 11 | 8.9 % | 3 | 3 | a function of the library of Julia (92) |
| `adapter/adaptagrams` | 10 | 2 | 20.0 % | 0 | 0 | a function of the library of Julia (3) |
| `adapter/anthropic` | 22 | 2 | 9.1 % | 1 | 2 | a type of the library of Julia (18) |
| `adapter/dataframes` | 266 | 85 | 32.0 % | 6 | 7 | a function of the library of Julia (100) |
| `adapter/languageserver` | 54 | 12 | 22.2 % | 2 | 3 | a type of the library of Julia (25) |
| `adapter/mcp` | 24 | 5 | 20.8 % | 0 | 0 | a function of the library of Julia (14) |
| `adapter/odbc` | 47 | 7 | 14.9 % | 0 | 0 | a function of the library of Julia (23) |
| `adapter/ollama` | 25 | 3 | 12.0 % | 1 | 1 | a function of the library of Julia (18) |
| `adapter/openrouter` | 5 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (4) |
| `adapter/tulip` | 5 | 0 | 0.0 % | 0 | 0 | a text with values inside (3) |
| `backend/console` | 43 | 13 | 30.2 % | 8 | 8 | a function of the library of Julia (16) |
| `backend/pdf` | 44 | 8 | 18.2 % | 0 | 0 | a function of the library of Julia (27) |
| `backend/sdl` | 360 | 56 | 15.6 % | 17 | 18 | a function of the library of Julia (199) |
| `backend/video` | 34 | 14 | 41.2 % | 0 | 0 | a function of the library of Julia (10) |
| `backend/web` | 61 | 11 | 18.0 % | 1 | 2 | a function of the library of Julia (27) |
| `domain/book` | 26 | 8 | 30.8 % | 0 | 0 | a function of the library of Julia (10) |
| `domain/chart` | 293 | 101 | 34.5 % | 23 | 25 | a tuple (95) |
| `domain/database` | 18 | 0 | 0.0 % | 0 | 0 | a text with values inside (15) |
| `domain/dbcatalog` | 55 | 35 | 63.6 % | 10 | 10 | a function of the library of Julia (10) |
| `domain/formula` | 219 | 63 | 28.8 % | 2 | 3 | a function of the library of Julia (58) |
| `domain/fsm` | 61 | 15 | 24.6 % | 1 | 1 | a function of the library of Julia (20) |
| `domain/git` | 161 | 38 | 23.6 % | 4 | 4 | a function of the library of Julia (58) |
| `domain/graph` | 194 | 38 | 19.6 % | 16 | 19 | a function of the library of Julia (91) |
| `domain/json` | 62 | 25 | 40.3 % | 6 | 6 | a function of the library of Julia (13) |
| `domain/julia` | 201 | 62 | 30.8 % | 12 | 12 | code as a value (63) |
| `domain/markdown` | 131 | 51 | 38.9 % | 9 | 9 | a function of the library of Julia (41) |
| `domain/math` | 199 | 89 | 44.7 % | 12 | 13 | a function of the library of Julia (62) |
| `domain/mermaid` | 70 | 12 | 17.1 % | 4 | 4 | a function of the library of Julia (33) |
| `domain/pivot` | 196 | 47 | 24.0 % | 9 | 11 | a function of the library of Julia (78) |
| `domain/process` | 74 | 21 | 28.4 % | 2 | 4 | a function of the library of Julia (18) |
| `domain/research` | 233 | 55 | 23.6 % | 10 | 14 | a function of the library of Julia (79) |
| `domain/rst` | 180 | 49 | 27.2 % | 7 | 7 | a function of the library of Julia (81) |
| `domain/sequencechart` | 288 | 86 | 29.9 % | 21 | 22 | a function of the library of Julia (81) |
| `domain/sql` | 247 | 95 | 38.5 % | 2 | 2 | a function of the library of Julia (78) |
| `domain/workflow` | 180 | 58 | 32.2 % | 2 | 3 | a function of the library of Julia (48) |
| `domain/xml` | 45 | 16 | 35.6 % | 5 | 5 | a function of the library of Julia (15) |
| `domain/yaml` | 61 | 25 | 41.0 % | 8 | 8 | a function of the library of Julia (19) |
| `kernel/agent` | 43 | 15 | 34.9 % | 12 | 12 | a function of the library of Julia (17) |
| `kernel/backend` | 11 | 9 | 81.8 % | 9 | 9 | a tuple (2) |
| `kernel/binding` | 37 | 11 | 29.7 % | 3 | 6 | code as a value (13) |
| `kernel/cell` | 101 | 44 | 43.6 % | 5 | 5 | a function of the library of Julia (30) |
| `kernel/clock` | 6 | 2 | 33.3 % | 0 | 0 | a field whose name is a value, or a question about the fields of a type (3) |
| `kernel/device` | 4 | 4 | 100.0 % | 2 | 2 | - |
| `kernel/document` | 185 | 66 | 35.7 % | 34 | 36 | a function of the library of Julia (45) |
| `kernel/editor` | 155 | 35 | 22.6 % | 6 | 8 | a function of the library of Julia (63) |
| `kernel/event` | 36 | 34 | 94.4 % | 30 | 33 | a tuple (2) |
| `kernel/fault` | 55 | 28 | 50.9 % | 20 | 20 | a function of the library of Julia (17) |
| `kernel/feed` | 2 | 2 | 100.0 % | 2 | 2 | - |
| `kernel/gesture` | 110 | 52 | 47.3 % | 35 | 35 | an argument or a field with the type `Type{T}` (16) |
| `kernel/immutable` | 29 | 3 | 10.3 % | 0 | 0 | a function of the library of Julia (13) |
| `kernel/intent` | 13 | 8 | 61.5 % | 8 | 8 | a function of the library of Julia (3) |
| `kernel/iomap` | 7 | 3 | 42.9 % | 3 | 3 | a function of the library of Julia (3) |
| `kernel/llm` | 15 | 6 | 40.0 % | 3 | 4 | a type of the library of Julia (5) |
| `kernel/operation` | 157 | 91 | 58.0 % | 51 | 67 | a function of the library of Julia (23) |
| `kernel/performance` | 19 | 3 | 15.8 % | 0 | 0 | a function of the library of Julia (10) |
| `kernel/playback` | 5 | 1 | 20.0 % | 0 | 0 | a tuple (3) |
| `kernel/projection` | 203 | 80 | 39.4 % | 28 | 33 | a function of the library of Julia (52) |
| `kernel/reference` | 442 | 160 | 36.2 % | 57 | 67 | a function of the library of Julia (142) |
| `kernel/selection` | 31 | 15 | 48.4 % | 4 | 4 | a field whose name is a value, or a question about the fields of a type (13) |
| `kernel/struct` | 50 | 11 | 22.0 % | 5 | 5 | code as a value (22) |
| `kernel/tool` | 303 | 38 | 12.5 % | 3 | 5 | a function of the library of Julia (200) |
| `package` | 2 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (2) |
| `platform/appearance` | 180 | 68 | 37.8 % | 12 | 14 | a closure or a local function (45) |
| `platform/application` | 77 | 20 | 26.0 % | 3 | 4 | a function of the library of Julia (31) |
| `platform/arrangement` | 244 | 68 | 27.9 % | 13 | 15 | a function of the library of Julia (85) |
| `platform/assistant` | 491 | 147 | 29.9 % | 13 | 13 | a function of the library of Julia (212) |
| `platform/backgroundwork` | 26 | 7 | 26.9 % | 1 | 1 | a closure or a local function (5) |
| `platform/clipboard` | 129 | 47 | 36.4 % | 12 | 12 | a function of the library of Julia (30) |
| `platform/collection` | 181 | 35 | 19.3 % | 6 | 6 | a type parameter (56) |
| `platform/component` | 1 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (1) |
| `platform/conversation` | 365 | 151 | 41.4 % | 25 | 26 | a function of the library of Julia (113) |
| `platform/display` | 34 | 10 | 29.4 % | 0 | 1 | a closure or a local function (15) |
| `platform/domain` | 129 | 32 | 24.8 % | 16 | 18 | an argument or a field with the type `Type{T}` (42) |
| `platform/dragging` | 15 | 7 | 46.7 % | 0 | 1 | a tuple (4) |
| `platform/dragtracking` | 30 | 17 | 56.7 % | 5 | 5 | a tuple (7) |
| `platform/explorer` | 210 | 53 | 25.2 % | 4 | 6 | a function of the library of Julia (57) |
| `platform/fault` | 53 | 24 | 45.3 % | 3 | 3 | a closure or a local function (8) |
| `platform/filechange` | 32 | 10 | 31.2 % | 1 | 1 | a closure or a local function (16) |
| `platform/fileformat` | 143 | 58 | 40.6 % | 16 | 16 | a function of the library of Julia (36) |
| `platform/filesystem` | 209 | 55 | 26.3 % | 2 | 2 | a function of the library of Julia (69) |
| `platform/focus` | 92 | 41 | 44.6 % | 15 | 17 | a function of the library of Julia (25) |
| `platform/gesturehelp` | 52 | 25 | 48.1 % | 12 | 13 | a function of the library of Julia (12) |
| `platform/gesturelog` | 57 | 21 | 36.8 % | 4 | 4 | a function of the library of Julia (14) |
| `platform/gesturetracking` | 19 | 9 | 47.4 % | 0 | 0 | a function of the library of Julia (5) |
| `platform/graphics` | 151 | 50 | 33.1 % | 12 | 15 | a tuple (38) |
| `platform/help` | 72 | 14 | 19.4 % | 0 | 0 | a function of the library of Julia (27) |
| `platform/inspector` | 27 | 18 | 66.7 % | 4 | 4 | a closure or a local function (3) |
| `platform/layout` | 297 | 95 | 32.0 % | 16 | 17 | a type parameter (93) |
| `platform/link` | 69 | 43 | 62.3 % | 5 | 5 | a function of the library of Julia (11) |
| `platform/log` | 37 | 7 | 18.9 % | 0 | 0 | a function of the library of Julia (13) |
| `platform/mcplog` | 30 | 6 | 20.0 % | 0 | 0 | a closure or a local function (9) |
| `platform/memory` | 40 | 3 | 7.5 % | 1 | 1 | a function of the library of Julia (27) |
| `platform/natural` | 84 | 28 | 33.3 % | 7 | 8 | a function of the library of Julia (29) |
| `platform/navigator` | 128 | 46 | 35.9 % | 2 | 3 | a function of the library of Julia (41) |
| `platform/outline` | 53 | 12 | 22.6 % | 1 | 1 | a function of the library of Julia (23) |
| `platform/pane` | 422 | 142 | 33.6 % | 21 | 27 | a function of the library of Julia (109) |
| `platform/plot` | 51 | 8 | 15.7 % | 6 | 6 | a tuple (28) |
| `platform/primitive` | 68 | 16 | 23.5 % | 8 | 9 | a function of the library of Julia (21) |
| `platform/projection` | 269 | 107 | 39.8 % | 29 | 43 | a function of the library of Julia (48) |
| `platform/reflection` | 74 | 31 | 41.9 % | 11 | 12 | a function of the library of Julia (16) |
| `platform/roster` | 151 | 44 | 29.1 % | 9 | 12 | a function of the library of Julia (58) |
| `platform/screen` | 161 | 67 | 41.6 % | 19 | 22 | a tuple (37) |
| `platform/serialization` | 187 | 38 | 20.3 % | 19 | 19 | a function of the library of Julia (108) |
| `platform/settings` | 72 | 18 | 25.0 % | 5 | 5 | a function of the library of Julia (25) |
| `platform/settingsmanaging` | 58 | 22 | 37.9 % | 1 | 1 | a closure or a local function (14) |
| `platform/shell` | 52 | 19 | 36.5 % | 5 | 5 | a function of the library of Julia (18) |
| `platform/statistics` | 79 | 22 | 27.8 % | 1 | 1 | a function of the library of Julia (25) |
| `platform/style` | 331 | 98 | 29.6 % | 26 | 27 | a function of the library of Julia (95) |
| `platform/syntax` | 336 | 140 | 41.7 % | 30 | 32 | a function of the library of Julia (85) |
| `platform/systemprocess` | 70 | 12 | 17.1 % | 2 | 2 | a function of the library of Julia (28) |
| `platform/task` | 634 | 158 | 24.9 % | 37 | 47 | a function of the library of Julia (203) |
| `platform/terminal` | 46 | 12 | 26.1 % | 1 | 1 | a function of the library of Julia (18) |
| `platform/text` | 568 | 269 | 47.4 % | 25 | 26 | a function of the library of Julia (147) |
| `platform/tooltip` | 48 | 16 | 33.3 % | 1 | 1 | a tuple (14) |
| `platform/tree` | 62 | 10 | 16.1 % | 1 | 3 | a function of the library of Julia (24) |
| `platform/undo` | 82 | 46 | 56.1 % | 4 | 5 | a function of the library of Julia (12) |
| `platform/versioning` | 20 | 7 | 35.0 % | 1 | 1 | a tuple (8) |
| `platform/widget` | 1624 | 644 | 39.7 % | 112 | 125 | a tuple (330) |
| `platform/workplan` | 51 | 19 | 37.3 % | 3 | 3 | a function of the library of Julia (17) |
| `test/bench` | 11 | 1 | 9.1 % | 0 | 0 | a function of the library of Julia (8) |
| `tool/builder` | 150 | 10 | 6.7 % | 7 | 8 | a function of the library of Julia (114) |
| `tool/precompile` | 39 | 1 | 2.6 % | 0 | 0 | a function of the library of Julia (31) |

## The table against Giulia

The converter gives to Giulia each definition that the table accepts, and also the refused methods.

| Definitions | Sent | Accepted by Giulia | Blocked by an error of another definition | Refused by Giulia | Refused because another definition is not there |
|---|---:|---:|---:|---:|---:|
| accepted by the table | 9594 | 5544 | 608 | 335 | 3107 |
| refused by the table | 15940 | 291 | 265 | 12591 | 2793 |

Differences without a cause: 0.

## What the converter could not read

Forms of the sources: 0. Errors of Giulia without a definition: 0.
