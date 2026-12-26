# Each key and click works in the window of the JSON editor in Giulia

State: in work since 2026-12-26, on the branch `json-user-events` from `main` fcc77d4bf. The owner approved the work on 2026-12-26, on a branch, without a land.
The base is [the-json-window-runs-in-giulia.md](../done/the-json-window-runs-in-giulia.md), and the parent plan is
[the-editor-moves-to-giulia.md](the-editor-moves-to-giulia.md).

## The goal

A person can use each key and each click in the converted JSON editor, and gets the same document, the same caret and the same picture as in the editor
in Julia.

The window has a list of the methods that run, and each other method only stops. The list came from 1,000 random inputs, so a key that no input has stops
the program: Page Up, Page Down, Ctrl+A, Ctrl+. and Ctrl+Space, and a letter with more than one byte in UTF-8, such as `é`.

## The steps

- [ ] **1. A program that sends each key and click.** The events are in [JsonWindowEvents.jl](../../tool/converter/rule/JsonWindowEvents.jl), and each one gets
  a window of its own. The text of an event has the document, the caret, the number of the picture and the fault.
- [ ] **2. The list of the methods that run** comes from the real editor with all events and with the 1,000 inputs of before.
- [ ] **3. The comparison.** The executable of Giulia gives the same line as the editor in Julia for each event. A difference that comes from the converter
  gets a repair here. A fault of Giulia goes to the session that coordinates Giulia, as the smallest program that shows it.
- [ ] **4. The daily run** has the comparison, with as many events as its time permits.
- [ ] **5. The smaller key press program is only counted**: the script of the 531 events says how many work, and the number goes into the parent plan. A
  person does not use this program, so no form is made only for it.
- [ ] **6. The checks**: the tests of the converter, of the window, of the picture and of SDL, the daily run, the static guards, and the time of a mean key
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
