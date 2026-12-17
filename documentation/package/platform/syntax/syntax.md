# Syntax domain

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [text.md](../text/text.md), [projection-system.md](../../kernel/projection-system.md), [domain-anatomy.md](../../../design/domain-anatomy.md)

The syntax slice of `ProjecturedPlatform` holds the generic tree between a structured document and styled text: leaves and compounds with delimiters, separators, indentation and a fold state. Every domain with a text form prints to it, and `SyntaxToText` prints it to a `TextBlock`. This document says how the tree is built, how `SyntaxToText` splices the output of the children, and how the shared insertion leaf and placeholder printer work.

<img width="396" alt="Syntax example" src="../../../asset/image/example/syntax.png">

## How it works

`SyntaxLeaf` is the only leaf. It holds a `value` and an optional `open` and `close`, each a `TextString`. Every other type is a `SyntaxCompound`:

| Type | Kind | Holds |
| --- | --- | --- |
| `SyntaxNode` | `SyntaxSequence` | `children`, `open`, `close`, `sep`, `indentation`, `collapsed` |
| `SyntaxConcatenation` | `SyntaxSequence` | `children` only |
| `SyntaxSeparation` | `SyntaxSequence` | `children` and a `separator` |
| `SyntaxDelimitation` | `SyntaxWrapper` | `content`, `opening_delimiter`, `closing_delimiter` |
| `SyntaxIndentation` | `SyntaxWrapper` | `content` and an `indentation` |
| `SyntaxCollapsible` | `SyntaxWrapper` | `content` and a `collapsed` flag |
| `SyntaxNavigation` | `SyntaxWrapper` | `content` only; it marks a place where the caret can stop |

A sequence addresses child `i` as `.children[i]`, and a wrapper addresses its one child as `.content`. `build_syntax_child_path` and `peel_child_step` are the only functions that see this difference. Tree navigation, collapse, the printer and both reference maps are written against `SyntaxCompound`, so a wrapper is a real level of the tree and not a special case.

**The compound contract** is the set of functions that describe a compound. Each function has a default of `nothing`, `0` or `false`:

| Function | Answers |
| --- | --- |
| `get_opening_delimiter`, `get_closing_delimiter`, `get_separator` | `field => span`, or `nothing` |
| `get_indentation` | the indentation, `0` when the compound does not indent |
| `is_syntax_collapsed` | whether the compound is folded now |
| `is_syntax_collapsible` | whether it can fold; only such a compound gets a fold marker |

`SyntaxNode` has a method of each function that reads its own fields. A wrapper has a method of only the one function that matches its name. Code that reads `node.indentation` works for a `SyntaxNode` and not for a wrapper, so call the contract when the input can be any compound. A delimiter comes back as `field => span` with the name of the document field. So a caret in the span maps back to `.<field>{k}`, and the printer does not depend on the name of the field.

**An absent delimiter is `nothing`, not `TextString("")`.** An absent delimiter makes no span and so no caret. An empty `TextString` makes a span that draws nothing and still holds a caret. A bare empty `String` becomes `nothing`. A `TextString` stays, because its content is a cell that can grow later. The tag close of an XML element changes between `" "` and `""`.

### The splice of SyntaxToText

`SyntaxToText()` is a `TypeDispatchingProjection` with `SyntaxLeafToText` for the leaf, one shared `SyntaxCompoundToText` for every compound, and `SyntaxListToText` for a lazy `ListNode`. The chain wraps it in a `RecursiveProjection`.

**Syntax text is a block of `TextLine`s, and a break is text.** A text run holds no `'\n'`. A field of the syntax holds a `TextString`, which is one run, or a `TextBlock` of lines. A string with a `'\n'` given to a field, such as `open = "[\n"`, becomes such a block in its style, and so does a `TextString` whose content is a constant with a break. A domain gives a value of many lines as `make_text_block`, with a function inside `bound`. A leaf prints the lines of its texts in order: the first line of each text joins the line before it. It never reads a run, so an edit of a run leaves its lines valid. Each line of a leaf after its first is a line of the chrome, so a value of many lines follows the indentation of the code around it.

