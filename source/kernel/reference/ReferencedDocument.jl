# Fragment of `ReferenceModule` — a document together with the reference that
# reached it, and the address of a document: a start and a reference.

"""
    ReferencedDocument{T}

A document together with the reference that reached it: the node, of type `T`, as
it was when it was found, and the complete reference to it from the root it was
found from. `T` is the type of whatever the reference reaches: a document, a
collection, or any other value.

It acts like the document it references. Reading or writing a property, indexing,
iteration, `length`, `isempty`, `keys`, `haskey`, `get` and `values` go to the
document. A read that answers a document or a
collection answers it as a `ReferencedDocument` too, with the reference extended by
the field or the index; a read that answers any other value — a string, a number, a
`Bool`, `nothing` — answers that value. So a chain of reads looks like code on the
document itself, and every value in it but the last holds the reference to its place.

A write through it is a direct write to the document. It works, but nothing
records it as an edit: it can not be undone, and nothing checks or transforms
it as it would an operation. To make a change that is recorded as an edit,
give the referenced document to a verb that makes an operation, or build one
at `get_reference(x)`, such as a `ReplaceReferencedValueOperation`.

Read its two parts with [`get_document`](@ref) and [`get_reference`](@ref); every
property name goes to the document. A referenced document is not an instance of the
type of its document, so code that checks a type asks `get_document(x)`.

Use it to keep a document and where it is together: to read a part of it, to write
to it, or to hand it to a function that needs the place, such as one that moves or
replaces what the reference names.

# Example

    tree = ReferencedDocument(root, EmptyReference())
    first_child = tree.children[1]     # a referenced document at `.children[1]`
    first_child.name                   # the name, a plain string

See also `get_document`, `get_reference` and `find_referenced_document`.

For the assistant.
"""
struct ReferencedDocument{T}
    document::T
    reference::Reference
end

# The document of a referenced document; the document layer answers any other
# value as it is.
get_document(x::ReferencedDocument) = getfield(x, :document)

"""
    get_reference(x::ReferencedDocument) -> Reference

The complete reference to the document of `x`, from the root it was found from.

Use it to get the place and not the document, such as a reference to
extend, to compare, or to evaluate again.

Any other value has no place, and throws an `ArgumentError` that says how to get a
part. A function that needs the place of its argument reads it here, so it refuses
a plain document with the same error.

# Example

    tab_1 = find_pane("items.json")
    tab_reference_1 = get_reference(tab_1)   # from the root of the editor's document

See also `get_document` and `find_pane_reference`.

For the assistant.
"""
function get_reference end

get_reference(x::ReferencedDocument) = getfield(x, :reference)

# How to get a value with a place, for the errors that refuse a value without one.
const _PART_ADVICE = "Pass a part, a document with its place: a read of a part gives one, " *
                     "and so does `search_documents(editor.document, query; places = true)`."

get_reference(x) =
    throw(ArgumentError(string("A ", nameof(typeof(x)), " has no place, because it is not a part. ", _PART_ADVICE)))

# Whether a method of `f` takes a part as its argument at `position`.
function _is_part_taken(f, position::Int)
    for method in methods(f)
        parameters = Base.unwrap_unionall(method.sig).parameters
        position < length(parameters) || continue
        parameter = parameters[position + 1]
        parameter isa TypeVar && (parameter = parameter.ub)
        parameter isa Type && parameter !== Any || continue
        typeintersect(parameter, ReferencedDocument) === Union{} || return true
    end
    false
end

# The hint that Julia prints below a `MethodError` when an argument is a plain
# document where a method of the function takes a part.
function _print_part_hint(io::IO, exception::MethodError, argument_types, keyword_types)
    f, arguments = exception.f, exception.args
    if f === Core.kwcall && length(arguments) >= 2
        f, arguments = arguments[2], arguments[3:end]
    end
    f isa Function || return
    for (position, argument) in enumerate(arguments)
        argument isa Document && _is_part_taken(f, position) || continue
        print(io, "\nThe argument ", position, " is a plain document, a ", nameof(typeof(argument)),
              ", and `", nameof(f), "` takes a part there. ", _PART_ADVICE)
        return
    end
end

# A value that a read answers as a referenced document: a document, a collection or
# a record, which is a named tuple. Any other value is a leaf and is answered as it is.
_is_referenced_value(value) =
    value isa Document || value isa AbstractVector || value isa AbstractDict || value isa Tuple ||
    value isa NamedTuple

