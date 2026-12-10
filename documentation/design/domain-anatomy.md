# The parts of a domain

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [concepts.md](concepts.md), [domain-inventory.md](domain-inventory.md), [projection-system.md](../package/kernel/projection-system.md)

This document describes the parts that every domain package has, and how an edit and a registration travel through them. The design document of each domain describes only how that domain differs from this shape. Read this document first, then the document of the domain.

## The parts

A domain package holds the documents of one kind of content and everything that is true of that content. JSON is the reference: each part below names the JSON file that has it.

| Part | What it is | JSON |
| --- | --- | --- |
| The documents | `@document` structs under one abstract root | `source/domain/json/JsonDocument.jl` |
| The placeholder kit | `XNothing`, `XInsertion` and their traits, from `@domain` | `@domain Json` |
| The gestures | the structural edits, as `@gestures` tables on the document types | `JsonDocument.jl` |
| The printer | `XToSyntax`, one projection rule for each document type | `source/domain/json/JsonToSyntax.jl` |
| The parser | a hand-written reader of the text form | `source/domain/json/JsonParser.jl` |
| The file format | an `XFileFormat <: FileFormat`, its methods, its seed and the short name `XFile` of its file | `source/domain/json/JsonFile.jl` |
| The registration | the two methods that name the notation and the format of the domain, and the imports of the module | `source/domain/json/JsonToSyntax.jl`, `JsonFile.jl` |
| The examples | a document factory and a projection factory | `example/domain/json/` |
| The tests | `test_json()`, with the layering guard first | `test/domain/json/JsonSuite.jl` |

A domain has no third-party dependency. A domain that needs one becomes an opt-in package, as `ProjecturedODBC` is for live SQL queries. [package-rules.md](../rule/package-rules.md) states the rule.

## The documents

