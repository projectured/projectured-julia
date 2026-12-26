# Fragment of `DocumentModule` — the document **contract**: the `Document`
# abstract type every document subtypes, and the open generics of its shared
# value protocol and reflection walk. Nothing here carries a body — the trait
# defaults live in `DocumentDefaults.jl`, deep copy in `DocumentCopy.jl`, the
# record shadow-sync in `DocumentSync.jl`, the reflection walk in
# `DocumentWalk.jl`, and the `@document` codegen that
# declares most concrete documents in `DocumentMacro.jl`.

"""
    Document

What the editor edits: data with a shape, which a projection can show and a
person can change. It is the abstract type of every document. The
[`@document`](@ref) macro declares most documents, and a hand-written struct can
also subtype `Document`.

Use it as the type of anything that is content rather than presentation: a
table of results, a chart, a page of a study, a pane tree, a line of text. A
document holds its fields in cells, so a change to one part redraws that part;
it carries its own selection; and a projection turns it into another document,
which is how it reaches a screen.

# Example

    @document struct Note <: Document
        title::String = ""
        body::String = ""
    end

See also `@document`, which declares most of them, `Projection`, which shows
one, and the guide `design/concepts`.
"""
abstract type Document end

"""
    is_element_collection(document) -> Bool

`true` when a document's children are addressed **by position** (an
`ElementReferenceStep`, i.e. `[i]`) rather than by named field — a 1-D positional
sequence, not a record. A reflection walk keys off this to emit `[i]` element
paths for a collection instead of descending into its internal storage fields,
so it never has to name a concrete collection type. Defaults to `false`
(records, leaves, and 2-D collections all answer `false`); a 1-D positional
collection opts in with its own method.
"""
function is_element_collection end

"""
    get_document_family(x) -> Type
    get_document_family(::Type) -> Type

The **family** a document belongs to: the identity used to decide whether two
documents are the same document — including when they are two different *variant
layouts* of one `@document` schema (the isbits/immutable stem and the native
`mutable struct`, which do not share a type wrapper). Defaults to the type's name
wrapper (`Base.typename(T).wrapper`), so a plain type is its own family; the
`@document` macro overrides it to the schema's **abstract family type**, so every
variant of one schema answers the same family.
"""
function get_document_family end

"""
    get_document_cell_type(x) -> Type
    get_document_cell_type(::Type) -> Type

The **cell layout** of a schema: the parametric struct whose fields hold cells.
Together with [`get_document_native_type`](@ref) this is the layout registry — the way
to ask for a layout without naming a type.

Takes any variant, because every variant of a schema subtypes its family. Defaults
to the type's own name wrapper, so a hand-written document is its own cell layout
and a copy of one rebuilds exactly what it was.
"""
function get_document_cell_type end

"""
    get_document_native_type(x) -> Type | Nothing
    get_document_native_type(::Type) -> Type | Nothing

The **native layout** of a schema: the plain struct whose fields hold the declared
value types with no cell around them. The companion of
[`get_document_cell_type`](@ref).

Returns `nothing` when a schema has no native layout, which is the default and is
what every hand-written document answers. A caller that builds a layout must
handle `nothing` rather than assume the pair is always complete.
"""
function get_document_native_type end

"""
    get_document_schema_name(x) -> Symbol
    get_document_schema_name(::Type) -> Symbol

The **schema's** own name — what the programmer wrote after `struct`. Every
variant of one schema answers it, so it is the name to show a reader.

`nameof` cannot do this job. A coded name is a type's real name and the bare name
is a `const` alias, so `nameof` of a schema that bound its bare name elsewhere
answers the coded one: when the bare name `Model` binds the native layout,
`nameof(Model)` is `:MModel`. A label built that way reads as the layout rather
than the thing.

Defaults to `nameof(T)`, which is right for a hand-written document and for any
schema that left its bare name where it was.
"""
function get_document_schema_name end

