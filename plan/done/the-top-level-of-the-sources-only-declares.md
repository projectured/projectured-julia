# The top level of the sources only declares

> **Status (2026-12-17): done. Steps 1 to 4 are done (`main` f732e9f8a, 9dae231ed,
> 1c7442b4c, 8982cf753; step 4 with part 5 in omnet-julia, `main` ed16e29ce). Step 5 is
> done (2026-12-17, `main` f3a8d01dd; its part 8, which is step 5 of the plan of omnet, is
> omnet-julia `main` c4e22a12c). Step 6 is done (2026-12-17).** The owner
> said "then we can start working on the plan" on 2026-12-10. The owner asked for the
> design on 2026-12-10 and gave five answers on the same day (section 8). No point is open. The assistant wrote
> the plan from that discussion. The decisions of section 4 are proposals of the assistant. The same plan for the sources of omnet is
> `plan/done/the-top-level-of-the-sources-only-declares.md` in omnet-julia. The part of the
> compiler is section 3.13 of `plan/pending/the-compiler-server-meets-its-requirements.md` in
> CompilerServer.jl.

## 1. The problem

A load of a Julia program is a script: Julia evaluates the top-level forms of each file in
their order. Most forms declare one thing: a method, a type, a constant. Some forms run code:
a loop that exports names, a call that puts an entry into a table, an `__init__` function that
fills a table at each start.

A form that declares changes one known thing. The compiler server carries an edit of such a
form in a small file of changes. A form that runs code can change each object of the program.
So after an edit that reaches such a form, the build evaluates the form again, and then it
checks each word of memory that the form wrote, or it writes the whole image. The long-term
design names this as the first hard fact of the language (section 12.6 of
`an-agent-gets-a-cheap-cycle-and-a-user-gets-a-fast-application.md`).

The owner, 2026-12-10: "What would we need to change in the source code of projectured-julia
and omnet-julia in order to greatly simplify the reactive incremental compilation basically
allowing it to always succeed."

## 2. The goal

The top level of each source file of projectured only declares, and the program has no global
state. Then:

- each edit of the sources is an edit of declarations, which the fast way of the compiler
  server carries;
- a load changes no table, so a test has the tables of its own editor, and a copy of a loaded
  program needs no repair;
- a later plan can hold the program as a linked document, because each top-level form is one
  thing with one name.

A guard keeps the rule, so that it holds after this plan too.

## 3. The facts

Each number names what was counted, on 2026-12-10, by this session. The counts of forms come
from the parser of Julia over the files of `source/` and of `package/`, with the kinds of
`SourceDiff.entry_kind` of CompilerServer.jl. The counts of names and of values come from the
image of the omnet IDE of 2026-12-09, which holds 39 packages of projectured and of omnet in
251 modules.

**The forms.** 26,557 top-level forms in 1,057 files. 25,979 are a method (16,143), a `using`
or an `import` (3,104), a type (2,258), an `include` (1,734), an `export` (1,293), a constant
(1,121), a module header (259), a macro (34) or a global with no `const` (33, of which 31 are
calls of `@insertion`, which make a method). The other 578 are:

| form | count | what it does |
|---|---|---|
| a call of a macro of ours that stands alone | 411 | `@projection_template` 187, `@compile_ahead` 76, `@gestures` 59, `@forward_vector_protocol` 30, `@rst_indented` 20, `@rst_flat` 12, and 5 more macros with 27 calls |
| a loop that passes names from one module to another | 96 | `Core.eval` of an `export`, a `using`, or `const Name = Module`, over `names(Module)` |
| a loop in a test package | 33 | the same loops over the names of a module, by one sample; not each one is read |
| a loop that makes methods from a fixed list | 7 | `Theme.jl:85`, `ConversationToWidget.jl:1106` and `:1173`, `AppearanceDocument.jl:96`, `MarkdownToSyntax.jl:512`, `JuliaParser.jl:528`, `RstToSyntax.jl:972` |
| a call of `Core.eval` | 11 | an `export` of each name of another module, for example `Projectured.jl:3` |

**What the loops of step 4 make** (2026-12-10, on the branch `top-level-names`). A script loaded
the packages and ran 136 of the 140 loops and calls once more in their modules, with each
`Core.eval` replaced by a `push!` into a list:

| where | what the loops make at a load |
|---|---|
| 57 example and test packages | about 42,000 `const Name = Module` and `using Module: names…` statements; `ProjecturedFSMTest` alone makes 680 of each |
| 5 collecting modules | about 38,000 names in `export` lists: `ProjecturedREPL` 13,157, `PlatformModule` 9,556, `ProjecturedAll` 9,371, `ProjecturedPlatform` 4,766, `KernelModule` 1,561 |
| the other packages | about 4,900 statements, most of them `const Name = Module` |

**What reads the collecting namespaces** (a text search, 2026-12-10): 44 files of `source/` and
`package/` write `using ..KernelModule` or `using ..PlatformModule`; 434 of the 607 test files
that the test packages include have no `using` or `import` line of their own; in omnet-julia,
119 files name `ProjecturedAll` and 29 of them write a bare `using ProjecturedAll`.
| a call that fills a table | 5 | `register_palette!` 4, and one loop with `register_icon!` |
| a docstring alone, `@doc`, `@enum`, `@static`, the call of a test suite or of a build script | 15 | |

**The macros.** A report of a subagent read 24 macros of projectured, and this session
checked three of its facts in the sources. No macro puts an entry into a table when its
result loads. `@document`, `@gestures` and `@content_view` read earlier definitions when they
expand, so the definition that they read must come first. The constant that `@compile_ahead`
makes runs the compile-ahead step when a build loads the package
(`documentation/design/compile-ahead.md`).

**The `__init__` functions.** 37. 34 put entries into a table of the program, and one of
these, `TerminalToWidget.jl:204`, also calls `atexit`. 3 do work that belongs to a process:
`SdlBackend.jl:45` (facts of the machine, two variables of the environment),
`ReferenceModule.jl:156` (an error hint in a table of `Base`), and `PrecompileFailure.jl:29`
(a report, and a callback in a table of `Base`).

**The tables that parts fill.**

| table | filled by | calls |
|---|---|---|
| `_GRAPHICS_FACTORIES`, `_SYNTAX_FACTORIES`, `_FALLBACK_FACTORIES` (`NaturalRegistry.jl`) | `register_natural_graphics!`, `register_natural_syntax!`, `register_syntax_fallback!` | about 39 in both repositories, in `__init__` |
| `_ASSISTANT_API`, `_ASSISTANT_API_DESCRIPTIONS` (`AssistantApi.jl`) | `register_assistant_api!` | 9, in `__init__` |
| `_ROSTER_SOURCES` (`RosterSource.jl`) | `register_roster_source!` | 6, in `__init__` |
| `_MARKER_FUNCTIONS` (`FileProject.jl`) | `register_marker_function!` | 3, in `__init__`; the first entry wins, so the result depends on the order of the starts |
| `_PALETTES` (`Palette.jl`) | `register_palette!` | 4, at the top level |
| `ICON_REGISTRY` (`WidgetToGraphics.jl`) | `register_icon!` | one loop at the top level |
| `_EXTRA_GUIDE_ROOTS` (`Documentation.jl`), `_PREFERRED_ENGINE` (`GraphLayoutChoice.jl`) | `register_guide_root!`, `register_layout_engine!` | called from omnet |

**The global values that can change in place.** In the image of the IDE the modules of
projectured and of omnet own 222 such values: 94 tables, 85 lists, 19 sets, 21 reference cells
and 3 atomic values. They also own 18 locks, 13 scoped values and 5 values of other kinds. No
global is without `const`. A search of the text of the sources finds a write to 46 of the 222:
17 tables, 7 lists, 1 set, 18 reference cells and the 3 atomic values. It finds no write to
176: 77 tables, 78 lists, 18 sets and 3 reference cells. The search reads the text, so it can
miss a write through a function that gets the value as an argument.

**The names.** Of about 11,100 names with no leading `_` (3,009 functions, 7,770 types, 337
values), 2 belong to more than one module: `run_package_workload` and `PRECOMPILE_FAILURE`,
which `@compile_ahead` makes in each package. Of about 8,300 names with a leading `_`, 207
belong to more than one module, in 496 definitions. The modules hold 27,528 export marks.
The export-collision guard keeps the exported names unique today.

**What the modules give today.** A module of the kernel names each module that it uses with a
`using` line, and the layering guard reads these lines as the edges between the layers
(`KernelModule.jl`). A module also keeps a name with a leading `_` private. 5 sealed files of
the kernel are module files, and the kernel has 23 sealed files in all.

**What a build costs today** (section 3.4 of the plan of the compiler server; the wall time
of the build command on projectured): an edit of a body 7.8 to 9.1 s; an exported name that
comes 26.3 s; an exported name that leaves 19.3 to 19.4 s; a new global variable 113.7 s and a
new module 90.0 s, as the whole image. In 400 commits of projectured, 30 % add an exported
name and 6 % remove one (§11.6 of `documentation/design/architecture.md` of CompilerServer.jl).

## 4. Decisions of the assistant (proposed)

