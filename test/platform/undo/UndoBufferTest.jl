# `UndoModule` — the buffer, the three operations and the transparent projection.
#
# Every case is one round trip: make a change through the buffer, take it back,
# and the document is what it was. The content projection is the identity, so
# what is under test is the buffer and the operations, not a chain.

@document struct UndoLeaf
    value::String
end

@document struct UndoList
    items::CellVector
end

# A list of leaves. It is a function and not another constructor, because the
# document macro already emits one that takes a vector.
_make_list(values) =
    UndoList(CellVector(Cell[Cell(UndoLeaf(v, nothing)) for v in values]), nothing)

# The editor an operation is applied against: whatever object holds the document.
mutable struct _UndoEditor
    document::Any
end

_texts(list::UndoList) = [item.value for item in list.items]

# Each text that a graphics output draws, with the place where it draws it.
function _drawn_texts(node, found = Tuple{String,Float64,Float64}[], x = 0.0, y = 0.0)
    node isa Cell && return _drawn_texts(node[], found, x, y)
    if node isa GraphicsCanvas
        foreach(element -> _drawn_texts(element, found, x + node.x, y + node.y), node.elements)
    elseif node isa GraphicsViewport
        _drawn_texts(node.content, found, x + node.x, y + node.y)
    elseif node isa GraphicsText
        push!(found, (String(node.text), x + node.x, y + node.y))
    end
    found
end

# Whether an IO map of type `T` is on the chain under `iomap`.
function _has_iomap(iomap, ::Type{T}; depth = 12) where {T}
    iomap isa T && return true
    depth == 0 && return false
    for name in fieldnames(typeof(iomap))
        value = getfield(iomap, name)
        value isa Cell && (value = value[])
        (value isa Document || value isa Projection || value isa Number ||
         value isa AbstractString || value === nothing) && continue
        _has_iomap(value, T; depth = depth - 1) && return true
    end
    false
end

# A write into the first element of the list the buffer holds, in the content's
# own frame — the frame the reader of the content answers in.
_write_first(text) = ReplaceReferencedValueOperation(nothing,
    Reference(FieldReferenceStep("items"), RangeReferenceStep(0, 1), FieldReferenceStep("value")),
    text)

