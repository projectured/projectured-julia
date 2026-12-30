# Explorer

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [tree.md](../tree/tree.md), [navigator.md](../navigator/navigator.md), [domain.md](../domain/domain.md)

The explorer slice of `ProjecturedPlatform` shows what an editor holds in one tab: a tree of sections and entries on the left, and the page of the selected node in a navigator on the right. This document says how a section holds its entries, how a person adds, removes, moves and filters them, how a dashboard holds cards, and how the content of a window is kept for the next start.

## How it works

### A section holds entries

An `ExplorerSection(title, entries)` is a list of entries with a title. An entry is any document: a folder, the task list of the editor, a project, a dashboard, another section. A section links its entries and does not own them, so one document can be an entry of many sections, and a removal leaves the document as it is.

`find_navigator_address(::ExplorerSection, document)` asks each entry for the document and puts the place of the entry before the answer. So a document with a root of its own, such as a task group that a Run starts, opens at its full address in the explorer.

Each editor has one root section, `get_session_explorer_content(; editor)`: the section that an explorer in a tab of its window shows when the editor is built, else a new empty one. The wrapper `explorer` of `build_editor` adds it as a part of the editor. The application makes the first content with `make_editor_explorer_content(; editor, entries)` once the editor exists. After the lists of the session, the first content holds the part of the editor of each kind for which `is_session_explorer_entry_type(::Type)` of the tree slice answers `true`, in the order of the names of the types. An editor that has no part of a kind shows none, for these kinds and for the lists, the logs and the statistics of the session: the wrapper that makes the part is off. The method table of the trait is the list, so a package that loads and marks a kind puts its document there, and no table names the kinds. Then come a section of evaluators with one evaluator, whose empty form has the caret, and a section of dashboards with one empty dashboard, so a person can type a form or paste a card without adding either first. After the section of what the editor does now come the settings and the appearance of the editor, each a node of its own at the top level, and last the section of the help.

### An explorer is a tree beside a navigator

`Explorer(content; filter)` holds four documents:

| Field | Document | What it holds |
| --- | --- | --- |
| `tree` | `DocumentTree` of the section | the open places, the shown rows, the mark of the current page |
| `navigator` | `Navigator` over the section | the page, the visits, the address |
| `filter` | `ExplorerFilter` | the words and the kinds that a row keeps |
| `matches` | a `DocumentTree` of `_ExplorerMatch` rows, or `nothing` | the rows that the filter keeps, while it keeps rows out |

`ExplorerToWidget` draws a `WidgetSplitPane` of two sides. The left side holds a bar (the field of the filter, `+` and `▾`) above the tree, or above the tree of the matches while the filter keeps rows out. The right side holds the navigator. Each side is a `LayoutConstraint` with a share of the width, 1 for the left side and 3 for the navigator, so the navigator starts three times as wide. A drag of the divider sets the two widths. After it, the tree keeps its width when the explorer gets narrower or wider, such as by a drag of a divider of the window, and the navigator takes the change. The widths live in the split pane, so a new start of the editor starts at 1 : 3 again. The paths map so:

```
filter.text<rest>    elements[1].child.children[1].children[1].content<rest>
tree.<rest>          elements[1].child.children[2].children[1].<rest>    while no filter
matches.<rest>       elements[1].child.children[2].children[1].<rest>    while a filter
navigator.<rest>     elements[2].child.<rest>
```

The holder of the tree is a `VerticalLayout` whose one child is computed, so the other tree prints when the filter starts or ends. Each layout of the left side carries the part of the path of the split pane below it, so a key reaches the part that holds the caret.

### A press shows a page

The reader of the view reads the answers of the tree and of the tree of the matches:

| Gesture on a row | Effect |
| --- | --- |
| press | the selection stays in the tree, and the navigator visits the page of the document of the row |
| Ctrl+press | the page opens in a new tab, as a navigator rooted at the section |
| double press, Return | the keyboard goes into the page, where it was the last time on that page, or on the whole page |
| right press | the menu of the row |

