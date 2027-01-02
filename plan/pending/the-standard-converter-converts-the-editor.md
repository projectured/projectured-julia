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

### The count of the parser (2027-01-01)

The last column has the definitions that only wait for another one.

| Giulia | Definitions | With a text | Accepted | Refused or unknown | Waiting |
| --- | ---: | ---: | ---: | ---: | ---: |
| 30c888bb0 | 697 | 638 | 246 | 73 | 369 |
| 351a19a66, with `@label` and `@goto` | 736 | 664 | 255 | 90 | 381 |
| 1542f327b + ef7ce5590, with `taken_definitions` | 705 | 656 | 254 | 56 | 386 |
| the same, with the fourth value of fault 688 given in a copy of the source | 705 | 656 | 254 | 51 | 391 |

The second count has 39 definitions of `base/meta.jl` too. The later ones take only the six functions of it that a parse needs.

**The accepted number is no measure for the parser.** A definition waits when one method of a function that it calls is not accepted, also a
method that no parse calls. So 420 definitions wait for `head(x::Syntax)` and its neighbours, which belong to the newer tree of Julia 1.14. The
measure is a run: a method without a text only stops, and the test says which one it reached. Fault 688 was the last fault of Giulia in
`parser.jl`: with the fourth value given, no function of this file is refused or unknown.

These forms of Julia needed a rule of the converter, and have one now:

- `global reset_node` and a method with `new` in a struct (`RawGreenNode`). The function is one of the program, and its method stays in the struct.
- `@isdefined(name)` of a local variable. A line `local name` in front of a loop stays too.
- `strs::Vararg{String, N}) where {N}`. A fixed number in place of `N` keeps its reason, because Giulia refuses it.
- A method of `IteratorSize` and `IteratorEltype`. It has no `Base.` in front, because the two belong to the library of Giulia.
- `value isa type <: Pair`.
- `@goto name` and `@label name`. Both stay as they are.
- `parse_string` gives a closure to `parse_brackets`, which comes back to `parse_string`. Giulia needs a written result type at `parse_brackets`. A type at
  `parse_string` does not help, as a small program showed.
- `@eval function …` with a `$(…)` that reads only functions and constants with a fixed value. The converter fills in the value, as Julia does
  while it loads the program. Each other `@eval` keeps its reason.

These definitions have no text, and no parse reaches them. A later count must not call them missing:

- `_kind_modules`, `parentmodule(k::Kind)` and the lines that register the kinds. Julia runs them while it loads the parser. The tables of the
  names have their values in the text.
- `syntax.jl`, a newer kind of tree, and the functions of `hooks.jl` that only the start of Julia calls.

What a parse of a file still needs from Giulia:

| What is missing | Where | State |
| --- | --- | --- |
| a method of the program for `string` | `Kind` | in work |
| `range .+ value` for a range of another type than `Int` | `_expr_leaf_val` | reported. Giulia stops with a message |
| the normal form NFC of a name outside ASCII, which Julia makes with `utf8proc` | `normalize_identifier` | question 37 for the user. Until then such a name is a stop. 78 of the 936 files of `source/` have one: `÷`, `∅`, `∈`, `∉`, `∘`, `≤`, `≥` or `⊻`. The normal form changes none of them |

These gaps are closed: a loop with a step from an `Int` to a `UInt32` (678), `UInt128(x)` and `BigInt(x)` of an open type (679), `unsafe_wrap(Array, address, count)`
of open values (684), `isgraphemebreak!`, `name, place = svec(…)`, and a default value that loses the written result type of the method (688).

**The converted parser runs in Giulia (2027-01-01, Giulia 3fbbeefff).** A test reads each of the 936 files of `source/` with `Meta.parseall` and
writes the tree into a file, and Julia writes its tree the same way. All 936 trees are equal. The last file, `WidgetToGraphics.jl` with
915 KB, needs more time than a test has, so an executable read it. Four definitions had another text for this measure only, in the open
store and not in the converter: `print(io, ::Kind)`, `_expr_leaf_val` with a written range, `utf8proc_map`, which gave the text back as it is,
and the `tryparse` of `parse_float_literal` with the type by name. The last one is in the text by hand now.

