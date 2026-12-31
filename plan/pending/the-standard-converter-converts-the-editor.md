# The standard converter converts the editor

> **Status (2026-12-31):** step 1 has its table, and 92 of the 198 texts of the editor are gone on the branch
> `replacements-that-go`. The test sets must prove it. Step 2 has two changes on the branch `editor-names-its-host`, and the
> owner looks at them before the land. Step 3 started with the module of a type. The gaps of step 4 are sorted by count, and
> sessions of Giulia have them.
>
> The owner asked for this plan on 2026-12-30: ProjecturEd stays a correct Julia program, and the standard converter of
> Giulia converts it with no part that is made only for ProjecturEd. On the same day the owner answered the four design
> questions of section 6 and said yes to the start of step 1. On 2026-12-31 the owner put this plan first for the night, and
> approved all lands and repairs of the night. The order and the counts for each way are proposals of the assistant.

## 1. The problem

The converter reads the Julia source of the editor and writes a program of Giulia. Where a function does not work in
Giulia, a person wrote another text for this one function. This is a **replacement**. The branch `whole-executable` has
256 replacements in 14 files of `tool/converter/rule`, about 4,700 lines.

- A replacement is a second copy of a function of the editor. A change of the function needs a change of the copy.
- Another Julia program gets no use from it.
- Many replacements are old: Giulia has the missing function now, and the replacement is still there.

The general part of the converter moves to the repository of Giulia. This plan is about the part that stays here.

## 2. The result

`tool/converter/rule` has only settings: the packages of a program, its start function and its tests. It has no
replacement.

*Done when:*

1. The count of the replacements is 0, and a check refuses a new one.
2. The test sets that passed before still pass in Giulia. On 2026-12-30 these are 2,520 of 2,883.
3. The tests of each changed package pass in Julia.
4. No exact measure of the executable is more than 2 % worse than before.

## 3. The four ways

I sorted the 256 replacements by the reason that each one gives in its comment. Step 1 checks this for each one.

| Way | What is missing | Count |
| --- | --- | ---: |
| **A. The library of Giulia** | patterns 22, dates 16, environment, processes and folders 10, TOML, `@sprintf` and JSON 8, other functions 34 | 90 |
| **B. The language of Giulia** | a type that only the run knows, as in `K{V}(x)` or `convert(T, x)`: 41. A method that a call selects by the parts of a tuple, `applicable`, `invoke`: 16. Types such as `AbstractVector` as a value: 10. The store of a task: 8. The newest method: 2 | 77 |
| **C. The converter writes a table** | types below a type, modules and names 41, methods of a function 8, help texts 6, frames and `eval` 4 | 59 |
| **D. A text or a function that is true only in Julia** | see section 4: the editor changes for 10 of them | 30 |

About 55 of the 90 in way A name a function that the library has now. This comes from a search in the text of the
library. Nobody tried it yet.

**The rules:**

1. Repair Giulia when Julia code is right and Giulia lacks the form. Do not change the editor for that.
2. Change the editor only when the new text is as good for Julia, or better. The owner sees each change before the land.
3. The replacement goes away in the same branch as its reason. So the count only falls.
4. A sealed file needs the word of the owner for this file.

## 4. The 30 replacements that say something about Julia

These parts say something that is true only in Julia, or they use an internal function of Julia.

