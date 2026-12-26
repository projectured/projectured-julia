# The documentation

> **Kind:** reference · **For:** user, developer · **Status:** current · **Stands on:** every document in this folder

This folder holds the documents of the editor, from why it exists to how the
code is laid out. This file is the map. It draws the chain that derives the code
from first principles, lists every document with its place in the chain, and
states the header that every document carries.

The other repositories of this author use the same structure, so a reader who
knows one of them knows this one.

## The folders and the chain

Each folder answers one question that a reader brings. The folders follow the
chain: each row stands on the row above it. A reader who wants to know why a
thing is the way it is walks up; a reader who wants to know what to build walks
down.

```
requirement/   why does anyone want it, and what must it do
  └─ design/   how is it built, why not otherwise, and what is each part
       ├─ rule/        what is a change checked against
       └─ the code     design/system-anatomy.md and package/ say where it lives
```

Beside the chain:

```
guide/         how to do a task: set up, debug, test, add a domain, compile
package/       the guide of each slice
evidence/      the numbers that a measurement gave
presentation/  the slide decks
```

Two more folders of this structure are **not** here, because there is nothing
yet to put in them. `study/` holds experiments that are not decisions;
`history/` holds how the chain came to be. Until then the history is
[plan/done/](../plan/done/), one plan per step.

## Every document

In the order of the chain. The kind is the one in the document's header.

