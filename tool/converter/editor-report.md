# What Giulia accepts of the projectured editor

Made by `tool/converter` from the commit `c8d2d67b2` of the program and the commit `b650c912` of Giulia.

- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.
- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.

## The definitions

| Definitions | All | Accepted | Share | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|---:|
| methods that a person wrote | 15812 | 3647 | 23.1 % | 802 | 907 |
| methods that a macro of the program made | 15055 | 3541 | 23.5 % | 14 | 14 |
| structs | 2980 | 1254 | 42.1 % | 541 | 541 |
| abstract types | 814 | 813 | 99.9 % | 813 | 813 |
| constants | 1012 | 238 | 23.5 % | 238 | 238 |
| functions without a method | 550 | 550 | 100.0 % | 550 | 550 |
| other code at the top level | 158 | 0 | 0.0 % | 0 | 0 |

## The program in the store

- Definitions in the branch `editor`: 7753.
- Types that Giulia does not accept yet, with an abstract type in their place: 1473. So Giulia can check the methods that name them. No value has such a type.
- Accepted definitions that stay out: 2290. A later definition has the same name and types, a method has the name of a type that Giulia does not accept, or the code asks a value for a type that is not there.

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
| today |  |  | 23.1 % | 33.2 % |
| A | 9379 | 3438 | 44.8 % | 44.8 % |
| B | 4519 | 722 | 56.7 % | 56.7 % |
| C | 769 | 83 | 59.1 % | 59.1 % |
| D | 2355 | 423 | 67.1 % | 67.1 % |
| operations | 3369 | 495 | 84.6 % | 84.6 % |
| macros | 408 | 58 | 86.2 % | 86.2 % |
| E | 740 | 56 | 90.2 % | 90.2 % |
| the converter | 1375 | 170 | 98.8 % | 98.8 % |
| another form | 96 | 0 | 99.3 % | 99.3 % |
| a rule of Giulia | 80 | 16 | 99.7 % | 99.7 % |
| no plan | 41 | 4 | 100.0 % | 100.0 % |

## The reasons

The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.

