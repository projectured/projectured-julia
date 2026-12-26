# A person gets the JSON editor in one folder

> **Status (2026-12-26): steps 1 and 3 are complete on the branch `json-editor-package`. Step 3 lands after step 2 is on `main` of Giulia and the pin of the converter moved to it. Step 4 is open.** The user ordered this plan on 2026-12-26 at 15:23: "Make the small plan for an executable with it's dependencies then."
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
| `bin/json-editor` | the executable of Giulia | 8.9 MB |
| `lib/` | SDL2, SDL2_ttf and the 14 files that they need, without the names for a debugger | 8.4 MB |
| `share/X11/locale/` | the tables of the languages that libX11 reads | 1.1 MB |
| `share/projectured/font/` | the fonts of the editor | 14.3 MB |
| `share/licenses/` | the licence text of each part | 0.2 MB |
| **together** | | **33 MB** |

The sizes are those of the folder that the command made on 2026-12-26, as the sum of the bytes of its files. For comparison, the folder of the same editor in Julia has 316 MB *without* SDL and the fonts, or 177 MB without the compiler of Julia.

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
| 8 | After a fault, the editor records the fault and goes on, with `FaultPolicy()`. | The editor that a person starts in Julia does the same. 518 methods of the program only stop, so a person can meet one, and must not lose the edits then. The policy goes into `open_json_window` as a parameter. If only `run_editor!` got it, the loop would drop the first print and print again. | *End at the first fault,* as the tests do: right for a test, because it hides nothing. |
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
- [ ] **Step 2: one option in Giulia.** The run process of the executables gets the folder `../lib`. *Check:* a test builds a program with a small library in C and puts it into `lib`. The program finds it, also after a move of the whole folder,
  and finds the library of the system when `lib` is empty. *This step is a land in the Giulia repository.* Built on 2026-12-26 on the branch `libraries-beside-executable` of Giulia, not landed: the size of an executable is the same, and its start needs 1.1 % more instructions. The folder `lib` comes before `LD_LIBRARY_PATH`.
- [x] **Step 3: the folder and the archive.** One command builds the folder of section 2. It reads the needed names from the files, copies each one, removes the names for a debugger, and copies the fonts, the tables of X11 and the licence texts.
  It stops with an error when a needed file or a licence text is missing. Before the first call of SDL, the program sets `XLOCALEDIR` and `XCURSOR_PATH` when they are not set, as the SDL package does in Julia. Without the second one, the pointer has a wrong size. *Check:* a container that has only the C library and the folder runs all 4,052 keys and clicks, and the lines are equal
  to Julia. The test at GitHub makes the same check.

  *Results of 2026-12-26,* with a build of the branch `libraries-beside-executable` (b375e5c95):
  - [build-json-editor.jl](../../tool/converter/rule/build-json-editor.jl) makes the folder and the archive, and [JsonEditorFolder.jl](../../tool/converter/rule/JsonEditorFolder.jl) has the code. The folder has 33.0 MB and the archive 14.5 MB.
  - The unpacked archive ran in a system that has only the six files of the C library, with no variable for its libraries. The sessions, all 1,000 inputs and all 4,052 events give the same lines as Julia. The start without an argument waits.
  - `XLOCALEDIR` and `XCURSOR_PATH` have the same values as in Julia, and a value of the user stays. The check of the title and of the pointer needs a real X11 screen, so it belongs to step 4.
  - Decisions of the assistant: `bwrap` makes the system, not a container, because it needs no image. The executable is for each x86-64 processor and has no names for a debugger. `libz` has its licence text in `asset/licence/`, because Julia ships this library without a text in its package files.
  - The test at GitHub is red when it can not make the system with only the C library, so it leaves nothing out in silence. The daily run also has the picture tests now, which it did not have before: their count was old since the window takes letters that are not ASCII, and no run showed it.
  - The pin 1633555c4 does not know the folder `lib`. So the tests of this step can not pass with it.
- [ ] **Step 4: a real window.** Two methods that only an X11 window calls, `_get_x11_window_id` and `_scale_to_mask`, come into the program, and the program reads the scale of the screen. The test at GitHub starts the program in a virtual X11 screen, sends keys and clicks, and compares the title and the picture. While no input comes, the program uses not more of a processor than the editor in Julia. The report gives both numbers. Then the user starts the archive on a real desktop. *This last part needs
  the word of the user.*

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
- **A real window uses calls that the driver `dummy` never makes.** Some of their methods can be missing in the program, because the build keeps only the methods that the tests need. Step 4 finds them, and it can take longer than the other steps.
- **A computer with only Wayland** has no window for the program, because this build of SDL2 knows only X11. The usual desktops have XWayland, which gives them X11.
- **The executable needs a C library from August 2021 or newer.** On an older system it does not start, and the message names the version.
