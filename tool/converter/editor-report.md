# What Giulia accepts of the projectured editor

Made by `tool/converter` from the commit `c08179864` of the program and the commit `90bac91` of Giulia.

- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.
- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.

## The definitions

| Definitions | All | Accepted | Share | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|---:|
| methods that a person wrote | 15812 | 2547 | 16.1 % | 784 | 881 |
| methods that a macro of the program made | 15055 | 3538 | 23.5 % | 14 | 14 |
| structs | 2980 | 1254 | 42.1 % | 541 | 541 |
| abstract types | 814 | 813 | 99.9 % | 813 | 813 |
| constants | 1012 | 237 | 23.4 % | 237 | 237 |
| functions without a method | 550 | 550 | 100.0 % | 550 | 550 |
| other code at the top level | 158 | 0 | 0.0 % | 0 | 0 |

## The plans of Giulia

The last two columns give the share of the written methods that are accepted when Giulia has this plan and each one above it. The last column does not count the missing functions, types, values and macros of Julia.

Three rows are no plans. *The converter*: Giulia has a form for it, and the converter does not write it yet. *A rule of Giulia*: the plans say that the language refuses it, so the program or the rule must change. *No plan*: no plan names it.

| Plan | Methods that need it | Methods that need only it | Accepted after it | Without the library |
|---|---:|---:|---:|---:|
| today |  |  | 16.1 % | 27.1 % |
| A | 9730 | 3601 | 38.9 % | 38.9 % |
| B | 4627 | 695 | 50.6 % | 50.6 % |
| C | 769 | 82 | 53.0 % | 53.0 % |
| D | 3323 | 1378 | 67.1 % | 67.1 % |
| macros | 408 | 58 | 68.6 % | 68.6 % |
| E | 740 | 47 | 71.9 % | 71.9 % |
| the converter | 1356 | 154 | 77.6 % | 77.6 % |
| a rule of Giulia | 1058 | 122 | 83.3 % | 83.3 % |
| no plan | 2646 | 311 | 100.0 % | 100.0 % |

## The reasons

The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.

| Reason | Plan | Methods that need it | Methods that need only it | Places |
|---|---|---:|---:|---:|
| a function of the library of Julia | A, step 5 | 6109 | 644 | 17860 |
| a type of the library of Julia | A, step 5 | 3968 | 524 | 7424 |
| a tuple | A, step 2 | 2528 | 256 | 5007 |
| a closure or a local function | B, step 3 | 2477 | 100 | 6020 |
| a field of a value with an open type | D | 2332 | 1261 | 4822 |
| a type parameter | B, step 4 | 1922 | 384 | 6242 |
| an assignment to several names | A, step 2 | 1810 | 82 | 3042 |
| a list from a rule | A, step 4 | 1309 | 69 | 1912 |
| a field whose name is a value, or a question about the fields of a type | D | 1129 | 102 | 1938 |
| `object[]` | no plan | 1096 | 63 | 2973 |
| a list with a written type, `Type[a, b]` | A, step 4 | 1060 | 99 | 1607 |
| a function as a value | B, step 3 | 993 | 46 | 1276 |
| a method or a call with keywords, and an argument with an open type | no plan | 987 | 184 | 987 |
| an operation, an index or `length` of a value with an open type | a rule of Giulia | 977 | 104 | 2562 |
| an `if` inside a value | the converter | 935 | 44 | 1297 |
| the call of a value | B, step 3 | 848 | 29 | 2500 |
| `f(items...)` | A, step 3 | 831 | 32 | 1328 |
| a dictionary or a set | C, step 4 | 745 | 80 | 1144 |
| a range as a value | A, step 4 | 537 | 3 | 769 |
| a question about types or methods | no plan | 531 | 9 | 738 |
| a text with values inside | A, step 4 | 429 | 52 | 727 |
| a named tuple | A, step 2 | 410 | 16 | 611 |
| code as a value | macros | 408 | 58 | 935 |
| a file, a process or the network | E | 392 | 18 | 1145 |
| a task, a lock or a timer | E | 378 | 23 | 633 |
| `end` in an index | A, step 4 | 374 | 5 | 516 |
| the type of a value or of a variable, `value::Type` | B, step 3 | 275 | 14 | 337 |
| a value of the library of Julia | A, step 5 | 239 | 6 | 450 |
| a method of a function of the library of Julia | A, step 5 | 239 | 19 | 239 |
| a `let` block | the converter | 211 | 22 | 2605 |
| a variable number of arguments | A, step 3 | 211 | 4 | 214 |
| a macro of the library of Julia | A, step 5 | 153 | 4 | 204 |
| a regular expression | A, step 4 | 130 | 2 | 167 |
| a method of an operator, of an index or of another function of the language | no plan | 125 | 52 | 125 |
| a `try` that gives a variable its value | the converter | 108 | 0 | 112 |
| a call with a point, `f.(items)` | A, step 4 | 107 | 0 | 162 |
| a union or a computed type as a value | B, step 4 | 100 | 5 | 107 |
| a method that calls itself, without a written result type | the converter | 77 | 77 | 77 |
| an index with several parts, or a matrix | A, step 4 | 75 | 3 | 114 |
| a module as a value | a rule of Giulia | 71 | 7 | 92 |
| a loop over a range with a step | A, step 4 | 68 | 2 | 71 |
| an operation on a type that has it only in Julia, such as `==` of two structs | A, step 5 | 38 | 38 | 38 |
| a call of C | E | 28 | 5 | 48 |
| a chained comparison with a call in the middle | the converter | 21 | 1 | 23 |
| `eval` | no plan | 21 | 0 | 34 |
| a scoped value | C, step 4 | 18 | 0 | 18 |
| a block, a `let` or a `try` inside a value | the converter | 17 | 0 | 21 |
| a method of a value, `(object::Type)(...)` | no plan | 16 | 2 | 16 |
| an argument with the type `Type{T}` | B, step 4 | 14 | 0 | 15 |
| an assignment inside a value | the converter | 11 | 2 | 12 |
| another form of Julia | the converter | 9 | 1 | 9 |
| a weak reference | C, step 4 | 9 | 2 | 9 |
| a variable or a result with values of two types | a rule of Giulia | 6 | 6 | 6 |
| a value that Julia converts to the type of a field | a rule of Giulia | 5 | 5 | 5 |
| `+=` with a call on its left side | the converter | 2 | 0 | 3 |
| a method with the name of an abstract type | no plan | 2 | 0 | 2 |