Giulia prints `QuoteNode(:name)` where Julia prints `:(:name)`. So a test that compares trees must not use `repr` for a `QuoteNode`.

The time in an executable of `giulia build` (4.2 MB, 1,513 compiled functions, load of the machine 12 to 17):

| Text | Parse in Giulia | Parse in Julia | Tree in Giulia | Tree in Julia |
| --- | ---: | ---: | ---: | ---: |
| 22.8 KB, 800 equal functions | 65 ms | 0.9 ms | 39 ms | 0.9 ms |
| 915 KB, `WidgetToGraphics.jl` | 1,126 ms | 18 ms | 588 ms | 19 ms |

So Giulia is 60 to 70 times slower for the parse and 30 to 45 times slower for the tree. The open store gives about the same time. In the samples of `perf`,
most of the time is in functions of the machine that select a method in the run or compute with a value of an open type, such as
`compute_operation`, `select_row` and `take_found_method`. `pushfirst!` of Giulia moves all items on each call (fault 701), and it has 22 % of
the samples of the tree.

The work on the parser stops here on 2027-01-01, because the user set five other targets. What a next step needs: an own method of `string` for a `Kind` comes
with decision 379, `range .+ value` is fault 697, and the normal form NFC is question 37. Then the comparison of the 936 files runs one time without the four texts.

`Meta.parseall` and `Meta.parse` come from `base/meta.jl` with their own text, by the rule `taken_definitions`. ProjecturEd calls both:
`Meta.parse(text; raise = false)` stands in `DataFrameExpression.jl`. These definitions need a text by hand:

| Text by hand | Why |
| --- | --- |
| `Base.Meta.parser_for_module(mod)` | Julia reads the parser from `Core._parse`, and it sets this value when it starts. A program of Giulia has no such start. So the text by hand gives a function that calls `JuliaSyntax.core_parser_hook` with the edition 1.13. The Julia 1.14 of this project goes through a `Syntax` in place of it. For the 936 files of `source/`, both ways give the same tree without the line numbers. 649 files have other line numbers: a short function with its body on the next line has one more |
| `ParseStream(text::SubString{String}, …)` | Julia reads the bytes at the address of the text. Giulia has no address of an own value, which is question 34 for the user. So the stream reads a copy of the same bytes |
| `parse_float_literal(T, text, first, last)` | Julia reads the number with `jl_strtod_c` and `jl_strtof_c`, two functions of C that only its own runtime has. The text by hand uses `tryparse` and finds out itself whether the number is too large or too small. 50 of 50 cases give the value and the state of Julia. One difference is known: for a hexadecimal number below the smallest normal one that is not exact, Julia says that it is too small, and the text by hand does not. The parser only writes a warning for it |
| `Base.syntax_to_expr` and `Base.expr_to_syntax` | They change a tree into one of the newer type `Syntax`, or back. The text by hand for `parser_for_module` takes the older way of the parser, which makes an `Expr` directly, so no call reaches the two. Both only stop |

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
| Kernel | 701 | **708**, commit d916b542b | No set is lost, and 7 more pass. The counts before were 678, 693 and 695; the repairs between them are below. |
| Formats | open | **450** of 592 in the store, **534** with an executable | Giulia 20df2ee5d, which is a later one than that of the kernel. The numbers are in the part about the fifth join. No base has a count with this Giulia. |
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

### The fifth join of Giulia (2026-12-31)

The converter goes from its present Giulia directly to the fifth join. The fifth join has forms that the converter had to write in
another way before:

- **`@atomic`** at a field, a read and a write stays as it is, and so do the functions of the threads and `rand(UInt32)`.
- **`UndefVarError`** is a type of the language.
- **The parts of a union** have an order in Giulia: `Missing`, then `Nothing`, then the others. The number of a type in a file depends
  on this order, so the converter gives the parts in the same order (fault 547).

The checks of an older form use the small library of the tests, because a Giulia without the new form still needs the older text. The new
form has checks of its own.