**A compound prints only its own level.** It prints each child through `print_child` and joins the lines of the child output into its own lines: the first line of the child joins the open line, every other line follows, and the last line of the child is the open line after it, where the separator or the closing delimiter goes. It never walks the subtree below a child. `_splice_compound` lays out every compound in the same five steps. They are the fold marker, the opening delimiter, the children with separators, the lines and their indentation, and the closing delimiter. A compound whose contract returns `nothing` or `0` for a step adds nothing for it. A folded compound prints no children and adds one ellipsis span. The breaks of the delimiters frame the children: a compound that shows no child, because it has none or the syntax folds it, prints only the first line of its opening delimiter and the last line of its closing delimiter, so it reads `[]` or `[…]` on one line.

**A view can fold the text in place of the syntax.** With `SyntaxToText(; text_folds = true)`, a compound prints its children whether it is collapsed or not, and a collapsible compound that indents and takes more than one line gives its first line a `TextFold`. The fold shares the `collapsed` cell of the compound, so the toggle of `TextFolding` toggles the compound; it holds the lines after the first, and its placeholder is the ellipsis and the closing delimiter. On a line that two compounds start, the fold of the outer one wins; a joined line keeps its own fold and takes the fold of the first line of a child when it has none. The lines stay in the text, so the numbers before `TextFolding` count them.

The IO map, `SyntaxCompoundToTextIoMap`, records where each part went. Each index is an entry of `flat_elements`, the flat list of the output: each span of each line in order, with an entry for the break and one for the indentation of each line after the first. A break counts one flat offset and an indentation its width, so the offsets of the list are the flat offsets of the output.

| Field | What it holds |
| --- | --- |
| `child_iomaps` | the IO map of each child |
| `flat_elements` | the flat list of the output |
| `child_elem_ranges` | the range of entries that the lines of each child fill |
| `chrome_lines` | for each line, whether its indentation is of the chrome of a compound |
| `marker_index` | the fold marker, or 0 |
| `ellipsis_index` | the ellipsis of a folded node, or 0 |
| `own_spans` | each entry of a delimiter span, as entry `=>` (document field, offset in the span) |
| `sep_indices` | each entry of each separator span, as entry `=>` offset in the span |

A parent speaks to a child in the language of the child output: a flat caret, a whole span `[i, j]` of a line, or characters of such a span. So a child that another projection prints works as a syntax child does. Both reference maps use these ranges. A path under `.children[i]` goes to the map of child `i`, and the result moves by the start of the range of that child. A whole-element selection of a child becomes a `TextSpanReferenceStep` box over the range. A caret in a delimiter maps back to `.<field>{k}`. A caret on the marker, a line break, an indentation, the ellipsis or a separator maps back as a projection-introduced position, because no document field holds it. A separator is not in `own_spans`: one field makes `n - 1` spans, so a caret in one of them names no single place in the document.

**A break in a text starts a line, and `indentation` only indents.** A line that a break in the opening delimiter or in the separator starts is inside the compound, at `indentation × indent_size` from the line of the compound. A line that a break in the closing delimiter starts is at the line of the compound. So `open = "[\n"`, `sep = ",\n"`, `close = "\n]"` and `indentation = 1` put each child on a line of its own one level in and the `]` on a line of its own, and texts with no break keep a compound inline. These are lines of the chrome. When a compound joins a child, it moves every line that the child marks in `chrome_lines` by its own `indentation × indent_size`, as the `nest` of a pretty printer does, and it marks them in its own list. The line a child starts on stays where the break before it put it, so `SyntaxIndentation`, which has no text, indents only the lines inside its content. The indentation adds up compound by compound, and no compound computes its absolute depth.

**An edit of a break is a flat edit.** Enter in a text of lines is `ReplaceTextRangeOperation({k:k}, "\n")`, and Backspace at the start of a line or Delete at its end is a flat edit that covers the break. Such an edit stays flat up to `SyntaxToText`: a compound gives it to the child that holds its whole range, in the flat offsets of the child, and a leaf maps it to the flat range of the field that holds it, which is the range of the string of a bound value. A projection that gives a value of one line declines a break, so Enter there goes on to the keys around the text, such as the one that makes an insertion.

The reader has the same shape. An edit in a span of child `i` goes to the reader of that child, and `.children[i]` goes in front of the result. An edit in a separator span changes the one separator field, so every gap changes. An edit on other spans of the node gives `nothing`. A click on the marker or on the ellipsis gives a `ToggleCollapseOperation` for the node, and an Alt+double click selects the whole leaf or node under it. Ctrl+. arrives with no target, and the reader resolves it to the innermost compound that can fold and holds the caret.

