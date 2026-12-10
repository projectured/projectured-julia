# The elements of a record: documents of any domain in a list field named
# `elements`, which the kit adds, moves and removes, and draws in a light inset.

using ProjecturedKernel.DocumentModule: @document

using ProjecturedKernel.OperationModule: CompoundOperation, SelectDocumentOperation,
    evaluate_invertible_operation!
using ProjecturedPlatform.DomainModule: DocumentInsertion, is_element_type
using ProjecturedPlatform.OutlineModule: get_outline_element_steps,
    make_add_element_operation, make_element_cancel_operation, make_element_choice_list,
    make_element_menu, make_move_element_operation, make_new_element_operation,
    make_outline_element, make_outline_values_field, make_remove_element_operation
using ProjecturedPlatform.WidgetModule: OpenPageOperation, WidgetChoiceList, WidgetMenuItem

"""
A record of the tests that holds elements.
"""
@document struct OutlineElementsHolder
    name::String = ""
    elements::CellVector = CellVector()
end

function test_elements()
@testset "elements" begin
    texts(holder) = [element.value for element in holder.elements]
    make_holder() = OutlineElementsHolder(name = "X1",
                                          elements = Any[PrimitiveString("a"), PrimitiveString("b"), PrimitiveString("c")])

    @testset "add, move and remove an element, and undo each" begin
        holder = make_holder()
        added = PrimitiveString("d")
        for (operation, expected) in ((make_add_element_operation(holder, added), ["a", "b", "c", "d"]),
                                      (make_add_element_operation(holder, PrimitiveString("z"); index = 1), ["z", "a", "b", "c"]),
                                      (make_move_element_operation(holder, 1, 2), ["b", "a", "c"]),
                                      (make_move_element_operation(holder, 3, 2), ["a", "c", "b"]),
                                      (make_remove_element_operation(holder, 2), ["a", "c"]))
            # A move is two edits, so its way back is taken as each one runs.
            inverse = evaluate_invertible_operation!((; document = holder), operation)
            @test texts(holder) == expected
            evaluate_operation(nothing, inverse)
            @test texts(holder) == ["a", "b", "c"]
        end
        # An added document is the document itself, so a note stands at two places.
        evaluate_operation(nothing, make_add_element_operation(holder, added))
        @test holder.elements[4] === added
    end

    @testset "the menu of an element opens it in a tab, moves it where it can move, and removes it" begin
        holder = make_holder()
        labels(menu) = [(string(item.action.label), item.enabled) for item in menu.elements if item isa WidgetMenuItem]
        @test labels(make_element_menu(holder, 1; open = nothing)) ==
              [("Move up", false), ("Move down", true), ("Remove", true)]
        @test labels(make_element_menu(holder, 3; open = nothing)) ==
              [("Move up", true), ("Move down", false), ("Remove", true)]
        menu = make_element_menu(holder, 2)
        @test labels(menu)[1] == ("Open in a tab", true)
        opened = menu.elements[1].operation
        @test opened isa OpenPageOperation && opened.document === holder.elements[2] && opened.place === :new_tab
    end

    @testset "the kinds list adds a new element of a kind that stands as an element" begin
        holder = make_holder()
        list = make_element_choice_list(holder)
        @test list isa WidgetChoiceList
        @test all(choice -> is_element_type(choice.value), list.find(""))
    end

    @testset "a new element is a type-in with the caret, and its cancel removes it" begin
        holder = make_holder()
        added = make_new_element_operation(holder)
        evaluate_operation(nothing, added.operations[1])
        insertion = holder.elements[4]
        @test insertion isa DocumentInsertion
        @test added.operations[2] isa SelectDocumentOperation && added.operations[2].document === insertion
        # Escape writes the empty document of the type-in over it.
        cancel = CompoundOperation(Any[
            ReplaceReferencedValueOperation(nothing, Reference(FieldReferenceStep("elements"), RangeReferenceStep(3, 4)),
                                            DocumentNothing()),
            ReplaceSelectionOperation(Reference(FieldReferenceStep("elements"), RangeReferenceStep(3, 4)))])
        removal = make_element_cancel_operation(holder, cancel)
        @test removal !== cancel
        evaluate_operation(nothing, removal.operations[1])
        @test texts(holder) == ["a", "b", "c"]
        # A write of anything else over an element stays as it is.
        other = CompoundOperation(Any[ReplaceReferencedValueOperation(nothing,
            Reference(FieldReferenceStep("elements"), RangeReferenceStep(0, 1)), PrimitiveString("z"))])
        @test make_element_cancel_operation(holder, other) === other
    end

    @testset "an element draws in a light inset, and the element is at the steps of the kit" begin
        outline = make_outline_values_field(nothing, nothing)
        element = PrimitiveString("a")
        block = make_outline_element(outline; content = element)
        reached = evaluate_reference(block, extend_reference(EmptyReference(), get_outline_element_steps()...))
        @test reached === element
    end
end
end