The tree marks the row of the page of the navigator (`DocumentTree.current`), also after a link on a page moves the navigator.

The explorer keeps a dormant selection (`has_dormant_selection`, [selection.md](../../kernel/selection.md)): while the keys are in the tree, each page keeps the place where they were on it, and while they are on a page, the tree keeps its row. The tree and the navigator show the same documents, so the selection of a row trims the selection of its page to the whole page, and the documents below the page keep the rest. A double press or Return links that rest back: it selects the page, the field of the page whose document keeps a selection, and that selection, when it still fits the page; else it selects the whole page. For a JSON file that is the `FileSystemFile` of the row, `.document`, and the place in the JSON. A new evaluator keeps its caret in its form, so a double press on its row puts the keys there at once.

A visit of the navigator to a page below the root section, such as a link on a page or a match of a search, opens the nodes above that page in the tree (`make_tree_reveal_operation`, [tree.md](../tree/tree.md)).

### The keys of the explorer

`@gestures Explorer` holds the keys that work while the selection is on a row:

| Key | Effect |
| --- | --- |
| Insert, `+` | the menu of the kinds that a person adds, and "Other document" |
| Delete | the selected entry leaves its section, and the section is selected |
| F2 | the caret goes to the title of a section or a dashboard, on its page |
| Ctrl+Shift+Up, Ctrl+Shift+Down | the selected entry moves in its section |
| Ctrl+F | the caret goes to the field of the filter |
| Return (in the field of the filter) | a search for its text below the node of the page |
| "New section" | a command with no key: a new section after the selected entry |

