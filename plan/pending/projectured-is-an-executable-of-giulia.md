# ProjecturEd is an executable of Giulia

> **Status (2026-12-27): the owner agreed to this way, and step 1 can start on a branch.** The words of the owner on 2026-12-27:
>
> - at 01:31: "Don't develop the json editor any further. Our goal from now on is the projectured binary executable porting."
> - at 01:48: "yes to both", for this way with the lists that the converter writes, and for the start on a branch without a land
>
> Section 4 says which decision comes from the owner and which one is a proposal of the assistant.

## 1. The problem

The JSON editor runs as an executable of Giulia, and the owner used it in a window on 2026-12-27. But it holds one kind of document and no application around it. The program `projectured` has much more: the Files pane, tabs, dialogs,
the settings, the Help, and all kinds of documents. It exists only as a program of Julia, and the folder of its last build has 1.2 GB.

[The plan of the move](the-editor-moves-to-giulia.md) has two steps between the JSON editor and the switch: the rest of the code, and all its tests. It does not say when a person can use the whole program for the first time.
This plan answers that question.

**A first whole program does not need each method.** A store with the whole program has 25,149 definitions, and 909 of its methods only stop when something calls them (2026-12-27). So most of the program can run now.

## 2. The result

One folder, made by the same tool as the folder of the JSON editor. A person starts one file on a Linux computer that has no Julia and no Giulia:

```
projectured/bin/projectured a.json --root=.
```

The window of the application opens with the Files pane and the file. The person opens a file of each format, edits it, saves it, and closes the window.

**In the first program:** the kernel, the platform, the SDL window, and the 22 domains that the binary of Julia holds
([Project.toml](../../package/ProjecturedBuild/Project.toml)).

**Not in the first program:**

| Part | Reason | What the person sees |
|---|---|---|
| the agents and the models, the MCP server, the language server | only 36 % of the methods of the adapters can run, and they need three packages of Julia | the assistant and the server are off |
| the web window, the console and PDF | the SDL window comes first | a message |
| the parser of Julia | it is code of Julia itself | a file of Julia code opens as plain text |
| code that a person types and runs | an executable has no compiler. The owner decided on 2026-12-26 that such code is Giulia, that the server compiles it, and that the editor runs it | a message |
| tasks, the terminal and git | they start other programs, which Giulia gets with its branch `commands` | a message, until that branch is there |

## 3. What is missing

The source of this list is the code of `source/platform/application`. No run measured it yet; step 1 does this.

1. **The application finds its own parts when it runs.** It asks for all types and methods that are loaded: the backend, the domains, the renderers, the palettes and the file formats (`compute_loaded_subtypes`, `collect_method_keys`).
   An executable has no such tables.
2. **The size.** The JSON window has 7,725 definitions with its list of methods. Without the list it had 18,654, and the build stopped, because one question to the server of Giulia can use at most 4 GB. The application is larger.
3. **The start makes the text for the assistant,** also when no assistant runs. The text comes from the docstrings of all modules.
4. **The program starts itself again** to get a second thread for the window (`restart_with_window_threads!`). A program of Giulia has one thread, so this step goes away.
5. **Constants that the start computes.** Three tables have the word of the owner: `_FONT_FACES`, `_FONT_FACE_PATHS` and `_FRAME_PART_MEASUREMENT_NAMES`. The start needs more.
6. **Two calls into Julia itself:** `jl_set_task_tid` in the loop of the editor, and `jl_value_ptr` in the graph of the memory.
7. **Files on disk:** `settings.toml`, `appearance.toml` and the content of the Explorer, which the program reads and writes; the folder `documentation` for the Help (4.1 MB); the fonts (14 MB).

The C libraries are the same 16 files as those of the JSON editor.

## 4. The decisions

