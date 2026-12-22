# What Giulia accepts of the part `cells` of the projectured editor

Made by `tool/converter` from the commit `51c97d7f6` of the program and the commit `dad8fde` of Giulia.

- **Accepted**: neither the table of the converter nor the checker of Giulia has a reason against the definition.
- **Can run**: the definition is accepted, and so is all that it needs. The converter does not find which method a call selects, so this number has a lower and an upper limit.

The part has its tests and each definition that they reach by the names in the code. All numbers are about these definitions.

## The definitions

| Definitions | All | Accepted | Share | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|---:|
| methods that a person wrote | 231 | 32 | 13.9 % | 6 | 6 |
| methods that a macro of the program made | 2 | 0 | 0.0 % | 0 | 0 |
| structs | 24 | 7 | 29.2 % | 3 | 3 |
| abstract types | 2 | 1 | 50.0 % | 1 | 1 |
| constants | 10 | 6 | 60.0 % | 6 | 6 |
| functions without a method | 11 | 11 | 100.0 % | 11 | 11 |
| other code at the top level | 0 | 0 | - | 0 | 0 |

## The tests

A test set that uses no variable of the function around it is a test of its own in Giulia. So one function of Julia gives several tests.

| Function of Julia | Tests | Accepted | Checks | Checks in the accepted tests | In tests that can run, lower limit | Upper limit |
|---|---:|---:|---:|---:|---:|---:|
| `test_cell` | 49 | 0 | 331 | 0 | 0 | 0 |
| `test_cell_example` | 1 | 0 | 2 | 0 | 0 | 0 |
| `test_cell_fault_scope` | 20 | 0 | 55 | 0 | 0 | 0 |
| `test_cell_writer_check` | 10 | 1 | 20 | 1 | 1 | 1 |
| `test_untracked_cell` | 10 | 0 | 48 | 0 | 0 | 0 |
| all | 90 | 1 | 456 | 1 | 1 | 1 |

## The program in the store

- Definitions in the branch `editor`: 55.
- Types that Giulia does not accept yet, with an abstract type in their place: 8. So Giulia can check the methods that name them. No value has such a type.
- Accepted definitions that stay out: 2. A later definition has the same name and types, a method has the name of a type that Giulia does not accept, or the code asks a value for a type that is not there.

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
| today |  |  | 13.9 % | 20.3 % |
| A | 124 | 20 | 22.5 % | 22.5 % |
| B | 144 | 19 | 36.8 % | 36.8 % |
| C | 11 | 2 | 40.7 % | 40.7 % |
| D | 18 | 1 | 43.3 % | 43.3 % |
| operations | 112 | 10 | 82.7 % | 82.7 % |
| macros | 2 | 0 | 82.7 % | 82.7 % |
| E | 24 | 3 | 92.6 % | 92.6 % |
| the converter | 9 | 0 | 96.5 % | 96.5 % |
| another form | 4 | 0 | 97.0 % | 97.0 % |
| a rule of Giulia | 3 | 0 | 97.8 % | 97.8 % |
| no plan | 5 | 1 | 100.0 % | 100.0 % |

## The reasons

The checker of Giulia gives its first error only, and only for a definition that the table accepts. So the rows that need the types of the values are lower limits.

