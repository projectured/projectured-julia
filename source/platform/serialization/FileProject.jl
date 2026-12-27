# Fragment of `SerializationModule` — the contract a file document keeps, and
# the marker language a reference is written in.
#
# A document graph is saved as text files that git can version the ordinary
# way. Every node that lives in a file of its own is a **file document**: a
# type with a `filename` and a `content`, either a subtype of `FileDocument` or
# a type that opts in with the `is_file_document` trait. A file reference is a
# fact about storage, so it never sits in the document as a node: the save in
# `FileCut.jl` writes one where it cuts, in the file's own notation, and the
# load in `FileSplice.jl` puts the node it names back in its place.
#
# What a format of a file contributes is in `FileFormat.jl`: its domain, a node
# of which is written in the file while any other document is a cut, its parser,
# its string, and its spelling of a reference, `make_reference_leaf`, which
# `find_reference_marker` of the leaf reads back.
#
# # The marker language
#
# A marker is `<<expr>>`, where `expr` is a **restricted Julia expression**: a
# call over a vocabulary of verbs whose arguments are literals or nested
# calls. It is read with the parser of `MarkerParser.jl` and run by the small
# interpreter in `FileSplice.jl` — never `eval`, so opening a project can never
# execute arbitrary code, and a marker is still analyzable data.
#
#     <<file("child.json")>>                            the file document
#     <<node(file("child.json"), "")>>                  the root of its content
#     <<node(file("child.json"), "entries[2].value")>>  one node inside it
#     <<definition(file("steps.jl"), "queue_step")>>    one definition inside it
#     <<section(file("page.md"), "Title")>>             what a heading heads
#     <<UdpHeader(source_port = 5000)>>                 a document, constructed
#
# `file` and `node` are the splice's own. Every other verb is a method of
# `get_marker_function(::Val{:name})` in the package that owns its machinery,
# and its function is called as `f(project, args...)`. A capitalised name constructs the
# loaded document type it names. A `.pred` file is one such call, at file scale:
# see `PredFile.jl`.

"""
    FileDocument

A document that owns a text file. Every direct subtype declares three
`@document` fields — `filename::String`, a format-native `content`, and
`disk::FileDiskState = FileDiskState()` — so `get_filename(f)`, `get_file_content(f)`
and `get_file_disk_state(f)` work uniformly. The constructor of a type makes a new
`FileDiskState` for each file. The file of a format is a [`File`](@ref); a file
that holds more declares a subtype of its own, with a method of
[`get_file_format`](@ref).

The abstract type is one of *two* ways to opt in; the other is the
`is_file_document` trait (see below), for types that already have an
incompatible supertype in their own domain.

Use it to recognise a document that owns a text file, such as `JsonFile`, `MarkdownFile`, `JuliaFile`, `SqlFile`, `YamlFile` or `TextFile`: a part is one when `part isa FileDocument`.

# Example

    files_1 = search_documents(get_edited_document(find_pane("project")), part -> part isa FileDocument)
    text_1 = get_file_content(files_1[1])

See also `search_documents`, `get_file_content`, `read_file_content` and `MarkdownFile`.

For the assistant.
"""
abstract type FileDocument <: Document end

"""
    is_file_document(x) -> Bool

The predicate every check of the save and the load goes through: a file
document is a cut in the graph and a file on disk.

Defaults to `false`. Every `FileDocument` inherits `true`. A type that already
has a supertype of its own opts in with a method:

    is_file_document(::MyDomainFile) = true

and declares its format, as a `FileDocument` of its own does, with a method of
[`get_file_format`](@ref).
"""
is_file_document(::Any)          = false
is_file_document(::FileDocument) = true

"""
    filename(f) -> String

The relative path (from the project's base dir) this file document
lives at on disk. Default reads through the `filename` field's
underlying reactive cell — works for any type that has one (both
`FileDocument` subtypes and trait-based opt-ins).
"""
get_filename(f) = unwrap_cell(getfield(f, :filename))

"""
    format_home_path(path) -> String

`path` with the home folder of the user written as `~`: `"~"` for the home folder
itself, `"~/rest"` for a path inside it (the home folder followed by a separator of
paths), and `path` unchanged otherwise. A folder whose name only begins like the home folder, such as
`/home/ann2` for the home folder `/home/ann`, is outside it.

Use it to show a path to a person, as the heading of a card or a fact of a document.

# Example

    format_home_path(joinpath(homedir(), "notes", "a.txt"))  # "~/notes/a.txt"
    format_home_path("/etc/hosts")                           # "/etc/hosts"

See also `get_filename`.
"""
function format_home_path(path::AbstractString)
    separators = unique(('/', only(Base.Filesystem.path_separator)))
    home = rstrip(homedir(), separators)
    path == home && return "~"
    inside = any(separator -> startswith(path, home * separator), separators)
    inside ? "~" * path[ncodeunits(home)+1:end] : String(path)
