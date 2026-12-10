# A part that a projection printed, such as the bracket of an array, is named by
# the projection that printed it: its introduced step holds the path of the part
# in that projection's output, and the path maps forward to the same place again.

using ProjecturedKernel.ProjectionModule: ProjectionReferenceStep
using ProjecturedPlatform.FocusModule: find_whole_part
using ProjecturedPlatform.PrimitiveModule: PrimitiveBool, PrimitiveNumber
using ProjecturedPlatform.SyntaxModule: CollectionCellVectorToSyntax,
    PrimitiveBoolToSyntaxLeaf, PrimitiveNumberToSyntaxLeaf, PrimitiveStringToSyntaxLeaf,
    SyntaxToText

# The steps of `path`, the steps inside an introduced step included.
_ip_steps(path::ConcreteReference) = vcat(Any[path.head], _ip_steps(path.head), _ip_steps(path.tail))
_ip_steps(step::ProjectionReferenceStep) = _ip_steps(step.output_path)
_ip_steps(::Any) = Any[]

# Is `step` an introduced step of the collection that holds a bare offset?
_ip_is_flat(step) = step isa ProjectionReferenceStep &&
    step.projection isa CollectionCellVectorToSyntax &&
    step.output_path isa ConcreteReference && step.output_path.head isa RangeReferenceStep

function test_introduced_part_round_trip()
@testset "a printed part maps back to the projection that printed it" begin
    document = CellVector([PrimitiveNumber(1),
                           CellVector([PrimitiveNumber(2), PrimitiveNumber(3)])])
    to_syntax = RecursiveProjection(TypeDispatchingProjection(
        CellVector      => CollectionCellVectorToSyntax(),
        PrimitiveNumber => PrimitiveNumberToSyntaxLeaf()))
    chain = ChainingProjection(to_syntax, RecursiveProjection(SyntaxToText()))
    iomap = print_document(chain, document)
    caret(k) = ConcreteReference(RangeReferenceStep(k, k), EmptyReference())
    paths = Any[]
    for k in 0:200
        path = map_reference_backward(chain, iomap, caret(k))
        path === nothing || push!(paths, _strip_every_type(path))
    end
    @test length(paths) > 10

    @testset "each caret goes forward and back to the same path" begin
        for path in paths
            forward = map_reference_forward(chain, iomap, path)
            @test forward !== nothing
            forward === nothing && continue
            @test _strip_every_type(map_reference_backward(chain, iomap, forward)) == path
        end
    end

    @testset "the inner array names its own bracket" begin
        inner = [path for path in paths
                 if path.head == ElementReferenceStep(2) && path.tail isa ConcreteReference &&
                    path.tail.head isa ProjectionReferenceStep]
        @test !isempty(inner)
        @test all(path.tail.head.projection isa CollectionCellVectorToSyntax for path in inner)
        @test any(path.tail.head.output_path isa ConcreteReference &&
                  path.tail.head.output_path.head == FieldReferenceStep("open") for path in inner)
    end

    @testset "no introduced step of the collection holds an offset of the text" begin
        @test !any(_ip_is_flat(step) for path in paths for step in _ip_steps(path))
    end
end

@testset "the value of a primitive is no part that its leaf printed: it maps to the text of the leaf as a whole" begin
    field = ConcreteReference(FieldReferenceStep("value"), EmptyReference())
    for (projection, primitive) in ((PrimitiveNumberToSyntaxLeaf(), PrimitiveNumber(42)),
                                    (PrimitiveStringToSyntaxLeaf(), PrimitiveString("ab")),
                                    (PrimitiveBoolToSyntaxLeaf(), PrimitiveBool(true)))
        iomap = print_document(projection, nothing, primitive, PrinterContext())
        @test strip_reference_types(map_reference_forward(projection, iomap, annotate_reference_types(primitive, field))) ==
              field
        @test strip_reference_types(map_reference_backward(projection, iomap,
                                                           annotate_reference_types(iomap.output, field))) == field
    end
end

@testset "an element of an array maps to its element of the syntax node, and the maps agree" begin
    document = CellVector([PrimitiveNumber(1),
                           CellVector([PrimitiveNumber(2), PrimitiveNumber(3)])])
    to_syntax = RecursiveProjection(TypeDispatchingProjection(
        CellVector      => CollectionCellVectorToSyntax(),
        PrimitiveNumber => PrimitiveNumberToSyntaxLeaf()))
    iomap = print_document(to_syntax, document)
    forward(path) = strip_reference_types(
        map_reference_forward(to_syntax, iomap, annotate_reference_types(document, path)))
    child(k, rest = EmptyReference()) =
        ConcreteReference(FieldReferenceStep("children"), ConcreteReference(ElementReferenceStep(k), rest))
    @test forward(Reference(ElementReferenceStep(1))) == child(1)
    @test forward(Reference(ElementReferenceStep(2), ElementReferenceStep(2))) == child(2, child(2))
    test_reference_round_trip("an array of numbers", document, to_syntax)
end
end # test_introduced_part_round_trip