# `value` as a referenced document one `step` below the document of `x`. The step
# records the type of the node it stands on, and the reference ends on the type of
# `value`, as `annotate_reference_types` records them, so a function that takes
# only a fully typed reference takes this one.
function _make_stepped_value(x::ReferencedDocument, step, value)
    _is_referenced_value(value) || return value
    typed = ConcreteReference(get_reference_node_type(get_document(x)), step,
                              EmptyReference(get_reference_node_type(value)))
    ReferencedDocument(value, concat_references(get_reference(x), typed))
end

# `value` as a referenced document when the document of `x` holds it at exactly one
# place, found by its identity. A value that the document does not hold, such as a
# new collection that a function computed from it, and a value that it holds at
# more than one place, such as a document with no fields, is answered as it is: no
# reference is better than a wrong one.
function _find_referenced_value(x::ReferencedDocument, value)
    _is_referenced_value(value) || return value
    document = get_document(x)
    # The search answers every path to the value itself, with its types recorded, so
    # a value at two places has two. The step that it records for a key of a
    # dictionary is the key as a string, so a key of another type gives a path that
    # does not read back, and the search leaves it out.
    found = search_references(document, node -> node === value; raw = true,
                              walk = DocumentWalk(; policy = :once_per_path))
    length(found) == 1 || return value
    try_evaluate_reference(document, only(found)) === value || return value
    ReferencedDocument(value, concat_references(get_reference(x), only(found)))
end

function Base.getproperty(x::ReferencedDocument, name::Symbol)
    document = get_document(x)
    value = getproperty(document, name)
    # A property that is not a field has no step that a reference can record, and
    # a field of a dictionary is not one of its entries, so their values are
    # answered as they are.
    (!(document isa AbstractDict) && hasfield(typeof(document), name)) || return value
    _make_stepped_value(x, FieldReferenceStep(String(name)), value)
end

# A write through a referenced document stores the document of its value, so the
# tree never holds a referenced document, also in a collection that is no
# document of `@document`.
Base.setproperty!(x::ReferencedDocument, name::Symbol, value) =
    setproperty!(get_document(x), name, get_document(value))

Base.propertynames(x::ReferencedDocument, private::Bool = false) =
    propertynames(get_document(x), private)

Base.length(x::ReferencedDocument) = length(get_document(x))
Base.isempty(x::ReferencedDocument) = isempty(get_document(x))
Base.firstindex(x::ReferencedDocument) = firstindex(get_document(x))
Base.lastindex(x::ReferencedDocument) = lastindex(get_document(x))
Base.eachindex(x::ReferencedDocument) = eachindex(get_document(x))
Base.keys(x::ReferencedDocument) = keys(get_document(x))
Base.haskey(x::ReferencedDocument, key) = haskey(get_document(x), key)

Base.setindex!(x::ReferencedDocument, value, key) =
    setindex!(get_document(x), get_document(value), key)

Base.push!(x::ReferencedDocument, values...) =
    (push!(get_document(x), map(get_document, values)...); x)
Base.insert!(x::ReferencedDocument, index::Integer, value) =
    (insert!(get_document(x), index, get_document(value)); x)
Base.deleteat!(x::ReferencedDocument, index) = (deleteat!(get_document(x), index); x)

# The step from a collection to the value at `key`: the entry of a dictionary, for
# a key that a field step can name, and an element, for a position. Any other key
# answers `nothing`, and the value is then found in the document by its identity.
_make_key_step(document, key) =
    document isa AbstractDict ?
        (key isa Union{AbstractString, Symbol} ? FieldReferenceStep(String(key)) : nothing) :
        (key isa Integer ? ElementReferenceStep(Int(key)) : nothing)

function _make_referenced_value(x::ReferencedDocument, key, value)
    step = _make_key_step(get_document(x), key)
    step === nothing ? _find_referenced_value(x, value) : _make_stepped_value(x, step, value)
end

Base.getindex(x::ReferencedDocument, key) = _make_referenced_value(x, key, get_document(x)[key])

# What the document's own `get` answers for a missing key, apart from every value it
# can hold.
struct _MissingKey end

# The value at `key` that the document holds, wrapped as `getindex` wraps it, or
# `default` for a key the document does not hold. A document with no `get` of its own
# for the key answers `default`.
function Base.get(x::ReferencedDocument, key, default)
    inner = get_document(x)
    applicable(get, inner, key, _MissingKey()) || return default
    value = get(inner, key, _MissingKey())
    value isa _MissingKey ? default : _make_referenced_value(x, key, value)
