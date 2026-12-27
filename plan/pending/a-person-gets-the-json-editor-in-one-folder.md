# A person gets the JSON editor in one folder

> **Status (2026-12-27): steps 1, 2 and 3 are complete. Step 4 is open.** The user ordered this plan on 2026-12-26 at 15:23: "Make the small plan for an executable with it's dependencies then."
> The user decided six decisions of section 4 on the same day:
>
> - at 17:31, decisions 1 and 2, with the words "I agree with the design decisions with your recommendations"
> - at 18:31, decisions 4, 6, 8 and 9, with the words "Yes to all"
>
> Decisions 3, 5 and 7 are decisions of the assistant.

## 1. The problem

The JSON editor in Giulia is an executable of 9.5 MB. But a person can not use it on another computer, for two reasons:

1. **It needs libraries that most computers do not have.** The program opens SDL2 and SDL2_ttf by name, and it finds them only in the folders of the system. They need 14 more files.
   The tests find all of them in the package files of Julia. The computer of the assistant has no SDL2_ttf in its system, so the window does not open there without the package files.
2. **It has no start for a person.** `json-window 1000` gives 1,000 recorded inputs to windows, writes one line for each of them, and ends. No command opens one window and waits for the keys of a person.

The machine of the build at GitHub showed the first problem on 2026-12-26: a run was red, because one of the 16 files, `libiconv.so.2`, was in none of the folders.

## 2. The result

One archive. A person unpacks it on a Linux computer that has no Julia, no Giulia and no SDL, and starts one file:

```
tar xf json-editor.tar.gz
json-editor/bin/json-editor
```

A window opens with the JSON example. The person edits it with the keys and the mouse. When the person closes the window, the program ends with the exit code 0.

| In the folder | What it holds | Size |
|---|---|---:|
| `bin/json-editor` | the executable of Giulia | 12.5 MB |
| `lib/` | SDL2, SDL2_ttf and the 14 files that they need, without the names for a debugger | 8.4 MB |
| `share/X11/locale/` | the tables of the languages that libX11 reads | 1.1 MB |
| `share/projectured/font/` | the fonts of the editor | 14.3 MB |
| `share/licenses/` | the licence text of each part | 0.2 MB |
| **together** | | **37 MB** |

The sizes are those of the folder that the command made on 2026-12-27 with Giulia 19dfe50c1, as the sum of the bytes of its files. For comparison, the folder of the same editor in Julia has 316 MB *without* SDL and the fonts, or 177 MB without the compiler of Julia.

## 3. What the parts need

**The 16 files.** The list comes from the files themselves: each library names the libraries that it needs. The sizes are those after `strip`, in MB:

| Group | Files |
|---|---|
| the window and the text | libSDL2 1.97, libSDL2_ttf 0.10, libfreetype 0.74, libbz2 0.07, libz 0.11 |
| X11 | libX11 1.33, libxcb 0.18, libXext 0.08, libXcursor 0.05, libXrender 0.05, libXfixes 0.02, libXdmcp 0.02, libXau 0.01 |
| sound and texts | libsamplerate 1.49, libasound 1.12, libiconv 1.11 |

- **The editor makes no sound.** But this build of SDL2 needs libasound and libsamplerate to start, so they come along. The sound plugins, which bring FFmpeg with parts that nobody can give away, do **not** come along:
  no file of the list needs them.
- **They need the C library in version 2.14 or newer.** The executable needs 2.34, from August 2021. So the libraries do not make the limit stricter.
- **SDL2 also opens files of the graphics driver by name**, such as `libGL.so.1`, `libEGL.so.1` and `libvulkan.so.1`, when the system has them. They belong to the driver of the computer. When none is there, SDL draws with
  the processor.
- **libX11 looks for its tables in a folder that exists only on the computer that built it.** Without them, the window has no title. The editor in Julia sets the variable `XLOCALEDIR` for this reason.

## 4. The decisions