"""
    get_document_layout_type(x) -> Type
    get_document_layout_type(::Type) -> Type

The layout of `x` with the type parameters that the programmer wrote after the
name, and with no type of a cell. A call of it with the cells or the values of the
fields makes a document of the same schema, the same layout and the same
parameters, so a copy calls it.

    @document struct Length{U} <: Document
        value::Float64 = 0.0
    end
    typeof(length)                                     # Length{Meter, Cell, …}: a parameter for each field
    get_document_layout_type(typeof(length))           # Length{Meter}
    get_document_layout_type(MLength{Meter})           # MLength{Meter}: the native layout stays native

A type with no parameter of its own answers its name wrapper, and so does a
hand-written type. [`get_document_schema_type`](@ref) answers the cell layout for
every layout of one schema.
"""
function get_document_layout_type end

"""
    get_document_schema_type(x) -> Type
    get_document_schema_type(::Type) -> Type

The **schema's** own type: the cell layout with the type parameters that the
programmer wrote after the name, and with no parameter of a layout. Every layout of
one schema answers it, so it is the type that a table of gestures and a kind of a
filter name.

    @document struct Length{U} <: Document
        value::Float64 = 0.0
    end
    typeof(length)                            # Length{Meter, Cell, …}: a parameter for each field
    get_document_schema_type(typeof(length))  # Length{Meter}

A schema with no parameter of its own answers its cell layout, and a hand-written
type answers its name wrapper, as [`get_document_cell_type`](@ref) does. A type that
is not concrete, such as a family or a `UnionAll`, answers itself.
"""
function get_document_schema_type end

"""
    get_document_title(document) -> String or nothing

The name a document carries for itself, or `nothing` when it carries none.

**A title is not a description.** A document's description says what it *is*
right now — "18 runs, running: 12 done, 6 running" — and that sentence changes
as the document does. A title is what the thing is called, and it holds still.
A pane needs the second: a tab that renamed itself as its runs finished would
be a tab nobody could point at.

The default answers `nothing`, so a document that has no name of its own falls
back to its description. **Each slice writes the method for its own documents**,
beside them.

The argument is untyped in the default on purpose: an application writes a method
for its own type, and a default of the same signature would be overwritten rather
than added to.
"""
function get_document_title end

"""
    get_document(x) -> document

The document that `x` stands for: for a referenced document, the document that
it references, as it was when a read found it; for any other value, the value
itself. So code that unwraps works on a referenced document and on a plain one
alike. A document keeps `get_document` of each value that its constructor or a
write of a field gives it, so a document never holds a referenced document.

Use it to get the document itself, to check its type or to hand it to a
function that has no method for a referenced document.

# Example

    tab_1 = find_pane("items.json")
    items_1 = get_document(get_edited_document(tab_1))   # the data, without its reference

See also `get_reference` and `get_edited_document`.

For the assistant.
"""
function get_document end

"""
    is_walk_opaque(document) -> Bool

`true` when a document is **opaque** to the reflection walk: its internals are
implementation detail, not addressable document content, so the walk treats it as
a leaf and never descends into it. Defaults to `false`; a document whose
contents are configuration or an implementation detail rather than navigable
structure opts in with its own method.
"""
function is_walk_opaque end

"""
    is_field_walked(document, name) -> Bool

Whether the reflection walk enters the field `name` of `document`: the name of a
field, or the position of an element of a tuple, as `fieldnames` gives them.
Defaults to `true`. A document whose field refers to a node that lives elsewhere, as a link
holds what it names, answers `false` for that field: a search of the document
does not walk into the node from there, and finds it where its own document
holds it. The walk still enters every other field. A save does not use this
walk, and writes the field as it writes any other.
"""
function is_field_walked end

"""
    is_collection_field_type(::Val{name}) -> Bool

`true` when a `@document` field declared with type `name` should receive the
collection-construction sugar — a positional constructor that wraps a raw
`AbstractVector` into that type (`Foo([a, b])` / `Foo(a, b)`). The expansion-time
companion of `is_element_collection`, keyed on the declared type's **symbol** so
the `@document` macro can ask without resolving — or even naming — the type: a
collection type registers `Val{:ItsName}` from the package that defines it (and
must offer a `Type(::AbstractVector)` constructor), so the document layer names no
concrete collection type. Defaults to `false`.
"""
function is_collection_field_type end