end

"""
    get_file_content(file) -> Any

The value of the `content` field of `file`: what the file holds, as its format
reads it — the parsed tree for a `JsonFile`, a raw `String` for a `TextFile`. An
application that keeps a history of each file keeps the history in this field,
so the answer is then the history and not the tree. To reach the document a
person edits, through the history too, use [`get_edited_document`](@ref). Given a
layer that shows a file, such as the tab of a file or the view of a file, it answers
the content of that file.

Default reads through the `content` field: the save copies it, and the load
fills it. A file whose whole node is its content answers with the node itself and
says so with [`is_own_content`](@ref).

Use it to read what an open file holds.

# Example

    notes_tab_1 = open_file!("notes.json")
    content_1 = get_file_content(notes_tab_1)

See also `get_edited_document` and `open_file!`.

For the assistant.
"""
function get_file_content end

function get_file_content(f)
    is_file_document(f) && return unwrap_cell(getfield(f, :content))
    # A layer a person sees through, such as the tab of a file or the view of a file,
    # answers the content of the file it shows.
    field = get_edited_field(f)
    field === nothing ? unwrap_cell(getfield(f, :content)) : get_file_content(getproperty(f, field))
end
get_file_content(file::ReferencedDocument) = get_file_content(get_document(file))

"""
    FileBand(; message, choices = Pair{String,Any}[])

A band above a file: `message`, one sentence, and `choices`, each the label of a
button and the operation that a click on it answers. The [`FileDiskState`](@ref) of
a file holds it while the file and its copy on disk disagree, and the view of the
file draws it.

# Example

    FileBand(; message = "notes.txt changed on disk.",
               choices = ["Load it" => load, "Keep mine" => keep])
"""
@document struct FileBand
    message::String = ""
    choices::Any = Pair{String,Any}[]
end

"""
    FileDiskState(; file_hash = nothing, band = nothing)

What a file document knows of its file on disk:

- `file_hash`, the hash of the text of the file at the last load or save of the
  document (`compute_file_text_hash`), or `nothing` when it does not know it.
- `band`, a [`FileBand`](@ref) while the file changed on disk under edits that no
  save wrote, or `nothing`.
- `file_stamp`, the time and the size of the file at the last read, load or save,
  or `nothing` when the document does not know them.
- `read_count`, how many changes of the file the watch reported, and `loaded_count`,
  the count whose text the document holds; `-1` for a file that was made unread. A
  file whose `read_count` is past its `loaded_count` reads its text when it is drawn.
- `text`, the background cell that reads the text of the file, or `nothing` while
  the file has none.

Every file document keeps one in its field `disk`, as it keeps `filename` and
`content`; [`get_file_disk_state`](@ref) reads it. The field is view state, so a save
writes none of it and a walk does not enter it.

# Example

    state = FileDiskState(; file_hash = hash("a note"))
"""
@document struct FileDiskState
    file_hash::Any = nothing
    band::Any = nothing
    file_stamp::Any = nothing
    read_count::Int = 0
    loaded_count::Int = 0
    text::Any = nothing
end

"""
    get_file_disk_state(file) -> FileDiskState

The state of `file` against its file on disk, the value of its `disk` field:
- `band` is the band "changed on disk" while the file on disk changed under edits
  that no save wrote, or `nothing`.
- `file_stamp` is the time and the size of the file at the last read, load or save.
- `read_count` counts the changes of the file that the watch reported, and
  `loaded_count` the change whose text the document holds. While `read_count` is
  past `loaded_count`, the document reads its file when a view of it is drawn.

Use it to find out whether an open file differs from its file on disk, and whether
a page shows the band of a change on disk.

# Example

    notes_1 = find_open_file_document("notes.md")
    state_1 = get_file_disk_state(notes_1)
    println(state_1.band !== nothing, " ", state_1.read_count, " ", state_1.loaded_count)

See also `find_open_file_document`, `has_unsaved_edits`, `reload_file_from_disk!`.

For the assistant.
"""
function get_file_disk_state end

get_file_disk_state(f) = unwrap_cell(getfield(f, :disk))
get_file_disk_state(file::ReferencedDocument) = get_file_disk_state(get_document(file))

# The state against the disk is what a view of the file shows, not what the file
# says, and a walk of the document does not enter it.
get_view_state_fields(::Type{<:FileDocument}) = (:disk,)
is_field_walked(::FileDocument, name::Symbol) = name !== :disk