| | Decision | Why | Rejected |
|---|---|---|---|
| 1 | The result is a folder, and `tar` makes one archive of it. | Each part is a normal file. A person can put another version of a library there, which the licences of libiconv and libasound ask for. | *One file that holds all libraries:* it needs code of its own to load them from memory. It can come later, with the same list of files. |
| 2 | The executable looks for its libraries first in `../lib` beside itself, and then in the system. The linker of the run process writes this into the file with one option, `-rpath` with `$ORIGIN/../lib`, and with `--disable-new-dtags`. Without the second part, the entry does not hold for the libraries that a library in `lib` needs. | Linux has this rule already, so Giulia needs no new code. An executable without a folder `lib` works as today. | *A start script that sets `LD_LIBRARY_PATH`:* each program that the editor starts gets the variable too. *A tool that changes the finished file:* it moves the end of the file, where the program of Giulia lies. |
| 3 | The build tool of the editor copies the libraries, not `giulia build`. | Only the tool knows which package files are the right ones and where their licence texts are. | *An option of `giulia build`:* Giulia can not know if a library of the system or of a package is the right one. It becomes useful when a second program needs it. |
| 4 | All 16 files come along, also those of X11. | The program then has the same files as in the tests and in the measures of Julia, and the check can use a system that has only the C library. | *X11 from the system:* most desktops have it, but the versions differ from those of the tests. |
| 5 | The C library and the graphics driver come from the system. | The driver belongs to the hardware, and two C libraries in one process do not work. | |
| 6 | The start for a person is the loop of the real editor: `run_json_editor` opens the window and calls `run_editor!(editor)`. | Without the option `mcp`, this loop starts no server. The editor in Giulia then waits, draws and ends exactly as the editor in Julia, and no second loop exists. | *A small loop of its own,* about 15 lines: it must repeat the wait, the timers of the gestures and the end. It was the way back in case Giulia refuses a part of the real loop. A trial on 2026-12-26 showed that Giulia accepts all of it. |
| 7 | The licence texts lie in `share/licenses/`, one folder for each part, with an index. | Each licence asks for its text in each copy. The binary of the editor in Julia does the same. | |
| 8 | After a fault, the editor records the fault and goes on, with `FaultPolicy()`. | The editor that a person starts in Julia does the same. Some methods of the program only stop, so a person can meet one, and must not lose the edits then. The policy goes into `open_json_window` as a parameter. If only `run_editor!` got it, the loop would drop the first print and print again. | *End at the first fault,* as the tests do: right for a test, because it hides nothing. |
| 9 | The program reads the scale of the screen from `Xft.dpi`, by libX11. | Without it, the window and its text are probably half as large as in Julia on a screen with a scale of 200 %. Julia starts the program `xrdb` for this, and libX11 gives the same text without a second program. | *A limit in section 6.* |

Decision 4 of the Giulia plan "a program becomes an executable" stays: an executable uses the libraries of the system. Decision 2 only adds one folder that it asks before.

## 5. The steps

- [x] **Step 1: the start for a person.** The window program gets the function `run_json_editor(Vector{String})`, which opens one window and runs the loop of the editor. It also gets the methods that only stop now and that a real window
  calls: the close of the window and the end of the loop, a new place and a new size of the window, two wheel steps in one frame, and the record of a fault. *Check:* with the driver `dummy`, the test puts keys, clicks, a move, a new size and
  a close of the window into the queue of SDL. The document and the picture are equal to those of Julia, and the program ends with 0. After a fault in an operation or in a reader, the message is in the output of the program, and the next key works. The converter leaves out the lines of the log, so one replacement of `_report_on_console` writes this message.

  *Results of 2026-12-26:*
  - Giulia accepts the loop of the real editor. Three sessions in this loop give the same 27 lines in both languages: keys, clicks, two steps of the wheel in one frame, a new place, a new size, the focus, two faults, a close, and an end of the program.
  - The message of a fault is the one that the log of Julia has. A known difference: for a call without a method and for a field that does not exist, Giulia writes only the first line of the message, without the hint of Julia. Nobody works on it now. 10 other common errors have the same text.
  - While no input comes, the program in Giulia uses 2.2 % of one processor, and the editor in Julia 2.3 %, in a rough measure of 20 s. The first text of this plan asked for less than 1 %. This is not possible while the editor draws 30 pictures in a second (section 6).
  - The full test passes with the pinned Giulia 1633555c4: the four tests, the sessions, the start, all 4,052 events and all 1,000 inputs. The check without the fonts of the checkout ran by hand, because `bwrap` does not work inside `julia-worktree run`.
  - The list of the methods that run has 64 more methods: 4,460 in place of 4,396 lines.
- [x] **Step 2: one option in Giulia.** The run process of the executables gets the folder `../lib`. *Check:* a test builds a program with a small library in C and puts it into `lib`. The program finds it, also after a move of the whole folder,
  and finds the library of the system when `lib` is empty. *This step is a land in the Giulia repository.* It is on `main` of Giulia since 2026-12-26 (b375e5c95): the size of an executable is the same, and its start needs 1.1 % more instructions. The folder `lib` comes before `LD_LIBRARY_PATH`.
