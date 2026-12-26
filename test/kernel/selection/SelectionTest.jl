# `SelectionModule` — the writers of the selection, over test-local documents.
#
# Covers:
# - `set_selection!` and `clear_selection!` write and clear the path in each
#   document along it, and `set_selection!` answers the document it wrote,
# - a path that does not match throws `SelectionMismatchException` and writes no cell,
# - a part of a number and of a `Bool` is a selection, as a part of a text is,
# - `replace_selection!` clears the branch that the new path leaves,
# - a caret move in one leaf writes no `selection` cell of an ancestor,
# - a keeper keeps the branch that the focus leaves as dormant, and a later write
#   makes it live again,
# - a write of the stored path gives its part to a document that a write of a value
#   put on the path, and writes no cell when each document holds its part,
# - `map_selection_forward` carries the live or dormant state to the image, also
#   from a document of the native layout, whose selection is a plain value,
# - `@selected` builds a path typed against the document that it builds.

using Test
using ProjecturedKernel.CellModule: Cell, @computation, is_cell_valid
using ProjecturedKernel.DocumentModule: @document, SelectionDocument
using ProjecturedKernel.OperationModule: splice_value!
using ProjecturedKernel.ReferenceModule: Reference, EmptyReference, FieldReferenceStep,
                                         MFieldReferenceStep, ElementReferenceStep,
                                         PositionReferenceStep, RangeReferenceStep,
                                         strip_reference_types, is_fully_typed_reference
using ProjecturedKernel.SelectionModule

@document struct SelectionLeaf
    text::String = ""
end

@document struct SelectionPair
    left::Any = nothing
    right::Any = nothing
end

# Holds a value that an edit shows as text: a number, a `Bool` or a text.
@document struct SelectionValue
    value::Any = nothing
end

# A document of the native layout, which holds its selection as a plain value.
@document [M, C] struct SelectionNative
    text::String
end

# Holds its documents in a plain vector, so an index can go past the end.
@document struct SelectionList
    items::Vector{Any} = Any[]
end

# Keeps the selection of its page when the focus goes elsewhere.
@document struct SelectionKeeper
    page::Any = nothing
end
SelectionModule.has_dormant_selection(::SelectionKeeper) = true