| Reason | Plan | Methods that need it | Methods that need only it | Places |
|---|---|---:|---:|---:|
| a function of the library of Julia | A, step 5 | 5382 | 523 | 13626 |
| a type of the library of Julia | A, step 5 | 3841 | 549 | 7151 |
| a closure or a local function | B, step 3 | 2477 | 106 | 6020 |
| a tuple | A, step 2 | 2452 | 271 | 4905 |
| an assignment to several names | A, step 2 | 1810 | 94 | 3042 |
| a type parameter | B, step 4 | 1429 | 154 | 5683 |
| a field of a value with an open type | D | 1364 | 299 | 3854 |
| a list from a rule | A, step 4 | 1309 | 78 | 1912 |
| a field whose name is a value, or a question about the fields of a type | D | 1129 | 108 | 1938 |
| `object[]` | operations, step 2 | 1096 | 66 | 2973 |
| a list with a written type, `Type[a, b]` | A, step 4 | 1060 | 107 | 1607 |
| an operation, an index or `length` of a value with an open type | operations, step 5 | 986 | 125 | 2571 |
| a method or a call with keywords, and an argument with an open type | operations, step 3 | 962 | 162 | 962 |
| an `if` inside a value | the converter | 935 | 54 | 1297 |
| the call of a value | B, step 3 | 860 | 31 | 2514 |
| a function as a value | B, step 3 | 845 | 49 | 1084 |
| `f(items...)` | A, step 3 | 831 | 33 | 1328 |
| a dictionary or a set | C, step 4 | 745 | 81 | 1144 |
| an argument or a field with the type `Type{T}` | B, step 4 | 589 | 233 | 622 |
| a range as a value | A, step 4 | 537 | 7 | 769 |
| a text with values inside | A, step 4 | 429 | 58 | 727 |
| a named tuple | A, step 2 | 410 | 16 | 611 |
| code as a value | macros | 408 | 58 | 935 |
| a file, a process or the network | E | 392 | 23 | 1145 |
| a task, a lock or a timer | E | 378 | 27 | 633 |
| `end` in an index | A, step 4 | 374 | 10 | 516 |
| the type of a value or of a variable, `value::Type` | B, step 3 | 257 | 14 | 314 |
| a value of the library of Julia | A, step 5 | 239 | 6 | 450 |
| a method of a function of the library of Julia | A, step 5 | 231 | 17 | 231 |
| a question about a type, such as its name or the type above it | operations, step 6 | 228 | 6 | 290 |
| a `let` block | the converter | 211 | 24 | 2605 |
| a variable number of arguments | A, step 3 | 211 | 8 | 214 |
| a macro of the library of Julia | A, step 5 | 153 | 5 | 204 |
| `invoke`, the call of a method that another one hides | operations, step 3 | 146 | 29 | 160 |
| a regular expression | A, step 4 | 130 | 2 | 167 |
| a method of an operator, of an index or of another function of the language | operations, step 2 | 125 | 52 | 125 |
| a `try` that gives a variable its value | the converter | 108 | 0 | 112 |
| a call with a point, `f.(items)` | A, step 4 | 107 | 0 | 162 |
| a union or a computed type as a value | B, step 4 | 100 | 5 | 107 |
| a question about the methods or the modules of the program | another form | 96 | 0 | 124 |
| a method that calls itself, without a written result type | the converter | 80 | 80 | 80 |
| an index with several parts, or a matrix | A, step 4 | 75 | 3 | 114 |
| a module as a value | a rule of Giulia | 71 | 7 | 92 |
| a loop over a range with a step | A, step 4 | 68 | 2 | 71 |
| a function of the library of Giulia with values that it does not take | A, step 5 | 59 | 11 | 79 |
| an operation on a type that has it only in Julia, such as `==` of two structs | operations, step 2 | 48 | 48 | 48 |
| a call of C | E | 28 | 5 | 48 |
| a chained comparison with a call in the middle | the converter | 21 | 1 | 23 |
| `eval` | no plan | 21 | 0 | 34 |
| a scoped value | C, step 4 | 18 | 0 | 18 |
| a block, a `let` or a `try` inside a value | the converter | 17 | 0 | 21 |
| `hasmethod` | the converter | 17 | 0 | 18 |
| a method of a value, `(object::Type)(...)` | no plan | 16 | 2 | 16 |
| an assignment inside a value | the converter | 11 | 2 | 12 |
| another form of Julia | the converter | 9 | 2 | 9 |
| a variable or a result with values of two types | a rule of Giulia | 9 | 9 | 9 |
| a weak reference | C, step 4 | 9 | 2 | 9 |
| a value that Julia converts to the type of a field | operations, step 4 | 6 | 6 | 6 |
| `+=` with a call on its left side | the converter | 2 | 0 | 3 |
| a method with the name of an abstract type | no plan | 2 | 0 | 2 |
| a list `[a, b]` of values with an open type | no plan | 2 | 2 | 2 |

## What stays when all plans are done

The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.

| Reason | Why it stays | Methods that need it | Methods that need only it | Examples |
|---|---|---:|---:|---|
| a question about the methods or the modules of the program | another form | 96 | 78 | `source/kernel/tool/Documentation.jl:174`, `source/platform/domain/Domain.jl:121`, `source/platform/domain/Domain.jl:341` |
| a module as a value | a rule of Giulia | 71 | 42 | `source/kernel/tool/Tool.jl:133`, `source/kernel/tool/Documentation.jl:976`, `source/platform/display/DisplayWorkload.jl:180` |
| `eval` | no plan | 21 | 9 | `source/kernel/tool/CodeExecution.jl:245`, `source/domain/formula/FormulaDocument.jl:583`, `source/domain/julia/JuliaExpression.jl:23` |
| a method of a value, `(object::Type)(...)` | no plan | 16 | 15 | `source/kernel/cell/UntrackedCell.jl:45`, `source/platform/screen/WindowPlacement.jl:233`, `source/kernel/document/DocumentWalk.jl:426` |
| a variable or a result with values of two types | a rule of Giulia | 9 | 9 | `source/kernel/reference/ReferenceCase.jl:262`, `source/kernel/reference/ReferenceCase.jl:290`, `source/kernel/operation/Inversion.jl:77` |
| a method with the name of an abstract type | no plan | 2 | 2 | `source/platform/collection/CellVector.jl:126`, `source/kernel/reference/ReferencePath.jl:80` |
| a list `[a, b]` of values with an open type | no plan | 2 | 2 | `source/platform/arrangement/Arranging.jl:130`, `source/domain/fsm/FsmToSyntax.jl:146` |