"""
    get_cell_layout_field_type(::Val{name}) -> Type | Nothing

The type a `@document` field declared with type `name` takes in the **cell**
layout, when the reactive representation of a value differs from the plain one.
`nothing`, the default, means the declared type is used unchanged.

**This is what lets a declaration state the PLAIN type.** A field written
`items::Vector{Item}` is exactly that in the native layout — no cells — while
the cell layout substitutes the reactive collection, so an editor still gets one
cell per element. The declaration names no reactive type.

Keyed on the declared type's **symbol**, the same way `is_collection_field_type`
is, so the `@document` macro asks without resolving or naming the type: the
reactive collection registers `Val{:Vector}` from the package that defines it, and
the document layer names no concrete collection type. The registered type must
offer a `Type(::AbstractVector)` constructor, since that is how a raw value
becomes one.
"""
function get_cell_layout_field_type end

"""
    copy_document(value)          -> value      # preserve every cell's kind
    copy_document(policy, value)  -> value      # preserve every cell's kind, as `policy` says
    copy_document(K, value)       -> value      # rebuild every cell as kind K
    copy_document(K, value, policy, depth::Int) -> value   # the same, bounded by `policy`

Deep-copy a document subtree, allocating fresh `Cell`s and containers so the
result shares no cell with the source. A value that is not a document, a vector
or a cell is shared, and a policy can share a document it does not descend
into. The one-argument form preserves each cell's kind; the form with a cell
type `K` rebuilds every cell as kind `K` (`ReactiveCell` / `MutableCell` /
`ImmutableCell`). Plain immutable leaves
(strings, numbers, symbols) pass through unchanged. A copy keeps the type
parameters that the programmer declared on a schema, and a copied vector keeps
its element type when each copied element fits it.

**A kind adds the four-argument form.** The form with a cell type walks each
child with `copy_document(K, child, policy, depth)`, and its shorter forms call
the four-argument form too. So a kind that copies in its own way adds
`copy_document(K, value::MyKind, policy, depth::Int)`, and the walk reaches that
method for a value at any depth. The four-argument form takes no default values:
`copy_document(K, value)` is a method of its own that calls it with `nothing` and
`0`, so a kind writes the full signature once. `policy` is the bound of
[`is_descendable_for_sync`](@ref), or `nothing`, and `depth` is the depth of
`value` below the root of the copy.

The form with a [`CopyPolicy`](@ref) is the walk that preserves the kind, steered.
`copy_document(value)` is that walk under [`PlainCopyPolicy`](@ref). A policy
steers it in two ways:

- **A method on the pair.** `copy_document(::MyPolicy, ::MyDocument)` replaces
  one step of the walk and keeps the others, because dispatch selects the most
  specific method. Such a method can rebuild the node with
  [`copy_document_fields`](@ref).
- **The stop hooks.** At each child document the walk calls
  [`is_descendable_for_copy`](@ref). Where it returns `false`, the walk puts
  the value of [`make_copy_placeholder`](@ref) in the slot.
  [`copy_computed_cell`](@ref) copies a cell that computes,
  [`copy_selection_cell`](@ref) copies a document's selection, and
  [`get_copy_memo`](@ref) gives the table that makes a document met twice one
  copy.

A hook that throws a [`DocumentCopyException`](@ref) stops the whole copy.

The policy comes first, and a cell type never is a policy, so no method of one
form is ambiguous with a method of the other.

Use it to put a copy of a document in a second place, such as a new tab, so that
an edit of one place leaves the other as it is.

# Example

    copy_1 = copy_document(get_document(get_edited_document(find_pane("items.json"))))
    open_pane!(copy_1; title = "Items, a copy")

See also `get_document` and `open_pane!`.

For the assistant.
"""
function copy_document end

"""
    CopyPolicy

The supertype of what steers [`copy_document`](@ref). A concrete policy is made
for one copy and can carry the state of that copy, such as the memo of
[`get_copy_memo`](@ref).
"""
abstract type CopyPolicy end

"""
    copy_document_fields(policy, document; replacements...) -> Document

Rebuild `document` with each field copied through `copy_document(policy, …)`.
A field named in `replacements` takes the value given instead: a value for a
field that holds a cell is put in a new cell of the same kind, and a cell is
used as it is.

This is the step the walk takes at a document it descends into, and the step a
method for one kind calls when that kind needs one field made by hand.

With a memo, a document that the rebuild meets again inside its own copy stops
the copy with a [`DocumentCopyException`](@ref), and a document it already
copied answers the same copy.
"""
function copy_document_fields end

