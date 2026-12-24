# What Giulia accepts of the part `cells` of the projectured editor

Made by `tool/converter` from the commit `6c2a1b944` of the program and the commit `39fd2f2b` of Giulia.

- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.
- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.

The part has its tests and each definition that they reach by the names in the code. All numbers are about these definitions.

## The definitions

| Definitions | All | Accepted | Share | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|---:|
| methods that a person wrote | 225 | 114 | 50.7 % | 18 | 29 |
| methods that a macro of the program made | 8 | 6 | 75.0 % | 6 | 6 |
| structs | 18 | 14 | 77.8 % | 9 | 9 |
| abstract types | 1 | 1 | 100.0 % | 1 | 1 |
| constants | 11 | 9 | 81.8 % | 7 | 7 |
| functions without a method | 11 | 11 | 100.0 % | 11 | 11 |
| other code at the top level | 0 | 0 | - | 0 | 0 |

## The tests

A test set that uses no variable of the function around it is a test of its own in Giulia. So one function of Julia gives several tests.

| Function of Julia | Tests | Accepted | Checks | Checks in the accepted tests | In tests that can run, lower limit | Upper limit |
|---|---:|---:|---:|---:|---:|---:|
| `test_cell` | 49 | 15 | 331 | 68 | 0 | 0 |
| `test_cell_example` | 1 | 0 | 2 | 0 | 0 | 0 |
| `test_cell_fault_scope` | 20 | 16 | 55 | 44 | 0 | 0 |
| `test_cell_writer_check` | 10 | 2 | 20 | 2 | 1 | 1 |
| `test_untracked_cell` | 10 | 7 | 48 | 24 | 0 | 0 |
| all | 90 | 40 | 456 | 138 | 1 | 1 |

## The program in the store

- Definitions in the branch `editor`: 154.
- Types that Giulia does not accept yet, with an abstract type in their place: 3. So Giulia can check the methods that name them. No value has such a type.
- Accepted definitions that stay out: 1. A later definition has the same name and types, a method has the name of a type that Giulia does not accept, or the code asks a value for a type that is not there.

## The replacements

A replacement is a definition that Giulia has in a form of its own. An old one replaces a definition that changed. The converter does not use it, and refuses the definition. A person then compares both forms, and writes the hash of today into the replacement. An added constant is one that only the replacements need.

| Definition | State | Hash of today | Reason | Place |
|---|---|---|---|---|
| `ProjecturedKernel.CellModule._CELL_WRITER_CHECK_ENABLED` | used | `467c85e1d22899e3` | A program of Giulia has no preferences, so the check of the writer has its default, which is on. | `EditorReplacements.gl:3` |
| `ProjecturedKernel.CellModule._COMPUTING_STACK` | added | - | Giulia has no store of a task. So a scoped value has the list of the cells that compute now, together with the task that computes them. | `EditorReplacements.gl:7` |
| `ProjecturedKernel.CellModule._get_computing_stack()` | used | `c6d13d0b8f7a9768` | A new task gets the scoped values of its maker, and in Julia it starts with an empty list. So the list of another task counts as an empty one. | `EditorReplacements.gl:11` |
| `ProjecturedKernel.CellModule.run_without_cell_tracking(f)` | used | `15920881109f278d` | The scoped value gets an empty list while `f` runs, as the store of the task does in Julia. | `EditorReplacements.gl:21` |
| `ProjecturedKernel.CellModule._bring_up_to_date!(c::ReactiveCell, in_check::Bool = false)` | used | `22b4c99f6661de86` | A scoped value changes only inside a `with`, so the first cell that computes in a task opens the scope. Each cell that computes inside it uses the same list. | `EditorReplacements.gl:30` |
| `ProjecturedKernel.CellModule.find_cell_fault_scope()` | used | `3a93503f0a5a1a83` | It takes the list of the cells from the scoped value, and makes no entry in a store. | `EditorReplacements.gl:49` |
| `ProjecturedKernel.CellModule._run_computation(f)` | used | `1e2dbf25e72fc4e3` | Each call in Giulia takes the newest method, so a computation needs no second run in a newer world. | `EditorReplacements.gl:63` |
| `ProjecturedKernel.CellModule.(scoped::_FaultScopedComputation)()` | used | `b6b91026a77d7ffd` | Each call in Giulia takes the newest method, so a `MethodError` is always a fault. The Julia code first asks whether its world is older than the newest method. | `EditorReplacements.gl:69` |

## The plans of Giulia