The tree moves its selection with Up and Down whatever the modifiers, so the two keys that move an entry are `override` rules. The explorer is a level of the walk, and the tree is its child: the tree reads a key first, and then the table of the explorer reads the answer of the tree, which only an `override` rule replaces. The default reader of a stage does this. Escape in the field of the filter empties the filter; the reader reads it, as the navigator reads Escape in its address. Return in the field starts a search ([the search below a node](#the-search-below-a-node)).

### The kinds that a person adds

A kind is in the list of `+` when `is_explorer_entry_type(::Type)` of the tree slice answers `true` for it. The list is the insertion candidates of `Document` with that trait, each named by its first insertion alias:

| Kind | Alias | The document of a new entry |
| --- | --- | --- |
| `WorkspaceFolder` | folder | a folder with no place, whose page has a field for the place |
| `TaskGroupList` | tasks | the task list of the session |
| `AssistantList` | assistants | the assistant list of the session |
| `ExplorerSection` | section | an empty section, "New section" |
| `Dashboard` | dashboard | an empty dashboard, "New dashboard" |

A domain adds its own kinds the same way: the research domain a study, "New study",
and the workflow domain a workflow, "New workflow", each of which opens with one
quiet row where the first key makes the first item.

The task list, the assistant list and the workflow list are parts of the editor, and `is_session_explorer_entry_type(::Type)` answers `true` for them. The list of `+` leaves out such a kind when the editor does not have the part, because the wrapper that makes it is off. So each kind in the list gives a document.

"Other document" adds a `DocumentInsertion`, whose page takes the name of any document.

### The add of an entry

`AddExplorerEntryOperation(document; section, index, navigator, selection)` is in the widget slice, beside `OpenFileOperation`, so a menu of the navigator and a command of the pane name it. The editor evaluates it: the entry goes into its section, then the navigator visits its page, and its node is selected. The visit and the selection come after the insert, because neither the page nor the node exists before it. Its inverse removes the entry.

"Add to explorer" adds a document at the end of the root section: from the menu of a part on a page, from the menu of a row below an entry, and from the command "Add the tab to the explorer" of the pane tree.

### The menu of a row

A right press on a row opens one layer named by the row: Open in a new tab; Remove from explorer for an entry, with Move the entry earlier and Move the entry later where the entry can move, or Add to explorer for a node below an entry; Rename for a section or a dashboard; New section and Add… for a section; Open as a list for a node with a lazy list or more than 50 children; then each command of the gesture table of the document that applies now, rerooted from the place of the document in the tree. Each item that the explorer makes names a command of the explorer ([below](#what-an-assistant-calls)): the seven rules of its gesture table, and Open in a new tab, Add the document of the row to the explorer, and Open the children of the row as a list. The menu belongs to the row: its source is the path of the row from the explorer, and the context menu window routes the command of each item to the row.

### The filter

The filter keeps a row when its label holds every word of the text, in any case, and its type is one of the kinds (the kinds are schema types, `get_document_schema_type`, so the files of one format are one kind), or when a row below it stays. The tree of the matches walks the open places of the tree with `collect_read_tree_children`, so it reads the labels of the rows that the tree read, and no disk. Every row of the matches is open. `▾` lists the kinds of the read rows, with the icon `check` on the kinds that the filter keeps. An edit of the filter is view state, so an undo records none.

### The search below a node

Return in the field of the filter, with a text, answers `StartExplorerSearchOperation(explorer, text)`. The node is the node of the page of the navigator, or the root when the content of the navigator is not the root section.

The evaluation makes `ExplorerSearch(root, steps, text; depth = 10, limit = 100, identifier)`. The identifier is `S1`, `S2`, …: one more than the items of the list of the session whose identifier starts with `S`. The evaluation adds the search to the task list of the session and shows its page in the navigator. The caret stays in the field. The operation is no edit, so undo records none, and it answers `is_self_contained_operation`.

The matches are the nodes below the node whose label holds every word of the text, in any case. They lie at most `depth` levels down, there are at most `limit` of them, and they come in the order of the tree: a match, then the matches below it. The walk keeps an entry for each node it enters: a cell of its matches and a cell that calls `demand_tree_children`. A node waits while that cell is provisional. A node on the path to itself is not entered again. A lazy list of children gives its first `limit` nodes.

The result holds these values:

- the matches, each a document, its steps from the node, and the labels of the nodes above it;
- the count of waiting nodes;
- whether the limit or the depth stopped the walk;
- the time from the start to a final result.

`ExplorerSearchToWidget` draws the page. It shows the title ("Find "smoke" below Files"), the line, and a table of the matches with their places. The line reads, for example, "waiting for 3 nodes · 12 matches", "12 matches · 0.4 s", "stopped at 100 matches", "not below a depth of 10" or "stopped". A match is a link, a `WidgetLink`. A press opens its page here (`OpenPageOperation(root, address)`). Ctrl+press or a middle press opens it in a new tab.

The search is a work item of the task list ([task.md](../task/task.md)). Its decoration reads its result, so its row in the Tasks pane, the node of the tasks in the tree, or its page keeps it going. While none shows, it waits. Stop keeps its matches and reads nothing more. Close leaves a closed row.

### A dashboard

`Dashboard(title, cards)` holds `DashboardCard(title, content; columns, height)` cards, which are the children of its node. `DashboardToWidget` draws the title in a field and the cards in a grid in a scroll pane. The grid has as many columns as cards of `card_width` fit in the exact width of the slot, and no more than the cards fill. The grid takes its rows as a `ListNode`, the list form of `GridLayout` with one column, in every place, so it builds and draws only the rows that the page shows: a dashboard of 64 cards on a page of 500 pixels builds 8 of its 22 rows, also in a scroll area that grows on its height. The grid is the content of the scroll pane itself, because a pane scrolls a list only in its content. Each row is a `GridLayout` of the columns of the page, whose cells are the cards of the row. Card `k` is `children[r][1].children[i].child` of the grid: the card `i` of row `r`. The count is a cell that reads the cell of that width, so a drag of a splitter or a resize of the window lays the cards out again, and a width that keeps the count builds no grid. The content of a card draws by the view of its own type, and the page maps `cards[k].content.<rest>` both ways, so a press, a caret and a key in a card reach its document. Insert on the page adds a card whose content is a `DocumentInsertion`. A document that is pasted while the dashboard is selected, as its row in the tree is, or while the caret is on its page, such as in its title, is a new card at the end with the title of the document (`make_pasted_document_operation`). Pasted text goes into the text at the caret.

**The size of a card.** `columns` is how many columns of the page the card spans: `1` (the default), `2`, … or `:all` for the whole row, and a card that asks for more than the page has takes the whole row. The cards flow row by row in their order, and a card that does not fit in what a row has left starts the next row (`compute_grid_places`, the placement of `GridLayout`), so a narrow page reflows them. `height` is `:content` (the default): as high as the content and at most the visible height of the page, so a higher content scrolls inside the card; `:page`: the visible height of the page; or a number of pixels. The body of a card is a `WidgetScrollPane` bounded by the height less `card_chrome`, the height that a card draws around its body, which `make_graphics_projection` measures from the card projection; a table of 9,000 rows in a card builds only the rows that show. With no visible height, `:content` and `:page` are as high as the content. A `.pred` file keeps both fields.

**One card fills the page.** `Dashboard.maximized` is the card that fills the page, or `nothing`. It is view state, as `PaneTree.maximized` is: a save keeps none (`get_view_state_fields`), an undo records none (`ReplaceViewStateOperation`), and two tabs of one dashboard share it. The page then shows the title of the dashboard and that card, one column wide and as high as the visible height of the page; the other cards are hidden, not closed. Three gestures make a card fill the page and give the page back: the button in the title of the card, which shows while the pointer is on the card and says maximize or restore (`:maximize`, `:minimize`); a double click on the text of the title; and Escape, which gives the page back only while a card fills it and does what it did before otherwise. Ctrl+M stays the maximize of a pane group. The gesture that makes a card fill the page selects the part that made it, so Escape reaches the dashboard.

**The menu of a card.** A right click on a card opens its menu, `compute_context_menu(::DashboardCard)`, and the command of the same name runs it by the palette. It has two submenus: Width (1 column, 2 columns, 3 columns, Full row) and Height (Fit content, One page, 240 px, 360 px, 480 px, 720 px). Each item is an edit of the field of the card, one entry of undo, and the layout follows.

A dashboard holds what its cards show, as a tree holds its open nodes. A card keeps the view of its content (`make_document_view`) in `content_view`, a `NavigatorViewSlot`, which a walk does not enter and a save does not write, as a navigator keeps the view of its page. The card draws that view, and the path of its content goes through the field of the view that holds the content: `cards[k].content.<field>.<rest>`, except a part that the view introduced. The acquire of the dashboard makes the view of each card that has none, or whose view another holder holds (the duplicate of a tab), and holds the view of each card. A view holds its content, so a file in a card watches its file while the dashboard is held, and a file that a tab shows too is one file document with a view in each place: the card keeps the `FileView` of the file in its slot, with a scroll pane of its own ([fileformat.md](../fileformat/fileformat.md)), and a content such as a folder reads while its dashboard shows. An edit of `cards` changes what the dashboard holds (`ChangeHeldDocumentsOperation`): the views of the cards that leave are released and the views of the cards that come are acquired, in the same answer as the edit, so an undo of the edit gives back what was held. The answer to Insert and a paste on a dashboard (`make_pasted_document_operation`) carry the change when they are made, because the key reaches the dashboard also from its row in the tree, where no reader of its page answers. An edit that a verb routes to `cards`, such as `insert_elements!` and `delete_elements!`, takes the path of the node of the dashboard in the tree of the explorer (`tree.root.entries[k].cards`), which no reader of the page of the dashboard reads, so the reader of the explorer adds the change to the edit that it answers (`_add_card_holds`), as it adds the reveal of a row to a visit. The reader of the page adds it to such an edit of a dashboard outside an explorer, which the default reader of a stage does not follow into a field that no part of the page draws. The make of the view of a card is view state, which an undo does not record.

**A view that keeps a selection of its own.** The page of a file and a card keep the view of what they show beside it: `document_view` of the row of a file, and the slot `content_view` of a card. A view of a file that shows the file through views keeps its own caret, so the selection of the page goes through the view: `document_view.<rest>` for a file, and `content_view.view.<rest>` for a card, in a dashboard and as a page by itself. Each page and each card then has a caret of its own. The same place has its path through the content, `document.<rest>` and `content.<rest>` (`find_content_path`, [focus.md](../focus/focus.md)). A file keeps its document when its page closes also for a place that its view keeps.

### The file of the content

`get_explorer_content_file(folder)` is `projectured/explorer/<name>-<hash>.pred` in the state folder of the user, with a 32-bit FNV-1a hash of the absolute path. `save_explorer_content!(content, path; folder, editor)` saves the section as a `.pred` file saved alone (`save_file_text!`), each entry as its kind writes itself, with `folder`, the work folder of the window, as the base of its names: a file document that a card holds is written as `file("notes.txt")` (`file("../other/notes.txt")` outside the folder), and the save writes nothing of that file. `load_explorer_content(path; folder, editor)` reads it with the file itself spliced, so a dashboard at two places is one object, and then gives each `file("…")` the file document that `editor` holds for that file (`open_file_document!`): the file document of a tab, else one that is not read yet. It answers `nothing` when the file is missing or does not read. A part of the editor writes a mark that a load gives back as the part of the editor that loads it. A file of an explorer, as the window file writes it, keeps the section only.

### What a row and a control say

Each row says what it holds when the pointer rests on it: the decoration of its document gives a function that makes a `TooltipNote` at that moment (see [tooltip.md](../tooltip/tooltip.md)). The filter field says what it keeps, its key (Ctrl+F) and what Return and Escape do; the kinds item says the kinds shown; the add item the kinds it offers; the items of the row menu say what they do, with the keys of Remove, the moves and Rename; the card of an entry on a section page says the note of the entry.

### What an assistant calls

An assistant works in the explorer with the verbs of its scope, and moves no selection of the person:

| Verb | What it does |
| --- | --- |
| `find_explorer_content()` | answers the root section as a part of the window, through the first tab that shows an explorer of it |
| `insert_elements!(content.entries, index, [document])` and `delete_elements!` | add and remove an entry, as an edit that undo takes back |
| `describe_commands(entry)` and `run_command!(entry, command)` | list and run the commands of the row of a node, such as `RemoveExplorerEntryCommand()` |
| `open_explorer_page!(part)` | shows the page of a node, or of a document that an entry holds, in the navigator, and opens the rows above it |
| `format_tree_node_label(entry)` | the label of a node as the tree shows it |

`Dashboard`, `DashboardCard` and `ExplorerSection` are in the scope too, so the assistant makes the documents that it adds.

The commands of a row are the commands of the explorer, which `make_command_operation` does at the row ([gesturehelp.md](../gesturehelp/gesturehelp.md#the-commands-of-a-part-for-a-verb)). `run_command!` takes the moves of the selection and of the page out of the answer: a removal is only the delete, and a move and a new section add with no selection and no page. Rename and Add… are not commands for an assistant, because one puts the caret in a field and the other opens a menu for the person; the assistant renames with `replace_referenced_value!(entry, :title, text)` and adds with an insert. A path of the navigator does not follow an insert or a delete before it, so after a removal by an assistant the page of a later entry can show the entry after it.

## How it fits

The slice uses the collection, domain, file format, focus, gesture help, layout, navigator, pane, projection, serialization, style, task, tooltip, tree and widget slices. It is included after the task slice. The shell uses it for the button Explorer of the toolbar, and the application uses it for the first tab of the window. A kind of another slice joins the explorer through the generics of the tree slice, `is_explorer_entry_type` and `is_session_explorer_entry_type`, with no code of this slice.

## Design decisions

- **An entry is a plain document.** A section links documents and wraps none, so a document shows the same in the explorer and in a tab. The owner chose it on 2026-10-17 ([the-explorer-shows-what-the-editor-holds.md](../../../../plan/done/the-explorer-shows-what-the-editor-holds.md), Q0).
- **The matches are a second tree.** A filter inside the tree would change the index path of every row, which the maps, the open places and the shown rows of the tree read.
- **Insert opens a menu.** The completion of an insertion filters by the type of its place, and the trait of the kinds is no type, so a typed name could not show the list.
- **The add evaluates its visit after the insert.** A visit made before the insert finds no page.
- **A search is a computation and a work item.** It shares the reads of the tree, follows the stored state, and needs no task of its own. Its row and its page keep it going. The reasons are in [the-search-below-a-node-reads-the-folders-it-needs.md](../../../../plan/done/the-search-below-a-node-reads-the-folders-it-needs.md) (Q2 and Q4).

## Limits

- **The field of the filter keeps its least width.** A text field takes the width of its text, and no text field fills its slot.
- **A dashboard with no exact width has one column.** With no exact width at the print, as in an editor with no window size, the cards stand in one column.
- **A write to `cards` or to the content of a card that passes no reader changes no hold.** The assistant edits through operations, so its edits pass the reader; a content that a person or a program replaces with a direct write is not held until the dashboard is acquired again.
- **A search does not watch the folders that it reads.** A later change on disk reaches its result only through a holder of the folder, such as an open node of the tree.
- **The tree holds a removed document until its next toggle or scroll.**
- **A card has no key that removes it.**
- **A kind of a package enters only a new first content.** A window that restores a content file saved before the package loaded, and a window that started before the package loaded, do not hold the part of its kind. A person adds it with `+` when the kind is also an entry kind.

## Layer structure

The slice is the folder [source/platform/explorer/](../../../../source/platform/explorer/), and `ExplorerModule` is its module.

```
explorer/ExplorerModule.jl        (ExplorerModule): the module, its exports and its include order
    ├─ ExplorerFilter.jl          : ExplorerFilter, the rows of the matches, the kinds of the read rows
    ├─ ExplorerDocument.jl        : ExplorerSection, Explorer, the root section of an editor, the kinds of +, the verbs of an assistant
    ├─ ExplorerToWidget.jl        : the view, its maps, and its reader
    ├─ ExplorerSectionToWidget.jl : the page of a section
    ├─ ExplorerSearch.jl          : ExplorerSearch, StartExplorerSearchOperation, the walk of a search
    ├─ ExplorerSearchToWidget.jl  : the page of a search
    ├─ Dashboard.jl               : Dashboard, DashboardCard
    ├─ DashboardToWidget.jl       : the page of a dashboard
    ├─ ExplorerRowMenu.jl         : the menu of a row, and the commands of a row for a verb
    ├─ ExplorerEntryEdits.jl      : the add of an entry, the keys of the explorer
    └─ ExplorerContentFile.jl     : the file of the content in the state folder
```

## Tests

`test_explorer()` in `ProjecturedPlatformTest`, in `test/platform/explorer/ExplorerTest.jl`:

- a section is a node and lists its first children, and says where it holds a document;
- a press shows a page, Ctrl+press opens a tab, a double press puts the keyboard in the page, where it was;
- the folders of a workspace are nodes, and a file is one document for its page, its tab and the open files;
- the page of the open files is a table of the files, which a filter and Show all keep, and a press on the name of a file opens its page;
- a file that a person edits on its page stays in the open files after another page takes its place, until a reload discards the edits;
- the kinds of `+`, a folder with no place, Insert, Delete, the moves, F2, the menu of a row and the command of the pane;
- the filter, its kinds, and the tree of the matches;
- a dashboard with its cards, a key in a card, and Insert;
- a dashboard holds the content of its cards, and a file in a card watches its file;
- a dashboard of 60 cards in a scroll area that grows prints only the cards on the screen;
- a document pasted on the row of a dashboard, or at the caret on its page, is a new card;
- Return in the filter searches below the node of the page and reads the folders that nobody opened;
- a search goes on while its page or its row shows, and waits while neither does;
- a search stops at its depth and at its limit, and a stop keeps its matches and reads nothing more;
- the file of the content, read back as the session of the next editor.
