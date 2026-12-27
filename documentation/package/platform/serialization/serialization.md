# Serialization

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [cell.md](../../kernel/cell.md), [document.md](../../kernel/document.md), [domain-anatomy.md](../../../design/domain-anatomy.md)

The serialization slice of `ProjecturedPlatform` writes documents to disk in two ways: as an exact binary snapshot of one document, and as a set of text files with references between them. It also holds the contract that each file type implements and the `.pred` format, which writes any document as its own constructor call. This document says how each way works, what a file type must give, and why a marker never runs code.

## How it works

### The binary snapshot

`save_document(document, path)` writes the text `PROJECTURED-DOC`, the format version `_VERSION` and the document, with the `Serialization` standard library. `load_document(path)` rejects a file with another header or another version, and returns a document whose cells are new and have no dependencies.

**A reactive cell writes only its type and its value.** Its dependencies, its dependents and its thunk are state of the running session, not data. So a write stops at every cell and never follows a dependent into the output of a projection. The selection is a `Reference` made of cells, so it is saved and loaded with the document.

The format depends on the layout of the structs in memory. It is for one version of the program, not for an exchange between versions; the file-format slice holds the portable text form. A document that holds a live resource, such as a database adapter or an open socket, can not be saved this way.

`SaveDocumentOperation(path)` and `LoadDocumentOperation(path)` are the two operations of the editor. The inverse of a save is `DoNothingOperation()`, because the file changes and the document does not. A load replaces the root document and drops the cached IO map of the editor, so the next print builds the projection again.

### The multi-file project

A document graph can also be saved as text files that a version control system compares line by line. A **file document** has a `filename`, a `content` and a `disk` state. It is a subtype of `FileDocument`, or a type with another supertype that returns `true` from `is_file_document`.