## What stays when all plans are done

The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.

| Reason | Why it stays | Methods that need it | Methods that need only it | Examples |
|---|---|---:|---:|---|
| `object[]` | no plan | 1096 | 997 | `source/kernel/cell/ReactiveCell.jl:623`, `source/kernel/cell/CellDefaults.jl:8`, `source/kernel/gesture/GestureRecognition.jl:71` |
| a method or a call with keywords, and an argument with an open type | no plan | 987 | 821 | `source/kernel/struct/CellStruct.jl:222`, `source/kernel/projection/ProjectionGestureBindings.jl:48`, `source/kernel/projection/ProjectionTemplate.jl:63` |
| an operation, an index or `length` of a value with an open type | a rule of Giulia | 977 | 857 | `source/kernel/gesture/ClickRecognition.jl:67`, `source/kernel/document/DocumentDefaults.jl:43`, `source/kernel/document/DocumentWalk.jl:262` |
| a question about types or methods | no plan | 531 | 412 | `source/kernel/fault/FaultRecord.jl:148`, `source/kernel/fault/FaultRecord.jl:155`, `source/kernel/document/DocumentSync.jl:104` |
| a method of an operator, of an index or of another function of the language | no plan | 125 | 114 | `source/kernel/immutable/ImmutableTable.jl:32`, `source/kernel/immutable/ImmutableList.jl:33`, `source/kernel/immutable/ImmutableSet.jl:26` |
| a module as a value | a rule of Giulia | 71 | 30 | `source/kernel/tool/Tool.jl:133`, `source/kernel/tool/Documentation.jl:976`, `source/platform/display/DisplayWorkload.jl:180` |
| `eval` | no plan | 21 | 6 | `source/kernel/tool/CodeExecution.jl:245`, `source/domain/formula/FormulaDocument.jl:583`, `source/domain/julia/JuliaExpression.jl:23` |
| a method of a value, `(object::Type)(...)` | no plan | 16 | 15 | `source/kernel/cell/UntrackedCell.jl:45`, `source/platform/screen/WindowPlacement.jl:233`, `source/kernel/document/DocumentWalk.jl:426` |
| a variable or a result with values of two types | a rule of Giulia | 6 | 6 | `source/kernel/reference/ReferenceCase.jl:262`, `source/kernel/reference/ReferenceCase.jl:290`, `source/kernel/operation/Inversion.jl:77` |
| a value that Julia converts to the type of a field | a rule of Giulia | 5 | 5 | `source/kernel/cell/ReactiveCell.jl:149`, `source/platform/widget/WidgetDocument.jl:1562`, `source/platform/terminal/TerminalToWidget.jl:190` |
| a method with the name of an abstract type | no plan | 2 | 2 | `source/platform/collection/CellVector.jl:126`, `source/kernel/reference/ReferencePath.jl:80` |