| Reason | Plan | Methods that need it | Methods that need only it | Places |
|---|---|---:|---:|---:|
| a type parameter | B, step 4 | 113 | 13 | 361 |
| `object[]` | operations, step 2 | 98 | 3 | 577 |
| a closure or a local function | B, step 3 | 94 | 0 | 272 |
| a function of the library of Julia | A, step 5 | 79 | 5 | 176 |
| a type of the library of Julia | A, step 5 | 42 | 2 | 61 |
| a task, a lock or a timer | E | 24 | 3 | 57 |
| a function as a value | B, step 3 | 21 | 2 | 29 |
| a method of a function of the library of Julia | A, step 5 | 16 | 1 | 16 |
| an assignment to several names | A, step 2 | 15 | 0 | 19 |
| a field whose name is a value, or a question about the fields of a type | D | 14 | 1 | 21 |
| a method of an operator, of an index or of another function of the language | operations, step 2 | 14 | 6 | 14 |
| a tuple | A, step 2 | 14 | 1 | 27 |
| the type of a value or of a variable, `value::Type` | B, step 3 | 13 | 0 | 13 |
| the call of a value | B, step 3 | 11 | 0 | 18 |
| a list from a rule | A, step 4 | 10 | 0 | 17 |
| a weak reference | C, step 4 | 8 | 2 | 8 |
| a macro of the library of Julia | A, step 5 | 7 | 0 | 9 |
| a text with values inside | A, step 4 | 6 | 1 | 9 |
| a range as a value | A, step 4 | 6 | 0 | 9 |
| a field of a value with an open type | D | 5 | 0 | 5 |
| a `try` that gives a variable its value | the converter | 5 | 0 | 7 |
| a question about the methods or the modules of the program | another form | 4 | 0 | 7 |
| a question about a type, such as its name or the type above it | operations, step 6 | 4 | 0 | 4 |
| `end` in an index | A, step 4 | 3 | 0 | 4 |
| `eval` | no plan | 3 | 0 | 7 |
| a module as a value | a rule of Giulia | 3 | 0 | 4 |
| a block, a `let` or a `try` inside a value | the converter | 2 | 0 | 2 |
| code as a value | macros | 2 | 0 | 4 |
| a method of a value, `(object::Type)(...)` | no plan | 2 | 1 | 2 |
| a scoped value | C, step 4 | 2 | 0 | 2 |
| a chained comparison with a call in the middle | the converter | 1 | 0 | 1 |
| an `if` inside a value | the converter | 1 | 0 | 1 |
| a dictionary or a set | C, step 4 | 1 | 0 | 1 |
| a `let` block | the converter | 1 | 0 | 14 |
| a value of the library of Julia | A, step 5 | 1 | 0 | 1 |
| an index with several parts, or a matrix | A, step 4 | 1 | 0 | 1 |
| a list with a written type, `Type[a, b]` | A, step 4 | 1 | 0 | 1 |

## What stays when all plans are done

The numbers count only the reasons of this table, as if Giulia had all its plans and the converter wrote each form. Each row names up to three methods, and first those with the fewest reasons.

| Reason | Why it stays | Methods that need it | Methods that need only it | Examples |
|---|---|---:|---:|---|
| a question about the methods or the modules of the program | another form | 4 | 1 | `source/kernel/cell/ReactiveCell.jl:425`, `source/kernel/cell/CellFaultScope.jl:95`, `test/kernel/cell/CellTest.jl:55` |
| `eval` | no plan | 3 | 0 | `test/kernel/cell/CellTest.jl:55`, `test/kernel/cell/CellFaultScopeTest.jl:47`, `example/kernel/Walkthrough.jl:15` |
| a module as a value | a rule of Giulia | 3 | 2 | `test/kernel/cell/CellTest.jl:55`, `example/kernel/CellExample.jl:75`, `example/kernel/Walkthrough.jl:15` |
| a method of a value, `(object::Type)(...)` | no plan | 2 | 1 | `source/kernel/cell/UntrackedCell.jl:45`, `source/kernel/cell/CellFaultScope.jl:95` |

## Functions of Julia

50 names. The table has the 50 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `isempty` | 18 | 2 | 21 |
| `print` | 10 | 0 | 18 |
| `eachindex` | 9 | 1 | 10 |
| `peek` | 9 | 0 | 12 |
| `foreach` | 7 | 0 | 9 |
| `getindex` | 5 | 0 | 7 |
| `show` | 5 | 0 | 5 |
| `sum` | 5 | 0 | 7 |
| `any` | 4 | 0 | 4 |
| `showerror` | 4 | 0 | 5 |
| `sprint` | 4 | 0 | 6 |
| `all` | 3 | 0 | 3 |
| `collect` | 3 | 1 | 3 |
| `repr` | 3 | 0 | 9 |
| `string` | 3 | 0 | 4 |
| `empty!` | 2 | 0 | 2 |
| `identity` | 2 | 0 | 4 |
| `in` | 2 | 0 | 2 |
| `only` | 2 | 0 | 3 |
| `parse` | 2 | 0 | 2 |
| `resize!` | 2 | 0 | 2 |
| `tls_world_age` | 2 | 0 | 2 |
| `Serialization.serialize` | 1 | 0 | 1 |
| `Serialization.serialize_type` | 1 | 0 | 1 |
| `String` | 1 | 0 | 1 |
| `_expr` | 1 | 0 | 3 |
| `catch_backtrace` | 1 | 0 | 1 |
| `convert` | 1 | 0 | 1 |
| `count` | 1 | 0 | 1 |
| `findfirst` | 1 | 0 | 1 |
| `fullname` | 1 | 0 | 1 |
| `gensym` | 1 | 0 | 1 |
| `get` | 1 | 0 | 1 |
| `get!` | 1 | 0 | 1 |
| `hasdoc` | 1 | 0 | 1 |
| `isbits` | 1 | 1 | 1 |
| `isbitstype` | 1 | 0 | 1 |
| `isodd` | 1 | 0 | 1 |
| `join` | 1 | 0 | 1 |
| `max` | 1 | 0 | 1 |
| `min` | 1 | 0 | 1 |
| `occursin` | 1 | 0 | 1 |
| `popfirst!` | 1 | 0 | 1 |
| `println` | 1 | 0 | 6 |
| `size` | 1 | 0 | 1 |
| `sort!` | 1 | 0 | 1 |
| `startswith` | 1 | 0 | 1 |
| `time_ns` | 1 | 0 | 2 |
| `uppercase` | 1 | 0 | 1 |
| `vcat` | 1 | 0 | 1 |