## Functions of Julia

499 names. The table has the 60 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `String` | 1188 | 40 | 1846 |
| `string` | 745 | 86 | 1086 |
| `in` | 482 | 18 | 599 |
| `get` | 436 | 32 | 709 |
| `collect` | 433 | 28 | 512 |
| `first` | 411 | 11 | 500 |
| `something` | 343 | 41 | 422 |
| `enumerate` | 312 | 0 | 377 |
| `findfirst` | 233 | 0 | 258 |
| `any` | 231 | 0 | 262 |
| `last` | 216 | 11 | 266 |
| `print` | 185 | 1 | 435 |
| `haskey` | 183 | 8 | 239 |
| `repr` | 175 | 10 | 224 |
| `eachindex` | 161 | 2 | 178 |
| `vcat` | 147 | 6 | 191 |
| `strip` | 144 | 5 | 200 |
| `append!` | 141 | 6 | 176 |
| `all` | 132 | 0 | 147 |
| `split` | 124 | 0 | 142 |
| `sort!` | 107 | 0 | 114 |
| `time` | 107 | 13 | 155 |
| `==` | 82 | 0 | 97 |
| `foreach` | 79 | 0 | 95 |
| `sprint` | 77 | 0 | 85 |
| `get!` | 74 | 0 | 84 |
| `replace` | 72 | 0 | 79 |
| `keys` | 67 | 0 | 82 |
| `sum` | 67 | 0 | 87 |
| `error with several values` | 66 | 3 | 89 |
| `filter` | 66 | 0 | 76 |
| `only` | 64 | 0 | 80 |
| `empty!` | 61 | 4 | 92 |
| `showerror` | 61 | 0 | 66 |
| `maximum` | 58 | 0 | 79 |
| `deleteat!` | 55 | 8 | 57 |
| `Vector{T}` | 54 | 0 | 79 |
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
| `rstrip` | 38 | 1 | 47 |
| `isfinite` | 35 | 0 | 49 |
| `tryparse` | 35 | 0 | 49 |
| `hash` | 33 | 1 | 65 |
| `catch_backtrace` | 31 | 4 | 32 |
| `parse` | 31 | 1 | 43 |
| `eltype` | 28 | 0 | 29 |
| `filter!` | 28 | 0 | 28 |
| `show` | 28 | 0 | 33 |
| `minimum` | 27 | 0 | 40 |
| `println` | 26 | 0 | 130 |

## Values that the library of Giulia does not take

10 names. The table has the 10 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `ceil with 2 values` | 29 | 0 | 36 |
| `floor with 2 values` | 23 | 0 | 29 |
| `isempty(Vector{Any})` | 4 | 4 | 4 |
| `isempty(Vector{Int})` | 3 | 3 | 3 |
| `max with 4 values` | 2 | 0 | 2 |
| `isempty(Vector{ReferenceRule})` | 1 | 1 | 1 |
| `isempty(Vector{SearchTerm})` | 1 | 1 | 1 |
| `isempty(Vector{SqlStatement})` | 1 | 1 | 1 |
| `isempty(Vector{Vector{PatStep}})` | 1 | 1 | 1 |
| `min with 4 values` | 1 | 0 | 1 |

## Types of Julia

