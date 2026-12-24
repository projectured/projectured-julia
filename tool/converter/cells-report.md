# What Giulia accepts of the part `cells` of the projectured editor

Made by `tool/converter` from the commit `f9d0c0a96` of the program and the commit `cfcf3a96` of Giulia.

- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.
- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.

The part has its tests and each definition that they reach by the names in the code. All numbers are about these definitions.

## The definitions

| Definitions | All | Accepted | Share | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|---:|
| methods that a person wrote | 225 | 111 | 49.3 % | 17 | 27 |
| methods that a macro of the program made | 8 | 6 | 75.0 % | 6 | 6 |
| structs | 18 | 13 | 72.2 % | 9 | 9 |
| abstract types | 1 | 1 | 100.0 % | 1 | 1 |
| constants | 10 | 8 | 80.0 % | 7 | 7 |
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

- Definitions in the branch `editor`: 146.
- Types that Giulia does not accept yet, with an abstract type in their place: 5. So Giulia can check the methods that name them. No value has such a type.
- Accepted definitions that stay out: 4. A later definition has the same name and types, a method has the name of a type that Giulia does not accept, or the code asks a value for a type that is not there.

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
| today |  |  | 49.3 % | 75.6 % |
| A | 91 | 67 | 79.1 % | 79.1 % |
| B | 9 | 6 | 82.7 % | 82.7 % |
| C | 1 | 0 | 83.1 % | 83.1 % |
| D | 14 | 9 | 88.4 % | 88.4 % |
| operations | 4 | 1 | 89.3 % | 89.3 % |
| macros | 2 | 0 | 89.3 % | 89.3 % |
| E | 16 | 6 | 96.4 % | 96.4 % |
| the converter | 0 | 0 | 96.4 % | 96.4 % |
| another form | 4 | 0 | 97.3 % | 97.3 % |
| a rule of Giulia | 4 | 0 | 98.7 % | 98.7 % |
| no plan | 3 | 0 | 100.0 % | 100.0 % |

## The reasons

The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.

| Reason | Plan | Methods that need it | Methods that need only it | Places |
|---|---|---:|---:|---:|
| a function of the library of Julia | A, step 5 | 62 | 25 | 133 |
| a type of the library of Julia | A, step 5 | 32 | 13 | 45 |
| a method of a function of the library of Julia | A, step 5 | 16 | 4 | 16 |
| a task, a lock or a timer | E | 16 | 6 | 19 |
| a field whose name is a value, or a question about the fields of a type | D | 14 | 9 | 20 |
| a list from a rule | A, step 4 | 10 | 1 | 17 |
| a macro of the library of Julia | A, step 5 | 7 | 1 | 9 |
| an argument or a field with the type `Type{T}` | B, step 4 | 7 | 4 | 7 |
| a range as a value | A, step 4 | 6 | 0 | 9 |
| a question about the methods or the modules of the program | another form | 4 | 0 | 7 |
| a question about a type, such as its name or the type above it | operations, step 6 | 4 | 1 | 4 |
| `eval` | no plan | 3 | 0 | 7 |
| a module as a value | a rule of Giulia | 3 | 0 | 4 |
| code as a value | macros | 2 | 0 | 4 |
| a function of the library of Giulia with values that it does not take | A, step 5 | 2 | 2 | 2 |
| a value with an open type in a call or a test that needs a type with parameters | B, step 4 | 2 | 2 | 2 |
| an operation of texts, such as `*` | A, step 4 | 2 | 2 | 2 |
| a dictionary or a set | C, step 4 | 1 | 0 | 1 |
| a value of the library of Julia | A, step 5 | 1 | 0 | 1 |
| a matrix | A, step 4 | 1 | 0 | 1 |
| a method of a function of the language that takes none | a rule of Giulia | 1 | 0 | 1 |

## What stays when all plans are done

The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.

| Reason | Why it stays | Methods that need it | Methods that need only it | Examples |
|---|---|---:|---:|---|
| a question about the methods or the modules of the program | another form | 4 | 2 | `source/kernel/cell/ReactiveCell.jl:425`, `source/kernel/cell/CellFaultScope.jl:95`, `test/kernel/cell/CellTest.jl:55` |
| `eval` | no plan | 3 | 0 | `test/kernel/cell/CellTest.jl:55`, `test/kernel/cell/CellFaultScopeTest.jl:47`, `example/kernel/Walkthrough.jl:15` |
| a module as a value | a rule of Giulia | 3 | 2 | `test/kernel/cell/CellTest.jl:55`, `example/kernel/CellExample.jl:75`, `example/kernel/Walkthrough.jl:15` |
| a method of a function of the language that takes none | a rule of Giulia | 1 | 1 | `source/kernel/immutable/ImmutableList.jl:28` |

## Functions of Julia

40 names. The table has the 40 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `eachindex` | 9 | 7 | 10 |
| `peek` | 9 | 3 | 12 |
| `print` | 8 | 0 | 16 |
| `foreach` | 7 | 0 | 9 |
| `show` | 5 | 0 | 5 |
| `sum` | 5 | 0 | 7 |
| `any` | 4 | 2 | 4 |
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
| `tls_world_age` | 2 | 0 | 2 |
| `Serialization.deserialize` | 1 | 0 | 1 |
| `Serialization.serialize` | 1 | 0 | 1 |
| `Serialization.serialize_type` | 1 | 0 | 1 |
| `String` | 1 | 0 | 1 |
| `_expr` | 1 | 0 | 3 |
| `catch_backtrace` | 1 | 0 | 1 |
| `convert` | 1 | 1 | 1 |
| `count` | 1 | 0 | 1 |
| `findfirst` | 1 | 1 | 1 |
| `fullname` | 1 | 0 | 1 |
| `gensym` | 1 | 0 | 1 |
| `get` | 1 | 0 | 1 |
| `get!` | 1 | 0 | 1 |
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

1 names. The table has the 1 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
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
| `kernel/cell` | 101 | 58 | 57.4 % | 12 | 21 | a function of the library of Julia (30) |
| `kernel/fault` | 4 | 3 | 75.0 % | 3 | 3 | a type of the library of Julia (1) |
| `kernel/immutable` | 7 | 2 | 28.6 % | 0 | 0 | a type of the library of Julia (3) |
| `kernel/struct` | 6 | 0 | 0.0 % | 0 | 0 | an argument or a field with the type `Type{T}` (4) |
| `platform/serialization` | 2 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (2) |
| `test/kernel/cell` | 103 | 48 | 46.6 % | 2 | 3 | a function of the library of Julia (27) |

## The table against Giulia

The converter gives to Giulia each definition that the table accepts, and also the refused methods.

| Definitions | Sent | Accepted by Giulia | Blocked by an error of another definition | Refused by Giulia | Refused because another definition is not there |
|---|---:|---:|---:|---:|---:|
| accepted by the table | 152 | 60 | 26 | 6 | 60 |
| refused by the table | 106 | 0 | 1 | 57 | 48 |

Differences without a cause: 0.

## What the converter could not read

Forms of the sources: 0. Errors of Giulia without a definition: 0.