"""
    is_own_content(file) -> Bool

Whether the file node is itself the root of its content. A `JsonFile` holds its
tree in a `content` field and answers `false`; a file whose node is the tree
answers `true`, so the save rebuilds that node instead of cutting it, and the
load takes what the parser built rather than wrapping it.

Default `false`. A file that answers `true` defines `get_file_content(f) = f`
and builds itself from its text with [`make_file`](@ref).
"""
is_own_content(::Any) = false

# A person edits the document a file holds, or the file itself when it is its own
# content.
get_edited_field(file::FileDocument) = is_own_content(file) ? nothing : :content

# ── The marker language ────────────────────────────────────────────────────
#
# `<<expr>>` where `expr` is a call over the vocabulary whose
# arguments are literals or nested calls. `MarkerParser.jl` parses it; the
# interpreter in `FileSplice.jl` runs it. See the head of this file.

"""
    get_marker_function(::Val{name}) -> f

The function that the verb `name` of the marker vocabulary calls, as
`f(project::FileProject, args...)` with the marker's evaluated arguments; it
returns the value the marker stands for. A module adds a method for each verb
that it offers. Two methods for one verb are an error when the second package
compiles, so two formats that both want one verb share it through a generic (see
`get_document_section`).
"""
get_marker_function(::Val{:section}) = marker_section

"""
    get_marker_function(name::Symbol) -> f or nothing

The vocabulary entry for `name`, or `nothing` when no loaded module offers the
verb.
"""
get_marker_function(name::Symbol) =
    name in collect_method_keys(get_marker_function) ? get_marker_function(Val(name)) : nothing

marker_function_names() = sort!(String[String(name) for name in collect_method_keys(get_marker_function)])

const _MARKER_OPEN  = "<<"
const _MARKER_CLOSE = ">>"

"""
    parse_marker_text(text::AbstractString) -> Union{Nothing, String}

Recognise a marker. Returns the marker's **body source** verbatim, or
`nothing` when `text` is not marker-shaped — which is not an error:
the caller (a format's `find_reference_marker`) uses `nothing` to leave
the leaf as it is. Surrounding whitespace is ignored, so a fenced
block's body works as-is.

Recognition is syntactic only: the body must parse as a restricted
call expression. Whether its function is in the vocabulary is settled
when the marker is evaluated, so a marker naming a function some not-yet-loaded
package registers still round-trips.
"""
function parse_marker_text(text::AbstractString)
    t = strip(text)
    (startswith(t, _MARKER_OPEN) && endswith(t, _MARKER_CLOSE)) || return nothing
    stop = prevind(t, prevind(t, lastindex(t)))
    start = firstindex(t) + ncodeunits(_MARKER_OPEN)
    start > stop && return nothing
    body = SubString(t, start, stop)
    _parse_marker_expression(body) === nothing ? nothing : String(body)
end

# ── The outside values that a file names with their module ─────────────────
#
# A value of a type of no package of the editor is written with the name of its
# module, `Dates.Date("2026-11-24")`, so the text says which package the type comes
# from. Such a type is built from its text, and only the types of this list are:
# a file builds a value of no other outside type. The module of each one is a
# standard library of `LOADABLE_STANDARD_LIBRARIES`, which loads when a file names
# it, so the platform depends on no package for it.

# The module and the name of each outside type that a file builds from its text.
const _TEXT_VALUE_TYPES = ((:Dates, :Date), (:Dates, :DateTime))

# The value that a call of a qualified name writes, such as the date of
# `Dates.Date("2026-11-24")`: one text, read by the constructor of a type of the
# list. Its module loads when no module of the process holds it yet.
function _build_text_value(call::_MarkerCall)
    module_name = call.module_name::Symbol
    written = string(module_name, ".", call.name)
    (module_name, call.name) in _TEXT_VALUE_TYPES ||
        error("a file names ", written, ", and the outside types that a file builds are ",
              join((string(m, ".", t) for (m, t) in _TEXT_VALUE_TYPES), ", ", " and "))
    Base.length(call.positional) == 1 && isempty(call.keywords) && only(call.positional) isa String ||
        error("a file builds ", written, " from one text, such as ", written, "(\"…\")")
    library = load_standard_library!(module_name)
    getfield(library, call.name)(only(call.positional))
end

# Whether `value` is of an outside type that a file writes as its text: a type of
# the list, of the standard library of its name.
function _is_text_value(value)
    T = typeof(value)
    names = (nameof(parentmodule(T)), nameof(T))
    names in _TEXT_VALUE_TYPES &&
        Base.PkgId(parentmodule(T)) == LOADABLE_STANDARD_LIBRARIES[first(names)]
end

