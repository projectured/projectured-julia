# See what Giulia accepts of a Julia program

> **Kind:** procedure · **For:** developer · **Status:** current

`tool/converter` reads the sources of a Julia program and writes each definition in
the language of Giulia. Giulia is a language and a store for programs that agents
write, in the repository `projectured/giulia`. The tool then writes a report: what
Giulia accepts, what it refuses, and all reasons for each refusal. It changes no
source file.

## Write the report

1. Build Giulia, as the `README.md` of its repository says. The build puts the file
   `giulia` into the root folder of the checkout.
2. Run the tool. It needs about 45 seconds and 3 GB of memory.

   ```bash
   julia --project=environment/all tool/converter/write-report.jl \
     tool/converter/rule/EditorRules.jl ../giulia/giulia report.md
   ```

The tool starts a server of Giulia with a new store in a temporary folder. It stops the
server and removes the folder at the end.

[editor-report.md](../../tool/converter/editor-report.md) is the last report about this
repository. Its first lines name the commit of both repositories.

## Read the report

| Word | What it says |
|---|---|
| accepted | neither the table of the converter nor the checker of Giulia has a reason against the definition |
| can run | the definition is accepted, and so is each definition that it needs |
| methods that need it | the methods that wait for this feature |
| methods that need only it | the methods that Giulia accepts at once when it gets this feature |
| places | how many times the sources use the feature |

A reason with few places is a cause to change the program. A reason with many places is
a cause to change Giulia.

The number of the methods that can run has a lower and an upper limit. The converter
counts the values of a call, and it does not find which method the call selects.

The part "The table against Giulia" gives both sides the same definitions. A difference
without a cause says that a row of the table is old or missing. The table is in
[LanguageTable.jl](../../tool/converter/source/LanguageTable.jl).

## Use it for another program

The folder `source/` is the general program, and it names no program that it reads. The
rules of a program are one file whose last value is a `ProgramRules`:

```julia
import MyPackage

const ROOT = "/path/of/my/program"

ProgramRules("my program", ROOT, Module[MyPackage], [joinpath(ROOT, "src", "MyPackage.jl")],
    path -> dirname(path))
```

The last value gives the part of the report for a file. Run the tool with a project that
has the packages of the program, because it asks Julia what each name means and what
each macro makes.

## Test the converter

```bash
julia --startup-file=no tool/converter/test/run-tests.jl ../giulia/giulia
```

The tests use the small program in `tool/converter/test/sample`. Without the last
argument, they start no server of Giulia.
