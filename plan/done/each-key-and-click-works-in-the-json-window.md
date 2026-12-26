# Each key and click works in the window of the JSON editor in Giulia

State: done on 2026-12-26, on the branch `json-user-events` from `main` fcc77d4bf. The owner approved the work on 2026-12-26, on a branch, and then its land on the same day.
The base is [the-json-window-runs-in-giulia.md](the-json-window-runs-in-giulia.md), and the parent plan is
[the-editor-moves-to-giulia.md](../pending/the-editor-moves-to-giulia.md).

## The goal

A person can use each key and each click in the converted JSON editor, and gets the same document, the same caret and the same picture as in the editor
in Julia.

The window has a list of the methods that run, and each other method only stops. The list came from 1,000 random inputs, so a key that no input has stops
the program: Page Up, Page Down, Ctrl+A, Ctrl+. and Ctrl+Space, and a letter with more than one byte in UTF-8, such as `é`.

## The steps

- [x] **1. A program that sends each key and click.** The events are in [JsonWindowEvents.jl](../../tool/converter/rule/JsonWindowEvents.jl), and each one gets
  a window of its own. The text of an event has the document, the caret, the number of the picture and the fault.
- [x] **2. The list of the methods that run** comes from the real editor with all events and with the 1,000 inputs of before.
- [x] **3. The comparison.** The executable of Giulia gives the same line as the editor in Julia for each event. A difference that comes from the converter
  gets a repair here. A fault of Giulia goes to the session that coordinates Giulia, as the smallest program that shows it.
- [x] **4. The daily run** has the comparison, with as many events as its time permits.
- [x] **5. The smaller key press program is only counted**: the script of the 531 events says how many work, and the number goes into the parent plan. A
  person does not use this program, so no form is made only for it.
- [x] **6. The checks**: the tests of the converter, of the window, of the picture and of SDL, the daily run, the static guards, and the time of a mean key
  before and after. The text of today needs 1.06 ms for a mean key and 0.44 ms for the middle one in Giulia, and 0.84 ms and 0.25 ms in Julia.

*Done when* each event gives the same document, caret and picture in both languages, and the daily run is green with the comparison in it.

## Limits

- No change in Giulia, and no change in the source of the editor.
- A function that only the library of Giulia lacks gets a support function. A form that Giulia does not have gets a replacement with the mark TEMPORARY.
- The start of the program names only the three tables that the owner approved.

## Decisions of the assistant

- **The program makes the events itself**, from lists of keys, modifiers, places and texts. So the list has 100 lines and not some thousand, and both languages
  make it with the same code. The line of an event starts with its inputs, so a difference in the list is a difference in the comparison too.
- **Each event gets a new window.** So the result does not depend on the events before it, a run can take each n-th event, and many processes can share the work.
- **A fault of the editor is a result too.** Some events end in a fault in the real editor. Then the text has the name of the fault, and it must be equal in both languages.
- **Frames run until no input waits.** Two frames for each input are not always enough: the answer about the colours of the system, an update of the display or a held move of the mouse can take a frame, and that
  depends on the load of the computer. In 1 of 400 runs the release of a drag had no frame. The frames after the second one have its time, so the time of the editor does not depend on their count.
- **A held move of the mouse comes at once.** The backend holds a move until 0.03 s of the clock of the computer passed since the last one. With a wait for that time in the program, a mean key took 6.4 ms in place of
  1.1 ms. Now the program sets the time of the last move to 0 before each frame. The result and the time of a key do not depend on that clock.
- **The mouse of SDL stands at the place of the event, and the held buttons come from the program.** After a frame that changed the window, the backend asks SDL for the mouse and gives the editor a move. An
  event in the queue does not change what SDL answers: the place was 0, 0 and no button was down, and such a move ends a drag. `SDL_WarpMouseInWindow` sets the place. SDL has no public function that holds a
  button down, so the program writes the held buttons into the move that waits (`hold_buttons!`).
- **An event that differs runs one more time alone.** The time between two clicks comes from the clock of the computer. With 0.35 s between them, a double click is two single ones. So a slow computer can change
  such an event, and only a difference that stays counts.