end

function Base.values(x::ReferencedDocument)
    document = get_document(x)
    document isa AbstractDict && return [x[key] for key in keys(document)]
    document isa AbstractVector && return collect(x)
    [_find_referenced_value(x, value) for value in values(document)]
end

# The iteration state: the position of the next value, and the state of the
# document's own iteration.
struct _ReferencedIterationState{S}
    position::Int
    inner::S
end

function Base.iterate(x::ReferencedDocument)
    next = iterate(get_document(x))
    next === nothing && return nothing
    _make_referenced_step(x, next, 1)
end

function Base.iterate(x::ReferencedDocument, state::_ReferencedIterationState)
    next = iterate(get_document(x), state.inner)
    next === nothing && return nothing
    _make_referenced_step(x, next, state.position)
end

function _make_referenced_step(x::ReferencedDocument, (value, inner), position::Int)
    (_make_iterated_value(x, value, position), _ReferencedIterationState(position + 1, inner))
end

# The value that iteration answers at `position`. A member of a dictionary is its
# key and its value read by that key. An element of a sequence is at its position.
# A value of any other document, such as a `(key, value)` member of a map, is found
# in the document by its identity, and so is each part of such a member.
function _make_iterated_value(x::ReferencedDocument, value, position::Int)
    document = get_document(x)
    document isa AbstractDict && return value isa Pair ? first(value) => x[first(value)] : value
    _is_referenced_value(value) || return value
    applicable(getindex, document, position) && document[position] === value &&
        return _make_stepped_value(x, ElementReferenceStep(position), value)
    value isa Tuple && return map(part -> _find_referenced_value(x, part), value)
    _find_referenced_value(x, value)
end

# The name of the type without the cell parameters that a document type carries.
_get_short_type_name(T) = T isa DataType ? nameof(T) : T

function Base.show(io::IO, x::ReferencedDocument{T}) where {T}
    _show_referenced_document_header(io, x)
    show(io, get_document(x))
end

# The display of the REPL and of the answer of a tool: the document as the REPL
# shows it, so a document with a display of its own, such as a table that says
# how many rows it has, is read that way through the reference too.
function Base.show(io::IO, mime::MIME"text/plain", x::ReferencedDocument)
    _show_referenced_document_header(io, x)
    show(io, mime, get_document(x))
end

_show_referenced_document_header(io::IO, x::ReferencedDocument{T}) where {T} =
    print(io, "ReferencedDocument{", _get_short_type_name(T), "} at ",
          strip_reference_types(get_reference(x)), ": ")

Base.convert(::Type{T}, x::ReferencedDocument) where {T <: Document} = convert(T, get_document(x))
Base.convert(::Type{T}, x::ReferencedDocument) where {T <: Reference} = convert(T, get_reference(x))

# A search of a part answers places by default, each after the place of the part.
function search_documents(x::ReferencedDocument, predicate; walk::DocumentWalk = DocumentWalk(),
                          places::Bool = true, keywords...)
    places || return search_documents(get_document(x), predicate; walk, places = false, keywords...)
    _search_places((node, reference) -> ReferencedDocument(node, reference), ReferencedDocument,
                   get_document(x), predicate, walk, get_reference(x); keywords...)
end
search_documents(x::ReferencedDocument, query::Union{AbstractString, Regex}; keywords...) =
    search_documents(x, make_string_predicate(query); keywords...)

search_references(x::ReferencedDocument, predicate; walk::DocumentWalk = DocumentWalk(), keywords...) =
    _search_places((node, reference) -> reference, Reference, get_document(x), predicate, walk, get_reference(x);
                   keywords...)
search_references(x::ReferencedDocument, query::Union{AbstractString, Regex}; keywords...) =
    search_references(x, make_string_predicate(query); keywords...)
get_wrapped_document(x::ReferencedDocument) = get_wrapped_document(get_document(x))

"""
    DocumentLocator(start, reference)

The address of a document: where a reference is read from, and the reference. It
is not resolved: [`find_referenced_document`](@ref) reads it when the document is
needed, so it still finds the document after the tree around it changed, as long
as the reference reaches a node.

`start` is read again every time the locator is resolved, not once when the
locator is built, so a locator built before a change still finds the right
node after it. It can be any object that a reference is read from: a document,
such as a root that an operation carries, or an object that holds a document in
a field, so the locator stays right when that field gets another document.

Use it to keep where a document is, and to find the document there again later.

A locator names a document and holds none: a walk of the documents stops at it,
so a document that keeps a locator, such as a link, is not a parent of the
document that the locator names.

# Example

    locator = DocumentLocator(root, get_reference(x))
    x = find_referenced_document(locator)

See also `find_referenced_document` and `get_reference`.

For the assistant.
"""
struct DocumentLocator{S}
    start::S
    reference::Reference
