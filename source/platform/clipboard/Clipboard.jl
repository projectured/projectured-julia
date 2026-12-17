# Fragment of `ClipboardModule` — the operating system clipboard: the shell
# commands that read and write it, and the helpers that pick one for the
# platform in hand.

_prog(cmd::Cmd) = first(cmd.exec)

"""
    CLIPBOARD_TOOL_SECONDS

How long a clipboard tool may take to read or to write before it is stopped. A
tool that waits for the owner of the clipboard can wait for ever.
"""
const CLIPBOARD_TOOL_SECONDS = 2.0

# Whether `process` ended inside the time limit; else it is stopped.
function _wait_for_tool(process)
    timedwait(() -> !process_running(process), CLIPBOARD_TOOL_SECONDS;
              pollint = 0.01) === :ok && return true
    kill(process)
    @warn("The clipboard tool did not end in time, so it is stopped.",
          tool = _prog(process.cmd), seconds = CLIPBOARD_TOOL_SECONDS)
    false
end

# Read a command's stdout as a String, or `nothing` if it errors or takes too long.
function _shell_read(cmd::Cmd)::Union{String,Nothing}
    try
        process = open(cmd, "r")
        text = @async read(process, String)
        _wait_for_tool(process) || return nothing
        output = fetch(text)
        return success(process) ? output : nothing
    catch
        return nothing
    end
end

# Pipe `text` into a command's stdin, returning `true` on success.
function _shell_write(cmd::Cmd, text::AbstractString)::Bool
    try
        process = open(cmd, "w")
        print(process, text)
        close(process.in)
        return _wait_for_tool(process) && success(process)
    catch
        return false
    end
end

# Read commands tried in order, as the words of each; first installed tool that
# yields text wins.
const _READ_COMMANDS = (
    ("xclip", "-selection", "clipboard", "-o"),
    ("xsel", "--clipboard", "--output"),
    ("wl-paste", "--no-newline"),
    ("pbpaste",),
)

# Write commands tried in order, as the words of each; first installed tool that
# succeeds wins.
const _WRITE_COMMANDS = (
    ("xclip", "-selection", "clipboard", "-i"),
    ("xsel", "--clipboard", "--input"),
    ("wl-copy",),
    ("pbcopy",),
)

function _default_read()::Union{String,Nothing}
    for words in _READ_COMMANDS
        Sys.which(first(words)) === nothing && continue
        cmd = Cmd(collect(words))
        out = _shell_read(cmd)
        out === nothing || return out
    end
    nothing
end

function _default_write(text::AbstractString)::Bool
    for words in _WRITE_COMMANDS
        Sys.which(first(words)) === nothing && continue
        _shell_write(Cmd(collect(words)), text) && return true
    end
    false
end

"""
    OsClipboard(; read, write)

The way of one editor to the clipboard of the operating system: the function
`read() -> Union{String,Nothing}`, the function `write(text) -> Bool`, and the
writes that an edit started. By default they run the first clipboard tool of the
platform that answers. The wrapper `os_clipboard` of `build_editor` makes it, and
[`get_session_os_clipboard`](@ref) answers it.

A test gives its editor a clipboard in memory:

    text = Ref("")
    clipboard = OsClipboard(read = () -> text[], write = t -> (text[] = t; true))
    build_editor(document, projection; os_clipboard = clipboard)

The writes run in order, one task after the other, and a read waits for the last
one, so a copy and a paste at once paste what was copied.
"""
mutable struct OsClipboard
    const read::Function
    const write::Function
    const lock::ReentrantLock
    last_write::Union{Nothing,Task}
end

OsClipboard(; read::Function = _default_read, write::Function = _default_write) =
    OsClipboard(read, write, ReentrantLock(), nothing)