| Part | Count | What makes the replacement unnecessary |
| --- | ---: | --- |
| Code that a person types into a form or a formula | 5 | The compiler of Giulia inside the program. The editor does not change, see below |
| The texts for the assistant | 3 | The tools of the assistant, by the steps 2 to 4 of [its plan](the-assistant-works-in-the-executable-of-giulia.md). Then the texts are true, apart from the name of the language |
| The reader of Julia code | 5 | The converter takes the parser `Base.JuliaSyntax` |
| `Base.inferencebarrier` | 2 | The converter writes its argument. The function has no other effect in Julia |
| A preference | 1 | The converter takes the value that Julia has at the conversion |
| The text of `xrandr` | 1 | The library starts processes now |
| Tasks on a given thread | 3 | Giulia takes the lines of the editor, with a function of its own for the internal C function of Julia. This is part 1 of [the threads](#6-the-answers-of-the-owner-on-2026-12-30) |
| **The editor does not change** | **20** | |
| The page About: version and language, with its test | 3 | The application gives both texts. The page does not ask Julia for them |
| The notice about `--threads` | 1 | The application gives the text for its own start command |
| The agent program and its sign-in, with a test | 3 | The agent is a separate program, as the owner uses it now. The agent inside of the process stays in a package that only the Julia program loads |
| `_readdirx` and the separator of a path | 2 | Public functions of Julia. `_readdirx` saves a system call for each file, so the time of a large folder is measured first |
| A window function of macOS | 1 | It is compiled only on macOS |
| **The editor changes** | **10** | |
| **Together** | **30** | |

**Code that a person types.** The plan of Giulia "A program runs new code in its own process" gives a program the function
`run_code`, with the compiler and its store. Its step 6 is the use in the editor: the converter writes `run_code` in place
of `eval`, and the source of the editor does not change. So this plan makes nothing for typed code. Until that step, the
5 replacements stay, and a form says that the program can not run code. For the goal of this plan, the rule for `eval`
is a general rule of the converter and not a replacement of one function.

## 5. The steps

Step 1 comes first. Steps 2, 3 and 4 do not depend on each other. Each step works on branches, and each land needs a
word of the owner.

- [ ] **Step 1: the inventory.** *(The table is done, and the count of the test sets runs.)* With the newest Giulia, take away each replacement whose missing function exists now,
      convert the editor and run its tests in Giulia. *Done when* a table has a row for each of the 256 replacements
      with its way, A to D, and the replacements that nobody needs are gone.
- [ ] **Step 2: the changes of the editor.** *(Two changes wait for the look of the owner.)* The 10 changes of section 4, and the two rules of the converter for
      `Base.inferencebarrier` and for a preference. *Done when* these 13 replacements are gone.
- [ ] **Step 3: the tables.** *(The tables of the modules, the names and the docstrings are done. The parser of Julia waits for Giulia.)* The general converter asks Julia for types, methods, names and help texts, and it writes
      them as tables that any program can use. It has a part of this now. *Done when* the replacements of way C are gone.
- [ ] **Step 4: the gaps of Giulia.** *(The gaps are sorted and given out. The type that only the run knows is done in the converter.)* Ways A and B, the largest group first: the type that only the run knows. Each gap
      goes into the plan of Giulia that has its subject, with its count from step 1. *Done when* the replacements of the
      ways A and B are gone. The replacements for typed code, for the texts of the assistant and for the reader of Julia
      code go away with the work that section 4 names.
- [ ] **Step 5: the end.** The check refuses a replacement. The rules of the old JSON editor window go away, about 7,700
      lines on `main`. *Done when* the four points of section 2 are true.

### What step 1 found (2026-12-31)

The inventory converted the whole editor with Giulia 86658b561. For each text by hand, it asked the converter and Giulia about
the Julia text of the same function.

| Way | Gone | Stays | Not tried | All |
| --- | ---: | ---: | ---: | ---: |
| A. The library of Giulia | 56 | 14 | 3 | 73 |
| B. The language of Giulia | 28 | 26 | 1 | 55 |
| C. A table of the converter | 1 | 35 | 9 | 45 |
| D. True only in Julia | 7 | 18 | 0 | 25 |
| JSON, StructUtils and the protocol of the agent | 0 | 44 | 0 | 44 |
| Helpers that the other texts call | - | 39 | 0 | 39 |

- "Not tried" are texts for functions that only the tests reach.
- "Gone" means that Giulia accepts the Julia text of the function. The count of the test sets says if the result is right.
- Three files of helpers went away too: the patterns of a line, the texts of a date and the ranges of numbers.
- Giulia accepts 7 texts of the tools of the assistant, but they stay. They read the names of a module, and the program has no
  table of these names.
- 9 texts stay although Giulia accepts the Julia text, because its result is right only in Julia. An example is the first text
  for the assistant, which says that the program is a Julia process.

### What step 2 changes (2026-12-31)

The converter takes more than the plan assumed, so the 10 changes are 2 changes now:

1. The notice about the threads of Julia is a choice of the program (`thread_notice`).
2. The language of the page About is a constant.

The list of a folder needs no change. The converter has a new rule: a condition that asks only whether Julia has a name gets
the answer of Giulia, and only this branch stays. The rules for `Base.inferencebarrier` and for a preference existed already.
The agent inside of the process is an open question for the owner: a package of its own that only the Julia program loads, or
the converter takes the package of the agent too. The assistant recommends the second way.

### The module of a type (2026-12-31, step 3)

The converter adds one function to the program. It has the name of each type and its module, so `parentmodule`,
`Base.moduleroot` and `fullname` give the answer of Julia. The table holds names and no types, because a type in a table would
keep its methods in the executable. This is a decision of the assistant.

### The names and the docstrings of the modules (2026-12-31, step 3)

A program that asks Julia for all its modules gets a table for each of them: the names, the values and the docstrings. So
`names`, `getfield`, `which`, `Base.loaded_modules` and `Base.Docs` need no text by hand. Decisions of the assistant:

- The names and the docstrings of a module are texts with a fixed order, and a search in them needs no list in the memory.
- A module as a value has only its two names. The converter passes the function that finds a table to each question. So only a
  question brings the tables into a program, and only a question for a docstring brings the docstrings. The first form had the
  table in the value, and then one module in the code brought the tables of all modules.
- A function has only its name in the table. Its value would keep all 34,000 definitions of the editor in the executable.
- The value of a type is in the table. The tests of a part get such a type without its methods.
- A name from a line such as `using .Round: Circle` is in the table with a mark, because `names` of Julia hides it and
  `isdefined` finds it. For a line `using .Round`, the table names the module, and a search goes on there.
- The field `module_tables` of the rules stays for the small modules of the tests, whose functions the tests call.

This replaces 26 texts by hand: the 14 of the tools of the assistant with their table `ToolNames.jl`, 5 of the tests of the
kernel, 5 of the help and of the checks of the tools, `_is_text_value` and `_collect_surface_packages`. The trees of the help stay in `HelpTable.jl`,
because `_collect_named_types` of the editor needs `typeintersect` and `get_world_counter` of Giulia.

`T.name` and `Base.typename(T)` give a `TypeName`, and the table of `_collect_named_types` uses it as a key.

### The parser of Julia (2026-12-31, step 3)

The editor calls `Base.JuliaSyntax`, the parser inside of Julia, and not the package JuliaSyntax 1.0.2. So the converter
takes the parser of the Julia that runs it. These changes of the converter make this possible, and none of them names the
parser:

- A module of `Base` can be a package of the program.
- A primitive type of the program keeps its form, and a value of it gets the text `reinterpret(Kind, UInt16(5))`.
- A table that the load of a program fills, such as the names of the kinds, keeps the value that it has after the load.
- A tuple argument with a default value, `f((a, b)::Tuple{Int, Int} = (1, 2))`, gets a name, and a line takes its parts.
- `Iterators.reverse`, `Iterators.filter` and their types have the names of the library: `reverse_iterator`, `Filter` and
  `ReverseIterator`.

The parser has 695 definitions, and 593 get a text. 35 of the others belong to `syntax.jl` and `hooks.jl`, which the editor
does not use. The rest waits for Giulia:

| What Giulia lacks | State on 2026-12-31 |
| --- | --- |
| `primitive type`, `bitcast` | a branch of Giulia is ready |
| `category_code`, `is_id_char`, `is_id_start_char` | a branch of Giulia is ready |
| `read(io, Char)` | in work |
| a method of the program for `IteratorSize`, `IteratorEltype` and `parentmodule` | in work |
| `VersionNumber` | in work |
| `Iterators.Reverse`, `Iterators.Filter`, ranges of `UInt32`, `nextind` of a list | in work |
| `Base.string` with a method for a type of the program | a question for the owner |
| `@isdefined`, and a variable with a value on some paths only (`build_tree`, `lex_digit`, `parse_call_chain`, `_node_to_expr`) | a question for the owner |
| `Int128`, `UInt128`, `BigInt` (4 functions) | no work now |
| `pointer_from_objref`, `utf8proc` with a callback (3 functions) | no work now |

### The type that only the run knows (2026-12-31, step 4)

Giulia calls a type that only the run knows, as Julia does: `type(values...)`, `find_type(x)(; text)`, `kind{typeof(value)}(value)`.
So the converter writes such a call as it stands, and the parts of it that made a detour are gone:

- the two constructor functions `make_from_list` and `make_from_names`, their rules and the methods that the converter made for each struct
- the added methods for a call such as `T(value)` with a type in an argument
- 16 texts by hand, for example `make_typed_cell`, `copy_document` and `make_from_values`

The converter has about 1,500 lines less. What stays:

- A part of a program needs the structs that a computed type can be. The inference of Julia gives them for a call such as
  `find_type(Memo)`. A whole program has all of them without this rule.
- `type.parameters` of a type in a variable, and `Type{<:Record}` as the type of a result, wait for Giulia.

A method of a type of numbers or texts, such as `Base.Int(value::Level)`, goes to Giulia as it stands. An enumeration gets this
method from the converter, because Julia has one for each `@enum`.

### Texts that were not necessary any more (2026-12-31)

- `_collect_wrapper_keywords`, `_collect_val_kinds` and `get_llm_backend_names` read the methods of a function. The rules field
  `list_functions` gives their lists, so three texts go. No general table for `methods(f)` is necessary for them.
- `_detect_display_density!` and its three helpers. The inventory asked Giulia only one time for each text. A conversion asks
  again with another form, and then `parse(Float64, x)` takes a value without a known type.

### The counts of the test sets (2026-12-31)

A text by hand is gone only when the test sets that use the function pass in Giulia. The branch lands when no set is lower than
the base. The base is the branch `converter-raise-repairs` with the same commit of Giulia.

| Part | Base | Branch | State |
| --- | ---: | ---: | --- |
| Kernel | 701 | 678, commit 148bf055d; 693, commit f99eb5cee; 695, commit 9591b1722 | 26 sets fell in the first count, 11 in the second one and 9 in the third one, and 3 new sets pass. The repairs are below, and the next count is open. |
| Formats | open | open | The count needs the swap file of the workflow. |
| Platform | open | open | Last. |

Why the 26 sets of the kernel fell:

- **13 sets need `rand(UInt32)`**, 1 needs `Iterators.product`, and 1 needs the text of `ImmutableTable`. Giulia does not have
  these forms yet, so the three texts came back. 163 texts by hand stay.
- **11 sets read the names of all modules.** The table of the test module has types such as `DmBounded{<:Real,…}`, and Giulia
  f12d580f8 does not take a type with an open parameter as a value. It then refused the whole table. Now such a name has the
  value `LostValue(:name)`, as a constant without a plain value has, and the other names keep their values. A name whose
  definition the program does not get has this value too.

  The first two repairs read the name from the message of Giulia. The third count found another message, for a union of types such as
  `Val{:one}`. So the line of the error gives the row of the table now, whatever the message says.
- **2 of these 11 sets** read the docstring of `toy_verb`, a function that two modules of the tests define. Each one has a longer
  name in Giulia, and `nameof` gave this longer name, so the search for the docstring found nothing. Now the added function
  `get_name_in_julia` has a row for such a function, as it has for such a type.

The report of a count now has a table with each method that only stops and the reason of Giulia.

### A text that loads is not a text that runs (2026-12-31)

Giulia f12d580f8 accepts a call of a type that only the run knows, and it stops the program when the run reaches the call. So the
load of a program is no proof for a removed text. The two picture tests showed this: the program loaded, and both tests stopped at
the message "Giulia has no call of a type that only the run knows yet", in `CellVector` and in `_wrap_list_value`.

- The branch `replacements-that-go` has 144 texts less than `converter-raise-repairs`. With f12d580f8, a part of them loads and
  does not run.
- The fourth join of Giulia has the call. So the branch lands after this join, with two numbers apart: the texts that load without
  the replacement, and the texts that also run in a window test or in a small case.

### Open forms (2026-12-31)

- `ShapeKeep{typeof(shape)}(shape)` with a type outside of the limit of the parameter throws a `TypeError` in Julia. Giulia refuses
  the text with a message, so nothing is wrong in silence. No set of the editor needs it, and it comes after the forms that the
  editor needs.

## 6. The answers of the owner on 2026-12-30

1. **Code that a person types:** no new part in the editor, because "the Giulia compiler running inside the editor is
   coming, so we should not develop something new when it's going to be solved".
2. **The store of a task:** the library of Giulia gets `task_local_storage` with the meaning of Julia, where a new task
   starts with an empty store. This changes the decision of 2026-12-24, by which the converter writes a scoped value in
   its place. 8 replacements exist only for the difference between the two.
3. **The reader of Julia code:** the converter takes the package JuliaSyntax, about 11,000 lines of plain Julia. Nobody
   tried it yet, so step 1 measures how much of it the converter takes.
4. **A task on a given thread:** Giulia takes the lines as they are, with `sticky`, `Threads.threadpooltids`,
   `Threads._spawn_set_thrpool` and a function of its own with the name `jl_set_task_tid`. The owner also ordered part 1
   of the threads in the plan of Giulia for tasks, files and processes: the names of Julia with one thread, and the store
   of a task. So 3 changes of the editor are not necessary, and these 3 and the 8 replacements of point 2 go away early.

## 7. Not in this plan

- The move of the general converter into the repository of Giulia. It has its own plan there.
- A new function of the editor.
- A way to run typed code. It is step 6 of the plan of Giulia for new code in a program.
- The test sets that do not pass in Giulia yet.

## 8. The risks

- **A gap of Giulia is larger than its count.** One gap can stand behind another one. The count of step 1 is for the
  first cause only.
- **`whole-executable` is not on `main`.** Step 1 works on this branch. The changes of step 2 land on `main` on their
  own, because they are right without Giulia.
- **A change of the editor is slower in Julia.** The list of a folder is the known case, and it gets a measure first.
