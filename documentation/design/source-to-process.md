# From source to process

> **Kind:** design · **For:** developer · **Status:** current; in design, built in part · **Stands on:** [compile-ahead.md](compile-ahead.md), [the long-term design](../../plan/pending/an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md)

This document shows in one picture how the source files of a worktree become the processes that run them. It names each part of the system, the operations between the parts, and the state of each part today. The decisions and the steps are in the plans that the last section names.

![The whole system in one picture](source-to-process.svg)

The source files in git are the truth. Two things come from them. The linked document shows the program to a person and to an assistant. The compiled code runs in the processes of the machine, and the processes share one store. One declaration is the unit on both sides: one method, one type or one constant.

## The regions of the picture

- **Git.** A worktree holds the files of one commit. A person or an assistant edits the files there.
- **For a person and an assistant.** The linked document holds the packages, their declarations, and bound code, in which each use holds its definition. The reader and the bind make it from the files. The printer writes a changed declaration back into its file.
- **For the machine.** Each arrow is a question. The answer of each question is stored with what it read, and it stays valid while each thing that it read has the same hash. So an edit computes again only what it reaches.
- **On the disk.** The given base is Julia, its standard libraries and each outside package; it does not follow an edit. The store holds each value by the hash of its content.
- **Processes.** A loaded program holds the program of one worktree. A test is a copy of it by `fork`. The application starts from a bundle. A process holds one program for its whole life, so a change gives a new process and not a changed process.

## The rule for the sources

The top level of a source file only declares: a method, a type, a constant, a macro, or a call of a macro that declares. The program has no global state: the editor holds the state of a session. A declaration changes one known thing, so the compile of an edit stays small. A statement that runs at the load can change each object of the program.

The rule is a plan, and its steps are not started. Today 578 of the 26,557 top-level forms of this repository break it.

## The parts and their state

| Part | What it is | State |
| --- | --- | --- |
| source files | plain `.jl` files in a worktree of git | works |
| the rule and its guard | the top level only declares, and a static guard checks it | planned |
| linked document | a document of the editor: packages, declarations, bound code | no plan |
| tree, forms, definitions, program | the values that the system computes from a worktree, a declaration at a time | decided, not built |
| typed code, machine code | the compile of a method by the compiler of Julia and LLVM | works |
| bundle | an image or an executable, linked ahead | works |
| given base | Julia and the outside packages, which stock Julia loads | decided, not built |
| the store | values by the hash of their content, one for each machine | built in part: today a build keeps one store for each folder of an application |
| system process | one for each machine, the only writer of the store | decided, not built: today each build is a process of its own |
| loaded program | a process that holds the program of one worktree and applies each edit | works for a build |
| test, probe | a copy of a loaded program by `fork` | decided, and a measure on the kernel and the platform holds: today the tests run in worker processes |
| application | starts from a bundle of `main` | works |
| a process that follows an edit while it runs | only at a request of the user | no plan |

## Where each part is decided

- The rule for the sources and its six steps: [the-top-level-of-the-sources-only-declares.md](../../plan/pending/the-top-level-of-the-sources-only-declares.md).
- The twelve decisions of the system, its proofs, and the linked document: sections 12 and 13 of [an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md](../../plan/pending/an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md).
- Bound code, in which each name is stored once: [bound-julia-code-stores-each-name-once.md](../../plan/pending/bound-julia-code-stores-each-name-once.md).
- The compile ahead of the packages and of their binaries: [compile-ahead.md](compile-ahead.md).