**A circle of calls costs one round, not one round for each method.** A method such as `map_reference_backward` that calls itself through
a helper needs a written result type. Giulia names one such method for each function in an answer. The converter gave the type only to the
methods that call their own function directly, so the first count of the 16 formats had 21 rounds in 90 minutes and did not end. In each of
the last 6 rounds it repaired two circles. Now `find_circle_methods` gives the type to each method that comes back to its function, through
one helper or through many. It uses the names of the calls, so it can give the type to a method that Giulia does not need it for. Such a
type is the one that Julia finds, so it is right. A method of a function of a library, such as `getindex`, counts only when it calls the
function directly, because the converter keeps the calls of the functions of the program only.

**The place of a written result type depends on the answer of Giulia (fault 546).** The type is the one that Julia finds, so it is always
the same. But the named functions come from the answer. When a circle goes through three functions and Giulia names one of them, the two
others stay without a type. So two conversions of the same source can give different texts. There are three ways:

- **A.** All functions of the circle of a named function get the type. The table of the callers exists, so the code is small. The table
  knows a call by its name and its count of values, not by its types, so the circle of `read_intent` can be very large. A method with
  keywords gets `::Any`, and this takes a type away from its callers. Nobody counted the circles yet.
- **B.** The converter adds no type. Then each circle that Giulia can not solve stays refused, and `read_intent` is such a circle.
- **C.** Each method in a circle gets its type before the first request. Then the text does not depend on an answer. It has the same open
  size as A, and circles that Giulia solves alone get a type too.

The converter stays as it is, because Giulia repairs fault 546: then the same text gives the same answer.

**A keyword keeps its name in each form.** In an older form, a variable with the name of a function of the language gets another name. A
keyword such as `copy` got one too, `copy_2`, and each call with `copy = true` was wrong then.

**The count of the 16 formats (2027-01-01).** The tests of the 16 formats are 592. Julia passes 591 of them. The converter of this
branch and the code tool made one program for Giulia 20df2ee5d. It has 0 errors, 394 warnings, and 589 of the 592 tests. The 36 rounds
ended by themselves. Each test ran alone in the server with its usual limit of 1 s.

| Outcome | Tests |
| --- | ---: |
| Passes in both languages | 450 |
| Passes only in Giulia | 0 |
| Passes only in Julia | 141 |
| Passes in neither | 1 |

The first causes of the 141 tests:

| Tests | Cause |
| ---: | --- |
| 87 | The test runs new code. A test in the server can not do this yet, only an executable can. |
| 10 | The test needs more than 1 s. |
| 9 | The program does not know the module `Base.JuliaSyntax`. It comes with the reader of Julia code. |
| 15 | The test reads Julia code. 11 texts have a form that Giulia refuses, such as `module`, `using`, an operator as a name or a docstring at another place. 4 tests get another tree than Julia makes. Nobody tried them with the reader of Julia code yet. |
| 6 | `UnionAll` has no fields in Giulia. |
| 4 | An array without a written type holds values of two types. |
| 10 | 4 tests need `_has_julia_statements`, a helper of the tests that has no text in the program. 3 tests are in `UncountedTestSets.jl`, so they are not in the program. 3 tests have a cause of their own. |

12 of the 141 tests are in `UncountedTestSets.jl`, so the user decided that they do not count: 9 of the 15 that read Julia code, and the 3 that are
not in the program. Without them, 450 of 580 tests pass, 87 wait for new code, and 42 have another cause.

**The 87 tests with new code ran in one executable.** 83 passed, and one more passed after a repair of
one function. So 534 of 592 tests pass in both languages, or 534 of the 580 that count. The
compiler of Giulia came into this program by hand, because the store of the count had the compiler before the repair of fault 654. Four
definitions changed: `COMPILER_HASH`, `compiler_find_direct_calls`, `compiler_find_sure_method` and `compiler_get_taken_types`. A comparison
of all definitions of the compiler showed no other difference. The executable has 172.6 MB and 326,525 functions, and its build took 45 s.
The 4 tests that stopped first:

- `UnionAll` has no fields in Giulia (1 test).
- `show(io, MIME"text/plain"(), [1, 2, 3])` is not in the language, and the support text has no print for a list (1 test).
- The replacement for `_define_printing_names!` called `show(parts...)`, which Giulia refuses (1 test). It selects by the count
  of the values now, as the three methods of the source do, and the test passes.