"""
    get_session_os_clipboard(; editor = find_evaluation_editor()) -> OsClipboard

The way of `editor` to the clipboard of the operating system. With no editor, a
new one, which runs the clipboard tools of the platform.
"""
get_session_os_clipboard(; editor = find_evaluation_editor()) =
    editor === nothing ? OsClipboard() : get_editor_part(editor, OsClipboard)

"""
    read_os_clipboard(; editor = find_evaluation_editor()) -> Union{String,Nothing}
    read_os_clipboard(clipboard::OsClipboard) -> Union{String,Nothing}

Return the OS clipboard's text, or `nothing` when no clipboard tool is available or
the read fails.

Use it to read what the person copied, such as a text that the person asks you
to put into a document.

# Example

    copied_1 = read_os_clipboard()

See also `write_os_clipboard!`, `parse_natural_text`.

For the assistant.
"""
function read_os_clipboard end

read_os_clipboard(; editor = find_evaluation_editor())::Union{String,Nothing} =
    read_os_clipboard(get_session_os_clipboard(; editor))
read_os_clipboard(clipboard::OsClipboard)::Union{String,Nothing} =
    (_wait_for_os_clipboard_writes(clipboard); clipboard.read())

"""
    write_os_clipboard!(text; editor = find_evaluation_editor()) -> Bool
    write_os_clipboard!(clipboard::OsClipboard, text) -> Bool

Write `text` to the OS clipboard, after the writes that an edit started before.
Returns `true` on success, `false` when no clipboard tool is available or the
write fails.

Use it to give the person a text to paste elsewhere, such as the text of a part
or a line of code.

# Example

    write_os_clipboard!(print_natural_text(find_selected_part()))

See also `read_os_clipboard`, `print_natural_text`.

For the assistant.
"""
function write_os_clipboard! end

write_os_clipboard!(text::AbstractString; editor = find_evaluation_editor())::Bool =
    write_os_clipboard!(get_session_os_clipboard(; editor), text)
write_os_clipboard!(clipboard::OsClipboard, text::AbstractString)::Bool =
    (_wait_for_os_clipboard_writes(clipboard); clipboard.write(text))

"""
    start_os_clipboard_write!(clipboard, text) -> Task

Write `text` to the OS clipboard on a task of its own, after the writes started
before it, so the task that asks never waits for a clipboard tool.
"""
start_os_clipboard_write!(clipboard::OsClipboard, text::AbstractString) =
    lock(clipboard.lock) do
        before = clipboard.last_write
        clipboard.last_write = Threads.@spawn begin
            before === nothing || _wait_quietly(before)
            clipboard.write(text)
        end
    end

_wait_for_os_clipboard_writes(clipboard::OsClipboard) =
    (last = lock(() -> clipboard.last_write, clipboard.lock);
     last === nothing || _wait_quietly(last); nothing)

_wait_quietly(task) = (try wait(task) catch end; nothing)

"""
    WriteOsClipboardOperation(text)

Side-effecting operation that writes `text` to the OS clipboard at evaluate time.
It is appended to the copy/cut/note compound when the clipboard projection has a
`to_text` converter, so a ProjecturEd copy is mirrored to the system clipboard.
The tool runs on a task of its own (`start_os_clipboard_write!`), so the editor
never waits for it. Best-effort: the write degrades to a no-op when no clipboard
tool is available, so this never fails an edit.
"""
struct WriteOsClipboardOperation <: Operation
    text::String
end

evaluate_operation(editor, op::WriteOsClipboardOperation) =
    (start_os_clipboard_write!(get_session_os_clipboard(; editor), op.text); nothing)

# The clipboard of the operating system changes, the document does not, so the
# way back is to do nothing. A history steps over it rather than stopping at it.
make_inverse_operation(document, ::WriteOsClipboardOperation) = DoNothingOperation()

# ── Reader gesture helpers ─────────────────────────────────────────────────────

_field_path(name::AbstractString) =
    ConcreteReference(FieldReferenceStep(name), EmptyReference())

