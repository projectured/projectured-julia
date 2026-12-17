# Clipboard

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [projection.md](../projection/projection.md), [document.md](../../kernel/document.md), [domain.md](../domain/domain.md)

The clipboard slice of `ProjecturedPlatform` adds copy, cut, note and paste to any document, a view of what the clipboard holds, and a bridge to the clipboard of the operating system. It works for every domain without a line of code in the domain. This document says how the wrapper stays out of the view, which rules decide where a paste can go, and why a copy is a deep copy.

## How it works

The clipboard is a wrapper document around the whole content of a window:

- `ClipboardSlice` has `content` and `slice`, the one stored document.
- `ClipboardCollection` has `content` and `elements`, a list of stored documents.

`make_clipboard_projection(projection)` builds a `RecursiveProjection` of a `TypeDispatchingProjection`: one arm for the clipboard document itself, `ClipboardSliceToAnyProjection` or `ClipboardCollectionToAnyProjection`, and `Any => NestingProjection(projection)` for every other document. So the clipboard is an arm of the recursive dispatch that draws the rest of the window, not a stage before it, and the recursion reaches every document under the clipboard exactly as it reaches every other document.

`ClipboardSliceToAnyProjection` prints the content on display through the recursion, at the context of the clipboard's own `content` step, or at the context of the clipboard itself when the content is a screen, as each wrapper around a screen prints it, because the screen draws each window by its place from the screen; and prints the stored `slice` through the recursion too, only while `display_slice` is set. Its output is a computed cell that chooses the content's output or the slice's output by that cell. So Ctrl+/ toggles the view with a plain cell write, and only the child on display prints again. The output has no node for the clipboard itself: a reference forward loses the `content` or `slice` step, and a reference backward gets it again. `ClipboardCollectionToAnyProjection` prints its `elements` vector as one document the same way, only while `display_collection` is set, so only a projection that draws a vector can render it.

The reader has eight gestures, in a gesture table of the projection:

| Key | Gesture | What it stores or does |
| --- | --- | --- |
| Ctrl+C | copy | a deep copy of the selected document, with no selection |
| Ctrl+Shift+C | copy the reference | Julia code that gives the selected document, as text |
| Ctrl+X | cut | what a copy of a range stores, or the selected document itself; and the content's Delete at the same selection |
| Ctrl+N | note | the selected document itself, not a copy: a live bookmark |
| Ctrl+V | paste | the stored document replaces the selection; for a stored view of a content, a second view of the same content does |
| Ctrl+Shift+V | paste a copy | a copy of the stored document replaces the selection |
| Ctrl+Alt+V | paste the same view | the stored document itself replaces the selection, a stored view too |
| Ctrl+/ | toggle | shows the stored document instead of the content |

A key that is not in the table goes to the content, and the reader roots the operation that comes back under `content`.

### A cut is a copy and a delete

Ctrl+X stores what it takes, and adds the answer of the content to Delete at the same selection, in one operation. The content deletes in its own way: the text reader takes a range out, and a number field refuses a delete that leaves no number. A cut that can not delete stores nothing, so a cut never copies alone. The delete comes last, so the selection is where the delete leaves it. A whole document goes into the slice itself, not a copy: it leaves the document, so a cut and a paste move it, a tool too.

Delete and Backspace with no modifier, on a whole selected document that nothing inside answers, take it out of its slot. An element leaves its list, and the selection goes to the element that takes its place, the one before it, or the document that holds the list. A field gets the empty document of the domain of what it held (`get_nothing_document` of its `get_domain_insertion`), which the view of that domain draws. The checks of a paste below decide whether the slot may change. A host that leaves out `:cut` gets no such delete.

### Each edit goes down to its place

The clipboard is outside the history of a window and of each tab. So an edit of the content that a cut or a paste makes is not answered up from the clipboard: it goes down to the document that holds its slot as an `Intent` with a `route`, and each reader and each history on the way reads it, as it reads the answer to a gesture. Ctrl+Z then takes back one cut or one paste. A reader whose IO map holds no children follows no route, so the edit goes to the deepest document of its place that the readers reach, with the rest of the path in the edit. The write of the slice and of the system clipboard stays out of every history.