- [x] **Step 3: the folder and the archive.** One command builds the folder of section 2. It reads the needed names from the files, copies each one, removes the names for a debugger, and copies the fonts, the tables of X11 and the licence texts.
  It stops with an error when a needed file or a licence text is missing. Before the first call of SDL, the program sets `XLOCALEDIR` and `XCURSOR_PATH` when they are not set, as the SDL package does in Julia. Without the second one, the pointer has a wrong size. *Check:* a container that has only the C library and the folder runs all 4,052 keys and clicks, and the lines are equal
  to Julia. The test at GitHub makes the same check.

  *Results of 2026-12-26,* with a build of the branch `libraries-beside-executable` (b375e5c95):
  - [build-json-editor.jl](../../tool/converter/rule/build-json-editor.jl) makes the folder and the archive, and [JsonEditorFolder.jl](../../tool/converter/rule/JsonEditorFolder.jl) has the code. The folder had 33.0 MB and the archive 14.5 MB, before the repair below.
  - The unpacked archive ran in a system that has only the six files of the C library, with no variable for its libraries. The sessions, all 1,000 inputs and all 4,052 events give the same lines as Julia. The start without an argument waits.
  - `XLOCALEDIR` and `XCURSOR_PATH` have the same values as in Julia, and a value of the user stays. The check of the title and of the pointer needs a real X11 screen, so it belongs to step 4.
  - Decisions of the assistant: `bwrap` makes the system, not a container, because it needs no image. The executable is for each x86-64 processor and has no names for a debugger. `libz` has its licence text in `asset/licence/`, because Julia ships this library without a text in its package files.
  - The test at GitHub is red when it can not make the system with only the C library, so it leaves nothing out in silence. The daily run also has the picture tests now, which it did not have before: their count was old since the window takes letters that are not ASCII, and no run showed it.
  - The tests of this step need the fixed commit 19dfe50c1 of Giulia or a newer one. The one before it, 1633555c4, does not know the folder `lib`.

  *A fault on the desktop of the user, 2026-12-26 at about 20:30, and its repair:*
  - **What happened:** the program ended at the start with the message "the list of the methods that run does not have ProjecturedSDL.SdlModule._get_x11_window_id". The list of the methods came only from runs with the driver `dummy`, which opens no window of X11.
    The proof in the bare system used `dummy` too, so it did not show the fault.
  - **The list now:** the methods that the tests run, and each method of the modules that the part names in `whole_modules`: the kernel, the SDL backend, the JSON domain, and the nine modules of the platform on the way of a JSON document to the window.
    A method that the platform adds to a function of the kernel stays too, because a person reaches it, such as what an operation does.
    The executable had 12.3 MB after this repair, in place of 8.9 MB. A method outside of the list still stops, with a message. 85 methods that Giulia does not accept stop too.
  - **Each method that Giulia accepts, without a list,** is the goal and not possible now. The program then has 18,654 definitions in place of 7,725, and one question to the server of Giulia stops at its limit of 4,294,967,296 bytes.
    The next smaller step is the list plus each method of the platform that a wrapper of this window can reach.
  - **A second gap, found with real keys in the program of the full test:** Control+A, Delete, the text `0./` and Escape gave a fault, because `_insert_gesture_binding` was not in the list. No event has these keys one after the other.
    A search in the methods that still stopped showed one more gap: a letter such as `→`, which the font of the editor does not have. So the nine modules above are whole now, and the sessions have both cases.
  - **The key Insert in an empty place** ended the wider program. The method calls `I()` with a type parameter `I`, which Giulia does not have in a call that selects its method in the run. A replacement takes the table of the insertion documents.
    In the program before it, this method only stopped with a message.
  - **Two methods had no text that works:** the place of the window had two possible types, which C does not take, and the count of equal faults called `log10`. Each one has a replacement now. Without the second one, the second equal fault ended the program.
  - **The events ran with the strict policy of a test,** which ends at the first fault. Only the policy of a person computes the inverse of each edit before it, so no run called these methods. All 4,052 events run with the policy of a person now, and their lines did not change.
  - **The scale of the screen** came into this step from step 4: the program reads `PROJECTURED_DISPLAY_DENSITY`, and then `Xft.dpi` with libX11.
  - **The new check:** the sessions run in Julia and in Giulia in an X server without a screen (`xvfb`), in memory, with the graphics driver, and with a scale of 2. The first session has three equal faults, and a method that only stops in Giulia.
  - **The program of this repair in the system with only the library of C:** by hand on 2026-12-27, the sessions, all 1,000 inputs and all 4,052 events are equal to those of the same program outside of it. The test itself leaves this system out here, because `bwrap` does not work
    inside `julia-worktree run`. So the first green run at GitHub is the first one that tests it.
  - **The full test passes with two builds of Giulia:** b375e5c95, and the fixed commit 19dfe50c1.
  - `xrandr` stays out: the program asks SDL for the monitors. When SDL shows several monitors as one, a menu can open on another one.

  *A known limit: what can still end the window.* The policy for the faults takes each exception, but not these ends, because no `catch` in Giulia takes them:
  - **A use of a type parameter** as a function, in brackets or in a text, in a call that selects its method in the run. Giulia writes the message of each one into the executable, so the test reads them there. Three are left: `the type T`, and a method of a
    struct with the parameter `T` or `V`. No key is known that reaches them. The test is red when a new one comes. *Decision of the assistant:* the executable and not the text of the program is the source, because it has only the code that the program can reach.
  - **A form that only the run shows,** such as `typeof` of a tuple in an open value, or a list of values with different types. The message is a part of the library of Giulia in each program, so the test can not list the places. Only runs find them.
  - **The limit of the memory** of a program.
  - 4,200 random keys in six windows reached none of them on 2026-12-26.

  *Two faults that the editor in Julia has too,* so they are faults of ProjecturEd and not of this program:
  - **Old lines stay in the window** after a new value replaces the whole document, for example after Control+A and `1`. The partial paint of the SDL backend has a repair since 2026-12-27, and the folder has it too. So the number of the fourth session changed from 23360385 to 360475911: its picture has no old lines now.
  - **Control+A in an empty number** gives a message with `SelectionMismatchException`, and the editor goes on. An example of the keys: Control+A, `8`, Backspace, Control+A. It has no repair yet.