`SyntaxListToText` prints a lazy list of syntax as a lazy list of the lines of its elements, with no separator between two elements, because a line implies its break. Element `k` maps to the run of its lines, counted from the head, and a part of an element maps to the line, the span and the characters that hold it.

**A range maps when one part holds it.** A non-empty range of characters maps in both directions when all of its characters are in one field: the value of a leaf, a delimiter of a leaf, or one entry of a delimiter of a compound. The backward map gives `.value{s:e}`, `.open{s:e}` or `.close{s:e}` with the direction of the range, and the forward map gives the flat range of those characters. Each map finds the part of the first character and of the last character of the range, so a range that ends at the border of a value and its delimiter belongs to the value. A range with characters in two fields, in the other chrome of a compound such as a separator, in an indentation that a level widened, or in two children has no image, and the key that would make it declines. `SyntaxListToText` maps no caret back, so it maps no range either.

**An Alt+double click and a move name the character under the pointer.** The text view names it as a range of one character, so the map above gives the delimiter or the value under the pointer, also beside the edge of the two, where a caret belongs to one of them only. On a character that no field holds, such as a separator or an indentation, the reader of the compound takes the place at the start of the character, which lies in the entry of the character and names the node that drew it.

**A caret at the edge of a value is on the value.** A value can end where a printed text starts: a delimiter, a separator or a break. The two carets are one place on the screen, but only the value takes a typed character. So the backward map gives the caret on the value:

- In a leaf, the map returns `value{n}` and not `close{0}`. Without this, the only caret of an empty string could not be reached.
- In a compound, the map asks the children that touch the caret, the nearest child first. In `(a)`, where `a` is a leaf with no quotes, the caret before `)` is `.children[1].value{1}` and not `.close{0}`.

Where two values meet, as in a concatenation of `a` and `b`, the caret is at the start of the second value. So a domain must print a fixed text, such as a parenthesis, as a delimiter or a separator of a compound. If it prints the text as the value of a leaf, the caret at the end of the token before it goes to that fixed text, and a typed character is lost.

### Tree gestures

The keyboard half of the reader is two `@gestures` tables in `source/platform/syntax/SyntaxDocument.jl`. They walk selection paths and read no pixels.

| Key | On | Edit |
| --- | --- | --- |
| Ctrl+Alt+Home | a compound or a leaf | select the root node, or the whole leaf |
| Ctrl+Space | a compound or a leaf | toggle between a whole-element selection and a text caret |
| Alt+arrow | a compound | move in the tree from any selection |
| Up, Down | a compound | move in the tree, only when a whole element is selected: Up to the parent, Down to the first child |
| Left, Right | a compound | move in the tree, only when a whole element is selected and it renders no character; on an element that renders a character they return `nothing`, so the text puts the caret at its start or end |

The table is on `SyntaxCompound`, so every wrapper type has tree navigation. `SyntaxCompoundToText` gives a `KeyDown` to this table and keeps only the mouse arms.

### The insertion leaf

`InsertionToSyntaxLeaf(commit; prefix, suffix, completion, commit_at_key, cancel, popup)` prints a document that has an editable `value` string as a typed-name buffer. The output is a `SyntaxDelimitation` around one leaf: `prefix`, the typed value, a pale continuation, `suffix`. The colour of the value and the text of the continuation are computed cells over `completion(insertion, place)`, so the feedback changes with each key and nothing prints again. `place` is the declared type of the place where the insertion stands, `Any` when it is unknown: the print finds it in the reference of its context with `find_declared_place_type`, and prints with a copy of the rule that holds it, so the reader of the insertion gets the place too. A policy that names candidates keeps only what the place admits; a policy that parses, as for SQL and for a primitive value, takes `place` and ignores it.

The default policy is `name_completion` of `ProjecturedDomain`. It returns one of four states:

| State | The typed value | The continuation |
| --- | --- | --- |
| `:empty` | the neutral colour | none |
| `:invalid` | red | none |
| `:ambiguous` | green | none; Tab adds the part that all the matching names share |
| `:unambiguous` | green | the rest of the one matching name |