function test_undo_buffer()
@testset "UndoBuffer" begin

    ctrl = ModifierKeys(ctrl = true)
    ctrl_shift = ModifierKeys(ctrl = true, shift = true)

    @testset "the history is bounded, and an edit forgets what could be redone" begin
        buffer = UndoBuffer(_make_list(["a"]); capacity = 2)
        push_undo_entry!(buffer, UndoEntry("one", DoNothingOperation(), nothing))
        push_undo_entry!(buffer, UndoEntry("two", DoNothingOperation(), nothing))
        push_undo_entry!(buffer, UndoEntry("three", DoNothingOperation(), nothing))
        @test [entry.label for entry in buffer.undo_entries] == ["two", "three"]

        push!(buffer.redo_entries, UndoEntry("gone", DoNothingOperation(), nothing))
        push_undo_entry!(buffer, UndoEntry("four", DoNothingOperation(), nothing))
        @test length(buffer.redo_entries) == 0

        clear_undo_history!(buffer)
        @test length(buffer.undo_entries) == 0
        @test length(buffer.redo_entries) == 0
    end

    @testset "a search does not enter the steps of a buffer, and a search of the steps finds them" begin
        buffer = UndoBuffer(_make_list(["now"]))
        gone = UndoLeaf("gone", nothing)
        push!(buffer.undo_entries, UndoEntry("remove", gone, nothing))
        is_gone(node) = node isa UndoLeaf && node.value == "gone"
        @test isempty(search_documents(buffer, is_gone))
        @test isempty(search_references(buffer, is_gone))
        @test only(search_documents(buffer.undo_entries, is_gone)) === gone
        @test length(search_documents(buffer, node -> node isa UndoLeaf && node.value == "now")) == 1
    end

    @testset "the default filter drops what changes nothing and a bare caret move" begin
        @test !is_undo_step(nothing, nothing)
        @test !is_undo_step(nothing, DoNothingOperation())
        @test !is_undo_step(nothing, ReplaceSelectionOperation(EmptyReference()))
        # A move of the pointer onto another part is view state.
        @test !is_undo_step(nothing, ReplaceMouseTargetOperation(EmptyReference()))
        @test is_undo_step(nothing, _write_first("x"))
        # A hover, a held button, a drag in flight: view state, and no edit.
        @test !is_undo_step(nothing, ReplaceViewStateOperation(_write_first("x")))
        @test !is_undo_step(nothing, CompoundOperation(Any[
            ReplaceViewStateOperation(_write_first("x")),
            ReplaceViewStateOperation(_write_first("y"))]))
        @test is_undo_step(nothing, CompoundOperation(Any[
            ReplaceViewStateOperation(_write_first("x")), _write_first("y")]))
        # A timer that a reader sets edits no document.
        @test !is_undo_step(nothing, SetTimerOperation(:dwell, 1.0))
        # An open of a page, a file or an address shows a document and edits none.
        @test !is_undo_step(nothing, OpenPageOperation(nothing, EmptyReference(), :here; target = "guide.md"))
        @test !is_undo_step(nothing, OpenFileOperation("guide.md"))
        @test !is_undo_step(nothing, OpenUrlOperation(Url("https://julialang.org")))
        # A compound that carries a write is kept.
        @test is_undo_step(nothing, CompoundOperation(Any[_write_first("x"),
                                                          ReplaceSelectionOperation(EmptyReference())]))
        # A compound of caret moves and view state changes no document.
        @test !is_undo_step(nothing, CompoundOperation(Any[
            ReplaceSelectionOperation(EmptyReference()),
            ReplaceViewStateOperation(_write_first("x"))]))
        @test !is_undo_step(nothing, CompoundOperation(Any[
            ReplaceSelectionOperation(EmptyReference()),
            CompoundOperation(Any[DoNothingOperation(), ReplaceViewStateOperation(_write_first("y"))])]))
        # A move to the next hole is a move of the selection.
        @test !is_undo_step(nothing, SelectNextInsertionOperation(_ -> true))
        # A fold is the view's own: a click on a chevron, read as a fold.
        @test !is_undo_step(nothing, ToggleCollapseOperation())
    end

    @testset "the way back from an edit with view state takes back only the edit" begin
        # A drop writes the document and ends the drag in one compound. Undo takes
        # the write back and leaves the drag ended, because a history does not
        # record view state.
        edited = UndoLeaf("a", nothing)
        held = UndoLeaf("held", nothing)
        editor = _UndoEditor(edited)
        drop = CompoundOperation(Any[
            ReplaceReferencedValueOperation(edited, "value", "b"),
            ReplaceViewStateOperation(ReplaceReferencedValueOperation(held, "value", "released"))])
        inverse = evaluate_invertible_operation!(editor, drop)
        @test inverse !== nothing
        @test (edited.value, held.value) == ("b", "released")
        evaluate_operation(editor, inverse)
        @test (edited.value, held.value) == ("a", "released")
    end

    @testset "an entry with no way back is a barrier" begin
        @test is_undo_barrier(UndoEntry("opaque", nothing, nothing))
        @test !is_undo_barrier(UndoEntry("plain", DoNothingOperation(), nothing))
    end

    @testset "the printer answers the content's output and the buffer vanishes" begin
        list = _make_list(["a", "b"])
        buffer = UndoBuffer(list)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        @test iomap.output === list
        @test iomap.content_iomap.input === list
    end

    @testset "the natural renderer draws a buffer as what it holds, and records through it" begin
        renderer = NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0))
        offer = PrinterContext(EmptyReference(), Cell(800), Cell(600), Dict{Symbol,Any}())
        held = print_document(renderer, nothing, UndoBuffer(PrimitiveString("held")), offer)
        plain = print_document(renderer, nothing, PrimitiveString("held"), offer)
        @test _drawn_texts(held.output) == _drawn_texts(plain.output)
        @test first.(_drawn_texts(held.output)) == ["held"]
        @test _has_iomap(held, UndoBufferToAnyIoMap)
    end

    @testset "a reference gains the content step going back and loses it going forward" begin
        buffer = UndoBuffer(_make_list(["a"]))
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        inner = Reference(FieldReferenceStep("items"), RangeReferenceStep(0, 1))
        back = map_reference_backward(projection, iomap, inner)
        @test get_reference_steps(back)[1] == FieldReferenceStep("content")
        @test map_reference_forward(projection, iomap, back) == inner
        # A path that does not go through the content has no pre-image.
        @test map_reference_forward(projection, iomap,
                  Reference(FieldReferenceStep("undo_entries"))) === nothing
    end

    @testset "the printer follows a replacement of the document that the buffer holds" begin
        old = _make_list(["a"])
        buffer = UndoBuffer(old)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        @test iomap.output === old
        replacement = _make_list(["x", "y"])
        @test replace_wrapped_document!(buffer, replacement) === buffer
        @test buffer.content === replacement
        @test iomap.output === replacement
        @test iomap.content_iomap.input === replacement
        inner = Reference(FieldReferenceStep("items"), RangeReferenceStep(1, 2))
        back = map_reference_backward(projection, iomap, inner)
        @test get_reference_steps(back)[1] == FieldReferenceStep("content")
        @test map_reference_forward(projection, iomap, back) == inner
        # The same document keeps its print.
        child = iomap.content_iomap
        @test replace_wrapped_document!(buffer, replacement) === buffer
        @test iomap.content_iomap === child
        # The natural renderer draws the new document.
        renderer = NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0))
        offer = PrinterContext(EmptyReference(), Cell(800), Cell(600), Dict{Symbol,Any}())
        held = UndoBuffer(PrimitiveString("old"))
        drawn = print_document(renderer, nothing, held, offer)
        @test first.(_drawn_texts(drawn.output)) == ["old"]
        replace_wrapped_document!(held, PrimitiveString("new"))
        @test first.(_drawn_texts(drawn.output)) == ["new"]
    end

    @testset "an edit through the buffer is recorded, taken back and put back" begin
        list = _make_list(["a", "b"])
        buffer = UndoBuffer(list)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        editor = _UndoEditor(buffer)

        operation = read_intent(projection, nothing, Intent(_write_first("changed")), iomap).operation
        @test operation isa RecordUndoOperation
        # The recorded operation is rooted at the buffer, not at the content.
        @test get_reference_steps(get_wrapped_operation(operation).reference)[1] ==
              FieldReferenceStep("content")

        evaluate_operation(editor, operation)
        @test _texts(list) == ["changed", "b"]
        @test length(buffer.undo_entries) == 1
        @test buffer.undo_entries[1].label == "set .content.items[1].value = \"changed\""

        evaluate_operation(editor, UndoOperation(buffer))
        @test _texts(list) == ["a", "b"]
        @test length(buffer.undo_entries) == 0
        @test length(buffer.redo_entries) == 1

        evaluate_operation(editor, RedoOperation(buffer))
        @test _texts(list) == ["changed", "b"]
        @test length(buffer.undo_entries) == 1
        @test length(buffer.redo_entries) == 0
    end

    @testset "a delete is taken back with the element it removed, and the same cell" begin
        list = _make_list(["a", "b", "c"])
        buffer = UndoBuffer(list)
        editor = _UndoEditor(buffer)
        cell = get_cell_at(list.items, 2)
        operation = RecordUndoOperation(buffer,
            make_delete_elements_operation(Reference(FieldReferenceStep("content"),
                                                     FieldReferenceStep("items")), 2))
        evaluate_operation(editor, operation)
        @test _texts(list) == ["a", "c"]
        evaluate_operation(editor, UndoOperation(buffer))
        @test _texts(list) == ["a", "b", "c"]
        # The element comes back in the cell it left, so whatever followed that
        # cell follows it still.
        @test get_cell_at(list.items, 2) === cell
    end

    # An entry names the object it writes into, not a path from the editor's
    # root, so it still applies after the buffer has moved somewhere else in the
    # tree — a tab dragged to another pane, a pane split.
    @testset "an entry survives the buffer moving in the tree" begin
        list = _make_list(["a", "b"])
        buffer = UndoBuffer(list)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        evaluate_operation(_UndoEditor(buffer),
                           read_intent(projection, nothing, Intent(_write_first("changed")), iomap).operation)
        @test _texts(list) == ["changed", "b"]
        # An editor whose document is another tree entirely takes the step back.
        evaluate_operation(_UndoEditor(UndoLeaf("elsewhere", nothing)), UndoOperation(buffer))
        @test _texts(list) == ["a", "b"]
    end

    @testset "an operation the filter drops is passed on unrecorded" begin
        buffer = UndoBuffer(_make_list(["a"]))
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        operation = read_intent(projection, nothing, Intent(ReplaceSelectionOperation(EmptyReference())), iomap).operation
        @test operation isa ReplaceSelectionOperation
        @test !(operation isa RecordUndoOperation)
    end

    @testset "a filter of its own decides instead" begin
        buffer = UndoBuffer(_make_list(["a"]))
        projection = UndoBufferToAnyProjection(filter = (gesture, operation) -> false)
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        @test !(read_intent(projection, nothing, Intent(_write_first("x")), iomap).operation isa RecordUndoOperation)
    end

    @testset "Ctrl+Z answers only when there is something to take back" begin
        list = _make_list(["a"])
        buffer = UndoBuffer(list)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        editor = _UndoEditor(buffer)

        # Nothing recorded yet: the key is not swallowed.
        @test !(read_intent(projection, nothing, Intent(KeyDown(:z, ctrl; time = 0.0)), iomap).operation isa UndoOperation)

        evaluate_operation(editor, read_intent(projection, nothing, Intent(_write_first("changed")), iomap).operation)
        undo = read_intent(projection, nothing, Intent(KeyDown(:z, ctrl; time = 0.0)), iomap).operation
        @test undo isa UndoOperation
        @test undo.buffer === buffer

        evaluate_operation(editor, undo)
        @test _texts(list) == ["a"]
        @test read_intent(projection, nothing, Intent(KeyDown(:y, ctrl; time = 0.0)), iomap).operation isa RedoOperation
        @test read_intent(projection, nothing, Intent(KeyDown(:z, ctrl_shift; time = 0.0)), iomap).operation isa RedoOperation
    end

    @testset "a barrier stops the way back" begin
        list = _make_list(["a"])
        buffer = UndoBuffer(list)
        editor = _UndoEditor(buffer)
        push_undo_entry!(buffer, UndoEntry("opaque", nothing, nothing))
        evaluate_operation(editor, UndoOperation(buffer))
        # The entry stays where it is, and nothing was put on the other list.
        @test length(buffer.undo_entries) == 1
        @test length(buffer.redo_entries) == 0
    end

    @testset "an operation nobody can invert is recorded as a barrier" begin
        list = _make_list(["a"])
        buffer = UndoBuffer(list)
        editor = _UndoEditor(buffer)
        # `SelectNextInsertionOperation` carries a predicate and no reference, and
        # a root that is not a Document leaves it with nothing to do; what matters
        # here is an operation whose inverse the kernel does not know.
        evaluate_operation(editor, RecordUndoOperation(buffer, ToggleCollapseOperation()))
        @test length(buffer.undo_entries) == 1
        @test is_undo_barrier(buffer.undo_entries[1])
    end

    @testset "the caret goes back to where the edit was" begin
        list = _make_list(["abc", "def"])
        buffer = UndoBuffer(list)
        editor = _UndoEditor(buffer)
        before = Reference(FieldReferenceStep("content"), FieldReferenceStep("items"),
                           RangeReferenceStep(0, 1), FieldReferenceStep("value"),
                           RangeReferenceStep(1, 1))
        replace_selection!(buffer, before)
        evaluate_operation(editor, RecordUndoOperation(buffer,
            ReplaceReferencedValueOperation(nothing,
                Reference(FieldReferenceStep("content"), FieldReferenceStep("items"),
                          RangeReferenceStep(1, 2), FieldReferenceStep("value")),
                "changed")))
        # Move the caret away, then undo: it comes back to the edit.
        replace_selection!(buffer, Reference(FieldReferenceStep("content"),
                                             FieldReferenceStep("items"),
                                             RangeReferenceStep(1, 2),
                                             FieldReferenceStep("value"),
                                             RangeReferenceStep(0, 0)))
        evaluate_operation(editor, UndoOperation(buffer))
        @test get_reference_steps(strip_reference_types(get_selection(buffer))) ==
              get_reference_steps(before)
    end

    # A step that deletes the selected element and selects the one before it. The
    # undo puts the element back first, and then the caret on it: the element does
    # not exist before that, so the way back holds no move of the caret.
    @testset "the caret of a step goes back after its edits" begin
        list = _make_list(["a", "b", "c"])
        buffer = UndoBuffer(list)
        editor = _UndoEditor(buffer)
        items = Reference(FieldReferenceStep("content"), FieldReferenceStep("items"))
        third = Reference(FieldReferenceStep("content"), FieldReferenceStep("items"), RangeReferenceStep(2, 3))
        second = Reference(FieldReferenceStep("content"), FieldReferenceStep("items"), RangeReferenceStep(1, 2))
        replace_selection!(buffer, third)
        evaluate_operation(editor, RecordUndoOperation(buffer, CompoundOperation(Any[
            make_delete_elements_operation(items, 3), ReplaceSelectionOperation(second)])))
        @test _texts(list) == ["a", "b"]
        evaluate_operation(editor, UndoOperation(buffer))
        @test _texts(list) == ["a", "b", "c"]
        @test get_reference_steps(strip_reference_types(get_selection(buffer))) == get_reference_steps(third)
        evaluate_operation(editor, RedoOperation(buffer))
        @test _texts(list) == ["a", "b"]
        @test get_reference_steps(strip_reference_types(get_selection(buffer))) == get_reference_steps(second)
    end

    # A run of typed characters is one step. A caret move, a key that is not a
    # character, and a pause each end the run. The content is the identity, so a
    # "typed character" is a `KeyPress` gesture answered with a write of the value.
    @testset "a run of typed characters is one step" begin
        list = _make_list(["", "b"])
        buffer = UndoBuffer(list)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        editor = _UndoEditor(buffer)
        press!(gesture, text) = evaluate_operation(editor,
            read_intent(projection, nothing, Intent(gesture, _write_first(text)), iomap).operation)
        type!(text) = press!(KeyPress(last(text); time = 0.0), text)

        type!("a"); type!("ab"); type!("abc")
        @test length(buffer.undo_entries) == 1
        evaluate_operation(editor, UndoOperation(buffer))
        @test _texts(list) == ["", "b"]
        evaluate_operation(editor, RedoOperation(buffer))
        @test _texts(list) == ["abc", "b"]
        @test length(buffer.undo_entries) == 1

        # A step put back by a redo does not take more characters.
        type!("abcd")
        @test length(buffer.undo_entries) == 2

        # A caret move ends the run.
        replace_selection!(buffer, Reference(FieldReferenceStep("content"),
                                             FieldReferenceStep("items"), RangeReferenceStep(1, 2)))
        type!("abcde")
        @test length(buffer.undo_entries) == 3

        # A key that is not a character is a step of its own, and ends the run.
        press!(KeyDown(:backspace, ModifierKeys(); time = 0.0), "abcd")
        type!("abcdx")
        @test length(buffer.undo_entries) == 5

        # The times of the keys decide a pause, not the time that the process takes: a
        # key less than `TYPING_PAUSE` after the last joins the run, and a key
        # `TYPING_PAUSE` after it begins a step of its own.
        press!(KeyPress('y'; time = 0.5), "abcdxy")
        @test length(buffer.undo_entries) == 5
        press!(KeyPress('z'; time = 0.5 + TYPING_PAUSE), "abcdxyz")
        @test length(buffer.undo_entries) == 6
    end

    # The window keeps a copy of each step of a file. A run joins in both buffers,
    # so one outer undo takes back the whole run below; and when the outer buffer
    # recorded something else since, the next character begins a run in both.
    @testset "a run joins in the inner buffer and in its copy outside" begin
        list = _make_list([""])
        inner = UndoBuffer(list)
        outer = UndoBuffer(inner)
        projection = UndoBufferToAnyProjection()
        inner_iomap = print_document(projection, IdentityProjection(), inner, PrinterContext())
        outer_iomap = UndoBufferToAnyIoMap(projection, outer,
                                           Cell(@computation inner_iomap.output), inner_iomap)
        editor = _UndoEditor(outer)
        type!(text) = evaluate_operation(editor,
            read_intent(projection, nothing, Intent(KeyPress(last(text); time = 0.0), _write_first(text)),
                        outer_iomap).operation)

        type!("a"); type!("ab"); type!("abc")
        @test (length(inner.undo_entries), length(outer.undo_entries)) == (1, 1)
        evaluate_operation(editor, UndoOperation(outer))
        @test _texts(list) == [""]
        @test (length(inner.redo_entries), length(outer.redo_entries)) == (1, 1)
        evaluate_operation(editor, RedoOperation(outer))
        @test _texts(list) == ["abc"]

        # A new run, and then a step of the outer buffer alone, such as a tab that
        # opens. The inner run is still open, but the next character begins a new
        # run in both buffers.
        type!("abcd")
        @test (length(inner.undo_entries), length(outer.undo_entries)) == (2, 2)
        push_undo_entry!(outer, UndoEntry("a tab opens", DoNothingOperation(), nothing))
        type!("abcde")
        @test (length(inner.undo_entries), length(outer.undo_entries)) == (3, 4)
        evaluate_operation(editor, UndoOperation(outer))
        @test _texts(list) == ["abcd"]
    end

    # Two buffers on one path. The inner one answers the key, and the outer one
    # records that it did — so an outer undo asks the inner buffer to redo rather
    # than repeating its work.
    @testset "the inner buffer answers, and the outer records that it did" begin
        list = _make_list(["a"])
        inner = UndoBuffer(list)
        outer = UndoBuffer(inner)
        projection = UndoBufferToAnyProjection()
        # The outer projection prints the inner buffer through the inner
        # projection, which prints the list through the identity.
        inner_iomap = print_document(projection, IdentityProjection(), inner, PrinterContext())
        outer_iomap = UndoBufferToAnyIoMap(projection, outer,
                                           Cell(@computation inner_iomap.output), inner_iomap)
        editor = _UndoEditor(outer)

        operation = read_intent(projection, nothing, Intent(_write_first("changed")), outer_iomap).operation
        @test operation isa RecordUndoOperation
        @test operation.buffer === outer
        @test get_wrapped_operation(operation) isa RecordUndoOperation
        @test get_wrapped_operation(operation).buffer === inner

        evaluate_operation(editor, operation)
        @test _texts(list) == ["changed"]
        @test length(inner.undo_entries) == 1
        @test length(outer.undo_entries) == 1

        # The outer step's way back is the inner buffer's undo, so taking it back
        # leaves the inner buffer's own two lists right.
        evaluate_operation(editor, UndoOperation(outer))
        @test _texts(list) == ["a"]
        @test length(inner.undo_entries) == 0
        @test length(inner.redo_entries) == 1
        @test length(outer.redo_entries) == 1

        # And the way back from that is the inner buffer's redo.
        evaluate_operation(editor, RedoOperation(outer))
        @test _texts(list) == ["changed"]
        @test length(inner.undo_entries) == 1
        @test length(inner.redo_entries) == 0
    end

    @testset "an undo inside is an edit outside" begin
        list = _make_list(["a"])
        inner = UndoBuffer(list)
        outer = UndoBuffer(inner)
        projection = UndoBufferToAnyProjection()
        inner_iomap = print_document(projection, IdentityProjection(), inner, PrinterContext())
        outer_iomap = UndoBufferToAnyIoMap(projection, outer,
                                           Cell(@computation inner_iomap.output), inner_iomap)
        editor = _UndoEditor(outer)
        evaluate_operation(editor, read_intent(projection, nothing, Intent(_write_first("changed")), outer_iomap).operation)

        # Ctrl+Z reaches the inner buffer, and the outer records the undo.
        undo = read_intent(projection, nothing, Intent(KeyDown(:z, ctrl; time = 0.0)), outer_iomap).operation
        @test undo isa RecordUndoOperation
        @test undo.buffer === outer
        @test get_wrapped_operation(undo) isa UndoOperation
        @test get_wrapped_operation(undo).buffer === inner

        evaluate_operation(editor, undo)
        @test _texts(list) == ["a"]
        @test length(outer.undo_entries) == 2
    end

    @testset "a buffer never records its own undo" begin
        list = _make_list(["a"])
        buffer = UndoBuffer(list)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        editor = _UndoEditor(buffer)
        evaluate_operation(editor, read_intent(projection, nothing, Intent(_write_first("changed")), iomap).operation)
        evaluate_operation(editor, read_intent(projection, nothing, Intent(KeyDown(:z, ctrl; time = 0.0)), iomap).operation)
        @test length(buffer.undo_entries) == 0
    end

    @testset "has_unsaved_edits follows each change, and the same answer reaches no reader" begin
        list = _make_list(["a"])
        buffer = UndoBuffer(list)
        projection = UndoBufferToAnyProjection()
        iomap = print_document(projection, IdentityProjection(), buffer, PrinterContext())
        editor = _UndoEditor(buffer)
        make_write(text) = read_intent(projection, nothing, Intent(_write_first(text)), iomap).operation
        reader = Cell(Computation(() -> has_unsaved_edits(buffer)))
        @test reader[] == false
        evaluate_operation(editor, make_write("b"))
        @test reader[] == true
        # A new step of a history that has edits writes `true` again.
        evaluate_operation(editor, make_write("c"))
        @test is_cell_valid(reader)
        record_saved_state!(buffer)
        @test reader[] == false
        evaluate_operation(editor, make_write("d"))
        @test reader[] == true
        evaluate_operation(editor, UndoOperation(buffer))
        @test reader[] == false
        evaluate_operation(editor, RedoOperation(buffer))
        @test reader[] == true
        # A typed character that joins the run of the newest step.
        joined = RecordUndoOperation(buffer, get_wrapped_operation(make_write("de")), :continues)
        evaluate_operation(editor, joined)
        @test length(buffer.undo_entries) == 3
        @test is_cell_valid(reader) && reader[] == true
        clear_undo_history!(buffer)
        @test reader[] == false
    end

    # The outermost buffer records every step a buffer below it records, so asking
    # it for one step back takes back the last thing that happened anywhere.
    @testset "find_undo_buffer answers the outermost one" begin
        list = _make_list(["a"])
        inner = UndoBuffer(list)
        outer = UndoBuffer(inner)
        @test find_undo_buffer(outer) === outer
        @test find_undo_buffer(inner) === inner
        @test find_undo_buffer(list) === nothing
    end

    @testset "a model takes a change back through a tool" begin
        list = _make_list(["a"])
        buffer = UndoBuffer(list)
        editor = _UndoEditor(buffer)
        tools = ToolSet()
        register_undo_tools!(tools)
        arguments = Dict{String,Any}()

        @test occursin("nothing to take back", call_tool(tools, "undo"; args = arguments,
                                                         target = editor))
        evaluate_operation(editor, RecordUndoOperation(buffer,
            ReplaceReferencedValueOperation(nothing,
                Reference(FieldReferenceStep("content"), FieldReferenceStep("items"),
                          RangeReferenceStep(0, 1), FieldReferenceStep("value")),
                "changed")))
        @test _texts(list) == ["changed"]

        @test occursin("take back", call_tool(tools, "undo"; args = arguments, target = editor))
        @test _texts(list) == ["a"]
        @test occursin("put back", call_tool(tools, "redo"; args = arguments, target = editor))
        @test _texts(list) == ["changed"]

        # An editor that keeps no history says so rather than failing.
        @test occursin("keeps no history",
                       call_tool(tools, "undo"; args = arguments, target = _UndoEditor(list)))
    end

    @testset "make_undoable_operation records a change from outside the reader" begin
        list = _make_list(["a"])
        buffer = UndoBuffer(list)
        editor = _UndoEditor(buffer)
        operation = make_undoable_operation(buffer,
            ReplaceReferencedValueOperation(nothing,
                Reference(FieldReferenceStep("content"), FieldReferenceStep("items"),
                          RangeReferenceStep(0, 1), FieldReferenceStep("value")),
                "changed"))
        @test operation isa RecordUndoOperation
        evaluate_operation(editor, operation)
        @test _texts(list) == ["changed"]
        evaluate_operation(editor, UndoOperation(buffer))
        @test _texts(list) == ["a"]
        @test make_undoable_operation(buffer, nothing) === nothing
    end

end
end # test_undo_buffer