| | Decision | Source |
|---|---|---|
| 1 | The whole program is the goal, and the JSON editor gets no more features. | the owner, 2026-12-27 |
| 2 | The converter writes the lists of the parts when it makes the program: the backends, the domains, the renderers, the palettes and the file formats. The Julia source does not change, and the lists come from the same functions that Julia runs. | the owner, 2026-12-27 |
| 3 | The first program has the content of section 2. | proposal of the assistant; the owner saw it before the answer of 01:48 and named no change |
| 4 | A method that Giulia does not take gets a body that stops. The error shows in the program, and the program goes on. | the owner, 2026-12-26, for the JSON editor; here a proposal of the assistant |
| 5 | The program holds only the methods that a run in Julia used, as the JSON editor does. A call of another method shows the error of decision 4. This stays until the server of Giulia builds a program of this size. | proposal of the assistant |
| 6 | The gestures of `warm_application` are the proof. The Julia build runs them already, so both languages run the same list. | proposal of the assistant |

**Rejected:**

- **Wait until all methods can run.** Then a fault in the start of the application shows late, and nobody can use the program for a long time.
- **Lists that a person writes by hand.** They get old when a domain or a format comes.
- **A change of the Julia source for the lists.** The application must also find a package that a user loads later, and only the reflection of Julia does this.

## 5. The steps

The number of steps is fixed. Each step works on a branch. Each land needs a word of the owner.

- [ ] **Step 1: the measure, only in Julia.** One run of `run_application` with one JSON file, the SDL window with its driver `dummy`, no assistant, no MCP and no settings file. A second run uses the gestures of `run_window_workload`.
  *Done when* this plan has: the number of the methods for each package, each place that needs a list of section 3, each constant that the start computes, and each program of the system that the start calls.
  *Stop:* the new constants go to the owner in one list, before step 2 uses them.
- [ ] **Step 2: the window without a screen.** The converter writes the lists of decision 2. The application starts in Giulia with `WorkloadBackend`, which has no screen, and runs the gestures of `run_window_workload`.
  *Done when* the pictures and the documents after each gesture are equal in both languages.
  *Stop:* when the build needs more than the 4 GB of one question also with the list of methods.
- [ ] **Step 3: a file of each format.** 15 types of files have a list of gestures (`make_workload_file`): open the file, click a text, type a key, save, undo, and open a new tab.
  *Done when* 14 formats give the same pictures, the same documents and the same saved files in both languages. The file of Julia code opens as plain text.
  *Stop:* a format that needs a decision about the language goes to the owner, and the others go on.
- [ ] **Step 4: one folder for a person.** The tool of the JSON editor makes the folder with the SDL window. It also has the documentation for the Help and the file of settings.
  *Done when* the real keys and clicks of a virtual screen give the pictures of Julia, the program runs in a system with only the C library, and the owner tried it.
- [ ] **Step 5: the numbers.** Both programs do the same work on the same computer: size, start, memory after the first picture, the time of a key press, and the time of the build with all processors.
  *Done when* [the numbers of the JSON editor](../../documentation/evidence/json-editor-in-giulia-and-julia.md) have a table for the whole program. An exact run needs a word of the owner.

**Beside these steps** go two works of the plan of the move, and they do not wait for this plan: the next fixed commit of Giulia with a new count for each package of the binary, and the tests of the platform and of the domains.
The methods that a start reaches come first in both.

## 6. The proof

- **Each step compares with Julia.** No picture and no text is written by hand.
- **The tests use no real window.** They use a backend without a screen, the driver `dummy` or a virtual screen.
- **The gestures wait for no fixed time.** On 2026-12-26 a test of the JSON editor failed, because two clicks at one place counted as a double click only on a fast computer. A gesture of this plan must not depend on the speed.
- **The parts that only stop are in the report.** The daily run names each one that a gesture of steps 2 and 3 reaches. The number can only go down.

## 7. The risks

| Risk | What we do |
|---|---|
| The program is too large for one question to the server of Giulia. | Decision 5. If this is not enough, the owner decides between a higher limit and a build in parts. |
| Many methods that only stop stand on the way of one gesture. | Step 1 counts them first. The causes go into the order of [the plan of the move](the-editor-moves-to-giulia.md#the-order-that-i-propose). |
| The source of the editor changes each day, and the list of methods gets old. | The run of Julia that makes the list is a part of the daily run. |
| A fault of ProjecturEd shows for the first time in this work. | It gets a test and a repair in Julia. The repair needs a word of the owner when a person can see the change. |

## 8. Not in this plan

- The parts of the second table of section 2. Each one gets its own step in the plan of the move, or a plan of its own.
- An update of the program while it runs, and the development of the editor from within.
- The switch, after which the Julia sources go.