- **A type that is only named brings no value into the program.** Giulia can not ask which types a program has, so the converter writes the list of the kinds for the Insert menu (`TYPE_NAMES`). The first form
  of it brought the code that makes each of the 130 documents into the program: 6,732 definitions in place of 4,593. Now the converter knows two more kinds of a need. `TYPE_ONLY` needs the definition of a type: the
  type of an argument, of a field and of a result, and the head of a struct. `LISTED_TYPE` also needs the methods for the type: a type in a list, and a type that a method gives for another type. The window has 5,317
  definitions now. The ones above 4,593 are the methods that the real editor runs for these kinds. The key press program has 6,887, and `main` has 7,376.
- **A call keeps a method.** With fewer values in a part, all methods for a call can stay out, and Giulia refuses such a call. One of the two tests of the picture waited for this reason. So the part takes
  these methods with a body that only stops. The first form took them with their own bodies, and the key press program grew to 18,837 definitions. Then Giulia reached its limit of 4 GB.
- **Four processes of each language share the events.** Most of the time of an event is a wait: for the colours of the system and for the frames. With one process for Julia, the comparison needs about 16 minutes, and with
  four 226 s.
- **The tests have a job of their own in the daily run.** The run of 2026-12-26 needed 60 minutes for the reports, 12 for the tests of the converter and 44 for the reports with the newest Giulia. The window beside them goes
  over the limit of 120 minutes. This run was red before the window started, so GitHub did not test the window yet. The red test is another one, and the session "Giulia converter 2" repairs it on its branch.

## The results of 2026-12-26

| Check | Giulia | Result |
| --- | --- | --- |
| 4,052 events and 1,000 inputs, the merged commit | 1633555c4, the one of the table | all equal, 11 min 29 s and 6.1 GB with 4 cores |
| 4,052 events and 1,000 inputs, the merged commit | 655f5f9b4 | all equal, 12 min 10 s and 6.1 GB |
| the executable without the fonts of the repository, by hand | 1633555c4 | its 1,040 lines are equal to those of Julia, and the 1,000 inputs need 7.5 s |
| tests of the converter | 655f5f9b4 | 1,422 of 1,422, and 63 of 63 for the calls of C |
| tests of the picture, of the SDL window | 655f5f9b4 | 4 of 4, 10 of 10 |
| daily run, all parts, before the merge of the mark in the cell | 655f5f9b4 | nothing needs a person: 90 of 90 tests of the cells, 127 of 127 of the thin chain, 2 of 2 of the key press |
| daily run, the parts `cells` and `key press`, the merged commit | 1633555c4 | nothing needs a person: 91 of 91 tests of the cells, 2 of 2 of the key press |
| static guards | | 6 of 6 |

The time of a key, with 1,001 keys in one window, 12 runs on one processor, and the middle of the runs. The text of `main` is from 849ea0ab2, and the one of the branch is from d4fbdae41 with the loop of
b666b5488. Both are from before the mark in the cell:

| | Giulia 655f5f9b4, `main` | Giulia 655f5f9b4, branch | Julia, `main` | Julia, branch |
| --- | --- | --- | --- | --- |
| mean key | 1.04 ms | 1.06 ms | 0.83 ms | 0.85 ms |
| middle key | 0.41 ms | 0.40 ms | 0.24 ms | 0.25 ms |
| the window and its first picture | 83 ms | 85 ms | 69 ms | 67 ms |

The merged commit is 8259b1a64. The converter tests and the tests of the picture and of the window of SDL ran before the merge.

The window program of `main` has 4,391 definitions, and the one of the branch has 5,317.

## Faults of the editor that the events found

Giulia gives the same result for each of them. This plan changes no source of the editor.

- **The SDL window drops each letter that is not ASCII**, such as `é`. `sdl_to_keypress` in [SdlBackend.jl](../../source/backend/sdl/SdlBackend.jl) puts the bytes of the text into a `UInt8[...]`. The bytes have the
  type `Cchar`, which is `Int8` here, so a byte above 127 throws an `InexactError`. The `catch` of the function gives `nothing`, and the letter is lost.
- **A selection with Shift in a number or in a Boolean value throws `SelectionMismatchException`** in `_matched_selection` of
  [SelectionDefaults.jl](../../source/kernel/selection/SelectionDefaults.jl). Click into the number `100` of the example and press Shift+Right. A drag inside the number does the same.
  Shift+Right makes the path `value[2]`, which is one digit. The check of a path (`_drop_terminal_cursor`) accepts a caret in a number, and not a part of the number. 60 of the 4,052 events end in this fault.

The owner approved the repair of both on 2026-12-26, on a branch of its own after this work landed.