`ClipboardCollectionToAnyProjection` has the same shape for a list: Ctrl+= adds the selected document to the list, Ctrl+- removes the selected element, and Ctrl+* shows the list.

**The clipboard takes and puts content.** A caret can be in the views of a place that shows its document through views. The clipboard reads its selection as the path of the same place through the content (`find_content_path`), so the selected document, the text of a field and the slot of an element are content, as with no view. An answer that selects a place goes back as the path through the views (`find_view_path`). "Copy reference" writes the code of the path through the content.

The clipboard reads its own `selection` field only, never its content's. Every write of the live selection starts at the root, so by the time a key reaches the clipboard, its own suffix already names what was selected (`PAR-SELECTION-WRITTEN-AT-ROOT`; see [selection.md](../../kernel/selection.md#writing-from-outside-a-gesture)).

### Where a paste can go

A paste replaces a whole document. Three checks decide whether the selection can take it:

1. The selection names a whole document, not a caret or a character range. A caret goes to the text reader of the content.
2. Every document from `content` down to the target accepts a pasted document: `accepts_pasted_document` of `ProjecturedDomain`.
3. The cell of the slot accepts the value, and the document there accepts a replacement: `accepts_pasted_replacement`. A field in an `ImmutableCell` does not.

A selection that ends in a character range of a text or number field is different. Copy and paste then act on the characters of that field with `ReplaceStringRangeOperation` and `ReplaceNumberRangeOperation`, and a cut takes the characters out with the Delete of the text reader. This is how Ctrl+C, Ctrl+X and Ctrl+V work in a text field of a form.

A stored text pasted while the selection names a whole document of another kind is typed over the value of that document: its `value` field, or its only field that holds text or a number. A stored copy of `Al` pasted on a whole JSON string `"Paris"` makes it `"Al"`, and a number takes only a text that is a number. A document with no value of its own, such as a JSON object or a list, refuses the text. With no stored copy and no `from_text`, the text of the system clipboard is pasted in the same way. A stored text on a document of the same kind replaces it, by the checks above. An empty place, such as a new tab or the hole that a cut leaves, takes the stored document; in a hole of a domain, a stored text becomes the insertion of that domain with the text in it, so the hole holds a document of its own domain.

A stored document that is no plain text, pasted at such a text cursor, goes first to the documents on the path of the cursor: each one, from the deepest, can take it with `make_pasted_document_operation(document, path, value)` of `ProjecturedDomain`. The draft of a conversation takes a plot this way, as a part before the text that the person types. Paste-copy gives the document a fresh copy. When no document takes it and the cursor is in the text of a `DocumentInsertion`, the place where a person types the kind of a document, as in a new tab, the paste replaces that whole insertion, by the three checks above. That text names a kind and is no content. Otherwise the paste puts text into the field, as above.

A stored document that is no plain text, pasted while the selection names a whole document, goes first to that document, by the same `make_pasted_document_operation`. A dashboard takes it as a new card and a workflow step as an element, so a paste on the row of a dashboard in an explorer adds a card. Only when the document takes nothing does the paste replace it, by the three checks above.

`find_clipboard_document(document)` returns the document that a selection copies. The default is the document itself. The pane slice adds a method, so the selection of a tab copies the content of the tab and not the frame around it.

### Pastes of a view

A stored document can be a view (`ContentView`) of a content. A view keeps the caret and the folds of one showing, so three pastes of it give three results:

| Keys | The content | The view |
| --- | --- | --- |
| Ctrl+C, then Ctrl+V | a copy | a new view |
| Ctrl+N, then Ctrl+V | the same content | a new view |
| Ctrl+N, then Ctrl+Alt+V ("Paste the same view") | the same content | the same view at a second place |