| Document | Kind | What it answers |
| --- | --- | --- |
| [product-vision.md](requirement/product-vision.md) | why | What is the long-term potential, which pain does it address, and how does it relate to other tools? |
| [accepted-requirements.md](requirement/accepted-requirements.md) | what | What must the editor do, as capabilities observable from outside? `PR-…` |
| [candidate-requirements.md](requirement/candidate-requirements.md) | what | Which requirements are proposed but not yet reviewed? `PR-…` |
| [delivery-roadmap.md](requirement/delivery-roadmap.md) | what | What is delivered, what is in progress, and what is next? |
| [architecture-decisions.md](design/architecture-decisions.md) | decision | Why is it built this way, and why not otherwise? |
| [compile-ahead.md](design/compile-ahead.md) | decision | What is compiled ahead of time, where is it saved, and what does each preference choose? In design. |
| [source-to-process.md](design/source-to-process.md) | design | How do the source files of a worktree become the processes that run them, and which part of that works today? In design, built in part. |
| [content-and-view.md](design/content-and-view.md) | design | What are a value, a content document and a view, and which rules must each domain follow? In design, built in part. |
| [architecture-invariants.md](rule/architecture-invariants.md) | rule | What must every change respect, so the system stays tractable as it grows? `PAR-…` |
| [architecture-rules.md](rule/architecture-rules.md) | rule | How is the code divided, and where does a new thing belong? |
| [package-rules.md](rule/package-rules.md) | rule | What is a package for, what may it depend on, and which one do I load? |
| [code-quality-rules.md](rule/code-quality-rules.md) | rule | How does the code read, and what keeps it readable? |
| [naming-rules.md](rule/naming-rules.md) | rule | How is a package, a file, a module, a type or a function named? |
| [writing-rules.md](rule/writing-rules.md) | rule | How is a document written, and what does `test_documentation()` check? |
| [layout-rules.md](rule/layout-rules.md) | rule | How does a widget or a layout get its size? |
| [spacing-rules.md](rule/spacing-rules.md) | rule | How much space goes where in a window, and who gives it? |
| [type-rules.md](rule/type-rules.md) | rule | Which font does each text of a window take, and why? |
| [division-terminology.md](rule/division-terminology.md) | reference | What do package, layer, slice and module mean, exactly? |
| [concepts.md](design/concepts.md) | design | What is projectional editing, and what are the five ideas? No code. **Start here if you are new.** |
| [engineer-tour.md](design/engineer-tour.md) | design | How do the concepts combine into a system, each one with its real code? |
| [system-anatomy.md](design/system-anatomy.md) | design | What is the editor made of? The pipeline, the package graph, the layers, the module inventory. |
| [communication-anatomy.md](design/communication-anatomy.md) | design | Which parts of the editor run at the same time, and by which means do they give data to each other? |
| [domain-anatomy.md](design/domain-anatomy.md) | design | What parts does every domain have, and how do an edit and a registration travel through them? |
| [domain-inventory.md](design/domain-inventory.md) | reference | What are the twenty domains, what depends on what, and where is the document of each? |
| [package/README.md](package/README.md) | reference | The design document of each package, one folder per slice. |
| [autointegration.md](package/autointegration/autointegration.md) | design | How does AutoIntegration load an installed package, and why is each integration its own package? |
| [essentials.md](package/platform/essentials/essentials.md) | design | Which few names does the umbrella give, and why does a program that needs more write `ProjecturedPlatform`? |
| [memory.md](package/platform/memory/memory.md) | design | What holds the memory of an editor, and how does the report find the holder of each object? |
| [orientation.md](guide/orientation.md) | reference | Where do I look first, and what do I search for? |
| [setup-guide.md](guide/setup-guide.md) | procedure | How do I install it and open a session? |
| [assistant-guide.md](guide/assistant-guide.md) | procedure | How do I run the assistant, with Ollama or with Claude? |
| [mcp-guide.md](guide/mcp-guide.md) | procedure | How does an external AI client drive a running editor? |
| [view-your-data-guide.md](guide/view-your-data-guide.md) | procedure | How do I put my own values on the screen, designed or on demand? |
| [own-project-guide.md](guide/own-project-guide.md) | procedure | How do I use ProjecturEd from my own project? |
| [keyboard-and-mouse-guide.md](guide/keyboard-and-mouse-guide.md) | procedure | Which keys and clicks work, and how do I see the rest? |
| [pointer-guide.md](guide/pointer-guide.md) | procedure | What does the program show where the pointer sits? |
| [dragging-guide.md](guide/dragging-guide.md) | procedure | How do I drag a slider, a divider, a tab or a list element, and how do I stop a drag with no change? |
| [gestures-guide.md](guide/gestures-guide.md) | procedure | What do a double click, a chord, a rest of the pointer and a right click do? |
| [tooltip-guide.md](guide/tooltip-guide.md) | procedure | How do I see and close the small window that says what a part is? |
| [popup-window-guide.md](guide/popup-window-guide.md) | procedure | Where does a menu, a dropdown list, a dialog or a tooltip stand, and how does it close? |
| [context-menu-guide.md](guide/context-menu-guide.md) | procedure | How do I open the menu of the part under the pointer, and see more of it? |
| [examples-tour.md](guide/examples-tour.md) | reference | Which examples exist, what does each show, and what should I try? |
| [debugging-guide.md](guide/debugging-guide.md) | procedure | How do I drive the printer and the reader by hand, and force a cell? |
| [testing-guide.md](guide/testing-guide.md) | procedure | Which test covers my change, and how do I read the summary? |
| [development-cycle-guide.md](guide/development-cycle-guide.md) | procedure | Where does the time of a change go from its first edit to `main`, and what does the guard of the cycle find? |
| [agent-record-guide.md](guide/agent-record-guide.md) | procedure | How do I record what the agents do, with the time, the processor time and the memory of each command? |
| [converter-guide.md](guide/converter-guide.md) | procedure | Which parts of the sources does the language Giulia accept, what is missing for the others, how does a store of Giulia get them, and what does the daily run say? |
| [new-domain-guide.md](guide/new-domain-guide.md) | procedure | How do I add a domain: documents, projection, reader, example, test? |
| [build-guide.md](guide/build-guide.md) | procedure | How do I build a native binary, and what does it need to run elsewhere? |
| [release-guide.md](guide/release-guide.md) | procedure | How do I release the packages to the registry, check the release as a new user, and publish it? |
| [static-compilation-guide.md](guide/static-compilation-guide.md) | procedure | How do I get a `juliac --trim` binary out of this repository? |
| [json-editor-in-giulia-and-julia.md](evidence/json-editor-in-giulia-and-julia.md) | evidence | How do the size, the compile, the tests, the speed and the memory of one JSON editor compare in Giulia and in Julia? |
| [presentation/README.md](presentation/README.md) | reference | Which slide decks exist, and how do I render one? |