- [ ] **Step 4: a real window.** The test at GitHub presses real keys and buttons in a virtual X11 screen, and compares the title, the pointer and the picture with those of Julia. While no input comes, the program uses not more of a processor than the editor in Julia. The report gives both numbers.
  Then the user starts the archive on a real desktop.

  *The user did this last part on 2026-12-27* and wrote: "I tested the JSON editor with the live window and it works! Yay!" The test at GitHub and the numbers without input are open.

  *A trial by hand on 2026-12-26,* with the program of step 3 in `xvfb`: real keys, clicks, the wheel, a move, a new size and the close work, and six pictures are equal to those of Julia, in memory and with a scale of 2. Only the caret, which blinks, differs in two of them, by 48 and 32 points. About 230 more keys and clicks gave no fault. 4,200 random keys in six windows gave one message, the one of Control+A in an empty number.

Steps 1 and 2 do not depend on each other. After step 3, the measures of
[the same JSON editor in Giulia and in Julia](the-same-json-editor-is-measured-in-giulia-and-in-julia.md) get the row "the folder that a person gets, with SDL and the fonts".

## 6. Not in this plan

- **Open and save a file.** The program edits the example. The reader of JSON files is not a part of the window program yet. It is the best next step after this plan.
- **Copy and paste with other programs.** They work only inside the window.
- **A document that is longer than the window.** The window has no scroll bar, so the end of the document is not visible.
- **The list of the faults on the screen.** When the print fails many times, the editor in Julia shows this list. The program keeps the last good picture, which is the default of the kernel.
- **Fewer fonts and a smaller SDL2.** The fonts are the largest part, 14.3 MB. An SDL2 of our own without sound saves about 2.6 MB. Both can come later and change no decision.
- **Fewer pictures while no input comes.** The caret blinks about two times in a second, but the window draws 30 pictures in a second, in Julia and in Giulia. Even a text without a caret reads the clock, at [TextToGraphics.jl:427](../../source/platform/text/TextToGraphics.jl#L427). This is a change of the editor in Julia, and it helps both. The user decides about it.
- **Windows, macOS and other processors.** Giulia runs only on Linux with an x86-64 processor.
- **Packages for a system,** such as those of Ubuntu, and a public release. A release needs its own word of the user. The licences of libiconv and libasound then also ask for an offer of their source, which the builder of the Julia binary already has as `build_source_archive`.
- **The way without Julia.** The libraries come from the package files of Julia. When the editor needs no Julia any more, another source must give them.

## 7. The risks

- **The driver of a computer can need a newer X11 file than the one in the folder.** The program then draws with the processor or stops. Step 4 shows it only for the computers of the check. The way back: take the file away from `lib`, and
  the program takes that of the system.
- **A real window uses calls that the driver `dummy` never makes.** This occurred on 2026-12-26 (step 3). A key or a click that no test has can still reach a method that is not in the program. The program then writes a message and goes on, but it does not do what the person asked for.
- **A computer with only Wayland** has no window for the program, because this build of SDL2 knows only X11. The usual desktops have XWayland, which gives them X11.
- **The executable needs a C library from August 2021 or newer.** On an older system it does not start, and the message names the version.