| | decision | set aside |
|---|---|---|
| D1 | **The rule.** A top-level form of a source file is a method, a type, a constant, a macro, a docstring, or a call of a macro that the guard lists as a macro that declares. The lines `module`, `using`, `import`, `export` and `include` are forms of the structure. Each other form breaks the rule: a loop, a condition, a block, a call of a function, a global with no `const`. | A rule only for the forms that the compiler server finds slow today: the next slow case would need a new rule. |
| D2 | **A guard keeps the rule.** One static guard for each test package, beside the layering guard: it reads the files with the parser of Julia and loads no package. It holds a list of the forms that break the rule today. A form that is not on the list fails the guard, and a step of this plan removes forms from the list. | A rule in a document with no guard: the count grows again. |
| D3 | **A table that parts fill is a function with a method for each part** (the owner chose this way, section 8; the form is the proposal). The key of a part is a type in the signature of its method: a document type where the entry belongs to one, else `Val{:key}`. One function of the platform lists the keys of such a function from its methods. A table whose content depends on a session is made by a function, and the editor holds it. | A function that names each entry in a list: the owner chose the method. |
| D4 | **The order of the entries of a table comes from the keys, not from the load.** Where an order matters, as for the marker functions, the entry says its place. | The order of the starts of the packages, as today: it is no property of the sources. |
| D5 | **An `__init__` function holds only work of a process:** a pointer, a handle of a library, a fact of the machine, a table of `Base` or of an outside package. The guard lists these functions. | No `__init__` function at all: Julia needs it for a value that only a running process has. |
| D6 | **`@compile_ahead` stays as it is.** `documentation/design/compile-ahead.md` decides it. The guard lists it as a macro that declares. | |
| D7 | **Git holds the plain `.jl` files, and they are the truth** (the owner: "The code would still be in a git repository and changes would still be tracked there"). | A linked form of the program in git: the plan of bound Julia code decides its stages. |
| D8 | **Each file imports each name that it uses from the module that owns the name** (proposed 2026-12-10, after the owner's "Let's plan for the AI era"; the owner agreed that it goes into the plan, section 8). The sources hold no collecting namespace: `KernelModule`, `PlatformModule`, the flat export lists of `ProjecturedAll` and `ProjecturedREPL`, and the module aliases of each package leave with their loops. A tool writes the imports one time, and stays as a helper for new code. A person at the REPL gets each name by one call in the session. The modules stay (the owner, section 8). | The first form of D8, a tool that writes out each line that the loops make: about 50,000 lines (section 3), and one new export changes several long lists. Only the collecting modules written out: about 38,000 names in 5 files, and the same coupling of each export to the lists. |
| D9 | **The types of data that can not change** (the owner chose such a type, section 8; the form is the proposal). One table type, one list type and one set type. Each has the read functions of its abstract type of Julia (`AbstractDict`, `AbstractVector`, `AbstractSet`) and no function that writes. They are in the kernel, because each layer holds such data. A short list can be a tuple, a form that the constants of the sources use today. | `Base.ImmutableDict`: it is a linked list, so a read looks at each entry. |

## 5. The steps

Each step is useful alone, and each ends with the guard of D2 on a shorter list.

### Step 1. The rule and its guard

- The rule of D1 goes into the rules of `documentation/rule/`, with the list of the macros that
  declare.
- The guard of D2 runs in each test package, with the list of the forms that break the rule
  today (the counts of section 3).
- **Check:** the guard passes on `main`, and a new loop at the top level of a file fails it.

**Step 1 — done (2026-12-10, `main` f732e9f8a).** What the work found and decided:

- **The files of the rule.** The guard reads each file that the load of a package evaluates:
  the include tree of `package/<Name>/src/<Name>.jl` inside `source/` and `package/`, and the
  package extensions in `package/<Name>/ext/`. A script that a person or Pkg runs
  (`runtests.jl`, `deps/build.jl`) and a file under `test/` that a test package includes are
  not such files. 1,054 files of 122 packages; the guard reads them in about 1 s.
- **An include of a computed path.** 94 includes of projectured and 360 of omnet name a path
  that a constant holds, such as `joinpath(_EXAMPLE_DIR, "x.jl")`. The guard computes a
  literal, `@__DIR__`, `joinpath`, `normpath`, `abspath`, and a constant that holds such a
  path. Each other form is an error of the guard, not a guess.
- **The macros that declare.** The 19 macros of projectured that stand at the top level, and
  `@enum`. A probe expanded each of their 1,725 top-level calls one level in its module and ran
  the rule over the expansion: each declares. `@theme` and `@settings` end their expansion
  with the name of the type that they define, the value of the call. The macros of Julia that
  give one form a property (`@inline`, `@kwdef`, `@max_methods`, …) declare when the form
  that they wrap declares, and `@static if` when each branch declares.
- **Where the guard runs** (D2). `check_top_level` and its self-test `test_top_level_checker`
  are in `test/kernel/layering/CheckTopLevel.jl`, beside `CheckLayering.jl`. The lists of
  projectured are in `test/kernel/layering/ProjecturedTopLevel.jl`. The layering function of
  each of the 40 test packages calls `check_projectured_top_level("<Name>")`, which reads
  `<Name>`, `<Name>Example` and `<Name>Test`, so the number of test parts does not change.
  The umbrella part `test_top_level` reads the whole repository, also the 8 packages with no
  test package of their own.
- **The `__init__` functions of D5** are a list of their own, `PROJECTURED_PROCESS_INITS`,
  which stays after step 6: `SdlBackend.jl`, `ReferenceModule.jl`, `PrecompileFailure.jl`.
- **The known list:** 190 forms, each with its reason and its step. 129 loops that pass names
  and 11 `Core.eval` calls (step 4); 34 `__init__` functions, 4 `register_palette!` calls and
  the loop of the icons (step 2); 7 loops over a fixed list (step 3); 4 docstrings that a
  comment separates from their definition, so they document nothing (step 3, new).
- The rule is `PAR-TOP-LEVEL-DECLARES` in `documentation/rule/architecture-invariants.md`, and
  the testing guide names `test_top_level`.
- **The layering functions of `ProjecturedODBCTest` and `ProjecturedTulipTest`** are in no
  suite, on `main` too, so their test packages run no layering guard. The umbrella part
  `test_top_level` reads their packages. A part for each of them is a change of its own.
- **The check (2026-12-10).** The layering part of each test package that has one (38), the
  self-test and `test_top_level` ran on the branch: 0 Fail, 0 Error. The land ran these parts
  and not the whole suites of the 41 test packages, because the change of each suite is in its
  layering part. `test_top_level` gives
  5 pass and 190 broken, one broken for each listed form. The self-test writes a new loop, a
  new `push!` and a new `__init__` at the top level of a file, and each fails the guard.
- **Omnet** calls the same `check_top_level` with its own lists, so its step 1 starts when this
  step is on `main`. The probe of the macros of omnet: `@rule` (53 calls), `@native_document`
  (20), `@document_preset` (14) and `@terminal` (4) declare. The 8 calls of the Unitful macros
  (`@unit`, `@dimension`, `@refunit`, `@derived_dimension`) break the rule, as the plan of
  omnet expects.

### Step 2. A table that parts fill is a function with a method for each part — done (`main` 9dae231ed)

- The tables of section 3: the natural graphics, the natural syntax and its fallback, the
  functions of the assistant, the sources of a roster, the marker functions, the palettes, the
  icons, the roots of the guides and the choice of the layout engine.
- Each `register_…!` call becomes a method (D3), and the function that needs the table reads
  the methods (D4).
- **Result:** 33 `__init__` functions leave, and 5 top-level forms. The `__init__` function of
  `TerminalToWidget.jl` keeps only its `atexit` call (D5).
- **Check:** the suite of each changed package; one test for each table that compares its
  entries with those of today.

**Step 2 on the branch `top-level-tables` (2026-12-10).** What the work found and decided:

- **One function lists the keys** (D3): `collect_method_keys(f)` in
  `source/kernel/tool/MethodKeys.jl` gives the key of each method of `f` whose first argument is
  `::Val{key}` or `::Type{T}`, each once, sorted by its text (D4). It is in the kernel and not
  in the platform, because the guide roots are a table of the kernel. The kernel and the
  platform hold about 12 other loops over a method table, each of its own; they stay.
- **The new form of each table** (a method for each part, the key a `Val`):
  | table | the function that a part adds a method to | the reader |
  |---|---|---|
  | natural syntax, graphics, fallback | `make_natural_syntax_rows(::Val{key}; appearance)`, `make_natural_graphics_rows(::Val{key}; measure, appearance)`, `make_natural_fallback_rows(::Val{key}; measure, font, wrap, appearance)` | `get_natural_*_entries` |
  | assistant API | `get_assistant_api_description(::Val{key})`, `get_assistant_api_declaration(::Val{key})` | `describe_registered_assistant_api`, `get_registered_assistant_api` |
  | roster sources | `make_roster_source(::Val{name}, link)`, `describe_roster_source(::Val{name})` | `get_roster_source_names`, `StoreRecords` |
  | marker functions | `get_marker_function(::Val{verb})` | `get_marker_function(name::Symbol)` |
  | palettes | `get_palette(::Val{name})` | `find_palette`, `get_palette_names` |
  | icons | `get_icon_renderer(::Val{name})`; a Lucide icon needs none, the lookup reads the constant `LUCIDE_ICON_GLYPHS` | `_push_icon!`, `icon_width` |
  | guide roots | `get_guide_root(::Val{key}) -> (directory, prefix)`; the guide index holds the roots it read and is built again when they change | `_guide_roots` |
  | preferred layout engine | `make_preferred_layout_engine(::Val{key}; orthogonal)`; the first key gives the engine | `resolve_layout_engine` |
- **The order of the natural rows** (D4). The rows of the natural syntax and graphics tables
  are read in order, and the first row for a type wins. A check on `main` built every row of
  each key: no two keys of a table claim the same type, and no row type is a subtype of a row
  type of another key (6 syntax keys with 6 rows, 25 graphics keys with 92 rows, 1 fallback key).
  So the order of the keys gives the same table as the order of the loads.
  With the packages of omnet loaded, one type has rows of two keys: `TaskDocument`, from `:task`
  and from `:omnet_legacy_campaign`. In the order of the loads the row of `:task` wins, so the
  row of omnet is never used. In the order of the keys the row of omnet wins. The owner
  answered: the row of omnet leaves (section 8), so the omnet part of this step removes it.
- **`run_module_initializers!` runs almost nothing now.** The workload of each domain package
  calls it through `run_natural_rows_workload`, and the workload of `ProjecturedPlatform` calls
  it, because the rows came from an `__init__`. After this step, the `__init__` that remains in
  the platform is the `atexit` call of `TerminalToWidget.jl`, and the domains of projectured
  have none. The workloads of `OmnetLegacyResultPresentation` and `OmnetIde` also call it, and
  after the omnet part of this step neither package has an `__init__`. This step keeps all the
  calls and corrects the comments.
  *Proposed:* remove `run_module_initializers!`, its call in the workload of
  `ProjecturedPlatform`, its call in `run_natural_rows_workload`, and the two calls of omnet.
- **A method that a test adds at run time** is in the newest world, and a caller in an older
  world does not see it. `collect_method_keys` reads the newest world. So a test that adds a
  method with `@eval` calls the reader and reads its lazy cells inside `Base.invokelatest`. The
  icon lookup asks `applicable`, which answers in the world of the caller.
- **Checked on the branch:** the six static guards; the parts `test_method_keys`,
  `test_declared_api`, `test_kernel_layering`, `test_layering_checkers`,
  `test_top_level_checker`, `test_assistant_api`, `test_marker_language`, `test_widget_icon`,
  `test_platform_layering`, `test_graph_projection`, `test_fruchterman_reingold_layout`, the
  layering of the graph and the workflow, `test_workflow_assistant_api`,
  `test_natural_registry`, `test_package_graph` and `test_essential_names`: 0 fail, 0 error.
- **Two faults that this step did not make**, found by the fast parts of omnet with this branch
  (8 fails in 4 parts of `OmnetLegacy`, the same 8 in a second run alone):
  - The poll of `FileChangeStore` marks a folder receiver only when the time of the folder
    changes. A file that grows in the folder does not change it, so a folder receiver misses it
    when `FolderMonitor` fails. Now it fails with `ENOSPC`: VS Code holds 65,330 of the 65,536
    inotify watches of the user. 6 fails.
  - `test_ini` of omnet expects the caret on a blank line item, and commit `ab71fd51f`
    (2026-12-09) makes it the element. 2 fails.
  The owner raised the limit of the watches of the user to 524,288 (2026-12-10), and the omnet
  branch changes `test_ini` to expect the entry of the blank line item. The gap of the poll
  stays a fault of `main`, for a change of its own.
- **The land runs** (2026-12-10, the commit `3b09037a5` and the correction `5674c2245`): the
  suites of the kernel, the platform, 14 domains and DataFrames give 556 parts, 252,770 pass,
  0 fail, 1 error. The error was in `test_markdown_parser`: its helper read no image, and
  `documentation/design/source-to-process.md` of `13559a947` on `main` holds one. Commit
  `5674c2245` gives the helper a method for an image; then `test_markdown_parser`,
  `test_natural_registry` and `test_package_graph` give 4 parts, 687 pass, 0 fail, 0 error.
  Each part ended with `done`.
- **Omnet calls four of these functions** (natural graphics 5, marker function 1, guide root 1,
  layout engine 1). So the omnet branch that changes these 8 calls lands with this step; the
  other tables of omnet stay for step 2 of the omnet plan.

### Step 3. The seven loops over a fixed list — done (`main` 1c7442b4c)

- Each loop becomes the methods that it makes, written out, or one method over a union of the
  items.
- The four docstrings that a comment separates from their definition move to their definition
  (`Editor.jl`, `McpServer.jl`, `TooltipContentToLayout.jl`, `TooltipNoteToLayout.jl`).
- **Check:** the suite of each changed package.

**Step 3 on the branch `top-level-loops` (2026-12-10).** What the work decided:

- `Theme.jl` (5 kinds of length) and `AppearanceDocument.jl` (6 themes) write out the
  methods. Each kind of length is a parametric type, so one `convert` method over a union
  would match `Type{Spacing}` in another way than the methods of today.
- `JuliaParser.jl`: one `_convert_head` method over the union of the 12 `Val` types of a
  compound assignment. The head of the expression is the operator, so the method reads
  `x.head`.
- `ConversationToWidget.jl`: `const _TranscriptProjection = Union{…}` of the three
  projections, as `_ResearchProjection` does. The three are plain `@projection` types, so a
  union in the first argument dispatches as the three methods did. The three operations that
  a transcript declines keep a method each, because a union of them in the third argument
  could make a call ambiguous with a method on `Projection`.
- `MarkdownToSyntax.jl` and `RstToSyntax.jl`: one `map_reference_backward` on the abstract
  types `MarkdownStyledInline` and `RstStyledInline`, whose subtypes are exactly the types of
  the loops. `_get_styled_node_type(p)` gives the type of the node, because `@reference`
  evaluates a type step when it runs.
- The docstrings of `Editor` and `McpServer` stand at their structs, and the constants and the
  helper type before them move above the docstring. The comment of the two tooltip projections
  moves into the struct, above the fields.
- The static guards give their output of `main`; the top-level guard gives 6 pass and 140
  known forms, 11 fewer.
- **The land run** (2026-12-10, `002d02174`): the suites of `ProjecturedKernelTest`,
  `ProjecturedPlatformTest`, `ProjecturedMarkdownTest`, `ProjecturedJuliaTest`,
  `ProjecturedRSTTest` and `ProjecturedMCPTest` give 437 parts, each `done`, 247,234 pass,
  0 fail, 0 error, 79 broken.

### Step 4. Each file imports what it uses, and no loop passes names between modules

The form is D8. The parts:

1. **The tool** (`tool/julia-imports.jl`, proposed name) — *done.* It loads the packages in the form of
   today. For each file of a package, an example or a test, it finds each global name that the
   file uses, and the module that owns the name (`Base.binding_module`). It writes
   `using Owner: a, b` lines at the top of the file, or at the top of the module of the file.
   `--report` shows the lines and writes nothing. To find what a file loses, the tool runs
   each loop once more in its module, with each `Core.eval` replaced by a `push!`, as the
   measure of section 3 did: a name that only a loop gives is a name that the file loses.
   *Proposed:* the `using ..X` lines of the sources stay. About 1,500 of them reach a module
   of a lower package through an alias of the package module (130 lines name
   `..ProjectionModule`). So the package file gets written `using ProjecturedKernel:
   ProjectionModule, …` lines, one for each lower package, with only the modules that its
   files name. The layering guard reads the edges from `..X` lines today, and reads such a
   line as it reads an alias. A path of a package in each `using` line would change about
   1,500 lines and the layering guard.

   *Found in the work (2026-12-10):*
   - **A relative line is a bare `using ..X`.** The rule PAR-QUALIFIED-EXTENSION and check 8 of
     the layering guard refuse a symbol list on a relative `using`. So the tool writes
     `using ..X` for each module whose names a module uses, in the file of its `module` line, and
     a name list only in an absolute line (a test, an example, a package file). Each name that a
     source module lost has a module that exports it; the tool found no exception. This kept the
     source change at 646 bare lines in 42 module files, in place of 1,142 lines with lists in
     342 files.
   - **The reader of names.** Three gaps of the first reader showed as load faults: the type of
     a keyword parameter (`x::T = d`), the arguments of a broadcast call (`f.(T)`), and a name in
     a quoted expression, which resolves in the module of a macro when it has no `esc`. The tool
     also reads each form after `macroexpand` in its module: `@document` emits `Reference` with
     `esc`, so each module that declares a document needs `Reference` in scope
     (`DocumentMacro.jl` says so). The reader takes a few local names as global ones (a loop
     variable `paths`); such a line is harmless where the package depends on the owner, and two
     of them in the standalone guards of `test/suite/` are removed by hand.
   - **A written `const` line gives its name**, so `const McpLogModule = ProjecturedPlatform.McpLogModule`
     gets no second line.
   - **Scripts.** The 15 scripts under `tool/` that load a package of projectured run in `Main`,
     outside each package. `--script` gives each name that a script uses and does not define a
     line from the module that exports it (12 scripts, 135 lines). `tool/assistant/warm_session.jl`
     runs command files that a model writes, as a REPL session does, so it calls
     `use_every_module!()`.
   - **Two reports.** The tool reports a package that names a module of a package that it does
     not depend on (49 pairs in 8 packages: `ProjecturedTest` 21, `ProjecturedExample` 11, and 6
     others), and a written line that takes a name from a flat export list (29 names in 4 files,
     for example `using ProjecturedPlatform: parse_application_arguments`).
2. **The imports** — *done* (the source, the example and the test commits on the branch). The
   tool ran once over all packages, and the lines went into three commits by path. These commits
   load only together with part 3: a written `using` line and a constant of a loop bind one name
   twice.
3. **The loops leave** — *done.* The 140 forms of the list go, and with them `KernelModule`,
   `PlatformModule`, the flat export lists of `ProjecturedAll` and `ProjecturedREPL`, and the
   module aliases of each package.
   - `ProjecturedREPL` gets `use_every_module!(target::Module)`, which runs a `using` line for
     each module of projectured in `target` when a person calls it. The start of the REPL
     aliases calls it.
   - `Projectured`, the package for people who use the library, keeps its short export list,
     written out.
   - *Proposed:* `ProjecturedAll` keeps its 105 module aliases (`const ToolModule =
     ProjecturedKernel.ToolModule`), written out, because omnet names modules through it, and
     a new module of projectured is rare. Its flat export list leaves.
   - *Proposed:* the export-collision guard stays, because `use_every_module!` needs each
     exported name once.
   - **The export list of a package that a user loads by name** (the owner, section 8): each
     domain package writes the sorted names that its slice exports, after its line
     `using .XxxModule`; `tool/julia-imports.jl --exports` writes and refreshes the list. The
     two tool packages that scripts load by name, `ProjecturedBuilder` and `ProjecturedPrecompile`,
     get the same list (decision of the assistant, as the same case). The backends and adapters
     already write the export list of their slice; the loop that they lose exported the 11 names
     of `EssentialsModule`, which `Projectured` exports. The example and test packages,
     `ProjecturedKernel` and `ProjecturedPlatform` write none. *Proposed:* a guard that the list
     of a package holds each name that its slice exports, so the list can not go stale.
   - *Found in the work:* the 49 missing dependencies of part 1 go into the `[deps]` and
     `[sources]` of their 8 packages, and into the `deps` lists of `environment/all/Manifest.toml`
     by hand. `Pkg.resolve()` of Julia 1.14 writes the manifest in a new format and moves 15
     standard libraries to new versions, which is far more than the change. The 29 names of the
     second report, and 14 qualified names such as `ProjecturedAll.print_document` and
     `ProjecturedPlatform.find_pane`, which a check of each `Package.a.b` in the files found,
     name their owner module.
4. **The guards** — *done.* The list of the top-level guard loses the 140 forms. The layering guard
   takes the aliases of a package from its `const` lines and from a set that its caller
   measures from the loaded package (`extra_aliases` of `CheckLayering.jl`); it must also read
   the written `using Package: X, Y` lines. *Done so:* `alias_names` reads the `const` lines and
   the names of each `using Package: X, Y` line of the package file, and `extra_aliases` leaves
   with its 39 callers. The naming guard loses its block for the two collecting modules, and
   the inventory of `SEALING.md` loses `KernelModule.jl`.
   *Checked (2026-12-10):* each of the 120 packages of `environment/all` loads; each qualified
   name `Package.a.b` in the files resolves; the six guards of `test/suite/` pass; the guard parts
   of `test_all` (each layering guard, the top level, the names, the exports, the export
   collisions, the documentation of the surface) give 44 parts, 3,848 pass, 0 fail, 0 error, 66
   broken, which are the items of the known lists. The land run of the suites is open.
5. **Omnet** follows in the same land: its files that use the flat namespace of
   `ProjecturedAll` get their imports from the same tool (step 4 of the plan of omnet).
   The six packages of omnet that pass on the export list of other packages lose it (the
   owner, section 8), and the packages that pass on the names of their own modules write the
   list out. The tool reads another repository with `--root` and `--prefix`; `--flat` names
   the packages whose export list leaves (`ProjecturedAll`, `ProjecturedKernel`,
   `ProjecturedPlatform`, `ProjecturedREPL`); a module of a package that an omnet package does
   not depend on comes through the alias in `ProjecturedAll`. A name that a part adds a
   method to gets an `import` line, because `_reexport!` of omnet imports each name, and a
   method after a `using` line defines a new function. *Done* on the branch `top-level-names`
   of omnet-julia; the facts of omnet are in its plan.

   *Found in the work (2026-12-10):*
   - **The tool in omnet** wrote 1,225 lines in 191 files. It wrote bare `using .X` lines into a
     package file above the `include` of `X`; it now reports that case, and the lines are
     removed by hand. An `export` line is no use of a name, so the tool can not see a name that
     a package exports and that only a collecting package gave: a check of each exported name
     for a binding found three such names, and they get a written line.
   - **A seventh package**, `OmnetTest`, also passed on the export lists of other packages, and
     loses its list as the six do (decision of the assistant, as the same case).
   - **A name that two bare lines give has no binding.** `_reexport!` imported each name, so it
     chose one; a bare `using` does not. `OmnetSimulator` binds `Queue` with a written line,
     because `DataStructures` also exports one.
   - **The manifest of omnet** is not in git, and it lists the dependencies of the packages of
     projectured. The 3 dependency lists that this branch changes must go into it, in the
     worktree and in the main checkout of omnet after the land.
   - **inet-julia breaks:** 6 of its files name 12 flat names of projectured, and 8 take flat
     names with a bare `using ProjecturedAll`. Work there is deferred (the owner, 2026-12-04).
   - **The root as `..Package`.** Five model files that `OmnetSimulator` includes name the
     root with `using ..OmnetSimulator`, which `extra_aliases` of omnet allowed. Each module
     binds its own name, so `alias_names` now counts the name of the package module as bound,
     and a self-test of the layering checkers says so (decision of the assistant, in place of
     the keyword that part 4 removed).

- **The land runs** (2026-12-10).
  - `ProjecturedTest test_all` at 5707f1bf2: 750 parts done, 3,567,786 pass, 1 fail, 0 error,
    3,810 broken. The fail is a time check of `test_assistant_stream`; it passes in the next run.
  - `ProjecturedTest test_all` and `test_repository` at c576a72a9: 757 parts, 1 crash,
    3,568,435 pass, 4 fail, 1 error, 3,812 broken. `test_package_graph` found that `ProjecturedBench`
    declares `ProjecturedGraph`, which the guard does not find named in it; the bench now takes
    the graph module through `ProjecturedAll`, and the dependency leaves. And
    `test_package_export_lists` found the 4 display names of `ProjecturedPlatform`, which are
    not each name of `DisplayModule`; both are corrected. The worker of
    `test_integrations_load_with_extensions` got a SIGTERM that neither the runner nor the test
    sends. `test_semantic_tokens` waited more than 10 s for the end of a clangd that it killed.
  - The four parts again: the three of `test_repository` pass. `test_semantic_tokens` failed
    again beside the parts that start child Julia processes, and passes alone in the runner
    (25 pass) and outside it (25 pass). The branch does not change the language server, and no
    marker is added.
  - After the corrections: `ProjecturedPlatformTest test_platform`, 306 parts done, 239,627
    pass, 0 fail, 0 error, 45 broken; `ProjecturedKernelTest test_kernel` (the change of the
    layering guard), 90 parts done, 5,607 pass, 0 fail, 0 error, 5 broken; the six guards of
    `test/suite/` pass; `ProjecturedBench` loads.

- **Result:** an `export` edit changes only the files that import the name. No collecting module
  depends on each export below it.
- **Check:** the suite of each changed package; a test of `use_every_module!`; the way and the
  time of a build after an `export` edit, from `builds.txt`.

### Step 5. No global state of the program

- Each global value that can change in place (section 3) gets one of four ends: it is data
  that no code changes, and it gets a type that can not change (D9; 176 values by the search
  of section 3); it is a table that parts fill, and it goes with step 2; it is state of a
  session, and it moves to the editor; it is a fact of a process, and it stays with its
  `__init__` function (D5).
- The search of section 3 can miss a write. With the type of D9 such a write fails at once,
  so the suites show it.
- The guard gets a second check, at a load, and it is exact: a global value of a type that
  can change in place is on the list of the guard, with its end. The check also reads the
  fields of a value, because a value of a type that can not change can hold a table, as a
  `Set` of Julia does.
- The pending plan `sdl-per-editor-state.md` covers the state of the SDL backend.
- **Check:** two editors in one process share no entry of a table; the suite of each changed
  package.

**The facts of step 5** (2026-12-10, on `main` 8982cf753). A script loaded each package of
`environment/all` whose name starts with `Projectured`, and read each global value of their
modules that can change in place, or that holds such a value in a field. A `String`, a
`Symbol`, a module, a type, a function and a scoped value do not count. A search of the text
found the writes. It found 783 values: 344 in the sources, 245 in the example packages and 194
in the test packages. The 344 of the sources:

| group | count | the end |
|---|---|---|
| a reference step or a path in its cell form: each holds a `ReactiveCell`, and each editor that reads it adds itself to the readers of that one cell | 105 | data: the immutable cell form `IC…`, which `@document` already makes |
| a table, a list or a set with no write, or a value that holds one in a field | 170 | data: a type of D9 |
| a pattern (`Regex`) | 9 | data: it stays, because a `Regex` changes only its compiled form, and an image saves no pointer |
| a value with a write: 20 reference cells, 13 tables, 3 atomic values, 1 list, 1 table in a field, `_CELL_WRITERS` | 39 | state of a session, a cache, or a fact of a process (below) |
| a lock, 15 alone and 1 in a field | 16 | it goes with the value that it guards |
| other values with no write: `_NO_MATCH`, `_IMAGE_SIZE_SOURCE`, `_SESSION_MCP_LOG_STORE`, `_SESSION_MESSAGE_LOG_STORE`, `_MAKE_FALLBACK` | 5 | read one by one |

The 39 values with a write, by kind:

- **State of a session** (it moves to the editor): `_TURN_WORKS`, `_EVALUATOR_SESSIONS`,
  `_SESSION` of `EditorDisplay.jl`, `_RUNNING_GROUPS`, `_SESSION_OUTPUT_FOLDER`, the three
  counters `_ASSISTANT_COUNT`, `_TASK_GROUP_COUNT` and `_OUTPUT_FILE_COUNT`, the clipboard
  values `_READER`, `_WRITER` and `_LAST_CLIPBOARD_WRITE`, and the SDL values `_HELD_FRAMES`,
  `_font_cache`, `_text_texture_cache` and `_LAST_PIXELS_PER_WINDOW_UNIT`.
- **A cache of a value that the loaded code or a file gives**: `_API_INDEX`, `_GUIDE_INDEX`,
  `_MEANING_STORES`, `_MEANING_FOLDER`, `_MEANING_WAIT_SECONDS`, `_NEWEST_MODELS`,
  `_EXPRESSION_FUNCTIONS`, `_CANDIDATE_CACHE`, `_CONCRETE_CACHE`, `_PRED_NAMES`,
  `_THEME_DEFAULTS`, `_UNIT_APPEARANCE`, `_checker_counter`.
- **A check of the process for the tests**: `_CELL_WRITERS`, `_FOREIGN_WRITES`,
  `_DECLARED_TYPE_CHECK_MODE`, `_DECLARED_TYPE_MISMATCHES`.
- **A fact of the process**: `_DISPLAY_DENSITY_DETECTED`, `_DISPLAY_DENSITY_PROBED`,
  `_PROBED_DISPLAY_DENSITY`, `_EGL_AVAILABLE`, `_GLX_AVAILABLE`,
  `_REPLACED_KEY_WINDOW_METHODS` (the `__init__` of `SdlBackend.jl` resets them, as D5 says),
  and `_WARNED_UNAVAILABLE`.

**The example packages.** 215 of their 245 values are the cache of `Example`
(`example/kernel/Harness.jl`): the fields `built_document` and `built_projection` keep the
document and the projection after their first read. The other 30 are 25 tables and lists and 2
patterns of examples, and 3 tables with a write.

**Decisions of the assistant for step 5 (proposed):**

- **D10. The types of D9** are `ImmutableTable{K,V} <: AbstractDict{K,V}`,
  `ImmutableList{T} <: AbstractVector{T}` and `ImmutableSet{T} <: AbstractSet{T}`, as
  `ImmutableCell` names a cell that can not change. They are a new layer 1 of the kernel,
  `source/kernel/immutable/` with `ImmutableModule`, below the fault layer: they use nothing
  of the kernel, and each layer above can use them. No sealed file changes, because a source
  file names the layers that it uses and never its number. The layer numbers of `SEALING.md`,
  `ProjecturedKernel.jl` and the guides move by one.
- **D11. A cache belongs to the editor.** The carve-out of `PAR-PER-EDITOR-STATE` for read-only
  data derived from process-invariant sources leaves the rule: an index that reflection over the
  loaded code builds is stale after an edit that the compiler server carries, and the owner
  asked for no global state at all (section 8). A cache is a field of the editor, or of a
  document of its session, and a function makes it.
  *Changed by the owner (2026-12-11, section 8):* the editor is built from parts. A cache or a
  value of a session is a field of a part that the builder makes and gives to the code that
  uses it. A type of the kernel is a field of the editor.
- **D12. A check of the process for the tests** is a scoped value, as the performance counters
  are: the test binds it, and the code reads it.
- **D13. The test packages are not the program.** Their 194 values are fixtures of the tests,
  and the check of part 1 does not read them.
- **D14. The form of each reference value of part 4.** The 107 values have three forms, and each
  gets its own end:
  - A step, or a tuple or a list of steps (88 values), takes the `IC` form. The kind
    constructor that `@document` makes takes the selection too, as
    `ICFieldReferenceStep("children", nothing)`, so `ReferenceStep.jl` gets
    `ICFieldReferenceStep(name)` and `ICRangeReferenceStep(start, stop)`, beside
    `ElementReferenceStep`. A copy of a selection keeps the step objects of the path that it
    copies (`strip_reference_types`), and a caret move writes the start and the stop of the last
    range step of a stored selection in place (`_mutate_terminal_step!`). So a write into a
    constant step is possible, and the `IC` form makes it fail at once.
  - A whole path (16 values: `ConcreteReference`, `Reference(…)`, `@reference`,
    `extend_reference`) and a document (`_FRAME_CHOICE_NOTE`, `_SUMMARY_CHOICE_NOTE`) becomes
    a function that makes it at each use, as `_make_insertion_cursor()`. A node of a path holds
    reactive cells (`@cell_struct`), and the kernel has no `IC` form of a path. The alternative,
    an `IC` form of the path in the kernel, is a new mechanism of the kernel; it is not in this
    plan.
  - `inset_default` gets cells that can not change: the four fields of `Inset` take any cell
    (`AbstractCell`). The alternative, a function at each of its 67 uses, makes 12 reactive
    cells for each card at each print.
- **D15. A part of the editor is the argument of a wrapper** (proposed, 2026-12-11). The build
  has this mechanism already: `make_wrapper_argument(Val(keyword), argument)` makes the object,
  `make_document_projection(document; arguments...)` gives it to the projection, and the start
  steps, the stop steps and the feeds of the wrapper capture it. The editor keeps the parts by
  their types in a field `parts`, and only `build_editor` writes it. `get_editor_part(editor, T)`
  reads a part for the four kinds of entry that have only the editor, and fails with the name of
  the wrapper when the editor has no such part. A type that no wrapper makes now gets a wrapper
  that is on by default (`is_wrapper_default`): the evaluator, the formulas, the holders of a
  document, the open files, the files of the workspace, the content of the explorer and the list
  of the workflows. The field `session_documents`, its lock and `get_session_document!` go. A
  type of the kernel (the background work store, the background demands, the window layers) is
  a field of the editor. Kind 3 with no editor at all, such as the load of a `.pred` file before
  an editor exists, makes a fresh document that no one keeps, as now.
- **D16. The explorer shows the documents of the session that the editor has** (proposed,
  2026-12-11). `make_editor_explorer_content` reads each list, log and statistic of the session
  with `find_editor_part`, and leaves out a document that the editor does not have, as it does for
  the settings and for the kinds that a package marks. So a window whose builder does not turn on
  a wrapper shows no document of that wrapper. Found in the work: the campaign window of omnet
  names no wrapper by its own rule (its caller decides), and a strict read of the logs gave an
  error at the start of that window. Set aside: the campaign window turns on the log wrappers
  itself, which breaks that rule.
- **D17. The files of the output of a task need no state** (proposed, 2026-12-16, with D18 to
  D22 for part 6.2). `get_session_output_folder!` computes the folder from the state folder of
  the user and the identifier of the process at each use, and makes it when it does not exist. The
  two files of an execution get a name that no other file of the folder has, in place of a count.
  The `__init__` of the slice registers the removal of the folder at the exit (D5: work of a
  process). A process that a fork makes then has its own folder, where a kept path names the
  folder of its parent.
- **D18. The store of the MCP log is a part of the editor.** `McpLogFeed` makes its own store, and
  the wrapper `mcp_log` gives it as a part. An `McpServer` writes into the store of the editor
  that it serves, and writes nothing when the editor has none. So the MCP log of an editor shows
  the calls that the servers of this editor answered. Before, each log showed the calls of every
  server of the process.
- **D19. The control of a turn holds the work of the turn.** `AssistantTurnControl` is the runtime
  object of the turn, as `TaskGroupRuntime` is of a group. It gets the field `work`, a walk of the
  documents stops at it, and the end of the turn clears the field. Set aside: a part of the
  editor with the table, which needs one more type and the same clear at the end.
- **D20. The identifier of an assistant comes from the clock.** It tells the rows of the task list
  that the assistant started, and no view shows it. So it only has to differ from that of each
  other assistant, and the constructor, which has no editor, makes it from `time_ns()`. Set
  aside: a random name, because `Random` is a new dependency of the platform.
- **D21. The store of the task feed is a part of the editor.** `TaskFeed` makes its own store, and
  the wrapper `task` gives it as a part. A start takes the store of its editor, and the runtime of
  the execution and of the group keeps it, so a wait needs no editor. An entry names no editor,
  because each store has one. With no editor, a start makes a store of its own, and a caller with
  no window that drains while the task runs calls `drain_task_feed!(document)`, which drains the
  store that the start kept.
- **D22. The task list gives the identifier of a row.** `T3` is the third row of tasks of its
  list, as `S1` is the first search. The list counts its rows, and a closed row keeps its place,
  so no counter exists. A group gets its identifier when it joins the list, at its first start.
  So a group that did not start shows no identifier, where it showed one before. Set aside: a
  counter in the part, as the example `make_task_group_identifier(tasks)` of 2026-12-11 had it. A
  group of a window file is made before the editor and its parts exist, so two such groups would
  have the same identifier.
- **D23. A measure of the font files holds the fonts that it parsed** (proposed). `FontFileMeasure`
  has one field, a `FontStore`: a table from the path of a font file to the parsed font, or to
  `nothing` when the file is not installed. So `_TTF_CACHE` and `_FONT_AVAILABLE` both go. Each
  user of fonts has its own store: the projections of an editor share the measure of their
  builder, and a backend and a PDF writer have one of their own. Measured (2026-12-16): the parse
  of one font file takes 0.02 to 0.4 ms, and the parsed font takes 0.2 to 2 MB.
- **D24. No code makes a measure for itself** (proposed), so `compute_text_extent(text, font)`
  goes: each call names its measure. A `GraphicsText` keeps the measure that its projection placed
  it with (Open 8, answered by the owner: way B), so the hit test, the bounds, the layouts and the
  backends read it from the text and take no measure.
- **D25. Who makes a measure** (proposed): a function that opens a window (`run_application`,
  `make_application_window`, the window of `display`, and the windows of omnet), a wrapper of
  `build_editor` that gets no `measure` in its argument, a function that writes a picture
  or a document to a file, a workload, an example and a test. Three parts of the editor draw when
  nothing else does, so each makes its own: the safe mode, the busy bar of a held SDL window and
  the fault line of a video. All other code gets it from its caller, and a backend reads it from
  each text.
- **D26. The metric functions of a font take a measure** (proposed): `font_ascent(measure, font)`
  and the others, so math with a `FixedMeasure` is fixed as a whole. A `FixedMeasure` gives the
  half of its ascent as the x height, its ascent as the height of a capital, and its box as the
  ink of a glyph.
- **D27. The SDL values stay for Open 3** (proposed). `_font_cache` and `_text_texture_cache` hold
  handles of SDL, not parsed fonts, and `SDL_Quit` ends them for the whole process.
- **D28. A measure is closed to the generic readers of a document** (proposed). A text of a drawing
  is a document that a person can search, print and save, and its measure holds the bytes of the
  fonts. So a walk of the documents does not go into a measure (`is_walk_opaque`), a print of an
  object shows its type name alone, and a `.pred` file writes `measure = FontFileMeasure()`. A file
  can not say that two texts share a measure, so each text that it gives back has its own, up to
  2 MB for each text that is drawn.
- **D29. The indexes of the searches are a part of the tool set** (proposed). A `ToolSet` holds what
  its searches look in: the sections of the guides, the entries of its declared API and the stores of
  the meaning vectors, each made at its first use. `search_api(set, query)` and
  `search_guides(set, query)` are the searches. A call with no tool set makes one for that call and
  keeps nothing: it costs 14 ms for the 2,285 sections of the guides, 19 ms for the API of one module
  and 0.74 s for the whole surface (measured 2026-12-17). `read_guide_section` and the footer of a
  guide read the one guide that they name. The folder of the vector files and the wait for a build
  are keywords of `ToolSet`, so a test gives a folder to its own tool set. This also settles the
  folder in item L18-11 of `kernel-audit-fixes.md`.
- **D30. The view of a data frame keeps the function of its expression** (proposed). The view holds
  the last function that it compiled, with the text and the columns that it is for, and compiles
  again only when one of them changes. It is no computed cell, because a refresh moves
  `frame_version`, and a computation that reads the names of the columns would then compile at each
  refresh of a live frame. The columns that an expression reads come from its text alone, so a
  refresh compiles nothing.
- **D31. An assistant keeps the model backend that its turn made** (proposed), with the settings that
  it was made from: the backend, the key, the model and the context. The next turn uses it again when
  the settings are the same, and makes another one when a person changed them. So an Anthropic backend
  with no model name asks the Models API when it is made, and needs no cache of its own. A file and a
  duplicate do not keep the backend. Two assistants ask two times, each at its first turn.
- **D32. The projection of the cached images counts its images itself** (proposed), so the color of
  the next checker comes from the count of that projection.
- **D33. A default value of a theme is computed where it is read** (proposed). `@theme` writes a
  method of `make_theme_field_default(T, name)` from the declaration, so one default needs no theme.
  `get_theme_value`, `get_theme_values` and `compute_theme_defaults` take a theme type.
  `get_theme_defaults` is gone. No appearance (`nothing`) means no scale, the default colors and the
  default font roles, so no appearance at no scale exists. A default must read no other field of its
  theme, and none does. A constant is no home for the defaults: an `Inset`, a `Point2D` and a color
  theme hold cells, so a constant could change, and each reader would add an edge to a cell that all
  editors share.
- **D34. The field that offers the kinds keeps them** (proposed), in an `InsertionCandidates`. It
  computes them again when the loaded code changed, as the global table did. The holders are the
  insertion leaf, the form of the conversation that takes a document, the JSON insertion and the list
  of the elements. Each other caller asks one time and computes: the help, the add of an explorer
  entry, the Tab key. The tooltip of the button "+" of the explorer finds its kinds when the pointer
  rests on it, so a print of the explorer walks no module.
- **D35. One read of a `.pred` text holds the types that it found by their names** (proposed). The
  load of a set of files (`FileProject`) holds them for all its files, and one print holds them too.
  The read asks each loaded module for the one name, and builds no table of all names. It finds a
  function that a file may name from the methods of `is_pred_constructible`.

- **D36. The inventory of the mismatched writes is one call** (proposed).
  `collect_declared_type_mismatches(f)` runs `f` and answers the records of its writes, as
  `run_with_performance_counters(f)` binds its counters. It takes the place of
  `set_declared_type_check_mode!`, `get_declared_type_check_mode` and
  `clear_declared_type_mismatches!`, which no code called. The mode that checks nothing is gone.
- **D37. A binary has no check of the writers.** The owner: "in release mode we could omit this
  check, so it wouldn't even slow down there" (2026-12-17). The way is the one of the performance
  counters: the preference `cell_writer_check` of `ProjecturedKernel`, `true` by default, which the
  kernel reads when it compiles. `build_executable` writes `false` when it compiles a binary
  (proposed: the keyword `cell_writer_check` says another, and a package that runs from source with
  `compile = false` keeps the check).
- **D38. The editor of the REPL is a fact of the process.** The owner: "yes, keep the REPL editor
  as a documented global value" (2026-12-17). `display_in_editor(value)` finds the window of the
  call before it in `DisplayModule._SESSION`, under the lock `_SESSION_LOCK`. A process has one
  REPL, and the value only says where the REPL shows its values, so no other editor depends on it.
  Both values go to `PROJECTURED_PROCESS_STATE`, and the `__init__` of the display sets the session
  to `nothing`.
- **D39. Each message log has a store of its own, and one logger fills the stores of all editors**
  (proposed). The wrapper `message_log` makes the store with the feed. The global logger of Julia is
  the place that the process has for a logger, so the `MessageLogLogger` that stands there holds the
  stores that it fills. An editor that starts adds its store, and an editor that stops takes its
  store out; the last one puts the logger back that the capture replaced.
  `get_session_message_log_store` goes.
- **D40. The system clipboard is a part of the editor** (proposed), an `OsClipboard`, which holds the
  function that reads, the function that writes and the last write that it started. The wrapper
  `os_clipboard`, on by default, makes it, and `os_clipboard = clipboard` gives another one, such as
  a clipboard in memory of a test. `read_os_clipboard` and `write_os_clipboard!` take the keyword
  `editor`, as the getters of the logs do; with no editor they use a new `OsClipboard`.
  `set_os_clipboard_backend!` and `reset_os_clipboard_backend!` go. The order of the writes is the
  order of one editor: between two editors it is as between two programs.
- **D41. The programs that run in the terminals of an editor are a part of the editor** (proposed), a
  `TerminalPrograms`, which the wrapper `terminal_programs` makes, on by default. The end of the loop
  ends the programs, as the end of a tab does, as `language_server` does for its servers. The exit of
  the process can come with no end of the loop, so the part registers its own function with `atexit`
  when its first program starts.
- **D42. The SDL values belong to what draws with them** (proposed).
  - A renderer of SDL goes with the textures of the texts that it drew and with the open fonts that
    it draws them with, in one object (`SdlRenderer`). A window and an offscreen renderer each have
    one.
  - A backend has one set of open fonts (`SdlFonts`), for all its windows. An offscreen renderer has
    its own. Who has a set of fonts has one start of SDL_ttf, which counts them, and ends it with the
    set. An image of a document measures its size and draws with one set.
  - The pixels in one window unit of the last window that opened, and the held frames, are fields of
    the backend. The size of a display is asked for a backend.
  - Two values are new facts of the process, on `PROJECTURED_PROCESS_STATE` (proposed, found in the
    work). `_FONT_LIBRARY_LOCK` guards the open and the close of a font: SDL_ttf has one font
    library and one count of its starts in a process, with no lock of its own, and an offscreen
    render can run on another thread. `_PROBED_PIXELS_PER_WINDOW_UNIT` is what the first window of
    the process measured, beside the probed density: the density is probed once for a process, so
    without the units the first window of a second editor gets half its size on a Retina screen.

**The parts of step 5:**

1. **The check at a load.** `check_global_state` reads the modules of a loaded package and
   gives each value of the inventory. A value that is not on a list fails. The list of the
   values that stay (`PROJECTURED_PROCESS_STATE`: the facts of the process and the patterns)
   passes; the list of the values that a part removes (`PROJECTURED_GLOBAL_STATE_KNOWN`, each
   with its end and its part) gives one broken test for each value, as the list of step 1 does.
   The layering function of each test package calls it for its package and its example package.
   *Done (2026-12-10).* `check_global_state` and its self-test `test_global_state_checker`
   are in `test/kernel/layering/CheckGlobalState.jl`, and the lists of projectured in
   `ProjecturedGlobalState.jl` beside it. The 40 layering functions that call
   `check_projectured_top_level` call `check_projectured_global_state` too, and the umbrella
   part `test_global_state` of `ProjecturedTest` reads each loaded package that is not a test
   package. Found in the work:
   - A `Regex` and a `ScopedValue` do not count (a scoped value holds the binding of each
     task), and neither does a mutable struct whose fields are all `const`, such as
     `BackgroundSource`: it is mutable only to have an identity.
   - The search of the text misses a cache that `get!(() -> …, TABLE, key)` fills, because the
     table is not the first argument: `_FONT_AVAILABLE`, `_TTF_CACHE` and `_DECLARED_INDEX`
     are such caches. A wider search, a line that names the value and calls a function with a
     `!`, gave the ends of the list, read one by one where it found a read.
   - **The lists on `main`:** 577 values. 6 stay (`PROJECTURED_PROCESS_STATE`): the probes of
     the machine of the SDL backend and the replaced methods of AppKit, which its `__init__`
     resets. 571 are known: 193 data (part 3), 105 references (part 4), 220 values of the
     examples (part 5: 215 caches of `Example`, and `_STEP_CACHE`, `_BESIDE_TITLES`,
     `_LAZY_LIST_TITLES`, `EDITOR_DOMAINS` and `examples`, which the examples write), 30 values
     of a session with their locks and 15 caches (part 6), 1 fact of the process that no
     `__init__` resets (`_WARNED_UNAVAILABLE`, part 6), and 7 checks of the process with their
     locks (part 7).
2. **The types of D10**, with their tests, in the new layer 1.
   *Done (2026-12-10).* `source/kernel/immutable/` holds `ImmutableModule` and one fragment
   for each type; `test_immutable` tests them, and `documentation/package/kernel/immutable.md`
   is the guide. The kernel has 24 layers; `SEALING.md`, `ProjecturedKernel.jl`, the layering
   guard and the guides number them again, and `ProjecturedAll` has the alias
   `ImmutableModule`. The check of part 1 reads the items of the three types, and not the
   collection of Julia inside them. The suite of the kernel and `test_repository` gave 106
   parts, 1 fail: the time check of `test_kernel_frame_guards` (a ratio of 30.2 against a
   bound of 3.0 while 8 workers ran); alone it gives 13 pass, 0 fail.
3. **The data:** the 170 tables, lists and sets with no write, and the 25 of the examples, get
   a type of D10 or a tuple. A write that the search missed fails in the suites.
   *Done (2026-12-11).* The 192 data values of the list got a type of D10 or a tuple, in about
   190 files. `_DECLARED_INDEX` is a cache that `get!` fills, so it moved to part 6. Found in
   the work:
   - A value of a type that can not change can hold a list in a field. `StandIn.keeps`,
     `StandIn.named_by` and `SourceOffer.patches` are tuples now, because the builder does not
     depend on the kernel; `SearchQuestion.expected` is an `ImmutableList{String}`; the fields
     of `GesturePattern.modifiers`, `TablePalette`, `ResultCodes`, `StreamWindow` and
     `_TableHeaderLevels` hold types of D10. `_VECTOR_PROTOCOL` holds the names in `Base`, and
     `@forward_vector_protocol` makes the expressions.
   - Julia converts a vector only to an `Array` type. So `ImmutableList` got a `convert` from a
     vector, and a field or an item of the type `ImmutableList{T}` takes a vector.
   - A signature that names a concrete collection does not take the type of D10:
     `_binary_operator(token, level::Set{Symbol})` of the math parser takes an
     `AbstractSet{Symbol}` now. The suites found no other.
   - A `DateFormat` is a mutable struct, so `_RESEARCH_TIME_FORMAT` and
     `_WORKFLOW_TIME_FORMAT` hold the text of the format.
   - The lists after the part: 389 known values (228 of the examples, 107 references, 30 of a
     session, 16 caches, 1 fact of the process, 7 checks) and the 6 that stay. Ten values now
     show the part inside them: the 8 lists of examples hold an `Example` with its cache
     (part 5), and the two prefixes of the terminal hold reference steps (part 4).
4. **The references:** the 105 constants in their cell form get the `IC…` form.
   *Done (2026-12-11), in the three forms of D14.* 88 step values in 38 files take the `IC`
   form, and `_get_child_steps` and `_get_side_steps` of the explorer, which make only such
   constants, make it too. 16 paths and the two notes of the frame statistics are functions
   `_make_…()`. The fields of `Inset` take any cell, and `inset_default` holds four
   `ImmutableCell`s. Found in the work:
   - A method on an alias that `@document` makes must come after the `@document` form: a
     method above it lands on a function of the same name, which the alias then replaces.
   - A type parameter on `Inset` breaks a field of a projection of the type `Inset`: the field
     takes only a cell of that exact type.
   - The lists after the part: 282 known values and the 6 that stay. The suites of the kernel,
     the platform, the data frames, git, Julia and the workflow, with the integration of the
     umbrella, gave 566 parts: 0 fail, 0 error.
5. **The example cache:** `Example` keeps no built document; a test that needs the same
   document twice keeps it in a local variable.
   *Done (2026-12-11).* `example.document` and `example.projection` call the functions of the
   example at each read. Found in the work:
   - `catalog` makes one step cache for each call and gives it to `path_sequences`,
     `_text_sequence` and `_atom_examples`.
   - The titles of the beside and lazy list examples are session documents of the editor
     (`BesideTitles`, `LazyListTitles`), which `get_session_document!` gives.
   - `EDITOR_DOMAINS` is an `ImmutableTable`, and `examples` an `ImmutableList{Example}`.
   - The initial selection of a `LiveExample` is a function of the document. The timed
     operation of `json_select_and_edit_live` is `_make_select_and_edit_operation`, which types
     its path against a fresh example document: a playback in a window gives the screen
     document, and reroots the operation itself.
   - `run_example` has no keyword `reset`: each run starts from a fresh document, and the
     debugging guide says so.
   - `test_reactive_surface` and `test_tree_navigation` keep the document in a local variable.
   - The lists after the part: 54 known values (30 of a session, 16 caches, 7 checks, 1 fact of
     the process) and the 6 that stay. The suites of the kernel, the platform and the video,
     with the integration of the umbrella, gave 521 parts: 0 fail, 0 error.
6. **The state of a session and the caches** move to the editor (D11), with their locks. The
   SDL values follow part 1 of `sdl-per-editor-state.md`.
   *Found before the work (2026-12-11),* from a read of each reader and writer:
   - The editor is in reach of these values, so they move as D11 says:
     `_SESSION_DOCUMENTS_LOCK` (a field of the editor) and `_EVALUATOR_SESSIONS` (a document of
     the session). The mock editor of the evaluator tests keeps session documents of its own.
     `_WARNED_UNAVAILABLE` is a fact of the process, and the `__init__` of the adaptagrams
     adapter resets it (D5).
   - **Open 5.** `_TURN_WORKS` can be a document of the session too, but 30 test files give a
     `NamedTuple` with `document` and `tools` as the editor, and a session document needs a
     real editor: in the platform and MCP tests, 70 errors. The tests can give a real editor,
     or a test type that keeps session documents.
   - **Open 1.** 13 caches are read where no editor is in reach: the parsed fonts
     (`_TTF_CACHE`, `_FONT_AVAILABLE`), the default values of a theme (`_THEME_DEFAULTS`, a
     field default of a projection), `_UNIT_APPEARANCE`, the searches over the loaded types
     (`_CANDIDATE_CACHE`, `_CONCRETE_CACHE`, `_PRED_NAMES`), `_EXPRESSION_FUNCTIONS`,
     `_NEWEST_MODELS`, `_checker_counter`, and the indexes of the tools (`_API_INDEX`,
     `_DECLARED_INDEX`, `_GUIDE_INDEX`; a tool call has the editor, a direct call does not).
     Six values of a session have the same problem: the counters of the names
     (`_ASSISTANT_COUNT`, `_TASK_GROUP_COUNT`, `_OUTPUT_FILE_COUNT`) and the stores
     `SESSION_TASK_FEED_STORE`, `_SESSION_MCP_LOG_STORE` and `_SESSION_OUTPUT_FOLDER`, which a
     constructor with no editor reads. The code can find an editor only through the scoped
     value of the running evaluation (`find_evaluation_editor()`), or through a new argument.
     The loop, each frame (`run_frame!`) and the first print bind that value. A value can not
     move into the object that uses it in each case: `FontFileMeasure` holds no font, because
     each call names its font.
   - **Open 2.** Some values are one for the process by their nature: `DisplayModule._SESSION`
     holds the editor that the REPL finds; the logger of Julia fills the message log store from
     any task; the system clipboard is one (`_READER`, `_WRITER`, the chain of writes); the
     `atexit` hook ends the process groups of `_RUNNING_GROUPS` at the exit of the process.
   - **Open 3.** Part 1 of `sdl-per-editor-state.md` keeps `_font_cache` and
     `_text_texture_cache` in the process, as the carve-out of `PAR-PER-EDITOR-STATE` allows,
     and names neither `_HELD_FRAMES` nor `_LAST_PIXELS_PER_WINDOW_UNIT`. D11 removes the
     carve-out. `_HELD_FRAMES` has one entry for each backend, so it can be a field of
     `SdlBackend`, but its type is defined after the backend.
   - *The check of composition (2026-12-11).* The owner: the editor is built from parts, not
     the other way around (section 8). A part owns its state. The builder makes the part and
     gives it to the editor and to the code that uses it. No code looks for the editor to find
     its state, and no code makes a part at its first use. A read of each reader and writer of
     the 19 values of Open 1 and of the 29 calls of `get_session_document!` gave four groups:
     - **An object that the builder makes is in reach, so the builder gives the part to it:**
       - the parsed fonts (`_TTF_CACHE`, `_FONT_AVAILABLE`): a font store in `FontFileMeasure`,
         in the SDL and web backends, and in the page context of the PDF writer. The metric
         functions `font_x_height` and the others take the measure of `MathConfig`. The 60
         places that write `FontFileMeasure()`, most of them default arguments, get the measure
         from their caller;
       - `_EXPRESSION_FUNCTIONS`: the data frame view; `_NEWEST_MODELS`: the model of the
         assistant; `_checker_counter`: its projection;
       - the indexes of the tools (`_API_INDEX`, `_DECLARED_INDEX`, `_GUIDE_INDEX`): the
         `ToolSet`, and the lookup functions that the evaluator binds in the scratch module;
       - the stores of the tasks (`SESSION_TASK_FEED_STORE`, `_OUTPUT_FILE_COUNT`,
         `_SESSION_OUTPUT_FOLDER`): the `TaskFeed`, and the runtime of a task group;
       - `_SESSION_MCP_LOG_STORE`: the `McpServer` and the `McpLogFeed`;
       - the start steps, the stop steps and the feeds of the wrappers `language_server`,
         `gesture_log`, `fault_log`, `assistant_list`, `message_log`, `mcp_log`,
         `frame_statistics` and `background_work`: the wrapper makes the part and captures it;
       - the stop button of an evaluation form: the projection holds the evaluator, and the
         action captures it.
     - **A part of the kernel.** The background work store, the background demands and the
       window layers have types of the kernel, so they are fields of the editor, as `faults` is.
     - **A value of the loaded code or of a type, with no content of a session:**
       `_THEME_DEFAULTS`, `_UNIT_APPEARANCE`, `_CANDIDATE_CACHE`, `_CONCRETE_CACHE` and
       `_PRED_NAMES`. Some readers have nothing: a projection constructor with no theme, the print
       of an insertion leaf, the parse of a `.pred` text. These values need no part if the code
       computes them at each use. Open: the cost of the three searches over the loaded types at
       each use.
     - **Only the editor.** Four kinds of entry give the code nothing but the editor or the
       document:
       1. A key binding on a document type (`@gestures`) makes its operation from the document
          alone. Example: Enter in the evaluator makes `EvaluateSelectedFormOperation`, which
          needs the session of the evaluator.
       2. `acquire_document!(editor, document)`, which a pane calls for each document that it
          shows: the language servers, the open files, the holders of a document, the formulas.
       3. A document made from its type (`make_insertion_document(::Type{T})`, for example a tab
          of the message log; 11 methods read a session document) or from a saved file
          (`make_pred_document`): the logs and the lists of the session, and the counters of the
          names of the assistants and the task groups.
       4. Code that a person types in the evaluator or the REPL: the task verbs, `open_file!`,
          `find_explorer_content`.

       Kinds 3 and 4 do not get the editor as an argument. They find it through the scoped
       value of the evaluation (`find_evaluation_editor()`).
   - *The work of part 6, in this order (2026-12-11), each with its own commit and its tests:*
     - [x] 6.1 The parts of the editor (D15): the field `parts`, `get_editor_part`, the kernel
       types as fields of the editor, and the new wrappers. Each of the 29 calls of
       `get_session_document!` moves: to a capture where an object of the builder is in reach,
       or to `get_editor_part` for the four kinds. A test that gives a fake editor gives its
       parts (Open 5).
       *Facts of the work (2026-12-11):*
       - The code that makes the editor gives the parts: `build_editor` the parts that its
         wrappers add (`add_editor_part!(parts::EditorParts, part)`), and a caller of
         `make_editor` or `Editor` the keyword `parts`. The first print sees them. Nothing adds
         a part later. 137 test files and the gallery, the playback and some examples make an
         editor with `make_editor` or `Editor`, so D15 takes this keyword in place of "only
         `build_editor` writes it".
       - The editor finds a part with `isa`: the type of a `@document` is parametric, so a
         part of `MessageLog` has the type `MessageLog{…}`. `parts` is a `Vector{Any}`, with at
         most one part for each name of a type.
       - `find_editor_part(editor, T)` answers `nothing` when the editor has no such part, and
         for an object that is no editor. Each reader of a part reads it with
         `get_editor_part`, which throws when an `Editor` has no such part (Open 6, way A). With
         no editor at all, a getter of the session answers a new document that nothing keeps;
         the holders of a document count nothing for the stand-in of a test that is no
         `Editor`. Only the explorer of the application reads with `find_editor_part`: it
         shows the entries of the session that the editor has.
       - A feed of a log makes its own log, and its wrapper gives that log as a part:
         `MessageLogFeed`, `McpLogFeed`, `BackgroundWorkFeed` and `FrameStatisticsFeed`. Their
         field of the log is never `nothing`.
       - The wrapper `task` takes `(; list)`, as `gesture_log` takes `(; log)`; else it takes
         the list that a tab of the window shows, or a new one. The campaign window of omnet
         gives its list there, and `fill_campaign_explorer_content!` has no keyword `tasks`.
       - New wrappers that are on by default: `evaluator`, `explorer`, `document_release`,
         `open_files`, `workspace_files`, `formulas`, `workflows` (after `open_files`, whose
         list it reads with `find_editor_part(parts::EditorParts, T)`); in the example package
         `show_beside` and `lazy_lists`; in omnet `legacy_test_files` and `run_details`.
       - The stop button of an evaluation form reads the session as a part: the projection of
         a form is made by a table of types, which no builder reaches.
       - The kernel types are fields of the editor: `background_demands`,
         `background_work_store` and `window_layers`. Their types come before the `Editor`
         struct: the data of the background cells in the new fragment
         `BackgroundCellState.jl`, and `WindowLayers` in `Editor.jl`.
       - The kernel suite: 92 parts, 1 fail in `test_editor_timer` (the first wait of the loop
         was not bounded by the timer). The part passes three times alone, so it fails only
         under the load of the suite.
       - The platform suite: 306 parts, 17 with faults, about 60 checks. Each of the 17 makes
         an editor with a plain `make_editor` or `Editor`, so no wrapper runs and the editor has
         no part. A session getter then answers a new object that nothing keeps, where the test
         reads the object of a feed, of a tab or of a verb; or `get_editor_part` throws. The
         gallery (`_make_window_scene_editor`) has the same fault: Enter in an evaluator and the
         formulas of a sheet throw. It also copies the feeds of the default wrappers by hand. So
         the rule "a getter answers a new document that nothing keeps" is wrong where two places
         must share one object. Open 6, answered by the owner: way A (section 8). The same cause gives faults in
         `test_formula` (2 errors and 1 timeout in 12 parts) and in `test_workflow` (2 of 10
         parts); `test_languageserver` passes (4 parts, 117 pass).
       - The work of way A: the 13 session getters read with `get_editor_part`, and make a new
         document only with no editor. The holders of a document read with `get_editor_part`
         for an `Editor`. The wrapper `workflows` fails when the wrapper `open_files` is off.
         The gallery (`_make_window_scene_editor`) calls `build_editor` with the default
         wrappers that make a window scene off (`_WINDOW_SCENE_WRAPPERS_OFF`: `window`,
         `tooltip`, `context_menu`, `tabs`, `focus_cycling`, `appearance`, `settings`), so it
         gets the parts, the feeds and the steps of the other default wrappers and copies no
         feed by hand. In omnet the test helper `_make_ide_test_editor` and the study recording
         give the root section of the explorer and the task list as parts. A test editor and a
         fake editor give the parts that their code reads. A name of a log or a list typed into
         a tab of an editor whose wrapper is off, such as `assistants` with `assistant_list`
         off, is an error, where it gave a new document that nothing filled.
       - After the strict getters: the platform suite has 20 parts with faults (52 errors, 20
         fails), all from a test editor with no part; `test_formula` 2 errors, `test_workflow`
         6 errors.
       - The tests of the 14 packages above the platform whose tests make an editor: faults in
         8 parts of the umbrella, 1 of Git and 1 of Pivot, all from a test editor with no part.
         There are two causes:
         1. At the end of each turn, an assistant reads the task list of its editor
            (`_find_turn_task_groups`). So an editor that runs a turn of an assistant needs a
            `TaskGroupList` part.
         2. Seven tests called `build_editor` over the window of `make_application_window`. They
            wrapped the window two times and dropped the parts of the first wrap, so
            `start_application!` found no message log. They now build as `run_application`
            does: `make_application_document`, then `build_editor` with
            `make_application_wrappers`. `ScrollWorkTest` still builds over
            `make_application_window`: it passes, and it runs no `start_application!`.

         After the fixes, all parts of these packages pass.
       - The omnet suites: the campaign window failed at its start, because its explorer read
         the logs strictly and `run_campaign_window` turns on no log wrapper. The explorer now
         leaves out a document of the session that the editor does not have (D16).
       - A review of the source found four more faults, now fixed:
         1. Two tools (`tool/assistant/rehearsal.jl`, `tool/video/rehearse_assistant.jl`) and
            the study recording of omnet made an editor with no parts. They now give the parts
            of `make_application_window`, or the holders and the open files.
         2. The evaluator session took the observers of the tools of the editor in a start step,
            and `make_application_window` runs none. The evaluation of a form now shares them.
         3. The wrapper `formulas` made the scratch module of the formulas at each build. An
            evaluation into a new module during the precompile of a package is an error, and a
            workload of a package builds editors. The first formula job now makes the module.
         4. Some docstrings named the removed mechanism ("session document").

         `play_live!(document, …)` makes an editor with no parts. Its one caller plays examples
         that read no part, so it gets no keyword `parts` until a caller needs one.
       - The land run of the 12 suites that the branch changes (2026-12-11, fresh workers, 57
         minutes): 619 parts, each `done`; 3 fail and 2 error in 5 parts.
         1. `test_catalog_clicks(other domains)`: a click into the example `explorer` throws "The
            editor has no part of type AssistantList". The `+` menu of the explorer makes the
            document of each kind when it builds its items (`_make_add_menu_operation`), and the
            table of keys of the explorer builds the menu for `Insert`. The click test builds its
            editor with the default wrappers, and `assistant_list` is off by default. A window of
            a user with that wrapper off, such as the campaign window of omnet, gives the same
            error. Before 6.1, the build of the menu made an assistant list in the editor. Open
            7, answered by the owner: way 1 (section 8). `TaskGroupList` and `AssistantList`
            answer `true` to `is_session_explorer_entry_type`, as `WorkflowList` does, and
            `_collect_entry_kinds` leaves out such a kind when the editor of the evaluation has
            no part of its type. The menu and the tooltip of `+` read that function. With no
            editor, each kind is there.
         2. `test_sdl_workload`: an Unexpected Pass of its marker. The test package of SDL starts
            SDL in its `__init__`, and a part that quits SDL before it in the same worker shuts
            the event queue down. In the land run the part ran alone in its worker, so the push
            worked. After `test_native_window` in one worker, the part gave its two broken
            checks again. The part now starts SDL itself, and both markers are plain checks:
            7 pass in that order.
         3. Checks of a time under the load of the run: `test_assistant_stream` (7.0 ms, the
            bound is 5 ms), `test_window_frame_guards` (a ratio of 3.04, the bound is 3.0) and
            `test_semantic_tokens` (no answer of the language server in 30 s). The first two pass
            in one worker with no other test job. Alone, `test_semantic_tokens` failed in the
            restart of clangd, as a run of another branch did on 2026-12-05.
       - The run of all suites but ODBC and Tulip, after the rebase on `main` 3507900bd and the
         fix of Open 7 (2026-12-16, fresh workers, 65 minutes): 804 parts, each `done`; 9 fail
         and 2 error in 5 parts. None comes from 6.1. Four have their cause in the test, and
         the test is corrected:
         1. `test_mcp_tools` is in `test_mcp` and in `test_integration`. Two workers ran it at
            the same time, and both took port 20000. The system now chooses the port.
         2. `test_semantic_tokens`: clangd can drop a SIGTERM that comes just after an answer,
            while its main thread goes back to its read (1 of 12 tries of a probe; the process
            then sleeps in the read with no pending signal). The test now sends a SIGKILL.
         3. `test_editor_timer`: in a new process the first frame compiles, and can take longer
            than the timer of 0.5 s. The test now runs its steps once before it measures.

         After that, the four parts pass in four runs. The fifth, `test_kernel_frame_guards`
         (a ratio of 17.6, the bound is 3.0), passes three times alone, so it fails only under
         the load of the run.
       - The omnet suites `test_ide` and `test_legacy` (2026-12-16, fresh workers): 165 parts,
         each `done`; 6432 pass, 0 fail, 0 error.
     - [x] 6.2 The stores and the counters of a session: the store of the task feed, the folder
       and the count of the output files, the store of the MCP log, the counters of the names of
       the assistants and the task groups, and `_TURN_WORKS`.
       *Done on the branch `top-level-stores` of both repositories (2026-12-16), with D17 to D22.*
       The list of the known values lost 8 lines. Found in the work:
       - The check of `test_assistant_work` compared the identifier of an assistant with the form
         `A` and a number. It now checks that two assistants differ (D20).
       - A start had a keyword for a store at first. `drain_task_feed!(document)` made it
         needless, so the starts have no such keyword (D21). The verb `wait_for_run_card!` of
         omnet uses the same form, so it names no editor for the drain.
       - A test editor that starts tasks gives `TaskFeedStore()` as a part, beside
         `TaskGroupList()`. An editor with no store answers with the error of `get_editor_part`.
       - **What a person sees:** a group that did not start shows no identifier, and the MCP log
         shows only the calls that its editor answered.
       - The suites of the changed packages and test files (2026-12-16, fresh workers):
         `test_platform`, `test_mcp`, `test_kernel`, `test_integration` and `test_repository`, 525
         parts, each `done`, 0 fail, 0 error. The omnet suites `test_ide` and `test_legacy`: 165
         parts, each `done`, 6429 pass, 0 fail, 0 error.
       - The CI run of the push of 6.1 is red in one job: the self test of `tool/agent-record`
         reads the group of a command, and a runner of GitHub starts no command in a group of the
         service. The self test now leaves out those checks there. The fault came here with a copy
         of the tool whose start in a group fails, and the corrected self test passes in both forms.
     - [x] 6.3 The fonts: a font store in `FontFileMeasure`, and the measure as a field of each
       text.
       *Done on the branch `top-level-fonts` of both repositories (2026-12-16), with D23 to D28.*
       The list of the known values lost 2 lines, `_TTF_CACHE` and `_FONT_AVAILABLE`. Found in
       the work:
       - **What a person sees:** nothing changes. The pictures of the 142 examples of
         `ProjecturedExample`, drawn by SDL with `main` 56c67257a and with the branch, are the
         same byte for byte.
       - The SDL and web backends have no measure of their own: they read it from each text. The
         cache of the SDL textures has the measure in its key. The PDF writer keeps a `FontStore`
         for the files that it embeds.
       - Types that measured nothing had a field `measure` (the window shell, the context menu,
         and the rows of the notebook of omnet). It is gone.
       - A test that makes a measure for each of 2,000 texts needs more than 4 GB, because each
         measure parses its fonts. So a code makes one measure for all its texts, and the
         docstring of `FontFileMeasure` says so.
       - A test helper that walks every field of a drawn tree reached the table of the fonts. It
         now leaves out the field `measure`.
       - A text with its measure broke three generic readers, and no test of the platform showed it:
         two parts of omnet did, with more than 8 GB. A search of one drawn text stopped at its
         bound of 100,000 visits inside the fonts, a print of the whole output printed the bytes of
         the fonts, and a `.pred` file refused a drawing that holds a text. D28 corrects them, and
         each has a test in the platform suite now.
       - The ink check of the layout rules tried two measures for each text. It now prints with the
         font files, the measure of the screen. This showed that a select lower than 16 pixels did
         not cut its chevron; it now cuts it at its box.
       - The demos and the example projections keep a default measure.
       - The tests: the platform suite, 306 parts, 245,455 pass; the suites of kernel, math, chart,
         sequence chart, SDL, web, PDF, video, pivot and data frames, 180 parts, of which 179 pass;
         the integration and repository suites, 123 parts, 3,342,335 pass;
         the five suites of omnet, 252 parts, pass, two of them after D28 and a correction of a test
         walker. `test_supervised_runs` of the kernel fails on this machine, because VS Code holds
         65,324 of the 65,536 inotify watches and Revise gets none (`ENOSPC`); it needs the higher
         limit and no code of the branch.
     - [x] 6.4 The caches that an object of the builder can hold: the indexes of the tools, the
       functions of the data frame expressions, the newest models, the checker counter.
       *Done on the branch (2026-12-17), D29 to D32.* The 13 values of the list are gone. Found in
       the work:
       - Each search of the source has a tool set. Only tests and measurements called a search
         without one.
       - The code of a model in a window that declares no API called the plain `search_api`, with no
         meaning model. It now calls the search of its tool set, as with a declaration. So the five
         lookup functions of the scratch module are the same in both cases.
       - Two tool sets that name one meaning model each read its vector file, as two processes do. A
         text that both compute is in the file twice, and the later record counts.
       - A refresh of a data frame view compiled the expression only to learn which columns it reads.
         It now parses the text for that.
       - An expression that parses but does not compile, such as `(const limit = 1; id > limit)`,
         gave an exception in the computation of the rows. It now gives its reason in the bar.
       - A test of omnet, which runs only on request (`test_campaign_verbs`), gave the searches a
         keyword `modules` that they do not take. It now gives the tool set.
       - The tests: projectured (kernel, data frames, Anthropic, MCP, platform): 425 parts done,
         252,421 pass, 74 broken. Only `test_supervised_runs` fails, with 10 fails and 1 error: an editor
         of this machine holds 65,306 of its 65,536 file watches. The suite `integration` and the
         suite `repository`: 123 parts done, 3,342,345 pass, 0 fail, 0 error, 3,688 broken.
         omnet, `test_ide`: 51 parts done, 2,788 pass, 0 fail, 0 error, 46 broken.
     - [x] 6.5 The values of the loaded code and of a type: measure the cost of each at each use;
       then a computation at each use, or a part, as the numbers show.
       *Measured (2026-12-17), with all packages loaded and after the first call compiled the code:*

       | What | Time of one use with no table |
       | --- | --- |
       | one default of a theme | a few µs |
       | all defaults of one theme, with a theme and an appearance made | 30 to 790 µs |
       | `Appearance()` | 28 µs |
       | the candidates of `Document` | 24 ms |
       | the concrete subtypes of `Projection` | 13 ms |
       | the table of all names that a file may use (2,163 names) | 49 ms |
       | the list of the loaded modules (301) | 11 ms |
       | one name in each loaded module | 8 to 13 µs |

       A whole theme, or a whole color theme, made at each read was too slow: the projection of a
       window took 785 ms in place of 168 ms, because it has about 7,700 style fields. So `@theme`
       writes the default of each field (D33). The projection of a window then took 96 ms at least
       (median 109 ms), and with the old table 126 ms (median 142 ms), under equal conditions.

       So the defaults of a theme are a computation at each read (D33). The candidates are asked at
       each key, so the field keeps them (D34). The names are asked at each call in a file, and a load
       of a study can read 40 files, so one load keeps them (D35).

       *Done on the branch (2026-12-17), D33 to D35.* The 7 values of the list are gone. Found in
       the work:
       - The marker `section(…)` on a Markdown page always gave an error, because the list of its
         blocks had a wrong element type. No suite ran its test. It works now, with a check.
       - Two tests were in no suite, `test_file_project` and `test_marker_vocabulary`. They run in
         `test_documents` now.
       - A print of an empty insertion walked all modules. It now takes no candidates for an empty
         text, and a test checks this.
       - The list of the loaded modules held `Main` two times.
       - The rule PAR-PER-EDITOR-STATE allowed a cache for the process. It now says that a cache
         belongs to the object that uses it, and that a fact of the process stays in the process.
       - A new test, `test_theme_defaults`, compares each default of each loaded theme with the value
         of a theme that is made.
       - A style field with a theme at no scale gives the inset of that theme, and no copy of it. So
         the walk of `test_printers` counts 68 fewer cells in each example with a widget: 17 insets
         that were copies, with 4 cells each. No drawn value changed.
       - The tests: projectured (kernel, platform, JSON, Julia, SQL, Markdown, chart, sequence chart,
         research, data frames): 505 parts done. Two JSON parts failed, because the JSON view called
         two old signatures. The JSON suite passes after the correction: 23 parts, 1,447 pass. Only
         `test_supervised_runs` fails, with 10 fails and 1 error, because of the file watches of this
         machine (part 6.4). The suites `integration` and `repository`: 126 parts done, 3,338,327 pass,
         0 fail, 0 error, 3,690 broken. The four suites of omnet (presentation,
         qtenv, IDE, legacy): 252 parts done, 879,811 pass, 0 fail, 0 error, 302 broken. One of these
         parts, `test_parallel_sim_dashboard_panel`, passes only with 4 threads for each worker: with
         2 threads the two workers of the parallel engine can hold both, and the test waits forever.
     - **Open 8** (part 6.3). A projection measures a text to place it. Later code measures the
       same text again: the hit test, the bounds of a repaint, the layouts and the window
       placement, for its box, and the three backends, for the place of each glyph. That code
       makes a new `FontFileMeasure()` each time, which is cheap only because the parsed fonts
       are global. When the measure holds them, the later code must get the measure from
       somewhere.
       - *Way A:* as an argument. `hit_element_at(canvas, x, y, measure)`, and each layout, the
         tables, the navigator, the screen and the passing of an event to a child
         (`read_child_event`) get a measure. Each backend has a measure of its own. A drawn text
         stays plain data.
       - *Way B:* the text keeps the measure that its projection placed it with, as a field beside
         its font: `GraphicsText(text, x, y; font, measure)`. The later code reads it from the
         text, so the hit test, the layouts and the backends need no argument and no measure of
         their own, and a text is hit and drawn exactly as it was placed. A text that a person or
         an assistant writes by hand must name a measure.
       - The assistant recommended way B: the projection knew the measure when it made the text.
         The owner chose way B (2026-12-16, section 8).
     - [x] 6.6 The last 13 values (Open 2 and Open 3), by D38 to D42, after part 7: the editor of
       the REPL, the message log, the system clipboard, the programs of the terminals, and the four
       values of SDL.
       *Found before the work (2026-12-17),* from a read of each reader and writer:
       - Two editors share one capture of the logger: the second one installs nothing, because the
         logger is a capture already. When the first editor stops, the second one gets no more
         messages, and when both stopped, the capture stays. A small script with the code of
         `MessageLogStore.jl` and `MessageLogCapture.jl` shows both.
       - No step ends the programs of the terminals when the loop of an editor ends and the process
         goes on, as in a REPL. They run until the process ends.
       *Done on the branch (2026-12-17), with D38 to D42.* `PROJECTURED_GLOBAL_STATE_KNOWN` is empty.
       Found in the work:
       - The file init of `AdaptagramsLayout.jl`, from part 6.1, was not on
         `PROJECTURED_PROCESS_INITS`, so `test_top_level` of `ProjecturedTest` failed on `main`. The
         entry is on the list now. The CI does not run this part: it runs `test_integration` and
         `test_repository`.
       - The fonts of a window stay open as long as its backend, and the fonts of a video as long as
         the recording. An image opens its fonts each time, so it costs more. `write_image` of a
         document with 4 fonts, at a width of 300 pixels: 0.39 ms on `main` and 1.47 ms on the branch
         with 4 texts, 3.43 ms and 4.93 ms with 40 texts (the median of 200 images, in one process).
       - The test of the joined inputs needed an SDL session that another part started. It starts SDL
         itself now.
       - A button of omnet that copies a text gives its editor to `write_os_clipboard!`. With no
         editor, the text goes to the system clipboard and not to the clipboard of a test.
       - A terminal needs an editor with the part `TerminalPrograms`. The test of the sign-in of an
         agent gave it a tuple in place of an editor. It makes an editor now.
       - The tests: the kernel, platform, SDL, video, integration and repository suites of projectured:
         558 parts, 3,586,513 pass, 0 fail, 1 error, 3,742 broken. The error was the test of the
         sign-in, and the part passes after the correction. The builder suite: 665 pass, 0 fail,
         0 error, 2 broken. The legacy and IDE suites of omnet: 166 parts, 6,525 pass, 0 fail,
         15 errors, 189 broken. The errors had one cause, a wrong name in a helper of the tests, and
         the parts pass after the correction: 318 pass, 0 fail, 0 error.
     - Open 2 and Open 3 are answered by D38 to D42. Open 4 is answered in part 7.
7. **The checks of the process** become scoped values (D12).
   *Found before the work (2026-12-11):*
   - The check of a declared type fits D12: only a person or a tool sets its mode, and the
     default is `:throw`.
   - **Open 4.** The check of the writer of a cell is not a check for the tests: the loop of
     each editor adds its task (`add_cell_writer!`), and the editor takes the foreign writes in
     each frame and records each one as a fault (`FaultBarriers.jl`). A scoped value that the
     loop binds checks only the tasks that start inside the loop, and the check at each write
     of a reactive cell reads it.
     *The trial (2026-12-17), on the yes of the owner to build it on a branch.* The readers of a
     cell lead to the editor, so no list is global. Each editor owns a `CellWriterCheck` with its
     tasks and with the writes that it found. The editor prints inside the fault scope of that
     check, and a fault barrier of the print answers the same check. A write asks the readers of
     its cell, and behind a reader that no print made, its readers, at most 64 in all.
     - The example of the REPL is found: a task that is older than the loop writes the document.
       A test runs it with a loop on a task of its own.
     - A probe ran the list of `main` beside the new check. In the kernel and platform suites,
       476,571 of 479,713 writes and computations of an owner led to its editor, and the rest are
       cells that no print reads. In `test_ide` of omnet, 635,788 of 724,020 did; 2 more had a
       print behind more than 64 readers.
     - In `test_ide`, the list reports 628 writes of tasks that are no owner, and each is a false
       alarm: the task printed a private text, which no window reads. The new check reports none.
     - The cost, on an owner: a write takes 73 ns in place of 45 ns, and a computation 113 ns in
       place of 112 ns (minimum of 300 rounds, 3 processes each). The frames of a JSON and of a
       Markdown window at 300 entries have the same minimum times: a key that types a character
       5.67 ms against 5.66 ms, and 1 % more allocated bytes.
     - What it does not find: a write of a cell that no print reads, such as a part that the
       window does not show. The list found it when any computation read the cell.
     - The owner chose this form (2026-12-17, section 8), and the sealed file `CellModule.jl`
       exports `CellWriterCheck` and `get_cell_writer_check` with the word of the owner.
   *Done on the branch (2026-12-17), with D36 and D37.* The 7 values of the list are gone. Found in
   the work:
   - Each check of the process had a caller of its own kind. The writer check belongs to an editor,
     and the inventory of the declared types belongs to one call.
   - The test of omnet for a watched run had no print that reads the view, so the new check would
     find nothing there. It makes the readout of the window in the scope of the check, and it first
     proves that the check finds a write of another task. The test of the parser makes the parse in
     the scope of a check.
   - With the preference off, a write takes 65 ns, and with it on 89 ns (the median of 8 processes
     each, with the two reads of the clock in both numbers).
   - The tests: the kernel, platform and builder suites: 404 parts done, 247,324 pass, 0 fail,
     0 error, 61 broken. The presentation and legacy suites of omnet: 200 parts done, 876,985
     pass, 0 fail, 0 error, 256 broken. The build test of omnet: 91 pass, 1 broken. `test_ide` of
     omnet ran with the trial: no part failed.
8. **Omnet** — *done* (2026-12-17, omnet-julia `main` c4e22a12c): step 5 of the plan of omnet.

### Step 6. The list of the guard is empty

- The forms that stay are those of D1 and the `__init__` functions of D5.
- The documents of `documentation/` say the rule and the form of a table (D3).

*Done (2026-12-17).* The sources had no form on the list
any more. The list held 12 forms of test files, which the guard reads since `main` 74cd6ad58. The
decisions here are proposals of the assistant:

- **D43. A guard and its script are two files** (proposed). Each of the six files of `test/suite/`
  was a file of a package and a script, so it ended with a condition on `PROGRAM_FILE`, and four
  began with a condition on `KnownViolations.jl`: 10 forms. The functions are now in
  `test/projectured/guard/`, and `test/suite/` holds the scripts, which no package loads. The
  command `julia test/suite/naming.jl` and the job of CI stay as they are. The alternative was one
  function for each guard and a longer command. With it, the old command would do nothing and end
  with no error, so a person would read a check that did not run as a pass.
- **D44. The umbrella test package exports only its own tests** (proposed). One loop gave it a
  constant for each of the 106 modules of `ProjecturedAll`. The test files use 19 of them, and a
  written line gives each one, so the loop left with no new line. A second loop exported the 2,349
  names of 24 lower test packages again. D8 removed such a namespace from the sources, and
  `use_every_module!()` gives a session these names, so the loop left. `CONTRIBUTING.md` and the
  setup guide start a session with `using ProjecturedREPL; use_every_module!()`.
- The four guards that have a list of known violations read `split_known_violations` of
  `ProjecturedKernelTest`. Before, `ProjecturedTest` held a second copy of it.
- The release of `ProjecturedTest` copies the folder `test/projectured`, so it needs no entry for
  `test/suite` any more.
- The rule PAR-TOP-LEVEL-DECLARES says the form of a table, with the keys and an example.
- The tests: the seven guard parts, 18 pass, 0 fail, 52 broken. The kernel suite, the builder
  suite, and the repository suite and the integration suite of the umbrella: 222 parts done,
  3,344,735 pass, 0 fail, 0 error, 3,697 broken. Each script of `test/suite/` prints the same text
  as on `main` before the step.

## 6. What this plan does not do

- **The program as a linked document, and the operations of an assistant on it.** This comes
  after the plan of bound Julia code (`bound-julia-code-stores-each-name-once.md`), in a plan
  of its own.
- **A process that follows edits while it runs** (R14, section 3.7 of the plan of the compiler
  server).
- **The base image of the outside packages** (section 3.14 of the plan of the compiler
  server).
- **The modules inside a package.** They stay until the linked document exists (the owner,
  section 8).
- **The sources of omnet:** the plan of the same name in omnet-julia.

## 7. How the work runs

- Each step has a worktree and a branch of its own, and one commit for each part of a step.
- A step that changes a sealed file needs the word of the owner for that file (`SEALING.md`).
  No file that section 3 names is sealed.
- Before a land: the suite of each package that the step changes, as `CLAUDE.md` says. A land
  and a push need the word of the owner.

## 8. The answers of the owner

- 2026-12-10, on the row of omnet for `TaskDocument` (step 2), to the question whether it
  leaves, so that a task tab stays as it is today: "Agreed, tasks are handled by projectured
  already".
- 2026-12-10, on the modules: "we can simply remove the loops for the export statements. I'm
  not even sure having the modules are useful for an AI, I kinda feel like it's for the human
  to read and write code efficiently, but for an AI it's not that useful. Of course, I still
  want to be able to read the source code occasionally but it would not be the primary way of
  doing it. The code would still be in a git repository and changes would still be tracked
  there."
- 2026-12-10, on global state: "What if we move all global state into data structures filled
  in by functions and used by the editor, etc. so no global state at all?"
- 2026-12-10, to the question "Does the function that makes a table name each entry itself,
  or does each part add a method that the function reads?": "way 2, a method for each part".
- 2026-12-10, on the outside packages: "we can assume the base image contains all external
  dependencies which are not developed as part of projectured or omnet. We don't have to
  support following the changes in these packages and can simply rely on the base image."
- 2026-12-10, to the question "Do the modules inside a package go in this plan, or do they
  stay until the linked document exists?": "they stay until the linked document exists". The
  facts of that question: with the modules go the module headers, most `using` and `export`
  lines and the loops of step 4; 496 definitions with a leading `_` get a new name; the
  layering guards need the edges between the layers from another source than the `using`
  lines; 5 sealed module files of the kernel change.
- 2026-12-10, to the question "Which form do you want for a global value that holds only
  data?", with the two forms "the type of today" (a `Dict`, a `Vector` or a `Set`, and a list
  in the guard) and "a type that can not change": "a type that can not change".
