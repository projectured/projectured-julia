# REPL

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [package-rules.md](../../../rule/package-rules.md)

`ProjecturedREPL` is the leaf that a person loads to work: one `using` gives the editor, the examples, the SDL backend and the tests. This document says what it holds and how it gets its compiled code.

## How it works

`ProjecturedREPL` depends on `ProjecturedAll`, `ProjecturedExample`, `ProjecturedSDL` and `ProjecturedTest`. It exports one function, `use_every_module!(target::Module = Main)`. It runs a `using` line in `target` for each loaded package whose name starts with `Projectured` and for each of its direct submodules, so the session has every exported name of every module, for example `run_example`, `test_all`, `test_json()` and `json_example`. `test_export_collisions()` checks that no two modules export one name with two different bindings, which would make the name ambiguous after `use_every_module!()`. `Revise` is not a dependency: it must load before the packages that it tracks, so the session line loads it first.

The leaf has no workload of its own. The session gets its compiled code from the images of the packages below it: each package compiles ahead of time with its `@compile_ahead`, as its preference `precompile_calls` says. [compile-ahead.md](../../../design/compile-ahead.md) holds the design, and [precompile.md](../precompile/precompile.md) says how a package compiles and how a recording is made.

## How it fits

The package is a name, its dependencies and the function `use_every_module!`. Nothing depends on `ProjecturedREPL`. A session starts with:

```julia
julia --project=environment/all
julia> using Revise, ProjecturedREPL; use_every_module!()
```

In a session that does not load `ProjecturedREPL`, a person takes a name from its module: `using ProjecturedKernel.CellModule: Cell`, or `using ProjecturedAll; using ProjecturedAll.CellModule`.

## Design decisions

- **No workload in the leaf.** Each package compiles its own code ahead of time, so a user of a release, who loads no leaf, gets the same compiled code as this session. The leaf gets a workload of its own only if a measurement shows that it needs one.

## Usage

```julia
using Revise, ProjecturedREPL         # what the session alias runs
```

- Test: `test_export_collisions()` in `test/projectured/ExportCollisionTest.jl`.