## Functions of Julia

529 names. The table has the 60 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `isempty` | 1287 | 74 | 1699 |
| `String` | 1188 | 30 | 1846 |
| `string` | 745 | 80 | 1086 |
| `in` | 482 | 18 | 599 |
| `get` | 436 | 31 | 709 |
| `max` | 435 | 16 | 816 |
| `collect` | 433 | 25 | 512 |
| `first` | 411 | 9 | 500 |
| `something` | 343 | 37 | 422 |
| `enumerate` | 312 | 0 | 377 |
| `join` | 255 | 1 | 324 |
| `findfirst` | 233 | 0 | 258 |
| `min` | 232 | 9 | 322 |
| `any` | 231 | 0 | 262 |
| `last` | 216 | 4 | 266 |
| `print` | 185 | 1 | 435 |
| `haskey` | 183 | 8 | 239 |
| `repr` | 175 | 7 | 224 |
| `eachindex` | 161 | 2 | 178 |
| `vcat` | 147 | 5 | 191 |
| `strip` | 144 | 1 | 200 |
| `append!` | 141 | 4 | 176 |
| `clamp` | 138 | 4 | 191 |
| `all` | 132 | 0 | 147 |
| `split` | 124 | 0 | 142 |
| `sort!` | 107 | 0 | 114 |
| `time` | 107 | 11 | 155 |
| `startswith` | 105 | 2 | 168 |
| `lowercase` | 86 | 1 | 103 |
| `occursin` | 85 | 2 | 101 |
| `==` | 82 | 0 | 97 |
| `foreach` | 79 | 0 | 95 |
| `sprint` | 77 | 0 | 85 |
| `abs` | 75 | 5 | 112 |
| `get!` | 74 | 0 | 84 |
| `replace` | 72 | 0 | 79 |
| `keys` | 67 | 0 | 82 |
| `sum` | 67 | 0 | 87 |
| `error with several values` | 66 | 2 | 89 |
| `filter` | 66 | 0 | 76 |
| `only` | 64 | 0 | 80 |
| `empty!` | 61 | 4 | 92 |
| `showerror` | 61 | 0 | 66 |
| `maximum` | 58 | 0 | 79 |
| `deleteat!` | 55 | 8 | 57 |
| `Vector{T}` | 54 | 0 | 79 |
| `endswith` | 54 | 0 | 64 |
| `reverse` | 51 | 2 | 54 |
| `values` | 50 | 1 | 54 |
| `delete!` | 48 | 2 | 72 |
| `peek` | 46 | 2 | 59 |
| `isequal` | 45 | 8 | 55 |
| `zip` | 45 | 0 | 51 |
| `count` | 43 | 0 | 53 |
| `match` | 40 | 0 | 59 |
| `write` | 39 | 0 | 80 |
| `zeros` | 39 | 0 | 60 |
| `findlast` | 38 | 0 | 43 |
| `map` | 38 | 0 | 44 |
| `rstrip` | 38 | 0 | 47 |

## Types of Julia