end

DocumentModule.is_walk_opaque(::DocumentLocator) = true

# What `try_evaluate_reference` answers when the reference reaches no node, apart
# from every value a node can hold.
struct _NotReached end

"""
    find_referenced_document(locator::DocumentLocator) -> ReferencedDocument or nothing

The document at the address `locator` names, read from its start now, with the
reference that reached it; `nothing` when the reference no longer reaches a node.

Use it to find a document again after the tree changed, or to bring a
`ReferencedDocument`, which holds the document as it was, up to date:
`find_referenced_document(DocumentLocator(root, get_reference(x)))`.

# Example

    tab_1 = find_pane("items.json")
    locator_1 = DocumentLocator(editor.document, get_reference(tab_1))
    tab_2 = find_referenced_document(locator_1)   # the tab as it is now

See also `DocumentLocator` and `get_reference`.

For the assistant.
"""
function find_referenced_document end

function find_referenced_document(locator::DocumentLocator)
    document = try_evaluate_reference(locator.start, locator.reference, _NotReached())
    document isa _NotReached && return nothing
    ReferencedDocument(document, annotate_reference_types(locator.start, locator.reference))
end

# A node that a parent is looked past: a collection, which holds the elements of
# the document around it.
_is_collection(node) = is_element_collection(node) || node isa AbstractVector ||
                       node isa AbstractDict || node isa Tuple

"""
    get_parent(root, x) -> ReferencedDocument or nothing

The document that holds `x`, read from `root` now: one step up the reference of
`x`, and past each collection on the way, so the parent of an element in a
vector field is the document that has the field, not the vector. `x` is a
`ReferencedDocument` or a `Reference` from `root`. `root` is the document the
reference starts at. `nothing` when `x` is the root, or when the reference no
longer reaches a node.

Use it to reach the document that holds a field, an element, or any other
part, read fresh at the call.

# Example

    @document struct Child
        value::Int
    end

    @document struct Parent
        child::Child
    end

    parent = Parent(Child(1))
    get_parent(parent, @reference(parent, child))   # parent itself

See also `find_pane` and `get_reference`.

For the assistant.
"""
function get_parent end

function get_parent(root, x::Union{Reference, ReferencedDocument})
    steps = get_reference_steps(strip_reference_types(convert(Reference, x)))
    while !isempty(steps)
        pop!(steps)
        reference = extend_reference(EmptyReference(), steps...)
        node = try_evaluate_reference(root, reference, _NotReached())
        node isa _NotReached && return nothing
        (isempty(steps) || !_is_collection(node)) &&
            return ReferencedDocument(node, annotate_reference_types(root, reference))
    end
    nothing
end

# The most layers `get_edited_document` passes through, so a cycle of layers ends.
const _MAX_EDITED_LAYERS = 16

"""
    get_edited_document(x) -> ReferencedDocument, or a document

The data that a tab or an open file shows: the document that a person edits in
`x`. It follows each layer that holds such a document, through the field
`get_edited_field` names, down to a document that is itself what a person edits:
from a tab to what it shows, from a file to the document read from it, from a
history to the document it keeps.

Given a `ReferencedDocument`, it answers a `ReferencedDocument` whose reference goes
through every layer it passed; given a document, it answers the document. A layer
whose field holds a leaf, such as a `String`, answers that value.

Use it to read or change the data that a tab or an open file shows, in one call,
without knowing which layers hold it.

# Example

    data = get_edited_document(tab)      # the document the tab shows, through its layers

See also `get_document` and `find_pane`.

For the assistant.
"""
function get_edited_document end

function get_edited_document(x::ReferencedDocument)
    for _ in 1:_MAX_EDITED_LAYERS
        field = get_edited_field(get_document(x))
        field === nothing && return x
        inner = getproperty(x, field)
        inner isa ReferencedDocument || return inner
        x = inner
    end
    x
end

function get_edited_document(document)
    for _ in 1:_MAX_EDITED_LAYERS
        field = get_edited_field(document)
        field === nothing && return document
        document = getproperty(document, field)
    end
    document
end