# The selection of the clipboard document as a path through the content. A caret is
# in the views of a place that shows its document through views, and the clipboard
# takes and puts content: the selected document, the text of a field, and the slot of
# an element. A selection that goes through no view is the selection itself.
function _find_content_selection(input)
    selection = input.selection
    selection isa ConcreteReference || return selection
    content = find_content_path(input, selection)
    get_reference_steps(content) == get_reference_steps(strip_reference_types(selection)) && return selection
    annotate_reference_types(input, content)
end

# `path`, a path of the content from the clipboard document, as the path through
# the views that show the place: the form of a selection. A path that goes through
# no view is `path` itself.
function _find_shown_path(input, path)
    path isa ConcreteReference || return path
    shown = find_view_path(input, path)
    get_reference_steps(shown) == get_reference_steps(strip_reference_types(path)) && return path
    annotate_reference_types(input, shown)
end

# The selected sub-document and its path, or (nothing, nothing) when there is no
# usable (non-empty) selection. The clipboard reads its own selection: every
# write of the live selection starts at the root, so its own suffix is current
# (PAR-SELECTION-WRITTEN-AT-ROOT).
function _selected(input)
    sel = _find_content_selection(input)
    (sel === nothing || sel isa EmptyReference) && return nothing, nothing
    obj = evaluate_reference(input, sel, missing)
    obj === missing && return nothing, nothing
    sel, obj
end

"""
    find_clipboard_document(document) -> Document | Nothing

The document that a copy or a note takes when `document` is selected, or
`nothing` when there is none. By default `document` itself, when it is a
document. A domain answers another document when a selection names a frame
around what a person sees, such as a pane tab around the document it shows.
"""
find_clipboard_document(document) = document isa Document ? document : nothing

"""
    make_pasted_document(stored) -> Document

The document that a paste puts in for `stored`, the document that a copy, a cut or
a note stored. `stored` itself by default, so a paste of a noted document puts
that document at a second place.

A view of a content answers a second view of the same content
(`make_sibling_view`), which starts with the folds and the caret of `stored`. A
paste then gives a view with a caret of its own, and never the same view twice;
the gesture "Paste the same view" puts `stored` itself.
"""
make_pasted_document(stored) = stored
make_pasted_document(stored::ContentView) = make_sibling_view(stored)

"""
    ClipboardCopyPolicy()

The policy of the copy that a copy gesture stores. It copies as the plain copy
does, except at a document that refuses a paste (`accepts_pasted_document`),
such as a tool: there it puts the duplicate that the document's kind declares,
so that the copy works apart from the original. The copy is refused when such a
kind declares no duplicate, and when a document holds itself through a
back-link. Made for one copy, because it records every document it copies.
"""
struct ClipboardCopyPolicy <: CopyPolicy
    copies::IdDict{Any,Any}
end
ClipboardCopyPolicy() = ClipboardCopyPolicy(IdDict{Any,Any}())

is_descendable_for_copy(::ClipboardCopyPolicy, document) = accepts_pasted_document(document)
make_copy_placeholder(::ClipboardCopyPolicy, document) =
    has_document_duplicate(document) ? make_document_duplicate(document) :
    throw(DocumentCopyException(document, "it refuses a paste, and its kind declares no duplicate"))
get_copy_memo(policy::ClipboardCopyPolicy) = policy.copies

# The copy the clipboard stores for `document`, or `nothing` when the copy is
# refused.
function _make_clipboard_copy(document)
    try
        copy_document(ClipboardCopyPolicy(), document)
    catch exception
        exception isa DocumentCopyException || rethrow()
        nothing
    end
end