182 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `AbstractString` | 1328 | 129 | 1625 |
| `Pair` | 693 | 35 | 2092 |
| `Integer` | 656 | 77 | 893 |
| `Val` | 381 | 146 | 403 |
| `Real` | 362 | 65 | 527 |
| `AbstractArray` | 267 | 15 | 311 |
| `Array` | 204 | 3 | 225 |
| `ArgumentError` | 197 | 2 | 262 |
| `IO` | 179 | 8 | 180 |
| `Ref` | 99 | 1 | 171 |
| `GenericIOBuffer` | 55 | 0 | 59 |
| `Some` | 39 | 0 | 53 |
| `Ptr` | 32 | 0 | 47 |
| `Number` | 24 | 1 | 26 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Rect` | 21 | 0 | 32 |
| `SubString` | 18 | 1 | 36 |
| `IOError` | 14 | 1 | 14 |
| `RefValue` | 13 | 0 | 15 |
| `BoundsError` | 10 | 0 | 10 |
| `DataFrames.AbstractDataFrame` | 10 | 2 | 10 |
| `Dates.DateTime` | 10 | 0 | 21 |
| `GenericMemory` | 10 | 0 | 10 |
| `AbstractFloat` | 9 | 0 | 10 |
| `AgentClientProtocol.ProtocolException` | 8 | 1 | 10 |
| `InvalidStateException` | 8 | 1 | 8 |
| `Binding` | 7 | 0 | 8 |
| `EOFError` | 7 | 0 | 7 |
| `Missing` | 7 | 4 | 8 |
| `Pipe` | 7 | 0 | 9 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Color` | 7 | 0 | 7 |
| `AbstractChar` | 6 | 0 | 6 |
| `Dates.Date` | 6 | 0 | 10 |
| `IndexLinear` | 6 | 0 | 6 |
| `MethodError` | 6 | 0 | 6 |
| `VersionNumber` | 6 | 0 | 12 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_FRect` | 5 | 0 | 9 |
| `TaskFailedException` | 5 | 0 | 5 |
| `FileWatching.FolderMonitor` | 4 | 0 | 4 |
| `IOContext` | 4 | 0 | 4 |
| `InterruptException` | 4 | 1 | 4 |

## Macros, values and methods of Julia

152 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `show` | 63 | 0 | 63 |
| `C_NULL` | 52 | 0 | 97 |
| `undef` | 52 | 0 | 77 |
| `@warn` | 50 | 2 | 57 |
| `missing` | 39 | 5 | 59 |
| `getindex` | 38 | 11 | 38 |
| `==` | 29 | 22 | 29 |
| `@info` | 27 | 0 | 43 |
| `ENV` | 24 | 0 | 33 |
| `hash` | 23 | 3 | 23 |
| `setindex!` | 21 | 5 | 21 |
| `showerror` | 19 | 0 | 19 |
| `iterate` | 18 | 2 | 18 |
| `get` | 15 | 1 | 15 |
| `length` | 13 | 11 | 13 |
| `size` | 13 | 0 | 13 |
| `@view` | 12 | 0 | 17 |
| `:` | 11 | 0 | 25 |
| `@error` | 11 | 1 | 11 |
| `@preserve` | 11 | 0 | 11 |
| `@__MODULE__` | 10 | 0 | 10 |
| `convert` | 10 | 0 | 10 |
| `stdout` | 9 | 0 | 10 |
| `@assert` | 8 | 0 | 9 |
| `isempty` | 8 | 2 | 8 |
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
| `VERSION` | 4 | 0 | 5 |

## The parts of the program

| Part | Methods | Accepted | Share | Can run, lower limit | Can run, upper limit | Most frequent reason |
|---|---:|---:|---:|---:|---:|---|
| `adapter/acp` | 124 | 1 | 0.8 % | 0 | 0 | a function of the library of Julia (95) |
| `adapter/adaptagrams` | 10 | 1 | 10.0 % | 0 | 0 | a type of the library of Julia (4) |
| `adapter/anthropic` | 22 | 1 | 4.5 % | 1 | 1 | a type of the library of Julia (19) |
| `adapter/dataframes` | 266 | 31 | 11.7 % | 3 | 3 | a function of the library of Julia (113) |
| `adapter/languageserver` | 54 | 7 | 13.0 % | 1 | 2 | a type of the library of Julia (33) |
| `adapter/mcp` | 24 | 2 | 8.3 % | 0 | 0 | a function of the library of Julia (15) |
| `adapter/odbc` | 47 | 2 | 4.3 % | 0 | 0 | a function of the library of Julia (25) |
| `adapter/ollama` | 25 | 1 | 4.0 % | 1 | 1 | a function of the library of Julia (20) |
| `adapter/openrouter` | 5 | 0 | 0.0 % | 0 | 0 | a type of the library of Julia (5) |
| `adapter/tulip` | 5 | 0 | 0.0 % | 0 | 0 | a text with values inside (3) |
| `backend/console` | 43 | 6 | 14.0 % | 3 | 5 | a function of the library of Julia (23) |
| `backend/pdf` | 44 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (32) |
| `backend/sdl` | 360 | 20 | 5.6 % | 6 | 8 | a function of the library of Julia (217) |
| `backend/video` | 34 | 1 | 2.9 % | 0 | 0 | a function of the library of Julia (16) |
| `backend/web` | 61 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (33) |
| `domain/book` | 26 | 7 | 26.9 % | 0 | 0 | a function of the library of Julia (12) |
| `domain/chart` | 293 | 39 | 13.3 % | 8 | 8 | a function of the library of Julia (132) |
| `domain/database` | 18 | 0 | 0.0 % | 0 | 0 | a text with values inside (15) |
| `domain/dbcatalog` | 55 | 26 | 47.3 % | 10 | 10 | a function of the library of Julia (11) |
| `domain/formula` | 219 | 30 | 13.7 % | 1 | 1 | a function of the library of Julia (65) |
| `domain/fsm` | 61 | 1 | 1.6 % | 0 | 0 | a type of the library of Julia (25) |
| `domain/git` | 161 | 16 | 9.9 % | 0 | 0 | a function of the library of Julia (80) |
| `domain/graph` | 194 | 17 | 8.8 % | 9 | 9 | a function of the library of Julia (99) |
| `domain/json` | 62 | 13 | 21.0 % | 3 | 3 | a field of a value with an open type (21) |
| `domain/julia` | 201 | 29 | 14.4 % | 9 | 9 | a function of the library of Julia (78) |
| `domain/markdown` | 131 | 30 | 22.9 % | 7 | 7 | a function of the library of Julia (48) |
| `domain/math` | 199 | 54 | 27.1 % | 9 | 10 | a function of the library of Julia (74) |
| `domain/mermaid` | 70 | 9 | 12.9 % | 4 | 4 | a function of the library of Julia (39) |
| `domain/pivot` | 196 | 24 | 12.2 % | 7 | 8 | a function of the library of Julia (104) |
| `domain/process` | 74 | 5 | 6.8 % | 2 | 3 | a function of the library of Julia (20) |
| `domain/research` | 233 | 19 | 8.2 % | 9 | 11 | a function of the library of Julia (100) |
| `domain/rst` | 180 | 25 | 13.9 % | 6 | 6 | a function of the library of Julia (92) |
| `domain/sequencechart` | 288 | 15 | 5.2 % | 3 | 3 | a type of the library of Julia (137) |
| `domain/sql` | 247 | 43 | 17.4 % | 2 | 2 | a function of the library of Julia (81) |
| `domain/workflow` | 180 | 30 | 16.7 % | 2 | 3 | a function of the library of Julia (64) |
| `domain/xml` | 45 | 8 | 17.8 % | 2 | 2 | a function of the library of Julia (15) |
| `domain/yaml` | 61 | 12 | 19.7 % | 3 | 3 | a function of the library of Julia (25) |
| `kernel/agent` | 43 | 9 | 20.9 % | 9 | 9 | a type of the library of Julia (21) |
| `kernel/backend` | 11 | 7 | 63.6 % | 7 | 7 | a task, a lock or a timer (2) |
| `kernel/binding` | 37 | 7 | 18.9 % | 3 | 6 | a function of the library of Julia (14) |
| `kernel/cell` | 101 | 14 | 13.9 % | 2 | 2 | a function of the library of Julia (35) |
| `kernel/clock` | 6 | 0 | 0.0 % | 0 | 0 | a field whose name is a value, or a question about the fields of a type (3) |
| `kernel/device` | 4 | 1 | 25.0 % | 1 | 1 | a type of the library of Julia (2) |
| `kernel/document` | 185 | 47 | 25.4 % | 27 | 29 | a function of the library of Julia (55) |
| `kernel/editor` | 155 | 11 | 7.1 % | 4 | 5 | a function of the library of Julia (73) |
| `kernel/event` | 36 | 8 | 22.2 % | 3 | 8 | a type of the library of Julia (23) |
| `kernel/fault` | 55 | 19 | 34.5 % | 18 | 18 | a function of the library of Julia (19) |
| `kernel/feed` | 2 | 2 | 100.0 % | 2 | 2 | - |
| `kernel/gesture` | 110 | 21 | 19.1 % | 14 | 14 | a type parameter (28) |
| `kernel/immutable` | 29 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (13) |
| `kernel/intent` | 13 | 8 | 61.5 % | 8 | 8 | a function of the library of Julia (3) |
| `kernel/iomap` | 7 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (3) |
| `kernel/llm` | 15 | 4 | 26.7 % | 3 | 3 | a type of the library of Julia (6) |
| `kernel/operation` | 157 | 69 | 43.9 % | 46 | 56 | a function of the library of Julia (34) |
| `kernel/performance` | 19 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (13) |
| `kernel/playback` | 5 | 0 | 0.0 % | 0 | 0 | a tuple (3) |
| `kernel/projection` | 203 | 44 | 21.7 % | 20 | 23 | a function of the library of Julia (56) |
| `kernel/reference` | 442 | 108 | 24.4 % | 46 | 56 | a function of the library of Julia (151) |
| `kernel/selection` | 31 | 10 | 32.3 % | 4 | 4 | a field whose name is a value, or a question about the fields of a type (13) |
| `kernel/struct` | 50 | 9 | 18.0 % | 5 | 5 | code as a value (22) |
| `kernel/tool` | 303 | 11 | 3.6 % | 1 | 2 | a function of the library of Julia (215) |
| `package` | 13 | 1 | 7.7 % | 0 | 0 | a function of the library of Julia (10) |
| `platform/appearance` | 180 | 33 | 18.3 % | 9 | 10 | a field of a value with an open type (50) |
| `platform/application` | 77 | 9 | 11.7 % | 3 | 3 | a function of the library of Julia (39) |
| `platform/arrangement` | 244 | 33 | 13.5 % | 8 | 9 | a function of the library of Julia (105) |
| `platform/assistant` | 491 | 60 | 12.2 % | 9 | 9 | a function of the library of Julia (257) |
| `platform/backgroundwork` | 26 | 5 | 19.2 % | 1 | 1 | a function of the library of Julia (6) |
| `platform/clipboard` | 129 | 27 | 20.9 % | 12 | 12 | a function of the library of Julia (30) |
| `platform/collection` | 181 | 13 | 7.2 % | 4 | 5 | a type of the library of Julia (81) |
| `platform/component` | 1 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (1) |
| `platform/conversation` | 365 | 89 | 24.4 % | 20 | 21 | a function of the library of Julia (133) |
| `platform/display` | 34 | 3 | 8.8 % | 0 | 0 | a closure or a local function (15) |
| `platform/domain` | 129 | 30 | 23.3 % | 16 | 17 | a type parameter (45) |
| `platform/dragging` | 15 | 3 | 20.0 % | 0 | 1 | a function of the library of Julia (4) |
| `platform/dragtracking` | 30 | 6 | 20.0 % | 4 | 4 | a field of a value with an open type (7) |
| `platform/explorer` | 210 | 21 | 10.0 % | 2 | 3 | a function of the library of Julia (74) |
| `platform/fault` | 53 | 15 | 28.3 % | 3 | 3 | a type parameter (13) |
| `platform/filechange` | 32 | 8 | 25.0 % | 1 | 1 | a closure or a local function (16) |
| `platform/fileformat` | 143 | 23 | 16.1 % | 10 | 10 | a function of the library of Julia (55) |
| `platform/filesystem` | 209 | 24 | 11.5 % | 1 | 1 | a function of the library of Julia (85) |
| `platform/focus` | 92 | 22 | 23.9 % | 10 | 12 | a function of the library of Julia (24) |
| `platform/gesturehelp` | 52 | 18 | 34.6 % | 12 | 13 | a function of the library of Julia (17) |
| `platform/gesturelog` | 57 | 10 | 17.5 % | 4 | 4 | a function of the library of Julia (25) |
| `platform/gesturetracking` | 19 | 1 | 5.3 % | 0 | 0 | a function of the library of Julia (6) |
| `platform/graphics` | 151 | 23 | 15.2 % | 9 | 10 | a type of the library of Julia (40) |
| `platform/help` | 72 | 8 | 11.1 % | 0 | 0 | a function of the library of Julia (33) |
| `platform/inspector` | 27 | 16 | 59.3 % | 4 | 4 | a type of the library of Julia (4) |
| `platform/layout` | 297 | 38 | 12.8 % | 10 | 10 | a type parameter (94) |
| `platform/link` | 69 | 35 | 50.7 % | 4 | 4 | a function of the library of Julia (15) |
| `platform/log` | 37 | 5 | 13.5 % | 0 | 0 | a function of the library of Julia (18) |
| `platform/mcplog` | 30 | 5 | 16.7 % | 0 | 0 | a type of the library of Julia (12) |
| `platform/memory` | 40 | 1 | 2.5 % | 0 | 0 | a function of the library of Julia (30) |
| `platform/natural` | 84 | 15 | 17.9 % | 7 | 8 | a function of the library of Julia (35) |
| `platform/navigator` | 128 | 19 | 14.8 % | 2 | 2 | a function of the library of Julia (50) |
| `platform/outline` | 53 | 3 | 5.7 % | 1 | 1 | a function of the library of Julia (22) |
| `platform/pane` | 422 | 86 | 20.4 % | 19 | 23 | a function of the library of Julia (130) |
| `platform/plot` | 51 | 3 | 5.9 % | 3 | 3 | a function of the library of Julia (36) |
| `platform/primitive` | 68 | 10 | 14.7 % | 8 | 8 | a function of the library of Julia (26) |
| `platform/projection` | 269 | 64 | 23.8 % | 25 | 37 | a function of the library of Julia (59) |
| `platform/reflection` | 74 | 13 | 17.6 % | 3 | 5 | a function of the library of Julia (27) |
| `platform/roster` | 151 | 24 | 15.9 % | 8 | 11 | a function of the library of Julia (65) |
| `platform/screen` | 161 | 34 | 21.1 % | 17 | 21 | a function of the library of Julia (43) |
| `platform/serialization` | 187 | 27 | 14.4 % | 18 | 18 | a function of the library of Julia (111) |
| `platform/settings` | 72 | 14 | 19.4 % | 5 | 5 | a function of the library of Julia (27) |
| `platform/settingsmanaging` | 58 | 10 | 17.2 % | 1 | 1 | a closure or a local function (14) |
| `platform/shell` | 52 | 8 | 15.4 % | 3 | 3 | a function of the library of Julia (19) |
| `platform/statistics` | 79 | 8 | 10.1 % | 1 | 1 | a function of the library of Julia (37) |
| `platform/style` | 331 | 33 | 10.0 % | 13 | 13 | a type of the library of Julia (123) |
| `platform/syntax` | 336 | 84 | 25.0 % | 25 | 26 | a function of the library of Julia (105) |
| `platform/systemprocess` | 70 | 3 | 4.3 % | 0 | 0 | a function of the library of Julia (36) |
| `platform/task` | 634 | 92 | 14.5 % | 30 | 34 | a function of the library of Julia (270) |
| `platform/terminal` | 46 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (21) |
| `platform/text` | 568 | 117 | 20.6 % | 21 | 21 | a function of the library of Julia (178) |
| `platform/tooltip` | 48 | 3 | 6.2 % | 0 | 0 | a function of the library of Julia (14) |
| `platform/tree` | 62 | 6 | 9.7 % | 1 | 2 | a function of the library of Julia (30) |
| `platform/undo` | 82 | 26 | 31.7 % | 4 | 4 | a field of a value with an open type (20) |
| `platform/versioning` | 20 | 0 | 0.0 % | 0 | 0 | a tuple (8) |
| `platform/widget` | 1624 | 313 | 19.3 % | 72 | 80 | a function of the library of Julia (459) |
| `platform/workplan` | 51 | 6 | 11.8 % | 1 | 1 | a function of the library of Julia (24) |
| `tool/builder` | 150 | 6 | 4.0 % | 6 | 6 | a function of the library of Julia (124) |
| `tool/precompile` | 39 | 1 | 2.6 % | 0 | 0 | a function of the library of Julia (34) |

## The table against Giulia

The converter gives to Giulia each definition that the table accepts, and also the refused methods.

| Definitions | Sent | Accepted by Giulia | Blocked by an error of another definition | Refused by Giulia | Refused because another definition is not there |
|---|---:|---:|---:|---:|---:|
| accepted by the table | 7893 | 5039 | 322 | 1244 | 1288 |
| refused by the table | 17447 | 8 | 42 | 16219 | 1178 |

Differences without a cause: 0.

## What the converter could not read

Forms of the sources: 0. Errors of Giulia without a definition: 0.
