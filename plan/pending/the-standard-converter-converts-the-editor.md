# The standard converter converts the editor

> **Status (2026-12-30): step 1 starts after the trial of the executables.** The owner asked for this plan on 2026-12-30:
> ProjecturEd stays a correct Julia program, and the standard converter of Giulia converts it with no part that is made
> only for ProjecturEd. On the same day the owner answered the four design questions of section 6 and said yes to the
> start of step 1. The steps 2 to 5 need their own words. The order and the counts for each way are proposals of the
> assistant.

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
| The reader of Julia code | 5 | The converter takes the package JuliaSyntax |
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

- [ ] **Step 1: the inventory.** With the newest Giulia, take away each replacement whose missing function exists now,
      convert the editor and run its tests in Giulia. *Done when* a table has a row for each of the 256 replacements
      with its way, A to D, and the replacements that nobody needs are gone.
- [ ] **Step 2: the changes of the editor.** The 10 changes of section 4, and the two rules of the converter for
      `Base.inferencebarrier` and for a preference. *Done when* these 13 replacements are gone.
- [ ] **Step 3: the tables.** The general converter asks Julia for types, methods, names and help texts, and it writes
      them as tables that any program can use. It has a part of this now. *Done when* the replacements of way C are gone.
- [ ] **Step 4: the gaps of Giulia.** Ways A and B, the largest group first: the type that only the run knows. Each gap
      goes into the plan of Giulia that has its subject, with its count from step 1. *Done when* the replacements of the
      ways A and B are gone. The replacements for typed code, for the texts of the assistant and for the reader of Julia
      code go away with the work that section 4 names.
- [ ] **Step 5: the end.** The check refuses a replacement. The rules of the old JSON editor window go away, about 7,700
      lines on `main`. *Done when* the four points of section 2 are true.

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