Ctrl+C stores a copy of the view: a new view of a copy of the content, with the folds of the view (`copy_document` of a `ContentView`). Ctrl+N stores the view itself. Ctrl+V puts in what `make_pasted_document` answers for the stored document, which for a view is `make_sibling_view(stored)`: a second view of the content of the stored view. It starts with the folds of the stored view and its caret as a dormant one, and it never is the stored view. Ctrl+Alt+V puts the stored view itself, so its two places share one caret and one fold, and the place that the live selection reaches draws the caret live ([selection.md](../../kernel/selection.md#a-selection-through-views)). Ctrl+Shift+V puts a copy, as for any document. A paste selects what it puts in as a whole; the caret of the stored view waits in the new view as a dormant one.

A view owns no place that takes a pasted value (`is_admitted_by_declared_type` of a `ContentView` answers `false`), and a cut takes an element out of a list only when the owner of the list accepts the change (`_is_slot_accepting`, the check that a paste makes). So a paste and a cut do not write into a view: its parts are the views of the parts of its content. A paste can replace the whole view at the place that its container owns, and a cut of a view that is an element of a layout takes it out of the layout.

### The reference

Ctrl+Shift+C answers `CopyReferenceOperation`, which holds the clipboard and no path, so it travels up the chain unchanged. When it runs, it reads the complete selection from the root document of the editor, and drops steps from the end until the path names a document: a caret inside a text names the document that holds the text. It writes this code into the slice as a `PrimitiveString` and onto the system clipboard:

    evaluate_reference(editor.document, @reference(editor.document, <path>))

`make_reference_code(reference)` makes the code. The path is the `show` of the reference without its type checkpoints, and `@reference` with the document types it again. In an evaluator, where `editor` is bound, the code gives the selected document itself. A paste at a caret types the code, in this editor or in another program. The operation writes no document, so its inverse is `DoNothingOperation()`.

### The copy

`ClipboardCopyPolicy` is the `CopyPolicy` of a copy; [document.md](../../kernel/document.md) describes the copy of a document under a policy. It goes into every document that accepts a paste. A document that does not accept a paste, such as a tool, is copied as its declared duplicate (`make_document_duplicate`). One policy object copies one tree and remembers each copied node, so a node that the tree reaches twice is copied once.

### The operating system

`make_clipboard_projection(…; to_text, from_text)` connects the clipboard to the operating system. A copy then adds a `WriteOsClipboardOperation` with the text form of the document, and a paste with an empty slice reads the system clipboard. The `OsClipboard` of the editor, a part that the wrapper `os_clipboard` of `build_editor` makes by default, holds the function that reads, the function that writes and the writes that an edit started. `read_os_clipboard()` and `write_os_clipboard!(text)` use the `OsClipboard` of the editor that evaluates the code, and a new one with no editor. By default it calls the first tool that is installed: `xclip` or `xsel`, `wl-paste` or `wl-copy`, `pbpaste` or `pbcopy`. With no tool they return `nothing` and `false`. The inverse of the write is `DoNothingOperation()`, because the system clipboard is not part of the document. A test gives its editor a clipboard in memory, `build_editor(…; os_clipboard = OsClipboard(; read, write))`.

The `clipboard` wrapper of `build_editor` takes `to_text` too. The window of the application gives it the value of a primitive, the natural text of a document that has one (`print_natural_text`), and an empty text for a document with none. So each copy, cut and note of an object writes the system clipboard, and a paste at a caret never types a text older than the stored copy.

The editor never waits for a clipboard tool:

- **A tool has a time limit.** A read or a write that does not end in `CLIPBOARD_TOOL_SECONDS` (2 s) is stopped, logs one warning, and gives `nothing` or `false`.
- **A copy writes on a task of its own.** `WriteOsClipboardOperation` and `CopyReferenceOperation` call `start_os_clipboard_write!`. Each write starts after the write of the same editor before it. A read, and a direct `write_os_clipboard!`, wait for the writes that were started, so a copy and a paste in one frame paste what was copied.
- **A reader reads no clipboard.** A paste that needs the text of the system clipboard answers `PasteOsClipboardOperation(place, projection, copy)`, in a `ReplaceViewStateOperation`, so undo does not record it. The readers above give it the place of the clipboard document, as they reroot any operation. Its evaluation reads the clipboard with `start_document_read!`. A read that ends inside 50 ms pastes in the same evaluation. A later read posts `ApplyOsClipboardPasteOperation`, which pastes in a later frame, at the place that the gesture named. It makes the edit from the root with `read_rooted_operation`, so each reader between the place and the root lifts it, as it lifts the answer to a gesture. When the place holds no clipboard document any more, it pastes nothing and logs one warning.

With `text = true` over a `TextBlock` content, the clipboard copies and pastes character ranges only, and never a node.

### The `clipboard` wrapper of `build_editor`

`clipboard = true | (; gestures, collection, to_text)` is the wrapper of `build_editor` that gives a window the clipboard and the walk of its objects: Alt and an arrow walk the objects of the window, an Alt+double click selects one, and the clipboard copies, cuts and pastes the object that is selected. `gestures` says which of `CLIPBOARD_GESTURES` the window offers, all of them by default; `collection = true` keeps a collection of copies instead of one, only in an editor with no window, because the collection shows its copies in place of what it wraps. It is off by default. The walk acts in the layer `:container` with the number 30, around the chrome of the `shell` wrapper and the cycle of the focus, so it reaches into the bands too, in each window. The clipboard acts in the layer `:window` with the number -30: when the editor makes a window (`is_window_made`), it goes around the screen, inside the trackers, so one clipboard serves every window, and a copy in one window pastes in another. Around the screen it offers no `:toggle`, because the toggle shows the stored slice in place of what the clipboard wraps, and the editor must draw a screen. Its rules read the key inside the `WindowInput` of the window, and the delete of a cut goes to the window that holds the selection. With no window, the clipboard goes around the root in the layer `:container`, with the walk inside it and every gesture it offers.

## How it fits

The clipboard slice depends on the domain slice for the paste hooks, the text slice for the text mode, and the collection and projection slices. The pane slice depends on it. `pred_arguments` of the two wrappers saves only `content`, so a loaded window starts with an empty clipboard.

`make_clipboard_projection` builds a `RecursiveProjection`, so it can be the outermost projection of a window: the arm that dispatches on the clipboard document reads its own keys before a key reaches your projection, and the `Any` arm hands every other document to your projection through a `NestingProjection`.

## Design decisions

- **The wrapper is not in the view.** The view of a wrapped document is the view of the document, so a test or a later stage sees no difference. See [plan/done/clipboard-to-t.md](../../../../plan/done/clipboard-to-t.md).
- **The toggle is a cell write.** It needs no new print of the stages before it. The versioning slice uses the same pattern; see [versioning.md](../versioning/versioning.md).
- **Copy and note are two gestures.** A copy can go anywhere without an alias; a note keeps the live object, for example a tool.
- **The paste rules come from the documents.** A domain blocks a paste with a method of `ProjecturedDomain`; the clipboard has no list of types. See [plan/pending/select-a-widget-and-paste-it-into-a-tab.md](../../../../plan/pending/select-a-widget-and-paste-it-into-a-tab.md), whose clipboard steps are done.
- **The bridge calls a command.** `InteractiveUtils.clipboard` also calls a command, and a new dependency on `InteractiveUtils` would change the manifests of the whole workspace. See [plan/done/clipboard-os-bridge-and-run-example-wrapper.md](../../../../plan/done/clipboard-os-bridge-and-run-example-wrapper.md).

## Usage

```julia
document   = make_clipboard_document(make_json_document_example())
projection = make_clipboard_projection(make_json_projection_example())
run_example(document, projection; name = "clipboard")
run_example("json"; clipboard = true)     # the same wrapper, from the gallery
```

- Example: `clipboard_example`. The general sweeps skip it, because its display cell keeps state between tests.
- Tests: `test_clipboard()`, `test_text_clipboard()`, and `test_clipboard_edits()`, which presses the keys in the window of the application.

## Limits

- The text mode copies a range inside one span only. A range across lines returns `nothing`.
- In the gallery, `clipboard = true` can not go with `tooltip = true`.
- A reference is a path, so a reference through an index goes stale when the tree changes shape, for example when the tabs are moved.
- A paste of text reads the complete selection. A tool that the toolbar of the application opens leaves that selection unwritten from the root, so Ctrl+V into it does nothing until a click places the caret.
- A whole document has the delete of Delete and Backspace only in a window with the `clipboard` wrapper, and a whole plain value, such as the key of a JSON entry, has none, so it takes no cut either.
- In Julia and SQL code, a caret stops at a part that the syntax projection makes, so typing, Delete and the clipboard do nothing at a range there.