- 2026-12-10, on step 4, after the measure of section 3 showed about 50,000 written lines for
  the first form of D8: "Wait, I expect humans to not write test code and run tests by hand,
  so it's ok to simplify here. Let's plan for the AI era. What do you suggest?" The assistant
  suggested the form of D8 that this plan now holds. To the question whether it goes into the
  plan as the new step 4, in place of the first D8, marked as a proposal: "Yes".
- 2026-12-10, on step 4, part 3, to the question whether the domain, adapter and backend
  packages keep a written export list of the names of their slice: "Yes, keep a written export
  list".
- 2026-12-10, on step 4, part 5, to the question whether the six packages of omnet that pass
  on the export list of other packages (`Omnet`, `OmnetRepl`, `OmnetExample`, `OmnetLegacy`,
  `OmnetIde`, `OmnetLegacySimulatorPresentation`) lose that list, as `ProjecturedAll` does, or
  keep it written out: "I agree" to the recommendation of the assistant that they lose it.
- 2026-12-11, on Open 1 of step 5, part 6, after the question whether the 19 values reach the
  editor through the scoped value of the evaluation or through a new argument: "We should use
  composition to build the editor from parts not the other way around." To four examples (the
  task feed makes its own store, the measure holds the fonts, a counter is a field of its part,
  the evaluator is a part that holds its session): "I like the above solutions." On the stop
  button of an evaluation form: "Why didn't the action capture the evaluator in the first
  place?" To the question whether the assistant checks each place for one that has no part to
  capture, and writes the result into the plan: "Yes". The result is in step 5, part 6, "The
  check of composition". This changes D11: a cache or a value of a session belongs to a part
  that the builder makes, not to a store of the editor that code fills at its first use.