"""
    is_descendable_for_copy(policy, document) -> Bool
    make_copy_placeholder(policy, document) -> value

The **stop control** of [`copy_document`](@ref) under a policy. The walk calls the
first at each child document. Where it returns `false`, the slot takes the value
of the second: a marker, or `document` itself, which the copy then shares with
the source.

Unlike [`is_descendable_for_sync`](@ref), the question receives the child, so a
policy can stop at a kind. The defaults descend everywhere, and the second
raises an error, because a policy that stops must say what stands there.
"""
function is_descendable_for_copy end
function make_copy_placeholder end

"""
    copy_computed_cell(policy, cell) -> AbstractCell

The copy of a cell that computes. The default is a cell of the same kind that
stores the value the cell has now, so the copy no longer follows what the
thunk reads. A policy that can not accept that throws a
[`DocumentCopyException`](@ref).
"""
function copy_computed_cell end

"""
    copy_selection_cell(policy, cell) -> AbstractCell

The copy of a document's `selection` cell. A selection is view state, and a
projection can wire it to a computation that follows the selection of the
document it prints. So the default is a cell of the same kind that stores the
selection the cell has now, whether it computes or not, and the copy's own
projection wires its own. The selection of a document never stops a copy.
"""
function copy_selection_cell end

"""
    is_view_state_field(name) -> Bool

Whether the field `name` of a document holds where a person stands in it rather
than what it holds, `false` for any other name, also a number that names a field
of a tuple: `selection`, the selected part, and `mouse_target`, the path
of the part under the pointer. A walk over the content of a document, a view of
its fields and a file skip such a field.

`@document` adds `mouse_target` to a document that the editor holds, next to
`selection`: `Union{Nothing, Reference}`, a `Reference` inside the document or
`nothing` when the pointer is not in it. A copy of a document starts with no mouse
target, a load gives none, and a history does not record it.

    is_view_state_field(T::Type, name) -> Bool

The same for a field of a document of type `T`, and also `true` for a field that
`T` declares as state of a view with [`get_view_state_fields`](@ref).
"""
function is_view_state_field end

"""
    get_view_state_fields(T::Type) -> Tuple of Symbol

The fields of a document of type `T` that hold the state of a view of it, beside
its `selection` and its `mouse_target`: what a view shows of the document, such as
the folds of an outline, and not what the document says. A file and a search leave
them out, and a view writes them with `ReplaceViewStateOperation`, so a history
records no change of them. A copy takes them as they are, as it takes a
selection. The default is `()`; a type that holds such a field adds a method.
"""
function get_view_state_fields end

"""
    has_document_duplicate(document) -> Bool
    make_document_duplicate(document) -> Document

A **duplicate** is the copy a person gets when they duplicate a pane: a new
document of the same kind that they control on its own. It owns what the person
controls in it, shares what it reads, and copies no process.

`has_document_duplicate` says whether the kind of `document` has one. A printer
can call it each time it shows a document, so a method answers from the type
and does not walk the tree. The default is `false`.

`make_document_duplicate` makes the duplicate with
`copy_document(DuplicatePolicy(), document)`. It throws a
[`DocumentCopyException`](@ref) when the kind declares no duplicate, or when the
tree holds something the duplicate can not own.

A kind declares its duplicate with `has_document_duplicate(::Kind) = true`, and
the walk copies its fields. A kind that needs one field made by hand also adds
`copy_document(::DuplicatePolicy, ::Kind)`, which can call
[`copy_document_fields`](@ref).
"""
function has_document_duplicate end
function make_document_duplicate end

"""
    get_copy_memo(policy) -> IdDict | Nothing

The table in which [`copy_document_fields`](@ref) records each document it
copies, keyed by the source. `nothing`, the default, records nothing: a document
met twice is copied twice, and a document that holds itself makes the walk
endless.
"""
function get_copy_memo end