The keys that edit the text of the buffer are those of the text domain, as in every text: the edit comes back as a range edit of `value`. The other keys are in a gesture table of the projection, `get_projection_gesture_bindings`, because two of them call the projection. Enter calls `commit(insertion, text, place)` and replaces the buffer with the result. Escape replaces it with `get_nothing_document(typeof(insertion))()`, the placeholder of the domain, or with what the option `cancel(insertion)` gives. The `placeholder` is a text, or a function of the insertion that gives one, so the type-in of a primitive shows its own. Tab adds the extension; `make_completion_operation(insertion, caret; completion, place)` makes that edit from the caret of the insertion or of a view of it, so the key table of a view of an insertion has the same Tab. **Insert widens the insertion**: where the place admits a `DocumentInsertion` as it is, it replaces the insertion of a domain with a `DocumentInsertion` that holds the same text, so a person can type a document of any domain there, such as `xml element` in a `JsonArray`. Where the place admits no `DocumentInsertion`, the key is not offered: in Julia code, which admits a document of another domain only as a `JuliaObject`, Insert does nothing. When the table gives `nothing` for a key, the key goes to the `@gestures` table of the insertion document. So a type-to-replace key of the domain still works on the buffer.

**A list of the kinds opens under the buffer.** With the option `popup`, a key that types text into the buffer also opens a `WidgetChoiceList` of the kinds that the text after the key names in the context menu window, under the buffer: the kinds of `find_insertion_choices` over the root of the insertion and its place, the whole-name matches first, at most twelve, each the row of `make_insertion_choice` with its icon and the first sentence of its docstring. The key comes either as a key of the buffer or as a text edit from a later stage, and both take this way. While the list is open, the selection stays in the buffer: the list gives a key of the text on, so the text domain edits the buffer, and that edit opens the list again with the new text. Up and Down move the row of the list, Return puts a new document of the kind of the row in place of the buffer, and Escape closes the list and keeps the buffer. `DocumentInsertionToSyntaxLeaf()` turns the option on, so the add of an element, the "Other document" of an explorer, a new card of a dashboard and a new tab show the list; the insertion of a domain, which a person types in place, as in a JSON array, shows none.

**A key can replace the buffer at once.** With the option `commit_at_key(insertion, text, caret)`, a key that edits the text asks it for a document for the text after the key. When it gives one, the key replaces the buffer with that document, whose caret is at `caret`; when it gives `nothing`, the key edits the text. A key that comes as a text edit from a later stage takes the same way. The type-in of a primitive uses both options.

Two constructors cover the name insertions. `DocumentInsertionToSyntaxLeaf()` shows "Type a kind" while it is empty, completes over every document type and opens the list of the kinds at the first key. `DomainInsertionToSyntaxLeaf(root)` completes over the candidates of one domain without the domain prefix, so inside a `JsonInsertion` the name `string` makes a `JsonString`. Its `placeholder` keyword gives the text that an empty buffer shows in place of the frame, in the colour of the label: JSON passes `"enter json value"`, as its empty key shows `enter key`. A caret on the placeholder, or on the completion hint, is the caret at the end of the name. The candidates come from reflection over the loaded types; [domain.md](../domain/domain.md) describes it. A domain whose buffer holds source text passes `completion = parse_completion(parser)`, and the value is green when it parses. `SqlInsertionToSyntaxLeaf` is built this way. `JuliaInsertionToSyntaxLeaf` is a separate projection, and the `@gestures JuliaInsertion` table holds its commit and its Tab.

### The placeholder printer

`InsertionNothingToSyntaxLeaf()` prints every `*Nothing` placeholder that `@domain` makes. It shows a muted italic label made from the type name: `JsonNothing` prints "empty json". It has no reference maps of its own. The fallback of `Projection` maps a whole-element selection, and it keeps a caret on the label as a projection-introduced position.

**A typed key on the placeholder runs the create gesture of the document type.** The text stage turns the key into an insert on the label, which arrives as a `ReplaceStringRangeOperation`. The reader gives it back to `read_gesture` on the placeholder as a `KeyPress`. So `{` on "empty json" makes a `JsonObject`, from any caret and without a whole-element selection first. A key with no create rule does nothing, and a delete does nothing. The Insert key goes through the fallback to the placeholder table and opens the insertion buffer.

`SyntaxNothing` does not exist. `SyntaxInsertion` is declared, but no projection prints it and no code makes one; see [plan/pending/simplest-syntax-document.md](../../../../plan/pending/simplest-syntax-document.md).

### The bridges