# The path a paste (or a delete) writes `value` to, or `nothing` when it must not
# write. Three rules hold, each checked against the tree as it stands:
#
# 1. The selection names a whole document. A caret or a range names none, so the
#    key goes on to the content, whose own reader pastes text.
# 2. Every document from the content down to the target accepts a pasted
#    document (`accepts_pasted_document`). A record or a tool refuses, and so
#    does everything inside it. Such a document can still be the pasted value:
#    a noted tool, or the duplicate that a copy of one stores.
# 3. The slot takes `value`: an immutable field cell refuses, and so does a slot
#    whose declared type does not admit `value` (`is_admitted_by_declared_type`),
#    and the document in the slot when it does not accept `value` as its
#    replacement (`accepts_pasted_replacement`).
#
# `selection` is the selection of `input` as a path through the content by default.
# A caller gives another one to ask about a whole document on the path of the
# selection.
function _find_paste_target(input, value; selection = _find_content_selection(input))
    slot = _find_writable_slot(input; selection)
    slot === nothing && return nothing
    _is_slot_accepting(slot.parent, last(slot.steps), value, slot.owner) || return nothing
    accepts_pasted_replacement(slot.document, value) || return nothing
    slot.path
end

# The slot of the whole document that the selection names, when rules 1 and 2
# above hold: the selection `path` and its `steps`, the `document` there, the
# `parent` that holds it, and the `owner`, the nearest document above the slot
# that is not a list, whose domain owns an element. `nothing` otherwise.
function _find_writable_slot(input; selection = _find_content_selection(input))
    sel = selection
    (sel === nothing || sel isa EmptyReference) && return nothing
    document = evaluate_reference(input, sel, missing)
    document isa Document || return nothing
    steps = get_reference_steps(strip_reference_types(sel))
    isempty(steps) && return nothing
    node = input
    parent = input
    owner = input
    for i in eachindex(steps)
        parent = node
        (parent isa Document && !is_element_collection(parent)) && (owner = parent)
        node = evaluate_reference(input, _make_steps_path(steps[1:i]), missing)
        node === missing && return nothing
        (node isa Document && !accepts_pasted_document(node)) && return nothing
    end
    (; path = sel, steps, document, parent, owner)
end

# The edit that takes the whole selected document out of its slot, or `nothing`
# when the slot must not change: the `place`, the path from the clipboard
# document to the nearest document above the slot that is not a list, and the
# `operation`, relative to that place. From a list the element goes, when the
# owner of the list admits a write of that slot, and the selection names the
# element that takes its place, the one before it, or the document that holds the
# list. A field takes the empty document of the domain of what it held, by the
# rules of a paste.
function _make_whole_delete(input)
    slot = _find_writable_slot(input)
    slot === nothing && return nothing
    step = last(slot.steps)
    (place, rest) = _split_at_place(input, slot.path)
    if step isa RangeReferenceStep && is_element_collection(slot.parent)
        step.stop == step.start + 1 || return nothing
        # The owner of the list decides whether its list changes, as it decides for
        # a paste. A view owns no place, so no element goes from the list of a view.
        _is_slot_accepting(slot.parent, step, slot.document, slot.owner) || return nothing
        steps = get_reference_steps(rest)
        return (; place, operation = _make_element_delete(steps, step.stop, length(slot.parent)))
    end
    empty = make_insertion_document(_find_empty_document_type(slot.document))
    _is_slot_accepting(slot.parent, step, empty, slot.owner) || return nothing
    accepts_pasted_replacement(slot.document, empty) || return nothing
    (; place, operation = make_replace_document_operation(rest, empty))
end

# `operation`, relative to the document that `place` names, read down its route
# by `read(place, operation)`, which answers the operation rooted at the start of
# the route, or `nothing`. A reader whose IO map holds no children follows no
# route, so the edit goes to the deepest document on `place` that the readers
# reach, with the rest of `place` in the edit.
function _read_down_to_place(read, place::Reference, operation)
    steps = get_reference_steps(place)
    for count in length(steps):-1:0
        rest = Tuple(steps[(count + 1):end])
        rooted = read(_make_steps_path(steps[1:count]),
                      isempty(rest) ? operation : reroot_operation(operation, rest))
        rooted isa Operation && return rooted
    end
    nothing