`get_file_content(file)` answers the value of the `content` field: the parsed tree, for most formats. An application that keeps a history of each file holds that history in the field instead, so `get_file_content` then answers the history and not the tree; [`get_edited_document`](../../kernel/reference.md#a-document-together-with-its-reference) reaches the document itself, through the history and every other such layer. `get_edited_field` of a `FileDocument` answers `:content`, unless the file's own node is its content, where it answers `nothing`. `get_file_content` also takes a `ReferencedDocument` in place of the file.

`FileProject(base_dir, files)` holds the files, because a reference from one file into another needs the other file.

**A file reference is a fact about storage, so it is never a node of the document.** In memory the graph is the real graph. A JSON object can hold an XML element, a shared subtree is one object, and a cycle is a cycle. Only the save writes references:

1. Each node gets an owner: the first file of its own domain that reaches it through nodes of that domain. A node that no file of its domain reaches belongs to the first file that reaches it and can write it inline, in the text of its format, as a `.pred` file writes a JSON value; `is_written_inline(format, node)` of the format of the file says which file can, and `make_inline_leaf(file, node, path)` gives its spelling. Any other node that no file reaches is an orphan.
2. Each file copies its content until it reaches a node that another file owns. There it writes a reference leaf in its own notation.
3. `make_document_string` of the format of the file prints the copy, the text of the file is that string and one line break, and the file is written only when its bytes change.

`save_project!(project)` writes every file. If a node is an orphan, it logs the reason, writes nothing and returns `false`. `save_file!(file, base_dir)` writes one file with no project. A file document that its content holds is written as `file("…")`, with the path of that file relative to `base_dir` and `..` for a file outside it, and the save writes nothing of the held file. A held file with no name refuses the save. Any other node must be of the domain of the file, or one that the file writes inline. A node that the file holds at two places, and a cycle, are written once, and each other place holds a marker into the file itself, which names the file by its path relative to `base_dir`; `load_file(base_dir, filename)` loads the file as a set of one and splices those markers. A project save names each file by the name that the file gives. `cut_file_text(file, base_dir)` answers the text that `save_file!` writes, and writes nothing.

**The text of a file is the string of its content and one line break.** The write adds one line break after the string, and the read removes one line break at the end of the text before the parse, in `read_file_content` and `make_file`. So a saved JSON file ends with a line break, as a Julia file does, and a text that ends with an empty line reads back to the same string.

`load_project(base_dir, filenames)` parses every file with the format that its extension names (`find_file_format`) first; a reference leaf is then an ordinary leaf, such as a `JsonString` that holds a marker. It then walks each tree and replaces each reference leaf with the node that the marker names. Every tree exists before the first replacement, so two markers of one node get the same object and a cycle across files becomes a cycle in memory. A marker that names a file outside the set stays a leaf, so one file can be opened alone and saved back unchanged. `follow = true` also opens the files that the set names, and `tolerant = true` logs a file that does not open and keeps its markers as text.

`splice_held_files!(content, base_dir, find_file)` is the splice of an editor. It replaces each leaf of `content` whose marker is a whole `file("p")` with what `find_file(path)` answers for the absolute path of `p` against `base_dir`, and answers the content: `content` itself, or the answer when the whole content is such a leaf. `find_file` is asked once for each path, so two slots of one file hold one object. An answer `nothing` keeps the leaf, and a `node(…)`, a `section(…)` and any other verb stay leaves. The walk goes into a tuple and a named tuple, and it reads no disk. For each document that it visits it calls `splice_named_file!(node, find_file)`, with a `find_file` that takes a path as the node writes it, against `base_dir`: a type that names a file by a path, such as an image of a Markdown page, adds a method and keeps the answer in a field of view state. The default does nothing. It shares its walk with `load_project`, which resolves a leaf against a set of files. The file-format slice, the file-system slice and the explorer slice call it when a file enters an editor, with the file documents that the editor holds ([fileformat.md](../fileformat/fileformat.md)).

The walk through fields, cells, vectors and tuples exists in four forms: `_child_slots` and `_cut_field` in `FileCut.jl`, and `_collect_references!` and `_splice_walk!` in `FileSplice.jl`. A new kind of container must be taught to each of the four.

### The marker language

A marker is `<<expr>>`, where `expr` is a call:

```
<<file("child.json")>>                             the file document
<<node(file("child.json"), "")>>                   the root of its content
<<node(file("child.json"), "entries[2].value")>>   one node in it, as a reference path
<<section(file("page.md"), "Title")>>              the part of a page under a heading
<<definition(file("steps.jl"), "queue_step")>>     one definition in a Julia file
<<UdpHeader(source_port = 5000)>>                  a document of a loaded type
```

**A parser of its own reads a marker, and a small interpreter runs it. Nothing calls `eval`.** `MarkerParser.jl` makes a tree with one struct for each form of the language, and `FileSplice.jl` and `PredFile.jl` evaluate this tree. The language is a part of Julia: each text that the parser accepts has the value that Julia gives to it. The parser accepts only a call to a plain name whose arguments are literals, keyword arguments, vectors, tuples, named tuples or such calls. The one other head is a name qualified by one module, for a value of an outside type that a file builds from its text, as the next paragraph says. An operator, an assignment, a bare name other than `nothing`, the name of a type that a file may build or the name of a function that a file may name, and any control flow are not markers. A string with `$`, a line of a string that continues behind a `\`, and a number in the octal or the binary form are no values of the language either. So opening a project can not run code, and a marker stays data that a program can analyse. `file` and `node` belong to the load. `file("…")` gives the file document in every place: as the whole value of a slot, and as the argument of another verb. A save writes `node(file("…"), "")` for the root of the content of another file, and `file("…")` for a file document that a node holds. A name with a capital letter constructs the loaded document type of that name. Any other name must have a method of `get_marker_function(::Val{:name})` that answers `f`, and the interpreter calls `f(project, args...)`.

**A date is written with the name of its module.** A value of a type of no package of the editor names its package, so the text says where the type comes from: `Dates.Date("2026-11-24")` and `Dates.DateTime("2026-11-24T10:15:00")`, the text that Julia prints with `repr`. The reader builds such a value from its one text, and only for the types of its list, which are `Dates.Date` and `Dates.DateTime`. It finds the module with `load_standard_library!` of the kernel, which loads a standard library of `LOADABLE_STANDARD_LIBRARIES` when no module of the process holds it yet. So a file never makes the editor load a package that is not on that list, and the platform depends on no package for a date. Each other qualified name, such as `Base.Cmd("ls")`, is an error that names the types of the list. The writer writes a `Date` and a `DateTime` in this form wherever they are: a field of a document, an element of a vector, or a field of a record of a `RecordTable`.

A verb is a method of `get_marker_function(::Val{name})`. Two methods for one verb are an error when the second package compiles, because otherwise the order of the loads would choose the winner. Two formats that need one name share a generic function instead: `section` calls `get_document_section`, and Markdown and RST each add a method for their own root type.

### The file of a format

A format is a type of its own, `FileFormat`, apart from the domain and from the file ([fileformat.md](../fileformat/fileformat.md) is the home of the subject). The file of a format `F` is a `File{F}`: the fields `filename`, `content` and `disk`, with the format as its type parameter. `get_file_format(file)` answers `F()`, and `get_file_type(format)` answers `File{F}`. A package gives the file of its format a short name, `const JsonFile = File{JsonFileFormat}`, which constructs a file, takes a method and answers an `isa` test for each cell layout. A file that holds more than a name, a content and a disk state keeps a struct of its own and declares `get_file_format` and `get_file_type`, as `SourceFile` of the language server does. A reader names the file of a format by the name of the format without `Format` (`get_document_schema_name`), `JsonFile` for `File{JsonFileFormat}`, and a `.pred` file builds a file by that name.

The functions that a format declares, and the default of each, are in the table of [fileformat.md](../fileformat/fileformat.md#what-a-format-declares). Two more seams of this slice are not format seams. `find_held_file(node)` answers `node` for a file document and `nothing` otherwise; a document that shows a file and keeps the state of that showing, as the view of a file does, answers the file, so a holder saves it as `file("…")` and writes none of that state. `make_inline_leaf(file, node, path)` is the seam of a notation that can hold a node of another format as its text, as `.pred` does with `is_written_inline`.

The domain of the format declares `make_document_seed(domain)`, the empty document of a new file of the domain and the default content of a `File{F}`; a domain with none gives an empty document, and the domain `Union{}` of plain text gives the empty string.

A file of a format that a person does not edit is read through `read_file_content`
when it opens and when it is read again, and a save writes nothing of it.

The JSON format is the smallest full example:

```julia
struct JsonFileFormat <: FileFormat end

get_file_format_extensions(::JsonFileFormat) = (".json",)
get_file_format_domain(::JsonFileFormat) = JsonDocument
parse_document_string(::JsonFileFormat, string::AbstractString) = parse_json(string)
make_reference_leaf(::JsonFileFormat, marker::AbstractString) = JsonString(make_marker_text(marker))
find_reference_marker(leaf::JsonString) = parse_marker_text(leaf.value)
make_document_seed(::Type{JsonDocument}) = JsonInsertion()

const JsonFile = File{JsonFileFormat}
```

The field `disk` is the state of the file against its file on disk: `file_hash`, the hash of the text of the last load or save, and `band`, the band that says that the file changed on disk. `get_file_disk_state(file)` reads it. It is view state (`get_view_state_fields`), so a save writes none of it and a walk does not enter it, and the default of the field makes a new state for each file ([fileformat.md](../fileformat/fileformat.md)).

`parse_marker_text` returns `nothing` for a string that is not a marker, so an ordinary string stays a string. Each format spells a reference with its own opaque unit: a JSON string, an XML `pred:ref` element, a Markdown fence, an RST directive. A file whose node is itself the content returns `true` from `is_own_content`, defines `get_file_content(f) = f` and builds itself in `make_file`.

No registry holds a format. `collect_file_formats()` reads the formats of the session from the methods of `get_file_format_extensions`, and `find_file_format(name)` finds the one format of an extension, a path or a short name, without regard to case; an extension that two formats declare is an error that names both.

### The `.pred` format

A `PredFile` holds one document of any type, written as its constructor call:

```julia
TestRun(
    name = "aloha",
    options = ["a", "b"],
    parameters = (lambda = 1.3, capacity = 8),
)
```

It is the marker language at the scale of a file, read by the same interpreter. A file can build any loaded subtype of `Document`, by its schema name or by `nameof(T)`, and a type that is data but not a document when its package adds a method of the seam `is_pred_constructible(::Type)`, as a wire format does. The reader asks each loaded module for the name, so a package loaded later brings its types, and a name that two loaded types have is an error that names both. A list of the loaded modules takes about 11 ms, and a search of one name in it about 10 µs (2026-12-17), so one parse, one load of a set (`FileProject`) and one print hold the list and the types that they found, and no table of the process does. `pred_arguments(document)` gives the arguments that the file writes, by default every field as a keyword. A document writes one argument on each line; a value that is not a document writes its call on one line, such as `size = Point2D(x = 800, y = 600)`, because it is one value in a diff. `make_pred_document(T, positional, keywords)` is its inverse, by default the constructor; a type with no keyword constructor is built from its fields in their declared order, and a type that a file must not build raises an error in its own method. A document that holds state of the session, such as a drag in progress or an API key, writes a reduced form with a method of each. A call in the file that names no type becomes a `PredReference`, which the load replaces. A function is written by its bare name when its package marks it with `is_pred_constructible(::typeof(f)) = true`, and the reader finds it by that method.

**A document of a text format that no file writes is written in the text of its format.** A workflow or a study holds a JSON value, a Markdown page or Julia code as an element, and one `.pred` file keeps it, with no file beside it. The save writes the node as the text that a file of its format alone would hold, inside a string tagged with the extension without its dot, at the indent of the value:

```julia
WorkflowStep(
    elements = [
        json"""
        {"port": 5000}
        """,
    ],
)
```

The reader reads the string with the parser of the format that has the extension, and the file runs no macro. The tag is the first extension of the format whose domain holds the node, among the formats of the session. A node that the file holds at two places is written once, and the other place is a marker into the file, so the load gives one object again. A node that a file of its format writes in the same set is a marker into that file, as before. A text that the indent would change is written with every quote escaped and no indent, and a text that no tagged string holds, such as one with a carriage return, is refused. A tagged string is a value of the marker language too, so a marker in a JSON string may hold one. A `PredText` stands for such a node in the copy that the save prints.

**A type is a value too, written by its bare name.** A field that limits what a document can become holds types, such as `allowed_types = (PrimitiveNumber,)` of a type-in. The writer prints a type that a file may build as its name, and refuses any other type; the reader looks a bare name that starts with a capital up among the same types as the name of a call, and a name that no such type has is an error that names it. A bare name that starts with a small letter is a marker only when it is the name of a function that its package lets a file name, such as `is_task_search_field`, which a source of a roster holds as the function of its searches. The reader gives the function as a value and never calls it: a call is built only for a name with a capital, so a file still can not run code. A closure has no name that a reader can find, so the writer refuses it.

`TextFile`, the file of `TextFileFormat`, holds a raw `String`, and its string is that content as it is; its domain is `Union{}`, so it holds no document.

## How it fits

The serialization slice depends only on the kernel and the `Serialization` standard library, and on no domain. The file-format slice uses it for the binary half of `write_document_file!` and `read_document_file`, and reads and writes each other file through the format of its extension. Each domain with a file type depends on `ProjecturedPlatform` for it; [domain-anatomy.md](../../../design/domain-anatomy.md) shows where the file type sits in a domain.

It gives the `section` marker with a method of `get_marker_function`. Plain text declares a path with no extension and `.txt`, and `.pred` its own extension; the domains declare `.json`, `.xml`, `.md`, `.markdown`, `.rst`, `.yaml`, `.yml`, `.math`, `.sql` and `.jl` with their formats. `ProjecturedJulia` also gives the marker `definition`.

## Design decisions

- **A cell saves only its value.** The reactive graph is state of the session, and a save that follows it reaches the whole output of every projection. The module docstring of `SerializationModule` states the rule.
- **The binary format is not an exchange format.** It is exact because it follows the structs in memory, so a change of the format must change `_VERSION`.
- **A reference is written only where the save cuts.** The document holds no storage node, so a projection, an edit and a copy see the real graph. The reason is at the head of `source/platform/serialization/FileCut.jl`.
- **A marker is data, not code.** The restricted interpreter keeps a project from running code when it opens.
- **The marker language has its own parser.** The alternative was `Meta.parse` of Julia and a check that refuses each form that is no data. A program that holds no compiler, such as an executable that opens a `.pred` file, has no parser of Julia, and a new version of that parser could change what a saved file means. The language has about twelve forms, and `test_marker_parser()` compares the values with those of Julia, so the two can not drift apart unseen. The decision of the owner of 2026-12-27 is in plan/pending/the-program-asks-about-itself.md.
- **Any loaded document type can be built, and a type that its package calls data.** A file names data: a subtype of `Document`, a type for which `is_pred_constructible` is `true`, or a function that its package marks the same way, which a file names as a value and never calls (the owner, 2026-10-29, plan/done/a-roster-and-its-arrangement-cost-what-changed.md). The owner chose this over a list of offered types (plan/pending/packages-compose-by-seams.md, C16), so no package lists its types and a file can hold any document of the session.
- **A `.pred` file writes a node of a format inline, not in a file beside it.** One workflow stays one file, and every holder of documents in a `.pred` file gets the same answer: a dashboard card, a workflow, a study saved from its tab. The alternatives were a folder save for every `.pred` file, and one for a workflow only (plan/done/a-study-and-a-workflow-read-as-one-quiet-outline.md, D7).
- **A marker name has one method.** A second method for one name is an error when its package compiles, so the load order does not choose the function.

## Usage

```julia
save_document(document, "state.pdoc")
loaded = load_document("state.pdoc")

get_marker_function(::Val{:definition}) = (project, file, name) -> find_julia_definition(file, name)

project = FileProject("data", Any[JsonFile("a.json", object), XmlFile("b.xml", element)])
save_project!(project)                                   # false, with a logged reason, on an orphan
project = load_project("data", ["a.json"]; follow = true)
text    = print_pred_text(document)
```

- Tests: `test_marker_parser()`, `test_marker_language()`, `test_pred_file()` and `test_text_file()` in `test/platform/serialization/`; `test_file_project()`, `test_marker_vocabulary()` and `test_serialization()` in `test/projectured/serializer/`. The fixtures of `FileProjectTest.jl` show a project across several formats.

## Limits

- The load raises an error for an extension that no format declares. `TextFile` covers only a path with no extension and `.txt`.
- A file written by an older `_VERSION` does not load. No migration exists.
- A save that can not cut the graph writes no file of the project, and `save_project!` only logs the reason.