- `ObjectToSyntax()` reflects any Julia value into a tree by its runtime type. A struct becomes a node of its type name and one node for each field. A `Bool`, number, string, `Symbol`, `Char` or `nothing` becomes a leaf. A type becomes a leaf of its name, because its fields reach the whole type system, and so does a `TextMeasure`, because its fields hold the bytes of the fonts.
- `ObjectFieldToSyntax()` prints one field of one object, an `ObjectField` of the primitive slice, as the name leaf and the value. `ObjectToSyntax` prints each field from its `Cell` through `CellToSyntax`, so a write to the cell repaints the field. An `ObjectField` has no cell, so it needs a separate projection. Put its row in front of the `ObjectToSyntax` table, or the `Any` row prints the whole object.
- `CollectionToSyntax()` prints a `CellVector` as a node in brackets and keeps a `ListNode` lazy.
- `MarkedTextToSyntaxLeaf(; theme, style, appearance)` prints a `MarkedText` as one `SyntaxLeaf` (`source/platform/syntax/MarkedTextToSyntax.jl`). The value of the leaf is the block of lines of `MarkedTextToText`, bound to the field `text`, so a key, Enter and a paste in the block edit the string. A document that holds a marked text, such as a section of C++, shows its colours among its other parts with it. See [text.md](../text/text.md).
- `PrimitiveToSyntax()` prints a `PrimitiveBool`, `PrimitiveNumber` or `PrimitiveString` as a leaf, and a `PrimitiveInsertion` as a type-in.
- **The type-in of a number.** `PrimitiveNumberToSyntaxLeaf` with `allows_type_in` reads a key whose text the number can not show, such as `-`, `1e` or `12.`, as a replace of the number with a `PrimitiveInsertion` of that text, limited to a number (`make_number_edit_operation` of [primitive.md](../primitive/primitive.md)). A range edit is no path operation, so the leaf reads it with a method for `ReplaceRangeOperation` over the default reader. Only `PrimitiveToSyntax` turns the option on, because its table also prints the type-in; the math domain prints its numbers with the same leaf and the option off. `PrimitiveInsertionToSyntaxLeaf()` is the source insertion of the type-in: its text is green when it parses as one of the allowed types and red when it does not, a key whose text an allowed type shows exactly replaces it with that document (`commit_at_key`), Enter replaces it with the first allowed type that the text parses as, so `1.50` becomes `1.5`, and Escape puts the first allowed type with no value (`cancel`). An empty type-in shows `enter a value`.

`make_natural_to_syntax_dispatch(; appearance)` builds the table of the general renderer, and passes the `Appearance` of the editor to every row. The rows that domains give with a method of `make_natural_syntax_rows` come first. Then come `PrimitiveToSyntax`, the placeholder and insertion rows of `Text` and `Document`, `CollectionToSyntax` and the `ObjectToSyntax` table. The `DocumentNothing` and `DocumentInsertion` rows are what an empty pane tab shows.

### Views of the syntax

A `SyntaxLeaf`, a `SyntaxNode` and a `SyntaxDelimitation` have views ([SyntaxView.jl](../../../../source/platform/syntax/SyntaxView.jl)); the other compounds have none. The caret and the fold are state of the view, and the tree holds neither.

- **`SyntaxLeafView(viewed)`** keeps the caret of one view of a leaf, a path of the leaf such as `.value{3}`, or `∅` for the whole leaf. Its key table has Ctrl+Alt+Home (select the whole leaf), Ctrl+A (select all) and Ctrl+Space (toggle the structural and the text cursor).
- **`SyntaxNodeView(viewed, children, collapsed)`** keeps the caret and the fold of one view of a node. `children` holds the view of the list of the children of the node, a `CellVectorView`, which gives the view of each child at the index of the child and follows the children by identity, so `.children[2].value{3}` is a path of the view and of the node. `collapsed` is the fold of this view. A closed view shows the first line of its node and the placeholder of its fold, and another view of the same node keeps a fold of its own. Its key table has the keys of a node: Ctrl+Alt+Home (select the root node), Ctrl+A, Ctrl+Space, and the arrows. A plain arrow moves the selected node (`_navigate_selected_syntax_node`), and Alt with an arrow navigates the tree.

- **`SyntaxDelimitationView(viewed)`** keeps the caret of one view of a wrapper, a content between two delimiters, such as the place where a person types a new value. It is one view of the whole wrapper: its caret is a path of the wrapper, such as `.content.value{3}`. Its key table is the table of `SyntaxNodeView`.