end

# `path`, a path from the clipboard document, split at the nearest document above
# its last step that is not a list: the place that an edit at `path` goes down
# to, and the rest of `path`, from that place.
function _split_at_place(input, path::Reference)
    steps = get_reference_steps(strip_reference_types(path))
    for count in (length(steps) - 1):-1:1
        node = evaluate_reference(input, _make_steps_path(steps[1:count]), missing)
        (node isa Document && !is_element_collection(node)) &&
            return (_make_steps_path(steps[1:count]), _make_steps_path(steps[(count + 1):end]))
    end
    (EmptyReference(), _make_steps_path(steps))
end

# The type of the empty document of the domain of `document`: the placeholder
# that an insertion of that domain aborts back to.
function _find_empty_document_type(document)
    insertion = get_domain_insertion(typeof(document))
    get_nothing_document(insertion === nothing ? DocumentInsertion : insertion)
end

# The removal of element `index` of a list of `count` elements, at the list that
# `steps` without their last step reach, and the selection after it.
function _make_element_delete(steps, index::Int, count::Int)
    list = _make_steps_path(steps[1:(end - 1)])
    selection = index < count ? _make_steps_path(steps) :
                index > 1 ? extend_reference(list, RangeReferenceStep(index - 2, index - 1)) :
                _make_steps_path(steps[1:(end - 2)])
    CompoundOperation(Any[make_delete_elements_operation(list, index),
                          ReplaceSelectionOperation(selection)])
end

_make_steps_path(steps) =
    foldr((step, tail) -> ConcreteReference(step, tail), steps; init = EmptyReference())

function _is_slot_accepting(parent, step, value, owner)
    # An element of a list is a slot; a step that holds a drawn object is not one.
    if step isa RangeReferenceStep
        declared_type = find_declared_element_type(parent)
        return declared_type === nothing ||
               is_admitted_by_declared_type(owner, declared_type, value)
    end
    step isa FieldReferenceStep || return false
    name = Symbol(step.name)
    hasfield(typeof(parent), name) || return false
    cell = getfield(parent, name)
    cell isa AbstractCell || return true
    cell isa ImmutableCell && return false
    declared_type = parent isa Document ? find_declared_field_type(typeof(parent), name) : nothing
    declared_type === nothing && return value isa get_cell_value_type(cell)
    is_admitted_by_declared_type(parent, declared_type, value)
end

# ── Text targets ──────────────────────────────────────────────────────────────
#
# A selection that ends in a field and a range of that field's text is a text
# target: a text cursor, or a range of characters. A paste there puts text in,
# a copy of a range takes its characters, and the edit is the one that typing
# makes. The field holds a string, nothing, or a number; any other value, such
# as a span of the text domain, is not a text target.

"""
    TextTarget

A place a paste puts text: the selection `path` (rooted at the clipboard
document), the `document` and the `field` it ends in, that field's `value`, the
selected characters `start..stop`, and whether the field holds text or a number
(`kind` is `:text` or `:number`).
"""
struct TextTarget
    path::Reference
    document::Any
    field::Symbol
    value::Any
    start::Int
    stop::Int
    kind::Symbol
end

# The text target the clipboard's selection names, or `nothing`. For an edit
# (`writes`), every document from the content down to the target must accept
# pasted text; a copy reads, and asks none.
_find_text_target(input; writes::Bool) = _find_text_target(input, _find_content_selection(input); writes)