function test_selection()
@testset "Selection" begin

    @testset "set_selection! selects a path and answers the document" begin
        leaf = SelectionLeaf(text = "a")
        path = Reference(FieldReferenceStep("text"))
        @test set_selection!(leaf, path) === leaf
        # The writer adds the node types to the path, so the test compares the
        # path without them.
        @test strip_reference_types(get_selection(leaf)) == path
    end

    @testset "clear_selection! clears the selection of a document" begin
        leaf = set_selection!(SelectionLeaf(text = "a"),
                              Reference(FieldReferenceStep("text")))
        clear_selection!(leaf)
        @test get_selection(leaf) === nothing
    end

    @testset "clear_selection! clears each document on the path that it holds" begin
        root = SelectionPair(left = SelectionLeaf(text = "a"))
        deep = Reference(FieldReferenceStep("left"), FieldReferenceStep("text"))
        set_selection!(root, deep)
        @test strip_reference_types(get_selection(root)) == deep
        clear_selection!(root)
        @test get_selection(root) === nothing
        @test get_selection(root.left) === nothing
    end

    @testset "a path of M steps descends as a path of C steps" begin
        root = SelectionPair(left = SelectionLeaf(text = "a"))
        set_selection!(root, Reference(MFieldReferenceStep("left"),
                                       MFieldReferenceStep("text")))
        @test strip_reference_types(get_selection(root.left)) ==
              Reference(FieldReferenceStep("text"))
        clear_selection!(root)
        @test get_selection(root.left) === nothing
    end

    @testset "a path through the native form of a document writes its plain selection" begin
        native = SelectionNative("abc")
        root = SelectionPair(left = native)
        set_selection!(root, Reference(FieldReferenceStep("left"), FieldReferenceStep("text")))
        @test strip_reference_types(get_selection(root)) ==
              Reference(FieldReferenceStep("left"), FieldReferenceStep("text"))
        @test strip_reference_types(native.selection) == Reference(FieldReferenceStep("text"))
        clear_selection!(root)
        @test native.selection === nothing
    end

    @testset "a path that does not match throws and writes no cell" begin
        root = SelectionPair(left = SelectionLeaf(text = "a"),
                             right = SelectionLeaf(text = "b"))
        set_selection!(root, Reference(FieldReferenceStep("left"),
                                       FieldReferenceStep("text")))
        before = getfield(root, :selection)[]
        before_left = getfield(root.left, :selection)[]

        missing_field = Reference(FieldReferenceStep("right"), FieldReferenceStep("none"))
        @test_throws SelectionMismatchException set_selection!(root, missing_field)
        @test_throws SelectionMismatchException replace_selection!(root, missing_field)
        @test getfield(root, :selection)[] === before
        @test getfield(root.left, :selection)[] === before_left
        @test getfield(root.right, :selection)[] === nothing

        list = SelectionList(items = Any[SelectionLeaf(text = "only")])
        past_end = Reference(FieldReferenceStep("items"), ElementReferenceStep(3))
        exception = try
            replace_selection!(list, past_end)
            nothing
        catch e
            e
        end
        @test exception isa SelectionMismatchException
        @test exception.document === list
        @test occursin("does not match", sprint(showerror, exception))
        @test get_selection(list) === nothing
    end

    @testset "a part of a number, of a Bool and of a text is a selection, and an edit replaces it" begin
        for (value, text, edited) in ((120, "7", 170), (12.5, "7", 17.5), (true, "x", nothing), ("abc", "x", "axc"))
            root = SelectionPair(left = SelectionValue(value = value))
            get_path(first, last) = Reference(FieldReferenceStep("left"), FieldReferenceStep("value"),
                                              RangeReferenceStep(first, last))
            count = length(string(value))
            for (first, last) in ((0, 1), (1, 2), (1, count), (count - 1, count), (0, count))
                for write_selection! in (set_selection!, replace_selection!)
                    write_selection!(root, get_path(first, last))
                    @test strip_reference_types(get_selection(root)) == get_path(first, last)
                    @test strip_reference_types(get_selection(root.left)) ==
                          Reference(FieldReferenceStep("value"), RangeReferenceStep(first, last))
                end
            end
            # A part after the end of the text is no place, and the selection stays.
            @test_throws SelectionMismatchException set_selection!(root, get_path(count, count + 1))
            @test strip_reference_types(get_selection(root)) == get_path(0, count)
            splice_value!(root.left, :value, value, 1, 2, text)
            @test root.left.value === edited
        end
    end

    @testset "replace_selection! clears the branch that the new path leaves" begin
        root = SelectionPair(left = SelectionLeaf(text = "a"),
                             right = SelectionLeaf(text = "b"))
        replace_selection!(root, Reference(FieldReferenceStep("left"),
                                           FieldReferenceStep("text")))
        @test strip_reference_types(get_selection(root.left)) ==
              Reference(FieldReferenceStep("text"))

        replace_selection!(root, Reference(FieldReferenceStep("right"),
                                           FieldReferenceStep("text")))
        @test get_selection(root.left) === nothing
        @test strip_reference_types(get_selection(root.right)) ==
              Reference(FieldReferenceStep("text"))
        @test strip_reference_types(get_selection(root)) ==
              Reference(FieldReferenceStep("right"), FieldReferenceStep("text"))

        replace_selection!(root, nothing)
        @test get_selection(root) === nothing
        @test get_selection(root.right) === nothing
    end

    @testset "a caret move in one leaf writes no selection cell of an ancestor" begin
        root = SelectionPair(left = SelectionLeaf(text = "abc"), right = nothing)
        replace_selection!(root, Reference(FieldReferenceStep("left"),
                                           FieldReferenceStep("text"),
                                           PositionReferenceStep(1)))
        root_reader = Cell(@computation getfield(root, :selection)[])
        leaf_reader = Cell(@computation getfield(root.left, :selection)[])
        root_reader[]
        leaf_reader[]

        replace_selection!(root, Reference(FieldReferenceStep("left"),
                                           FieldReferenceStep("text"),
                                           PositionReferenceStep(2)))
        @test is_cell_valid(root_reader)
        @test !is_cell_valid(leaf_reader)
        @test strip_reference_types(get_selection(root.left)) ==
              Reference(FieldReferenceStep("text"), PositionReferenceStep(2))
        @test strip_reference_types(get_selection(root)) ==
              Reference(FieldReferenceStep("left"), FieldReferenceStep("text"),
                        PositionReferenceStep(2))
    end

    @testset "a keeper keeps the branch dormant, and a later write makes it live" begin
        keeper = SelectionKeeper(page = SelectionLeaf(text = "a"))
        root = SelectionPair(left = keeper, right = SelectionLeaf(text = "b"))
        page_path = Reference(FieldReferenceStep("page"), FieldReferenceStep("text"))
        replace_selection!(root, Reference(FieldReferenceStep("left"),
                                           FieldReferenceStep("page"),
                                           FieldReferenceStep("text")))

        replace_selection!(root, Reference(FieldReferenceStep("right"),
                                           FieldReferenceStep("text")))
        @test get_selection(keeper) === nothing
        @test !is_live_selection(keeper)
        @test !is_live_selection(keeper.page)
        @test strip_reference_types(get_stored_selection(keeper)) == page_path
        @test getfield(keeper, :selection)[] isa SelectionDocument
        @test is_live_selection(root)

        # A write that ends on the keeper takes the dormant path back.
        replace_selection!(root, Reference(FieldReferenceStep("left")))
        @test is_live_selection(keeper)
        @test is_live_selection(keeper.page)
        @test strip_reference_types(get_selection(keeper)) == page_path
        @test strip_reference_types(get_selection(root)) ==
              Reference(FieldReferenceStep("left"), FieldReferenceStep("page"),
                        FieldReferenceStep("text"))
        @test get_selection(root.right) === nothing
    end

    @testset "the stored path gives its part to a document that a write put on it" begin
        root = SelectionPair(left = SelectionLeaf(text = "a"), right = SelectionLeaf(text = "b"))
        left = Reference(FieldReferenceStep("left"))
        replace_selection!(root, left)

        # While each document holds its part, a write of the stored path writes no cell.
        watch = Cell(@computation getfield(root.left, :selection)[])
        watch[]
        replace_selection!(root, left)
        @test is_cell_valid(watch)

        # Another document of the same type goes into the place, as a paste puts it.
        pasted = SelectionLeaf(text = "c")
        root.left = pasted
        @test get_stored_selection(pasted) === nothing
        replace_selection!(root, left)
        @test get_selection(pasted) isa EmptyReference
        @test is_live_selection(pasted)

        # A document that holds a dormant selection of its own becomes live.
        shown_before = SelectionLeaf(text = "d")
        getfield(shown_before, :selection)[] =
            SelectionDocument(; primary = EmptyReference(), live = false)
        root.left = shown_before
        replace_selection!(root, left)
        @test is_live_selection(shown_before)
        @test get_selection(shown_before) isa EmptyReference
    end

    @testset "map_selection_forward carries the live or dormant state" begin
        live = SelectionLeaf(text = "a")
        set_selection!(live, Reference(FieldReferenceStep("text")))
        @test map_selection_forward(live, path -> :image) === :image

        dormant = SelectionLeaf(text = "a")
        getfield(dormant, :selection)[] =
            SelectionDocument(; primary = Reference(FieldReferenceStep("text")),
                              live = false)
        image = map_selection_forward(dormant, path -> :image)
        @test image isa SelectionDocument
        @test !image.live
        @test image.primary === :image
        @test map_selection_forward(dormant, path -> nothing) === nothing

        # With no selection the map runs only when the caller asks for it.
        none = SelectionLeaf(text = "a")
        calls = Ref(0)
        @test map_selection_forward(none, path -> (calls[] += 1; :image)) === nothing
        @test calls[] == 0
        @test map_selection_forward(none, path -> (path, :image);
                                    map_missing = true) == (nothing, :image)

        # A document of the native layout holds a plain value, live.
        native = SelectionNative("a")
        @test map_selection_forward(native, path -> :image) === nothing
        native.selection = Reference(FieldReferenceStep("text"))
        @test map_selection_forward(native, path -> :image) === :image
    end

    @testset "@selected builds a path typed against the new document" begin
        caret = @selected SelectionLeaf(text = "abc") text{1}
        @test caret isa SelectionLeaf
        path = get_selection(caret)
        @test is_fully_typed_reference(path)
        @test path.type === SelectionLeaf
        @test strip_reference_types(path) ==
              Reference(FieldReferenceStep("text"), PositionReferenceStep(1))

        whole = @selected SelectionLeaf(text = "abc")
        @test get_selection(whole) == EmptyReference(SelectionLeaf)
        @test_throws LoadError @eval @selected SelectionLeaf() text other
    end

end
end # test_selection
