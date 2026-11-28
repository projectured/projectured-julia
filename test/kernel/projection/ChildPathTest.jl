# A document that a printer puts into another one takes the part of the paths of
# its parent below the steps of its place (`set_child_path_computations!`), so a
# printer wires each widget where it makes it, and no walk of the output is needed.

using Test
using ProjecturedKernel.CellModule
using ProjecturedKernel.ProjectionModule
using ProjecturedKernel.DocumentModule
using ProjecturedKernel.ReferenceModule

@document struct ChildPathProbeLeaf
    name::String = ""
end

@document struct ChildPathProbeHolder
    content::Any = nothing
end

_child_path_of(steps...) = extend_reference(EmptyReference(), steps...)

function test_child_path_computations()
@testset "a child takes the part of the paths of its parent below its steps" begin

@testset "the part below the steps, with what it holds" begin
    leaf = ChildPathProbeLeaf(name = "a")
    holder = ChildPathProbeHolder(content = leaf)
    @test set_child_path_computations!(leaf, holder, FieldReferenceStep("content")) === leaf
    path = _child_path_of(FieldReferenceStep("content"), FieldReferenceStep("name"))
    getfield(holder, :selection)[] = path
    @test getfield(leaf, :selection)[] === path.tail
    getfield(holder, :selection)[] = _child_path_of(FieldReferenceStep("other"))
    @test getfield(leaf, :selection)[] === nothing
    getfield(holder, :selection)[] = nothing
    @test getfield(leaf, :selection)[] === nothing
end

@testset "a place of two steps, whose range is named by its start and its stop" begin
    leaf = ChildPathProbeLeaf(name = "b")
    holder = ChildPathProbeHolder(content = leaf)
    set_child_path_computations!(leaf, holder, FieldReferenceStep("content"), RangeReferenceStep(1, 2))
    below = _child_path_of(FieldReferenceStep("name"))
    getfield(holder, :selection)[] =
        _child_path_of(FieldReferenceStep("content"), RangeReferenceStep(1, 2, :backward),
                       FieldReferenceStep("name"))
    @test getfield(leaf, :selection)[] == below
    getfield(holder, :selection)[] =
        _child_path_of(FieldReferenceStep("content"), RangeReferenceStep(2, 3), FieldReferenceStep("name"))
    @test getfield(leaf, :selection)[] === nothing
end

@testset "each child of a list takes its index" begin
    first_leaf, second_leaf = ChildPathProbeLeaf(name = "d"), ChildPathProbeLeaf(name = "e")
    holder = ChildPathProbeHolder()
    leaves = [first_leaf, second_leaf]
    @test set_children_path_computations!(leaves, holder, FieldReferenceStep("content")) === leaves
    getfield(holder, :selection)[] =
        _child_path_of(FieldReferenceStep("content"), ElementReferenceStep(2), FieldReferenceStep("name"))
    @test getfield(first_leaf, :selection)[] === nothing
    @test getfield(second_leaf, :selection)[] == _child_path_of(FieldReferenceStep("name"))
end

@testset "the wiring reads no cell" begin
    leaf = ChildPathProbeLeaf(name = "c")
    holder = ChildPathProbeHolder(content = leaf)
    wiring = Cell(@computation (set_child_path_computations!(leaf, holder, FieldReferenceStep("content")); 0))
    wiring[]
    @test isempty(something(wiring.dependencies, Any[]))
end

end
end