**A character typed where two parts share a place.** Two parts of a node can share one position of the text, such as the end of an empty delimiter and the start of the content after it. The print of a node with no view reads the caret of the node to choose the part. A node under a view has no caret, so the view of the node chooses with its own caret: a method of `read_view_operation` for `SyntaxNodeView` and `SyntaxDelimitationView` turns an edit of zero width at the place where the caret of the view shows into an edit at that caret.

A step of `SyntaxToText` for views is `ViewingProjection(SyntaxToText(text_folds = true))`. With `text_folds`, a collapsible node keeps its children in the text and makes a `TextFold` over their lines, so the closed state is not in the text itself. The step gives a `TextView` of the text of the node. The view computes its `closed_folds` from the views of the nodes: the fold of each `SyntaxNodeView` that is closed (`map_view_state!`). `TextFolding` then hides those lines in that view only. A click on the placeholder of a fold, or Ctrl+. in a fold, reaches the step as a `ToggleCollapseOperation` of a `TextFold`, and `read_view_operation` turns it into a `ToggleFoldOperation` at the path of the view of the node whose print made the fold. The operation flips `collapsed` of that view and changes no tree.

```julia
node = SyntaxNode(...)                          # the tree holds no fold
view_a, view_b = SyntaxNodeView(node), SyntaxNodeView(node)
view_a.collapsed = true                         # closed in view_a, open in view_b
```

Limits: a child that is not a node, a leaf or a wrapper with a view prints as content, and takes no caret in its text inside a view. The content of a wrapper has no view of its own: the view of the wrapper keeps the path into it. A chain of `SyntaxToText` that has no view, which is most of them, keeps the caret in the tree, and its fold is a cell of the node that each print makes.

### The theme

`SyntaxTheme` holds the text of each kind of leaf that this slice prints (a
boolean, a number, a string and its quotes, a symbol, a nothing, a reflected
boolean), of the name of a type and of a field and of a note (an undefined field, a
cycle, an empty placeholder), of a delimiter and a separator of a collection, and of
the parts of an insertion and the colors of its completion states. The leaves, the
reflection, the collections, the insertions and `SyntaxToText` take `theme`; with none they draw
the default values. The natural renderer gives them the scaled `SyntaxTheme` of
its `Appearance`, so at a font scale of 1.5 its syntax is 1.5 times as large. A
domain that prints its own leaves styles them from a theme of its own.

## How it fits

The syntax slice depends on the kernel and on the text, domain, natural, primitive, collection, projection, style and widget slices; the widget slice gives the list of the kinds of an insertion. Every domain with a syntax chain depends on it; [domain-anatomy.md](../../../design/domain-anatomy.md) shows the chain.

It adds `make_natural_fallback_rows(::Val{:syntax}; …)`, the reflection table as the fallback of the natural renderer, and the rung from syntax to text. So a session that loads `ProjecturedPlatform` can draw a document of any shape, and the natural slice does not name this one. The fallback has a row for `SyntaxDocument` too: a syntax tree that a view puts among its parts, such as the path view in the bar of a navigator, starts at the stage from syntax to text and is not reflected as a struct.

**The fallback has rows for a view.** The row for `ContentView` prints a view of a content in the stages of a view: the step of a view around the stage from any domain to syntax, the step of a view around the stage from syntax to text with `text_folds`, `TextFolding`, and the stage that draws the `TextView` at the line spacing of code. The barrier of a fault is inside each step, so a fault costs one node. A view draws the same texts at the same places as its content with no view. The three views of the syntax have rows that start at the stage from syntax to text. The row of the widgets for a `TextView` comes before these rows.

### The views of the place of every domain

`DocumentInsertionView(viewed)` and `DocumentNothingView(viewed)` are the views of the place where a person types the name of a kind, and of the empty place ([InsertionView.jl](../../../../source/platform/syntax/InsertionView.jl)). Their key tables hold the rows that the printers have for a place with no view: Return makes the document that the typed name names, Escape puts the empty place back, Tab takes the completion, and Insert makes the place of the empty place. `make_insertion_widen_operation(insertion)` puts the place of every domain in the place of the insertion of one domain, with the same typed text. The printer of an insertion and the view of the insertion of a domain call it for Insert.

## Design decisions