- 2026-12-11, to the question "For the four kinds of code that have only the editor, do you
  want way A?" (way A: the editor keeps the parts by type, and only the builder puts them in;
  the alternative: each of these kinds of code gets its part directly, for example a key
  binding of the projection in place of `@gestures` on the document type): "Agreed".
- 2026-12-11, on Open 6 of step 5, part 6 (who gives the parts of an editor that a plain
  `make_editor` or `Editor` makes, with no wrapper; way A: the code that calls `make_editor`
  gives the parts that it reads, and a getter throws when the editor has no part; way B:
  `make_editor` makes a default part of each kind itself): "Yes, way A".
- 2026-12-16, on Open 7 of step 5, part 6 (the `+` menu of the explorer offers the lists
  "Tasks" and "Assistants"; way 1: the menu leaves out a list that the editor does not have;
  way 2: the menu offers it, and the choice gives an error): "agreed" to way 1, the
  recommendation of the assistant.
- 2026-12-16, on Open 8 of step 5, part 6.3 (from where the code that measures a text after
  its projection placed it gets the measure; way A: each caller gives the measure as an
  argument; way B: each `GraphicsText` keeps the measure that it was placed with): "yes, each
  text keeps its measure", so way B.
- 2026-12-17, on Open 4 of step 5, part 7 (how the check of the writers finds its editor), after
  the assistant offered a trial on a branch: "yes, build the trial on a branch". To the result of
  the trial, with the question whether part 7 is finished in this form and whether the sealed file
  `source/kernel/cell/CellModule.jl` may export the two names: "yes, BTW in release mode we could
  omit this check, so it wouldn't even slow down there". To the question whether the same file may
  import `@load_preference` for that: "Yes".
- 2026-12-17, on Open 2 of step 5, part 6.6 (how a second call of `display_in_editor` finds the
  window of the first; way A: the package keeps the editor of the REPL in a global value, as a
  documented fact of the process; way B: the person keeps the window and names it in each call):
  "yes, keep the REPL editor as a documented global value", so way A, the recommendation of the
  assistant.

## 9. Open points for the owner

None. The owner answered Open 8 (section 8).