# A type name, by the convention every `@document` follows: an identifier that
# starts with a capital. It is the whole difference between `file("a.md")` and
# `MarkdownFile("a.md")` — one names a vocabulary function, the other a type.
_is_type_name(name::Symbol) =
    (text = String(name); Base.isidentifier(text) && isuppercase(first(text)))

# ── The names and the canonical text of a marker ───────────────────────────

# A bare name of a function that a file may name, such as a function of the
# searches that a source of a roster holds. The reader gives the function as a
# value, and it never calls it.
_is_marker_function_name(name::Symbol) = !isempty(Base.invokelatest(_collect_pred_functions, name))

# The value of a bare name of a marker: the type or the function that a file may name
# so. A type as a value stands in a field that limits what a document can become.
function _evaluate_marker_name(names::_PredNames, name::Symbol)
    T = _find_pred_type(names, name)
    T === nothing && error("a marker names ", name,
                           ", and no loaded type or function that a file may name has that name")
    T
end

# The marker printed in one canonical form, which a reference of a `.pred` file holds
# and an error message shows: so `file("a.json")` and `file( "a.json" )` read the
# same, and so do the two spellings of a keyword, before and after a `;`.
function _canonical_marker(call::_MarkerCall)
    io = IOBuffer()
    _print_canonical(io, call)
    String(take!(io))
end

function _print_canonical(io::IO, call::_MarkerCall)
    call.module_name === nothing || print(io, call.module_name, ".")
    print(io, call.name, "(")
    _print_canonical_elements(io, call.positional)
    isempty(call.positional) || isempty(call.keywords) || print(io, ", ")
    _print_canonical_fields(io, call.keywords)
    print(io, ")")
end

function _print_canonical(io::IO, list::_MarkerList)
    print(io, "[")
    _print_canonical_elements(io, list.elements)
    print(io, "]")
end

function _print_canonical(io::IO, tuple::_MarkerTuple)
    print(io, "(")
    _print_canonical_elements(io, tuple.elements)
    print(io, Base.length(tuple.elements) == 1 ? ",)" : ")")
end

function _print_canonical(io::IO, mapping::_MarkerNamedTuple)
    isempty(mapping.fields) && return print(io, "(;)")
    print(io, "(")
    _print_canonical_fields(io, mapping.fields)
    print(io, Base.length(mapping.fields) == 1 ? ",)" : ")")
end

_print_canonical(io::IO, text::_MarkerText) =
    print(io, text.tag, "\"", sprint(Base.escape_raw_string, text.text), "\"")
_print_canonical(io::IO, symbol::_MarkerSymbol) = print(io, repr(symbol.value))
_print_canonical(io::IO, name::_MarkerName) = print(io, name.name)
_print_canonical(io::IO, literal) = print(io, repr(literal))

function _print_canonical_elements(io::IO, elements::Vector{Any})
    for (index, element) in enumerate(elements)
        index > 1 && print(io, ", ")
        _print_canonical(io, element)
    end
end

function _print_canonical_fields(io::IO, fields::Vector{Pair{Symbol,Any}})
    for (index, (name, value)) in enumerate(fields)
        index > 1 && print(io, ", ")
        print(io, name, " = ")
        _print_canonical(io, value)
    end
end

# ── The `section` vocabulary function ──────────────────────────────────────

"""
    section(document, title)  [marker vocabulary]

The part of `document` headed `title`, in that document's own format. Addressing
a section by the words of its heading is what lets it survive being moved, and
what makes a renamed heading fail loudly instead of embedding the wrong part of
a page.

Open generic: a format adds a method for its own root type — markdown gathers
the blocks that follow a heading, RST returns the section node, which already
owns its blocks. One verb serves every format, because the marker registry holds
one function per name and two formats registering `:section` would leave the
winner to load order.
"""
function get_document_section end

get_document_section(document, title::AbstractString) =
    error("section(…): no section vocabulary for a ", typeof(document),
          " — the format registers one by adding a `get_document_section` method")

# A marker naming a file gets the file; the section lives in its content.
get_document_section(file::FileDocument, title::AbstractString) =
    get_document_section(get_file_content(file), title)

function marker_section(::Any, document, title)
    title isa AbstractString ||
        error("section(…): expected a title string, got ", typeof(title), " (", repr(title), ")")
    get_document_section(document, String(title))
end

# The write gate: skip the write when the text matches what's already on
# disk. Reads as bytes, not as
# a decoded string, so a caller cannot trip the check with an encoding
# difference the read wouldn't survive.
function _write_if_changed(path::AbstractString, text::AbstractString)
    bytes = Vector{UInt8}(codeunits(text))
    if isfile(path)
        existing = read(path)
        existing == bytes && return path
    end
    open(io -> write(io, bytes), path, "w")
    path
end
