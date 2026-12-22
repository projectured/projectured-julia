# Convert a Julia program to Giulia

> **Kind:** procedure · **For:** developer · **Status:** current

`tool/converter` reads the sources of a Julia program and writes each definition in
the language of Giulia. Giulia is a language and a store for programs that agents
write, in the repository `projectured/giulia`. The tool has two commands:

- `write-report.jl` writes a report: what Giulia accepts, what it refuses, and all
  reasons for each refusal.
- `write-program.jl` also puts each accepted definition into a branch of a store.

Both change no source file. Nobody edits a converted program, because the next run
takes its place.

## Write the report

1. Build Giulia, as the `README.md` of its repository says. The build puts the file
   `giulia` into the root folder of the checkout.
2. Run the tool. It needs about 80 seconds and 3 GB of memory.

   ```bash
   julia --project=environment/all tool/converter/write-report.jl \
     tool/converter/rule/EditorRules.jl ../giulia/giulia report.md
   ```

The tool starts a server of Giulia with a new store in a temporary folder. It stops the
server and removes the folder at the end.

[editor-report.md](../../tool/converter/editor-report.md) is the last report about this
repository, and [cells-report.md](../../tool/converter/cells-report.md) is the one about
the cells and their tests. The first lines name the commit of both repositories.

## Put the program into a store

```bash
julia --project=environment/all tool/converter/write-program.jl \
  tool/converter/rule/EditorRules.jl ../giulia/giulia /var/tmp/editor-store report.md cells
```

The arguments are the rules, the file `giulia`, the folder of the store, the report and a
part of the program. Without a part, the store gets the whole program without its tests.
The store can be a new folder. If a server runs for the store, it gets the program. If
not, the tool starts one and stops it at the end.

The rules name the branch, which is `editor` for this repository. Do not work in this
branch: each run deletes it and makes it again. The old branch goes away only when the
new program is in the store.

To run the tests of the program, start the server and ask it:

```bash
../giulia/giulia start /var/tmp/editor-store     # in a terminal of its own
/var/tmp/editor-store/giulia test editor
```

**The same sources give the same program.** The number of a definition in the store
comes from the name of its Julia definition. So a definition keeps its number in each run
and in each store, and the store keeps the results of all code that did not change.

**An abstract type stands for each type that Giulia does not accept yet.** These types are in the group
`stand-ins.gl`. No value has such a type, so a method with such an argument is in the
program, and nothing can call it.

### Take a part of the program

A part has the tests that choose it. The rules name the parts, and
[EditorRules.jl](../../tool/converter/rule/EditorRules.jl) has the part `cells`. The
converter takes the tests and each definition that they reach by the names in the code. A method of
a reached function stays out when one of its arguments has a type whose values no code of
the part can make.

A test function of Julia becomes one test of Giulia or more:

- `@test check` becomes an `if` with an error, and `@test_throws` becomes a `try`.
- A test set with a plain title becomes a test of its own when it uses no variable of the
  function around it. So one missing feature stops one test set, and not the whole function.
- Each other test set stays in its function.

### Replace a definition

Some definitions need another form in Giulia, for example a definition that reads the
preferences of Julia. Put this form into the file with the replacements,
[EditorReplacements.gl](../../tool/converter/rule/EditorReplacements.gl):

```
# replaces SampleProgram.get_label_size(label::Label) hash 6f603876adc2e159
# Giulia has no `sizeof`.
function get_label_size(label::Label)
    return ncodeunits(label.text)
end
```

1. Write the name of the Julia definition with its modules. A method also needs its arguments, as
   the source has them.
2. Write `?` as the hash, and write the reason on the next line.
3. Run the tool. The report shows the hash of today, and it says that the replacement is old.
4. Write this hash in the place of `?`.

The hash is that of the Julia definition without its comments. When the definition
changes, its replacement is old: the converter does not use it, refuses the definition,
and the report shows it. Compare both forms, correct the replacement, and write the new hash.

## Read the report

| Word | What it says |
|---|---|
| accepted | neither the table of the converter nor the checker of Giulia has a reason against the definition |
| can run | the definition is accepted, and so is each definition that it needs |
| methods that need it | the methods that wait for this feature |
| methods that need only it | the methods that Giulia accepts at once when it gets this feature |
| places | how many times the sources use the feature |

A method that names a missing definition is accepted, and it can not run. Giulia can find
another reason in it when the definition is there. So the number of the accepted methods is an
upper limit.

A reason with few places is a cause to change the program. A reason with many places is
a cause to change Giulia.

The number of the methods that can run has a lower and an upper limit. The converter
counts the values of a call, and it does not find which method the call selects.

A few reasons have no plan of Giulia. Their column says one of four things: the converter
does not write the form yet, the program needs another form, a rule of Giulia refuses the form, or
no plan names it. The plan *operations* is `an-operation-is-a-call-of-a-function.md` in the
repository of Giulia.

The part "The tests" is only in the report of a part. It counts the tests and their
checks for each test function of Julia.

The part "The table against Giulia" gives both sides the same definitions. A difference
without a cause says that a row of the table is old or missing. The table is in
[LanguageTable.jl](../../tool/converter/source/LanguageTable.jl).

## Use it for another program

The folder `source/` is the general program, and it names no program that it reads. The
rules of a program are one file whose last value is a `ProgramRules`:

```julia
import MyPackage, MyTests

const ROOT = "/path/of/my/program"

ProgramRules("my program", ROOT, Module[MyPackage], [joinpath(ROOT, "src", "MyPackage.jl")],
    path -> dirname(path);
    branch = "my-program",
    parts = Dict("parser" => ProgramPart([:test_parser], Module[MyTests], [joinpath(ROOT, "test", "MyTests.jl")])),
    replacements = [joinpath(ROOT, "MyReplacements.gl")])
```

The fifth value gives the row of the report for a file, in the table with the parts of the
program. The branch, the parts and the replacements are optional.
[SampleRules.jl](../../tool/converter/test/sample/SampleRules.jl) is a small example.

Run the tool with a project that has the packages of the program, because it asks Julia
what each name means and what each macro makes.

## Test the converter

```bash
julia --startup-file=no tool/converter/test/run-tests.jl ../giulia/giulia
```

The tests use the small program in `tool/converter/test/sample`. With the last argument
they need about 40 seconds, and they also put the program into two stores and run its tests in Giulia.
Without it, they start no server of Giulia.