The last two columns give the share of the written methods that are accepted when Giulia has this plan and each one above it. The last column does not count the missing functions, types, values and macros of Julia.

The plan *operations* is `an-operation-is-a-call-of-a-function.md`. Four rows are no plans. *The converter*: Giulia has a form for it, and the converter does not write it yet. *Another form*: the program gets another form at these places, or a replacement. *A rule of Giulia*: the plans say that the language refuses it, so the program or the rule must change. *No plan*: no plan names it.

| Plan | Methods that need it | Methods that need only it | Accepted after it | Without the library |
|---|---:|---:|---:|---:|
| today |  |  | 50.7 % | 78.2 % |
| A | 88 | 71 | 82.2 % | 82.2 % |
| B | 10 | 7 | 86.2 % | 86.2 % |
| C | 1 | 0 | 86.7 % | 86.7 % |
| D | 14 | 9 | 92.0 % | 92.0 % |
| operations | 4 | 1 | 92.9 % | 92.9 % |
| macros | 2 | 0 | 92.9 % | 92.9 % |
| E | 10 | 5 | 97.3 % | 97.3 % |
| the converter | 0 | 0 | 97.3 % | 97.3 % |
| another form | 2 | 0 | 97.3 % | 97.3 % |
| a rule of Giulia | 4 | 0 | 98.7 % | 98.7 % |
| no plan | 3 | 0 | 100.0 % | 100.0 % |

## The reasons

The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.

| Reason | Plan | Methods that need it | Methods that need only it | Places |
|---|---|---:|---:|---:|
| a function of the library of Julia | A, step 5 | 57 | 25 | 127 |
| a type of the library of Julia | A, step 5 | 32 | 13 | 45 |
| a method of a function of the library of Julia | A, step 5 | 16 | 4 | 16 |
| a field whose name is a value, or a question about the fields of a type | D | 14 | 9 | 20 |
| a list from a rule | A, step 4 | 10 | 2 | 17 |
| a task, a lock or a timer | E | 10 | 5 | 11 |
| a macro of the library of Julia | A, step 5 | 7 | 1 | 9 |
| an argument or a field with the type `Type{T}` | B, step 4 | 7 | 4 | 7 |
| a range as a value | A, step 4 | 6 | 0 | 9 |
| a function of the library of Giulia with values that it does not take | A, step 5 | 5 | 5 | 5 |
| a question about a type, such as its name or the type above it | operations, step 6 | 4 | 1 | 4 |
| `eval` | no plan | 3 | 0 | 7 |
| a module as a value | a rule of Giulia | 3 | 0 | 4 |
| a value with an open type in a call or a test that needs a type with parameters | B, step 4 | 3 | 3 | 3 |
| code as a value | macros | 2 | 0 | 4 |
| a question about the methods or the modules of the program | another form | 2 | 0 | 5 |
| a dictionary or a set | C, step 4 | 1 | 0 | 1 |
| a value of the library of Julia | A, step 5 | 1 | 0 | 1 |
| a matrix | A, step 4 | 1 | 0 | 1 |
| a method of a function of the language that takes none | a rule of Giulia | 1 | 0 | 1 |
| an operation of texts, such as `*` | A, step 4 | 1 | 1 | 1 |

## What stays when all plans are done

The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.

| Reason | Why it stays | Methods that need it | Methods that need only it | Examples |
|---|---|---:|---:|---|
| `eval` | no plan | 3 | 0 | `test/kernel/cell/CellTest.jl:55`, `test/kernel/cell/CellFaultScopeTest.jl:47`, `example/kernel/Walkthrough.jl:15` |
| a module as a value | a rule of Giulia | 3 | 2 | `test/kernel/cell/CellTest.jl:55`, `example/kernel/CellExample.jl:75`, `example/kernel/Walkthrough.jl:15` |
| a question about the methods or the modules of the program | another form | 2 | 0 | `test/kernel/cell/CellTest.jl:55`, `test/kernel/cell/CellFaultScopeTest.jl:47` |
| a method of a function of the language that takes none | a rule of Giulia | 1 | 1 | `source/kernel/immutable/ImmutableList.jl:28` |

## Functions of Julia