# Every kind of path maps back as the selection does: a mouse target at a text
# caret arrives at the collection as the whole part that holds the caret of the
# selection, the part that an Alt+double click selects, and it stays a mouse
# target.
function test_every_kind_of_path()
@testset "every kind of path maps back as the selection does" begin
    document = CellVector([PrimitiveNumber(1),
                           CellVector([PrimitiveNumber(2), PrimitiveNumber(3)])])
    to_syntax = RecursiveProjection(TypeDispatchingProjection(
        CellVector      => CollectionCellVectorToSyntax(),
        PrimitiveNumber => PrimitiveNumberToSyntaxLeaf()))
    chain = ChainingProjection(to_syntax, RecursiveProjection(SyntaxToText()))
    iomap = print_document(chain, document)
    caret(k) = ConcreteReference(RangeReferenceStep(k, k), EmptyReference())
    select(k) = read_intent(chain, nothing, Intent(ReplaceSelectionOperation(caret(k))), iomap).operation
    point(k) = read_intent(chain, nothing, Intent(ReplaceMouseTargetOperation(caret(k))), iomap).operation

    compared = 0
    for k in 0:200
        selection = select(k)
        selection isa ReplaceSelectionOperation || continue
        target = point(k)
        @test target isa ReplaceMouseTargetOperation
        target isa ReplaceMouseTargetOperation || continue
        @test _strip_every_type(get_operation_path(target)) ==
              _strip_every_type(find_whole_part(document, get_operation_path(selection)))
        compared += 1
    end
    @test compared > 10

    @testset "the pointer on the inner bracket" begin
        is_inner_bracket(path) = begin
            path = _strip_every_type(path)
            path isa ConcreteReference && path.head == ElementReferenceStep(2) &&
                path.tail isa ConcreteReference && path.tail.head isa ProjectionReferenceStep &&
                get_reference_head(path.tail.head.output_path) == FieldReferenceStep("open")
        end
        k = findfirst(k -> (op = select(k); op isa ReplaceSelectionOperation && is_inner_bracket(op.path)), 0:200)
        @test k !== nothing
        k === nothing && return
        evaluate_operation((document = document,), point(k - 1))
        inner = document[2]
        @test _strip_every_type(document.mouse_target).head == ElementReferenceStep(2)
        @test inner.mouse_target isa ConcreteReference
        @test inner.mouse_target.head isa ProjectionReferenceStep
        @test inner.mouse_target.head.projection isa CollectionCellVectorToSyntax
        @test document[1].mouse_target === nothing
        @test inner[1].mouse_target === nothing
    end
end
end # test_every_kind_of_path

# Every kind of path of an output document is the forward image of the same kind of
# path of its input: the syntax node of each array holds the part under the pointer
# in its own terms.
function test_output_paths()
@testset "an output document holds the forward image of each kind of path" begin
    document = CellVector([PrimitiveNumber(1),
                           CellVector([PrimitiveNumber(2), PrimitiveNumber(3)])])
    to_syntax = RecursiveProjection(TypeDispatchingProjection(
        CellVector      => CollectionCellVectorToSyntax(),
        PrimitiveNumber => PrimitiveNumberToSyntaxLeaf()))
    chain = ChainingProjection(to_syntax, RecursiveProjection(SyntaxToText()))
    iomap = print_document(chain, document)
    caret(k) = ConcreteReference(RangeReferenceStep(k, k), EmptyReference())
    select(k) = read_intent(chain, nothing, Intent(ReplaceSelectionOperation(caret(k))), iomap).operation
    is_inner_bracket(path) = begin
        path = _strip_every_type(path)
        path isa ConcreteReference && path.head == ElementReferenceStep(2) &&
            path.tail isa ConcreteReference && path.tail.head isa ProjectionReferenceStep
    end
    k = findfirst(k -> (op = select(k); op isa ReplaceSelectionOperation && is_inner_bracket(op.path)), 0:200)
    @test k !== nothing
    k === nothing && return
    evaluate_operation((document = document,),
                       read_intent(chain, nothing, Intent(ReplaceMouseTargetOperation(caret(k - 1))), iomap).operation)

    syntax = print_document(to_syntax, document).output
    outer = strip_reference_types(getfield(syntax, :mouse_target)[])
    inner = strip_reference_types(getfield(syntax.children[2], :mouse_target)[])
    @test get_reference_head(inner) == FieldReferenceStep("open")
    @test outer isa ConcreteReference && get_reference_head(outer) == FieldReferenceStep("children")
    @test getfield(syntax.children[1], :mouse_target)[] === nothing

    # A move to the number `3` moves the image too.
    evaluate_operation((document = document,), ReplaceMouseTargetOperation(
        ConcreteReference(ElementReferenceStep(2), ConcreteReference(ElementReferenceStep(2),
            ConcreteReference(FieldReferenceStep("value"), ConcreteReference(RangeReferenceStep(0, 0), EmptyReference()))))))
    @test getfield(syntax.children[2], :mouse_target)[] !== nothing
    @test get_reference_head(strip_reference_types(getfield(syntax.children[2], :mouse_target)[])) ==
          FieldReferenceStep("children")
    @test getfield(syntax.children[2].children[2], :mouse_target)[] !== nothing
end
end # test_output_paths