- A check with `@test_broken` passes in Giulia (1 test): the memory of a frame at 1,000 formulas, which grows in Julia. This counts as
  "broken in Julia, passes in Giulia".

Two of the tests are slow: `test_formula_frame_guards` needs 57.5 s, and `test_formula_task_waits_for_a_busy_editor` 32.7 s. The middle of
the 87 is 0.1 s.

An earlier count with Giulia d26f49ff3 had 458 tests in both languages. 29 tests are new in this count, and 37 are not in it any more. 35
of these 37 run new code. The earlier program had another way for this code, and the code tool replaces it. All 35 pass in the executable.

**The text of `Meta.parseall` with the reader of Julia code.** `Meta.parseall(text)` becomes the first part of
`JuliaSyntax.core_parser_hook(String(text), filename, lineno, 0, :all, edition)`, as in Julia, and `edition` is the oldest edition of Julia. If
the converter can take the text of `Meta.parseall` and `Meta.parse` from Julia, it does this, and no text by hand is necessary. A fault of the
reader itself stops the run there, because the old reader of Julia is a program in another language.

### Open forms (2026-12-31)

- `ShapeKeep{typeof(shape)}(shape)` with a type outside of the limit of the parameter throws a `TypeError` in Julia. Giulia refuses
  the text with a message, so nothing is wrong in silence. No set of the editor needs it, and it comes after the forms that the
  editor needs.

### The part before the read (2027-01-02)

Before the converter reads the editor, it loads itself, the packages and the rules. This part needs 27 s at a load of 11.
The goal is less than 5 s. The measure is of `ServerApplicationRules.jl` in the worktree, with no change of the code.

| Part | Time | Cause |
|---|---|---|
| `list_server_constants` | 8.8 s | It reads each of the 9 server packages alone. LoggingExtras, DataStructures and HTTP have a loop with `@eval`, so each of these reads starts a second Julia of its own and waits for it. In the profile, 94 % of the time of the reads is this wait. |
| The table of the help | 10.7 s | 9.7 s are compile. The same table needs 0.8 s when it runs again in the process. |
| The rest of the rules, with the load of the packages | 4.9 s | 1.7 s are the load of the packages, and about 3 s are compile of the rules. |
| The converter | 2.3 s | The load of its source. |
| The library | 0.6 s | |

This Julia keeps compiled machine code between two runs (`JULIA_OBJCACHE`). The first run after a change of the converter
needs about 60 s of compile for the whole editor, and the second run of the same source about 40 s. So two times are
comparable only when both are a first run or both are a second run.

The compile of the whole measure, by cause: the constructors of 665 types, because `insertable` asks if a type has a
constructor without arguments (7.0 s); `findfirst(==(type), types)` in `HelpTable.jl`, compiled 1,176 times (1.4 s); a set
with a type as its value, compiled 381 times (1.1 s); the rest 5.7 s.

The ways, in the order of my proposal. The coordinator said yes to 1 and 2, and 3 waits until the converter changes less:

1. **One second Julia for the whole conversion.** It starts before the rules load, and the reads of the packages and the
   read of the program use it. An answer for a loop stays, so no loop runs two times. This takes away about 8.5 s.
   **Done.** The rules make the process with `make_second_julia`, and `ProgramRules` has it as `second_julia`. A process that ends at
   its start or between two loops stops the conversion with an error. Before, each loop only had this reason in the report. The
   texts of the whole editor are equal byte for byte. The rules need 17.4 s in place of 38.9 s (load 10 and 16), and the read and
   the print of the editor end after 114 s in place of 154 s.
2. **The text of the help table stays from the last conversion.** Its key is the build of each loaded package and the
   content of `HelpTable.jl`, so a change of the editor makes the table again. This takes away about 10 s when no package
   changed. The loop in `HelpTable.jl` without `findfirst` takes away 1.4 s in each case.
3. **An image of the converter.** It can take away most of the 2.3 s and of the 3 s. It needs 45 to 53 s of precompile after each
   change of the converter. It does not help the two large parts, because they are a wait and compile of the editor.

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