35 names. The table has the 35 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `eachindex` | 9 | 7 | 10 |
| `peek` | 9 | 3 | 12 |
| `print` | 8 | 0 | 16 |
| `foreach` | 7 | 0 | 9 |
| `show` | 5 | 0 | 5 |
| `sum` | 5 | 0 | 7 |
| `any` | 4 | 3 | 4 |
| `showerror` | 4 | 0 | 5 |
| `sprint` | 4 | 1 | 6 |
| `all` | 3 | 0 | 3 |
| `collect` | 3 | 1 | 3 |
| `repr` | 3 | 2 | 9 |
| `empty!` | 2 | 2 | 2 |
| `identity` | 2 | 0 | 4 |
| `in` | 2 | 0 | 2 |
| `only` | 2 | 0 | 3 |
| `resize!` | 2 | 0 | 2 |
| `Serialization.deserialize` | 1 | 0 | 1 |
| `Serialization.serialize` | 1 | 0 | 1 |
| `Serialization.serialize_type` | 1 | 0 | 1 |
| `String` | 1 | 0 | 1 |
| `_expr` | 1 | 0 | 3 |
| `count` | 1 | 0 | 1 |
| `findfirst` | 1 | 1 | 1 |
| `fullname` | 1 | 0 | 1 |
| `gensym` | 1 | 0 | 1 |
| `getindex` | 1 | 0 | 1 |
| `hasdoc` | 1 | 0 | 1 |
| `isbits` | 1 | 1 | 1 |
| `isbitstype` | 1 | 0 | 1 |
| `parse` | 1 | 0 | 1 |
| `println` | 1 | 0 | 6 |
| `size` | 1 | 0 | 1 |
| `sort!` | 1 | 0 | 1 |
| `vcat` | 1 | 0 | 1 |

## Values that the library of Giulia does not take

2 names. The table has the 2 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `isempty(Vector{ReactiveCell})` | 3 | 3 | 3 |
| `isempty(Vector{Any})` | 2 | 2 | 2 |

## Types of Julia

8 names. The table has the 8 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `Ref` | 16 | 10 | 23 |
| `IO` | 10 | 0 | 10 |
| `AbstractArray` | 3 | 1 | 3 |
| `OutOfMemoryError` | 2 | 1 | 3 |
| `Serialization.AbstractSerializer` | 2 | 0 | 2 |
| `IOContext` | 1 | 0 | 1 |
| `IndexLinear` | 1 | 0 | 1 |
| `Pair` | 1 | 0 | 2 |

## Macros, values and methods of Julia

13 names. The table has the 13 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `show` | 5 | 0 | 5 |
| `@inferred` | 4 | 1 | 5 |
| `peek` | 4 | 4 | 4 |
| `showerror` | 3 | 0 | 3 |
| `@MIME_str` | 1 | 0 | 1 |
| `@__MODULE__` | 1 | 0 | 2 |
| `@assert` | 1 | 0 | 1 |
| `IndexStyle` | 1 | 0 | 1 |
| `Serialization.deserialize` | 1 | 0 | 1 |
| `Serialization.serialize` | 1 | 0 | 1 |
| `convert` | 1 | 0 | 1 |
| `size` | 1 | 0 | 1 |
| `stdout` | 1 | 0 | 1 |

## The parts of the program

| Part | Methods | Accepted | Share | Can run, lower limit | Can run, upper limit | Most frequent reason |
|---|---:|---:|---:|---:|---:|---|
| `example/kernel` | 2 | 0 | 0.0 % | 0 | 0 | a type of the library of Julia (2) |
| `kernel/cell` | 101 | 61 | 60.4 % | 13 | 23 | a function of the library of Julia (25) |
| `kernel/fault` | 4 | 3 | 75.0 % | 3 | 3 | a type of the library of Julia (1) |
| `kernel/immutable` | 7 | 2 | 28.6 % | 0 | 0 | a type of the library of Julia (3) |
| `kernel/struct` | 6 | 0 | 0.0 % | 0 | 0 | an argument or a field with the type `Type{T}` (4) |
| `platform/serialization` | 2 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (2) |
| `test/kernel/cell` | 103 | 48 | 46.6 % | 2 | 3 | a function of the library of Julia (27) |

## The table against Giulia

The converter gives to Giulia each definition that the table accepts, and also the refused methods.

| Definitions | Sent | Accepted by Giulia | Blocked by an error of another definition | Refused by Giulia | Refused because another definition is not there |
|---|---:|---:|---:|---:|---:|
| accepted by the table | 164 | 67 | 36 | 10 | 51 |
| refused by the table | 100 | 0 | 0 | 59 | 41 |

Differences without a cause: 0.

## What the converter could not read

Forms of the sources: 0. Errors of Giulia without a definition: 0.