# The text target that `sel`, a path from the clipboard document, names.
function _find_text_target(input, sel; writes::Bool)
    sel isa ConcreteReference || return nothing
    steps = get_reference_steps(strip_reference_types(sel))
    length(steps) >= 3 || return nothing
    range, field = steps[end], steps[end - 1]
    (range isa RangeReferenceStep && field isa FieldReferenceStep) || return nothing
    document = nothing
    for i in 1:(length(steps) - 2)
        document = evaluate_reference(input, _make_steps_path(steps[1:i]), missing)
        document === missing && return nothing
        (writes && document isa Document && !accepts_pasted_text(document)) && return nothing
    end
    document isa Document || return nothing
    name = Symbol(field.name)
    hasfield(typeof(document), name) || return nothing
    (writes && !accepts_pasted_text(document, name)) && return nothing
    value = getproperty(document, name)
    kind = _find_text_kind(document, name, value)
    kind === nothing && return nothing
    TextTarget(sel, document, name, value, range.start, range.stop, kind)
end

# The text target over the whole value of the document that the selection names
# whole, where a paste of a text types it over that value: its `value` field, or
# else its only field that holds text or a number. `nothing` for a document with
# neither, such as an object or a list.
function _find_whole_value_target(input)
    sel = _find_content_selection(input)
    sel isa ConcreteReference || return nothing
    document = evaluate_reference(input, sel, missing)
    document isa Document || return nothing
    name = _find_value_field(document)
    name === nothing && return nothing
    value = getproperty(document, name)
    count = value === nothing ? 0 : length(value isa AbstractString ? value : string(value))
    path = concat_references(strip_reference_types(sel),
                             _make_steps_path((FieldReferenceStep(String(name)), RangeReferenceStep(0, count))))
    _find_text_target(input, path; writes = true)
end

function _find_value_field(document)
    hasfield(typeof(document), :value) &&
        _find_text_kind(document, :value, getproperty(document, :value)) !== nothing && return :value
    names = [name for name in fieldnames(typeof(document))
             if name !== :selection && getproperty(document, name) isa Union{AbstractString,Number}]
    length(names) == 1 ? only(names) : nothing
end

# Whether a field takes text or a number, or `nothing` when it takes neither. An
# empty field says it by its document, or by the value type of its cell.
function _find_text_kind(document, name::Symbol, value)
    value isa AbstractString && return :text
    value isa Number && return :number
    value === nothing || return nothing
    document isa PrimitiveNumber && return :number
    cell = getfield(document, name)
    T = cell isa AbstractCell ? get_cell_value_type(cell) : Any
    String <: T ? :text : Int <: T ? :number : nothing
end

# The characters `start+1 .. stop` of a target's value.
function _get_text_target_text(target::TextTarget)
    value = target.value
    chars = collect(value isa AbstractString ? value : value === nothing ? "" : string(value))
    n = length(chars)
    String(chars[(clamp(target.start, 0, n) + 1):clamp(target.stop, 0, n)])
end

# The edit that puts `text` over a target's range: the one typing makes, at
# `path`, the path of the range from where the edit stands.
_make_text_target_edit(target::TextTarget, text::AbstractString; path::Reference = target.path) =
    target.kind === :number ? ReplaceNumberRangeOperation(path, String(text)) :
                              ReplaceStringRangeOperation(path, String(text))

# The text a paste puts at `target`, from `text`, or `nothing` when it puts none.
# A field that holds no line break drops the line breaks `text` ends with, and a
# number field takes only a result that is a number.
function _make_pasted_text(target::TextTarget, text::AbstractString)
    text = replace(String(text), "\r\n" => "\n")
    value = target.value
    (value isa AbstractString && occursin('\n', value)) || (text = rstrip(text, ('\n', '\r')))
    isempty(text) && return nothing
    if target.kind === :number
        old = value === nothing ? "" : string(value)
        result = splice_string(old, target.start, target.stop, text)
        splice_number(old, target.start, target.stop, text) === nothing &&
            !isempty(result) && return nothing
    end
    String(text)
end

# Only a real collection merges; anything else a reader returned is not one.
_collected_intents(op::CollectedIntentsOperation) = op
_collected_intents(::Any) = nothing