`@domain Json` makes the abstract root `JsonDocument`, the empty placeholder `JsonNothing`, the typed-name buffer `JsonInsertion`, the Insert-key gesture from the placeholder to the buffer, and the traits that the completion reads. [macros.md](../package/kernel/macros.md#domain) lists what it makes. The package that holds the macro is `ProjecturedDomain`; see [domain.md](../package/platform/domain/domain.md).

Each concrete type is an `@document` struct. The macro wraps each field in a reactive cell and adds a `selection` field. **The field names are the reference vocabulary of the domain**: a selection path such as `entries[1].value.value{3}` names them. A rename of a field breaks every stored reference to it.

A container field holds a `CellVector`. A structural change of the vector invalidates only the cells that read that vector, so an insert repaints one container and not the whole document.

`@insertion JsonString = @selected JsonString("") value{0}` says what a committed insertion of a type becomes, with the caret already in place. A type without `@insertion` becomes its zero-argument constructor.

## The printer chain

Most domains reach the screen through three projections:

```
JsonObject ──JsonToSyntax──▶ SyntaxNode ──SyntaxToText──▶ TextBlock ──TextToGraphics──▶ GraphicsCanvas
```

`XToSyntax()` is a `TypeDispatchingProjection` with one rule for each document type, and the chain wraps it in a `RecursiveProjection`. Two rules of the table come from the shared kit, and `@domain` does not write them:

```julia
JsonInsertion => DomainInsertionToSyntaxLeaf(JsonDocument),
JsonNothing   => InsertionNothingToSyntaxLeaf(),
```

A rule is written with `@projection_template` when it can be. The markers `bound(:field, …)` and `collection(:field)` say which output part holds which input field. From them the template makes the printer, both reference maps and the reader. A rule is written by hand only when the output has a part that no field produces but that must take a caret. The XML element chrome and the YAML block sequence are the two cases. [syntax.md](../package/platform/syntax/syntax.md) and [text.md](../package/platform/text/text.md) describe the two shared stages.

Four other routes exist:

- **The domain draws itself.** `chart` and `sequencechart` project to graphics directly, with the axis arithmetic of the plot slice.
- **The domain becomes a graph.** `fsm` and `process` build a `GraphGraph` and reuse the layout and graphics stages of `graph`.
- **The domain becomes a page.** `markdown` and `rst` also project a page to a vertical layout of blocks, and each block goes through its own chain. So a block of another domain in the page takes its own clicks.
- **The domain becomes widgets.** `conversation` and `assistant` project to widgets. `filesystem` has a syntax chain and a widget tree.

## How an edit goes back

The editor gives an event to the outermost projection. Each stage maps it one step inward, and the operation that comes back out of the domain stage is the edit. The reader section of [projection-system.md](../package/kernel/projection-system.md) states the rules. For a domain, three paths matter:

1. **A typed character.** `TextToGraphics` finds the run, and the `@gestures` table of `TextBlock` makes a `ReplaceTextRangeOperation` on the flat text. It is lowered to a `ReplaceStringRangeOperation` on one run. `SyntaxToText` maps the run to the leaf, and the `bound` marker of the domain rule maps the leaf to the field.
2. **A structural gesture.** A key that the text and syntax stages do not use, such as `,` in a JSON array, reaches the template reader of the domain. A key whose text edit the domain stage can not carry, such as a `,` on the closing quote of a JSON string, also reaches it. The reader gives it to the selected child first. Then the rules of its own document read the answer of the child (`read_gesture`, which reads the `@gestures` table): if the child returned `nothing`, the first rule that matches makes the edit, and if the child answered, only a rule whose `override` condition holds for that answer replaces it. So the nearest enclosing node that has a rule for the key makes the edit.
3. **A retype.** On a whole-element selection, a key such as `[` replaces the selected node. The shared verbs of `ProjecturedDomain` make these operations: `replace_selected_document`, `append_insertion_operation` and `move_to_field`. They return a `ReplaceReferencedValueOperation`, so a domain defines no operation type for an insert or a delete.

A rule marked `override(PATTERN, condition)` replaces the answer of a part or a stage nearer the gesture when its condition holds for that answer. XML uses `override(KeyPress('<'), is_text_edit(answer))` for `<` and `"` inside an element, because the two characters can not occur in a tag name: the rule takes the key back from the text that made it a character, and of two nested elements the inner one keeps it.

## The placeholder and the insertion

An empty place in a document holds `JsonNothing`. `InsertionNothingToSyntaxLeaf` prints it as a muted label, "empty json". A printable key on the placeholder runs the create gesture of the document type. So `{` on "empty json" makes a `JsonObject`.

The Insert key replaces the placeholder with a `JsonInsertion` buffer. The candidates of the buffer come from reflection over the loaded types: every concrete, insertable subtype of `JsonDocument`. No list of names exists, so a new document type is a candidate as soon as Julia evaluates its `struct`. Tab completes the name, Enter commits it, and Escape goes back to the placeholder. A domain whose insertion parses source text builds its own leaf. `SqlInsertionToSyntaxLeaf` is an `InsertionToSyntaxLeaf` with `parse_completion(parse_sql_text)`. `JuliaInsertionToSyntaxLeaf` is a projection of its own, and the `@gestures` table of `JuliaInsertion` parses the text on commit.

## The text form and the file

A domain with a text form has a parser, `parse_json`. The parsers are hand-written, because a domain has no third-party dependency. Each one reads a subset of its format, and the document of the domain says which subset.

The format is a type of its own, `struct JsonFileFormat <: FileFormat end`, and its file is `File{JsonFileFormat}`, with the short name `const JsonFile = File{JsonFileFormat}`, which holds a `filename`, a `content` and a `disk` state. A domain declares no struct for its file. The format declares these methods of the serialization slice:

| Method | What it says |
| --- | --- |
| `get_file_format_extensions(::JsonFileFormat)` | the extensions; the first is for a new file |
| `get_file_format_domain(::JsonFileFormat)` | `JsonDocument`, the type of the content |
| `parse_document_string(::JsonFileFormat, string)` | the parser, `parse_json` |
| `make_reference_leaf(::JsonFileFormat, marker)` and `find_reference_marker(leaf)` | how a reference to a node in another file is spelled, and read back |

The spelling of a reference depends on the format: a JSON string, an XML `pred:ref` element, a Markdown fence or an RST directive. The string of a file is the print of the content in the syntax notation of the domain, so a format with a syntax notation declares no `make_document_string`. [fileformat.md](../package/platform/fileformat/fileformat.md) lists each seam with its default and describes the read and the write of a file. [serialization.md](../package/platform/serialization/serialization.md) describes the multi-file project that uses the references.

`make_document_seed(::Type{JsonDocument})` gives the document that a new, empty file of the domain starts from, and the content of a `JsonFile` made with no content.

## The registration

The domain declares its natural notation and the format of its documents with two methods, beside the methods of its format. The module imports the generic functions that it extends from the natural and the serialization slices. No `__init__` and no table registers the format:

```julia
make_syntax_projection(::Type{<:JsonDocument}; appearance) = JsonToSyntax(; …)
find_natural_file_format(::JsonDocument) = JsonFileFormat()
```

The two methods, with the format `JsonFileFormat`, give the domain these, without more code:

- `print_natural_text(document)` and `parse_natural_text(:json, text)`;
- `read_document_file` and `write_document_file!` by the file extension;
- a row in `NaturalToGraphics`, so that a tab draws the document when it has no designed view;
- the text form that a tool gives to a language model.

A domain adds a method of `make_natural_syntax_rows` or `make_natural_graphics_rows` as well when the general renderer must use a different projection. Markdown draws the rendered page in a tab and prints the source form to a file. [natural.md](../package/platform/natural/natural.md) describes the seams and the renderer table.

## One domain inside another

A domain that holds the documents of another domain depends on that package. A state machine guard is a Julia expression, so `ProjecturedFSM` depends on `ProjecturedJulia`. The printer of the outer domain puts the rules of the inner domain in its dispatch table, and the inner documents go through their own chain. `ProjecturedDBCatalog` depends on `ProjecturedSQL` for the other reason: its printer makes SQL documents. [domain-inventory.md](domain-inventory.md) has the table of these edges.

## Usage

Every domain has two example factories, and the example registry pairs them:

```julia
document   = make_json_document_example()
projection = make_json_projection_example()     # the chain above, with a real text measure
run_example("json")                             # the registered pair, in a window
run_example(document, projection; name = "mine")
print_natural_text(parse_json("""{"a": [1, 2]}"""))
```

`example/projectured/DomainExamples.jl` holds the `Example(...)` registry. `atomic_documents()` holds one small, hand-written document for each document type. `example/projectured/Catalog.jl` builds a generated example from each one, and `CatalogCoverageTest` compares the document types with the catalog and lists the types that have no entry yet. The narrowest test of a domain is `test_example(json_example)`; the test of the package is `test_json()`. [testing-guide.md](../guide/testing-guide.md) lists the others.

## Where the shape does not hold

- `book` has no text form, no file type and no method of `make_syntax_projection`.
- `chart`, `sequencechart`, `fsm` and `process` register no natural row. A caller builds their projection chain.
- `markdown`, `rst`, `book`, `math` and `mermaid` declare their abstract root by hand and have no `@gestures` tables. `sql` uses `@domain` but has no `@gestures` table either.
- `MathFile` has no reference marker, so a multi-file project can not cut a math document into another file.
- `database` holds an adapter interface and no projection. `odbc` is the opt-in package that implements it.