"""
    sync_document!(shadow, source) -> shadow
    sync_document!(shadow, source, policy, depth::Int) -> shadow   # the form a kind adds

Update the writable `shadow` document to match `source`, writing a shadow cell
**only when its value changed** — so the downstream reactive graph sees a
*minimal* invalidation set, not a wholesale rebuild. `shadow` may be any
writable kind (`ReactiveCell` or `MutableCell`); `source` may be any kind.

Both shapes are handled: a **record** (children are named fields) syncs
field-by-field, and a **positional collection** (`is_element_collection`) syncs
its elements by index through the vector protocol. A child that a record needs
again is built in the kind of the cell of its own field, so the fields of a record
can have different kinds. An element is built in the kind of the first field of
the collection, which `get_cell_struct_kind` reads: a collection keeps one kind
for all its elements.

The shadow must be a **cell layout**, and the source may be either layout. A
native tree holds no cells, so nothing in it can invalidate a reader and it is
not a shadow. Syncing into one raises an error the moment a child has to be
built. `source` may be a native document: a rebuilt child converts to the
shadow's layout, which is what [`copy_document`](@ref) does for a kind.

A kind that syncs in its own way adds the four-argument form, as it does for
`copy_document`; `policy` and `depth` take no default values there. The
two-argument form is a method of its own that calls it with `nothing` and `0`.
"""
function sync_document! end

"""
    is_descendable_for_sync(policy, depth, slot) -> Bool
    compute_sync_element_limit(policy, source, shadow) -> Int
    make_unsynced_placeholder(policy, source, current) -> value

The **bound** on a sync or a copy. `sync_document!`/`copy_document` consult these
at every child; the default policy (`nothing`) answers "descend", "take them all"
and never reaches the third, so an un-policed walk is the whole walk.

A policy that answers otherwise makes the walk stop, and
`make_unsynced_placeholder` supplies what stands where it stopped — a marker the
policy's owner understands. So this layer does not name the type of the marker:
the walk puts the value in the slot and does not read it.

`depth` is the child's depth (1 for a root's children). `slot` is what occupies
it now — including a placeholder the policy itself put there, which is how a
policy recognises "already stopped here" and how a consumer's request to go
deeper reaches the walk. `make_unsynced_placeholder` likewise receives `current` so a
policy can hand back the placeholder already standing there rather than a fresh
one, leaving the shadow's identity alone.

`compute_sync_element_limit` is given the whole source and shadow rather than counts,
because how many elements to keep depends on what the shadow already holds —
including whether its trailing placeholder was flagged — and that is the
policy's own bookkeeping, not this layer's.

Unbounded defaults in `DocumentDefaults.jl`.
"""
function is_descendable_for_sync end
function compute_sync_element_limit end
function make_unsynced_placeholder end

"""
    get_wrapped_document(node)

The document that `node` stands for.

Use it to get the document itself when the code can hold a transparent wrapper
around it: a history, a version list, a clipboard slice. The
default answers `node`, so a caller that names this asks a question every
document can answer, and a wrapper adds one method.

A wrapper is transparent on the screen — its projection prints what it holds and
answers that output — but it is a real node in the tree, so anything that reads
the tree rather than the picture meets it. Saving a file is the case this exists
for: the file holds the document, not the history of it.

# Example

    document = get_wrapped_document(node)   # what a save writes to the file

See also `copy_document`.

For the assistant.
"""
function get_wrapped_document end

"""
    replace_wrapped_document!(node, document) -> node

Put `document` where `node` stood, and answer what belongs there now.

Use it where a document is replaced rather than edited — a file re-read from
disk. The default answers `document`, so the caller stores that in place of
`node` and the wrapper, if there was one, is gone. A wrapper that must survive
the replacement writes `document` into itself, deals with whatever state it kept
about the old one, and answers itself.

# Example

    node = replace_wrapped_document!(node, document)   # document: the file read again

See also `get_wrapped_document`.
"""
function replace_wrapped_document! end

"""
    get_edited_field(node) -> Symbol or nothing

The field of `node` that holds the document a person edits in it, or `nothing` when
`node` is itself what a person edits.

A layer that holds a document for a person to edit answers the name of its field:
a tab holds what it shows, a file holds the document read from it, a history holds
the document it keeps the steps of. The default answers `nothing`, so a layer adds
one method. A walk that follows these fields from a node reaches what a person
edits.

# Example

    get_edited_field(tab)          # :content, the field that holds what it shows
    get_edited_field(document)     # nothing: a person edits the document itself
"""
function get_edited_field end