## The header

Every document starts with one block-quote line under its title:

```markdown
> **Kind:** decision · **For:** developer · **Status:** current · **Stands on:** [accepted-requirements.md](requirement/accepted-requirements.md)
```

**A slide deck is exempt.** A file under `presentation/` that Marp renders is a
rendered artifact, not a reference page: its first lines are YAML front matter,
and a block-quote placed after them appears as text on the first slide. The
folder's own [README.md](presentation/README.md) carries the header and says what each deck is.

**Kind** is one of:

| Kind | The document answers |
| --- | --- |
| why | What does a user gain? |
| what | What must the editor do? |
| decision | How is it built, and why not otherwise? |
| rule | What is a change checked against? |
| design | What is each part, in the settled form? |
| reference | Where is what, and how is it used? |
| procedure | How do I do this task? |
| evidence | Which numbers did a measurement give, and under which conditions? |

`study` and `history` are two more kinds, which no document here
carries yet. Add one when the folder that holds it arrives.

**For** says who reads the document: `user`, `developer`, or `user, developer`.
A user uses the editor, and so does the assistant in a window of the editor. A
developer changes the code of the editor. The documents under `package/`,
`design/`, `rule/` and `requirement/` are for developers. `search_guides`
searches the documents for users, unless its `audience` names the developers or
all.

**Status** is `current`, `snapshot <date>`, `superseded by <document>`, or
`generated, do not edit`. A qualifier can follow `current` after a semicolon.

**Stands on** names the documents the document depends on directly, by their
path from the citing file. It is the citation direction, which can differ from
the order of the chain. A benefit names the requirements it comes from, and a
requirement never names a benefit.

## Two rules that hold everywhere

**A document describes what is.** How it came to be is in
[plan/done/](../plan/done/), one plan per step. A reader who wants the current
state is not made to read the history, and a reader who wants the history finds
it in one place.

**Cite, do not repeat.** A statement that belongs to one document is linked from
the others. Two copies drift, and one of them is then wrong. A bare `§N` means a
section of the file you are reading; cite any other file by name.

## The neighbours

| Folder | What it holds |
| --- | --- |
| [plan/pending/](../plan/pending/) and [plan/done/](../plan/done/) | The design and implementation plans. A done plan is a step of the history. |
| [../SEALING.md](../SEALING.md) | Which kernel files are sealed, and the audit before a seal. |
| [asset/](../asset/) | Fonts, the reference screenshots the examples are checked against, the web client, and the precompile recording. |

## Where to start

1. New to ProjecturEd: [concepts.md](design/concepts.md), then [setup-guide.md](guide/setup-guide.md) and [examples-tour.md](guide/examples-tour.md).
1b. Here to show your own data: [view-your-data-guide.md](guide/view-your-data-guide.md), then [own-project-guide.md](guide/own-project-guide.md).
2. New and an engineer: [engineer-tour.md](design/engineer-tour.md), then [system-anatomy.md](design/system-anatomy.md) and [communication-anatomy.md](design/communication-anatomy.md).
3. About to open a session: [setup-guide.md](guide/setup-guide.md), then [debugging-guide.md](guide/debugging-guide.md).
4. About to change code: [architecture-invariants.md](rule/architecture-invariants.md), then [architecture-rules.md](rule/architecture-rules.md), [package-rules.md](rule/package-rules.md) and [naming-rules.md](rule/naming-rules.md).
5. About to add or change a domain: [domain-anatomy.md](design/domain-anatomy.md), [domain-inventory.md](design/domain-inventory.md), the document of the domain in [package/](package/README.md), then [new-domain-guide.md](guide/new-domain-guide.md).
6. About to run a test: [testing-guide.md](guide/testing-guide.md).