- **A compound prints only its own level.** A printer that walks the whole subtree prints every node again for one edit and loses the identity of each child output. The splice keeps the output of an unchanged child. See [plan/done/syntaxtotext-delegation.md](../../../../plan/done/syntaxtotext-delegation.md).
- **The indentation adds up compound by compound.** A compound moves the lines of the chrome that its children report by its own indentation, as the `nest` of a pretty printer does. No compound needs its absolute depth. See N2, N3 and N8 of [plan/done/a-text-span-holds-no-line-break.md](../../../../plan/done/a-text-span-holds-no-line-break.md).
- **A break is text.** The domain writes where its lines break, in the texts of its compounds and in its values, so an edit of a run never changes the lines, and the layout makes no break of its own. See §1, N2 and N10 of [plan/done/a-text-span-holds-no-line-break.md](../../../../plan/done/a-text-span-holds-no-line-break.md).
- **Syntax text is lines, and a leaf never reads its value.** A line is what the gutter, the numbers and the folds of the text domain stand on. A `TextString` is one run, so a domain states that a field can hold lines by the type it gives the leaf value; a leaf that read its value to find a break would build its lines again after every keystroke, because a cell has no cut-off for an equal value. See [plan/pending/text-domain-kit.md](../../../../plan/pending/text-domain-kit.md), Q1 to Q5 of step 3 of Phase 3, and [plan/done/a-text-span-holds-no-line-break.md](../../../../plan/done/a-text-span-holds-no-line-break.md).
- **The printer records where each span went.** With optional delimiters no position identifies the opening or the closing span, so `own_spans` holds the field of each one.
- **The contract is five functions, not one type with five fields.** A wrapper adds one thing to any document and is a real level of the tree. `SyntaxConcatenation` and `SyntaxSeparation` can not get a delimiter by accident. See [plan/pending/simplest-syntax-document.md](../../../../plan/pending/simplest-syntax-document.md), whose first two phases are done.
- **Content is positional and chrome is a keyword.** `SyntaxLeaf(value; open, close)` and `SyntaxNode(children; open, close, sep)` put the content first. See [plan/done/syntax-constructor-keywords.md](../../../../plan/done/syntax-constructor-keywords.md).
- **A placeholder key is a create gesture, not a text edit.** The label is a prompt, so a typed key goes to the document table and not into the label.
- **Completion is reflection.** No list of names exists; a new document type is a candidate as soon as Julia evaluates its `struct`.

## Usage

```julia
leaf = SyntaxLeaf("hello"; open = "(", close = ")")
render(leaf)                         # "(hello)"

node = SyntaxNode(SyntaxDocument[SyntaxLeaf("a"), SyntaxLeaf("b")]; open = "[", close = "]", sep = ", ")
render(node)                         # "[a, b]"

wrapped = SyntaxDelimitation(SyntaxLeaf("x"); opening_delimiter = "<", closing_delimiter = ">")
chain   = RecursiveProjection(SyntaxToText(; indent_size = 2))
```

A path into a leaf is `.open{k}`, `.value{k}` or `.close{k}`. A path into a compound is `.children[i]` or `.content` for a child, or a caret in one of its delimiters, such as `.open{k}` on a `SyntaxNode`.

- Examples: `syntax_example` and `object_field_syntax_example` in `example/platform/`. Each domain has its own syntax examples, such as `sql_syntax_example`.
- Tests: `test_syntax()`, `test_syntax_to_text()` and `test_object_field_to_syntax()` in `test/platform/`; `test_syntax_tree_selection()` and `test_document_insertion()` in the umbrella suite.

## Limits

- `SyntaxLeaf` has `indentation` and `collapsed` fields, but the compound contract is not defined for a leaf and `SyntaxLeafToText` reads neither.
- JSON and XML do not pass `collapsed` to their nodes, so their containers do not fold. See [plan/pending/collapse-expand-syntax-nodes.md](../../../../plan/pending/collapse-expand-syntax-nodes.md).
- A selection of a range of siblings, such as `.children[2..4]`, does not exist. See [plan/pending/syntax-tree-selection.md](../../../../plan/pending/syntax-tree-selection.md).
- `SyntaxToText` does not cut a run at a `'\n'`: no run holds one. The guards `test_text_runs_hold_no_break` and `test_text_blocks_hold_only_lines` check every example.
- Each compound keeps the lines of its whole subtree, so the memory of a print grows with the count of lines times the depth of the tree. A reflected object of 21,818 lines and 44 objects deep keeps each line 56 times, 6.1 GB. See [plan/tentative/the-text-of-a-syntax-tree-costs-its-lines-not-its-depth.md](../../../../plan/tentative/the-text-of-a-syntax-tree-costs-its-lines-not-its-depth.md).