## Types of Julia

10 names. The table has the 10 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `Ref` | 16 | 0 | 23 |
| `IO` | 12 | 0 | 12 |
| `Real` | 7 | 0 | 11 |
| `Pair` | 3 | 0 | 4 |
| `AbstractArray` | 2 | 0 | 2 |
| `InterruptException` | 2 | 1 | 3 |
| `OutOfMemoryError` | 2 | 1 | 3 |
| `IOContext` | 1 | 0 | 1 |
| `Serialization.AbstractSerializer` | 1 | 0 | 1 |
| `TaskFailedException` | 1 | 0 | 1 |

## Macros, values and methods of Julia

13 names. The table has the 13 that most methods need.

| Name | Methods that need it | Methods that need only it | Places |
|---|---:|---:|---:|
| `show` | 7 | 0 | 7 |
| `convert` | 5 | 0 | 5 |
| `getindex` | 5 | 3 | 5 |
| `@inferred` | 4 | 0 | 5 |
| `peek` | 4 | 1 | 4 |
| `setindex!` | 4 | 3 | 4 |
| `showerror` | 3 | 0 | 3 |
| `@MIME_str` | 1 | 0 | 1 |
| `@__MODULE__` | 1 | 0 | 2 |
| `@assert` | 1 | 0 | 1 |
| `Serialization.serialize` | 1 | 0 | 1 |
| `size` | 1 | 0 | 1 |
| `stdout` | 1 | 0 | 1 |

## The parts of the program

| Part | Methods | Accepted | Share | Can run, lower limit | Can run, upper limit | Most frequent reason |
|---|---:|---:|---:|---:|---:|---|
| `example/kernel` | 2 | 0 | 0.0 % | 0 | 0 | a type of the library of Julia (2) |
| `kernel/cell` | 101 | 27 | 26.7 % | 2 | 2 | a function of the library of Julia (35) |
| `kernel/fault` | 4 | 2 | 50.0 % | 2 | 2 | a type of the library of Julia (2) |
| `kernel/immutable` | 5 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (2) |
| `kernel/struct` | 6 | 0 | 0.0 % | 0 | 0 | a type parameter (4) |
| `platform/serialization` | 1 | 0 | 0.0 % | 0 | 0 | a function of the library of Julia (1) |
| `platform/style` | 9 | 0 | 0.0 % | 0 | 0 | a type of the library of Julia (9) |
| `test/kernel/cell` | 103 | 3 | 2.9 % | 2 | 2 | `object[]` (87) |

## The table against Giulia

The converter gives to Giulia each definition that the table accepts, and also the refused methods.

| Definitions | Sent | Accepted by Giulia | Blocked by an error of another definition | Refused by Giulia | Refused because another definition is not there |
|---|---:|---:|---:|---:|---:|
| accepted by the table | 55 | 41 | 1 | 0 | 13 |
| refused by the table | 173 | 0 | 1 | 150 | 22 |

Differences without a cause: 0.

## What the converter could not read

Forms of the sources: 0. Errors of Giulia without a definition: 0.