179 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `AbstractString` | 1328 | 144 | 1625 |
| `Pair` | 693 | 35 | 2092 |
| `Integer` | 656 | 81 | 893 |
| `Val` | 381 | 147 | 404 |
| `Real` | 362 | 67 | 527 |
| `AbstractArray` | 267 | 16 | 311 |
| `Array` | 204 | 3 | 225 |
| `IO` | 179 | 8 | 180 |
| `Ref` | 99 | 1 | 171 |
| `GenericIOBuffer` | 55 | 0 | 59 |
| `Some` | 39 | 0 | 53 |
| `Ptr` | 32 | 0 | 47 |
| `Number` | 24 | 1 | 26 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_Rect` | 21 | 1 | 32 |
| `SubString` | 18 | 1 | 36 |
| `IOError` | 14 | 1 | 14 |
| `RefValue` | 13 | 0 | 15 |
| `DataFrames.AbstractDataFrame` | 10 | 2 | 10 |
| `Dates.DateTime` | 10 | 1 | 21 |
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
| `Union` | 6 | 0 | 6 |
| `VersionNumber` | 6 | 0 | 12 |
| `SimpleDirectMediaLayer.LibSDL2.SDL_FRect` | 5 | 0 | 9 |
| `TaskFailedException` | 5 | 0 | 5 |
| `FileWatching.FolderMonitor` | 4 | 0 | 4 |
| `IOContext` | 4 | 0 | 4 |
| `InterruptException` | 4 | 2 | 4 |
| `JSON3.Object` | 4 | 0 | 5 |
| `Returns` | 4 | 0 | 5 |

## Macros, values and methods of Julia

151 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `show` | 63 | 0 | 63 |
| `C_NULL` | 52 | 0 | 97 |
| `undef` | 52 | 0 | 77 |
| `@warn` | 50 | 3 | 57 |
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
| `keys` | 4 | 0 | 4 |

## The parts of the program

| Part | Methods | Accepted | Share | Can run, lower limit | Can run, upper limit | Most frequent reason |
|---|---:|---:|---:|---:|---:|---|
| `adapter/acp` | 124 | 5 | 4.0 % | 0 | 0 | a function of the library of Julia (93) |
| `adapter/adaptagrams` | 10 | 1 | 10.0 % | 0 | 0 | a type of the library of Julia (4) |
| `adapter/anthropic` | 22 | 2 | 9.1 % | 1 | 2 | a type of the library of Julia (19) |
| `adapter/dataframes` | 266 | 62 | 23.3 % | 3 | 3 | a function of the library of Julia (107) |
| `adapter/languageserver` | 54 | 8 | 14.8 % | 1 | 2 | a type of the library of Julia (33) |
| `adapter/mcp` | 24 | 3 | 12.5 % | 0 | 0 | a function of the library of Julia (14) |
| `adapter/odbc` | 47 | 4 | 8.5 % | 0 | 0 | a function of the library of Julia (25) |
| `adapter/ollama` | 25 | 3 | 12.0 % | 1 | 1 | a function of the library of Julia (18) |
| `adapter/openrouter` | 5 | 0 | 0.0 % | 0 | 0 | a type of the library of Julia (5) |
| `adapter/tulip` | 5 | 0 | 0.0 % | 0 | 0 | a text with values inside (3) |
| `backend/console` | 43 | 8 | 18.6 % | 4 | 6 | a function of the library of Julia (20) |
| `backend/pdf` | 44 | 4 | 9.1 % | 0 | 0 | a function of the library of Julia (27) |
| `backend/sdl` | 360 | 35 | 9.7 % | 7 | 9 | a function of the library of Julia (201) |
| `backend/video` | 34 | 9 | 26.5 % | 0 | 0 | a function of the library of Julia (13) |
| `backend/web` | 61 | 4 | 6.6 % | 0 | 0 | a function of the library of Julia (29) |
| `domain/book` | 26 | 7 | 26.9 % | 0 | 0 | a function of the library of Julia (12) |
| `domain/chart` | 293 | 54 | 18.4 % | 8 | 8 | a type of the library of Julia (111) |
| `domain/database` | 18 | 0 | 0.0 % | 0 | 0 | a text with values inside (15) |
| `domain/dbcatalog` | 55 | 30 | 54.5 % | 10 | 10 | a function of the library of Julia (11) |
| `domain/formula` | 219 | 59 | 26.9 % | 1 | 1 | a function of the library of Julia (62) |
| `domain/fsm` | 61 | 11 | 18.0 % | 0 | 0 | a type of the library of Julia (25) |
| `domain/git` | 161 | 23 | 14.3 % | 0 | 0 | a function of the library of Julia (71) |
| `domain/graph` | 194 | 26 | 13.4 % | 10 | 11 | a function of the library of Julia (91) |
| `domain/json` | 62 | 17 | 27.4 % | 3 | 3 | a function of the library of Julia (19) |
| `domain/julia` | 201 | 54 | 26.9 % | 9 | 9 | a type of the library of Julia (77) |
| `domain/markdown` | 131 | 39 | 29.8 % | 8 | 8 | a function of the library of Julia (41) |
| `domain/math` | 199 | 67 | 33.7 % | 10 | 11 | a function of the library of Julia (65) |
| `domain/mermaid` | 70 | 9 | 12.9 % | 4 | 4 | a function of the library of Julia (35) |
| `domain/pivot` | 196 | 36 | 18.4 % | 7 | 8 | a function of the library of Julia (91) |
| `domain/process` | 74 | 14 | 18.9 % | 2 | 3 | a function of the library of Julia (18) |
| `domain/research` | 233 | 26 | 11.2 % | 9 | 11 | a function of the library of Julia (92) |
| `domain/rst` | 180 | 40 | 22.2 % | 6 | 6 | a function of the library of Julia (82) |
| `domain/sequencechart` | 288 | 28 | 9.7 % | 3 | 3 | a type of the library of Julia (134) |
| `domain/sql` | 247 | 48 | 19.4 % | 2 | 2 | a function of the library of Julia (79) |
| `domain/workflow` | 180 | 38 | 21.1 % | 2 | 3 | a function of the library of Julia (60) |
| `domain/xml` | 45 | 9 | 20.0 % | 2 | 2 | a function of the library of Julia (15) |
| `domain/yaml` | 61 | 17 | 27.9 % | 3 | 3 | a function of the library of Julia (23) |
| `kernel/agent` | 43 | 9 | 20.9 % | 9 | 9 | a type of the library of Julia (21) |
| `kernel/backend` | 11 | 7 | 63.6 % | 7 | 7 | a task, a lock or a timer (2) |
| `kernel/binding` | 37 | 8 | 21.6 % | 3 | 6 | code as a value (13) |
| `kernel/cell` | 101 | 29 | 28.7 % | 2 | 2 | a function of the library of Julia (30) |
| `kernel/clock` | 6 | 1 | 16.7 % | 0 | 0 | a field whose name is a value, or a question about the fields of a type (3) |
| `kernel/device` | 4 | 2 | 50.0 % | 1 | 1 | a type of the library of Julia (2) |
| `kernel/document` | 185 | 50 | 27.0 % | 27 | 29 | a function of the library of Julia (49) |
| `kernel/editor` | 155 | 22 | 14.2 % | 4 | 4 | a function of the library of Julia (70) |
| `kernel/event` | 36 | 8 | 22.2 % | 3 | 8 | a type of the library of Julia (22) |
| `kernel/fault` | 55 | 24 | 43.6 % | 19 | 19 | a function of the library of Julia (19) |
| `kernel/feed` | 2 | 2 | 100.0 % | 2 | 2 | - |
| `kernel/gesture` | 110 | 22 | 20.0 % | 14 | 14 | a type of the library of Julia (25) |
| `kernel/immutable` | 29 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (13) |
| `kernel/intent` | 13 | 8 | 61.5 % | 8 | 8 | a function of the library of Julia (3) |
| `kernel/iomap` | 7 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (3) |
| `kernel/llm` | 15 | 4 | 26.7 % | 3 | 3 | a type of the library of Julia (6) |
| `kernel/operation` | 157 | 73 | 46.5 % | 46 | 60 | a function of the library of Julia (33) |
| `kernel/performance` | 19 | 2 | 10.5 % | 0 | 0 | a function of the library of Julia (11) |
| `kernel/playback` | 5 | 0 | 0.0 % | 0 | 0 | a tuple (3) |
| `kernel/projection` | 203 | 56 | 27.6 % | 20 | 22 | a function of the library of Julia (52) |
| `kernel/reference` | 442 | 129 | 29.2 % | 46 | 56 | a function of the library of Julia (145) |
| `kernel/selection` | 31 | 14 | 45.2 % | 4 | 4 | a field whose name is a value, or a question about the fields of a type (13) |
| `kernel/struct` | 50 | 10 | 20.0 % | 5 | 5 | code as a value (22) |
| `kernel/tool` | 303 | 18 | 5.9 % | 1 | 2 | a function of the library of Julia (203) |
| `package` | 2 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (2) |
| `platform/appearance` | 180 | 52 | 28.9 % | 9 | 11 | a closure or a local function (45) |
| `platform/application` | 77 | 11 | 14.3 % | 3 | 3 | a function of the library of Julia (36) |
| `platform/arrangement` | 244 | 46 | 18.9 % | 8 | 10 | a function of the library of Julia (98) |
| `platform/assistant` | 491 | 106 | 21.6 % | 10 | 10 | a function of the library of Julia (228) |
| `platform/backgroundwork` | 26 | 6 | 23.1 % | 1 | 1 | a function of the library of Julia (6) |
| `platform/clipboard` | 129 | 31 | 24.0 % | 12 | 12 | a function of the library of Julia (28) |
| `platform/collection` | 181 | 13 | 7.2 % | 4 | 4 | a type of the library of Julia (79) |
| `platform/component` | 1 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (1) |
| `platform/conversation` | 365 | 125 | 34.2 % | 20 | 21 | a function of the library of Julia (112) |
| `platform/display` | 34 | 5 | 14.7 % | 0 | 0 | a closure or a local function (15) |
| `platform/domain` | 129 | 31 | 24.0 % | 16 | 17 | an argument or a field with the type `Type{T}` (42) |
| `platform/dragging` | 15 | 6 | 40.0 % | 0 | 1 | a tuple (4) |
| `platform/dragtracking` | 30 | 11 | 36.7 % | 4 | 4 | a tuple (7) |
| `platform/explorer` | 210 | 37 | 17.6 % | 2 | 3 | a function of the library of Julia (63) |
| `platform/fault` | 53 | 21 | 39.6 % | 3 | 3 | a type of the library of Julia (10) |
| `platform/filechange` | 32 | 8 | 25.0 % | 1 | 1 | a closure or a local function (16) |
| `platform/fileformat` | 143 | 38 | 26.6 % | 10 | 10 | a type of the library of Julia (45) |
| `platform/filesystem` | 209 | 43 | 20.6 % | 1 | 1 | a function of the library of Julia (70) |
| `platform/focus` | 92 | 37 | 40.2 % | 10 | 12 | a function of the library of Julia (24) |
| `platform/gesturehelp` | 52 | 24 | 46.2 % | 12 | 13 | a function of the library of Julia (15) |
| `platform/gesturelog` | 57 | 15 | 26.3 % | 4 | 4 | a function of the library of Julia (20) |
| `platform/gesturetracking` | 19 | 5 | 26.3 % | 0 | 0 | a function of the library of Julia (5) |
| `platform/graphics` | 151 | 34 | 22.5 % | 9 | 11 | a type of the library of Julia (39) |
| `platform/help` | 72 | 12 | 16.7 % | 0 | 0 | a function of the library of Julia (30) |
| `platform/inspector` | 27 | 17 | 63.0 % | 4 | 4 | a type of the library of Julia (4) |
| `platform/layout` | 297 | 54 | 18.2 % | 11 | 12 | `object[]` (93) |
| `platform/link` | 69 | 41 | 59.4 % | 4 | 4 | a function of the library of Julia (12) |
| `platform/log` | 37 | 5 | 13.5 % | 0 | 0 | a function of the library of Julia (13) |
| `platform/mcplog` | 30 | 5 | 16.7 % | 0 | 0 | a type of the library of Julia (12) |
| `platform/memory` | 40 | 2 | 5.0 % | 0 | 0 | a function of the library of Julia (30) |
| `platform/natural` | 84 | 21 | 25.0 % | 7 | 8 | a function of the library of Julia (34) |
| `platform/navigator` | 128 | 35 | 27.3 % | 2 | 2 | a function of the library of Julia (43) |
| `platform/outline` | 53 | 5 | 9.4 % | 1 | 1 | a function of the library of Julia (22) |
| `platform/pane` | 422 | 108 | 25.6 % | 19 | 23 | a function of the library of Julia (122) |
| `platform/plot` | 51 | 4 | 7.8 % | 4 | 4 | a type of the library of Julia (34) |
| `platform/primitive` | 68 | 13 | 19.1 % | 8 | 9 | a function of the library of Julia (25) |
| `platform/projection` | 269 | 85 | 31.6 % | 25 | 36 | a function of the library of Julia (49) |
| `platform/reflection` | 74 | 21 | 28.4 % | 4 | 6 | a function of the library of Julia (22) |
| `platform/roster` | 151 | 36 | 23.8 % | 8 | 11 | a function of the library of Julia (62) |
| `platform/screen` | 161 | 51 | 31.7 % | 17 | 19 | a tuple (37) |
| `platform/serialization` | 187 | 27 | 14.4 % | 18 | 18 | a function of the library of Julia (109) |
| `platform/settings` | 72 | 18 | 25.0 % | 5 | 5 | a function of the library of Julia (26) |
| `platform/settingsmanaging` | 58 | 17 | 29.3 % | 1 | 1 | a closure or a local function (14) |
| `platform/shell` | 52 | 10 | 19.2 % | 3 | 3 | a function of the library of Julia (18) |
| `platform/statistics` | 79 | 14 | 17.7 % | 1 | 1 | a function of the library of Julia (30) |
| `platform/style` | 331 | 55 | 16.6 % | 14 | 14 | a type of the library of Julia (120) |
| `platform/syntax` | 336 | 105 | 31.2 % | 25 | 26 | a function of the library of Julia (92) |
| `platform/systemprocess` | 70 | 6 | 8.6 % | 0 | 0 | a function of the library of Julia (34) |
| `platform/task` | 634 | 114 | 18.0 % | 31 | 36 | a function of the library of Julia (232) |
| `platform/terminal` | 46 | 9 | 19.6 % | 0 | 0 | a function of the library of Julia (18) |
| `platform/text` | 568 | 196 | 34.5 % | 22 | 22 | a function of the library of Julia (159) |
| `platform/tooltip` | 48 | 11 | 22.9 % | 0 | 0 | a tuple (14) |
| `platform/tree` | 62 | 7 | 11.3 % | 1 | 2 | a function of the library of Julia (26) |
| `platform/undo` | 82 | 42 | 51.2 % | 4 | 4 | a function of the library of Julia (13) |
| `platform/versioning` | 20 | 4 | 20.0 % | 0 | 0 | a tuple (8) |
| `platform/widget` | 1624 | 470 | 28.9 % | 76 | 86 | a function of the library of Julia (341) |
| `platform/workplan` | 51 | 15 | 29.4 % | 1 | 1 | a function of the library of Julia (19) |
| `test/bench` | 11 | 1 | 9.1 % | 0 | 0 | a function of the library of Julia (8) |
| `tool/builder` | 150 | 7 | 4.7 % | 7 | 7 | a function of the library of Julia (115) |
| `tool/precompile` | 39 | 1 | 2.6 % | 0 | 0 | a function of the library of Julia (32) |

## The table against Giulia

The converter gives to Giulia each definition that the table accepts, and also the refused methods.

| Definitions | Sent | Accepted by Giulia | Blocked by an error of another definition | Refused by Giulia | Refused because another definition is not there |
|---|---:|---:|---:|---:|---:|
| accepted by the table | 8040 | 5066 | 320 | 287 | 2367 |
| refused by the table | 17314 | 9 | 39 | 15641 | 1625 |

Differences without a cause: 0.

## What the converter could not read

Forms of the sources: 0. Errors of Giulia without a definition: 0.
