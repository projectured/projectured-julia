# `ReferenceModule` — `ReferencePair`, the pairs of a map between the places of two
# documents, and the relations between the values of their two sides.
#
# Kernel tests use only toy documents, so the paths here are built from the step
# vocabulary directly.

using Test
using ProjecturedKernel.ReferenceModule

_pair_field(name) = FieldReferenceStep(name)
_pair_element(i) = ElementReferenceStep(i)
_pair_range(start, stop, direction = :forward) = RangeReferenceStep(start, stop, direction)

# The node type of each node of `reference`, the terminal last.
function _get_pair_types(reference)
    types = Any[]
    while reference isa ConcreteReference
        push!(types, reference.type)
        reference = reference.tail
    end
    push!(types, reference.type)
    types
end

# A toy node: a label, then the items, each an entry with a name. Its output is a list
# of children: the label leaf first, then one leaf for each item, each with a text.
function _make_toy_node_pairs()
    leaf = [ReferencePair(@reference_pattern(∅), @reference_pattern(∅)),
            ReferencePair(@reference_pattern(name), @reference_pattern(text); rest = :place)]
    [ReferencePair(@reference_pattern(∅), @reference_pattern(∅)),
     ReferencePair(@reference_pattern(label), @reference_pattern(children[1])),
     ReferencePair(@reference_pattern(label), @reference_pattern(children[1].text); rest = :any),
     ReferencePair(@reference_pattern(items[i]), @reference_pattern(children[i]); rest = :child,
                   relation = ShiftValueRelation([:i], 1, 1),
                   find_child = (count, values) -> 1 <= values[:i] <= count ? leaf : nothing),
     ReferencePair(@reference_pattern(items{s:e}), @reference_pattern(children{s:e});
                   relation = ShiftValueRelation([:s, :e], 1, 0))]
end

_map_toy_child_forward(child, rest) =
    find_output_reference(child, nothing, rest; map_child = _map_toy_child_forward)
_map_toy_child_backward(child, rest) =
    find_input_reference(child, nothing, rest; map_child = _map_toy_child_backward)

function test_reference_pair()
@testset "ReferencePair" begin

    @testset "a pattern of @reference_pattern builds and splits a path" begin
        name = "items"
        pattern = @reference_pattern field(^(name))[i]
        path = Reference(_pair_field("items"), _pair_element(2))
        @test build_reference_from_pattern(pattern, Dict(:i => 2)) == path
        @test split_reference_by_pattern(:at, pattern, path) == (Dict{Symbol,Any}(:i => 2), EmptyReference())
        @test isempty(@reference_pattern ∅)
        @test build_reference_from_pattern(@reference_pattern(items{s:e}), Dict(:s => 1, :e => 3)) ==
              Reference(_pair_field("items"), _pair_range(1, 3))
        @test build_reference_from_pattern(@reference_pattern(items{s:e}), Dict(:s => 1, :e => 3);
                                           direction = :backward) ==
              Reference(_pair_field("items"), _pair_range(1, 3, :backward))
        @test build_reference_from_pattern(@reference_pattern(items{k}), Dict(:k => 2)) ==
              Reference(_pair_field("items"), _pair_range(2, 2))
        @test build_reference_from_pattern(@reference_pattern(field(f)), Dict(:f => "beta")) ==
              Reference(_pair_field("beta"))
    end

    # Fact 2 of the redesign of the template engine: each relation is a bijection
    # between the values that it accepts.
    @testset "each relation is a bijection between the values that it accepts" begin
        same = SameValueRelation()
        values = Dict{Symbol,Any}(:i => 1)
        @test find_input_values(same, nothing, find_output_values(same, nothing, values)) == values

        shift = ShiftValueRelation([:i], 2, 1)
        for i in -1:6
            input = Dict{Symbol,Any}(:i => i, :x => "x")
            output = find_output_values(shift, nothing, input)
            @test (output === nothing) == (i < 1)
            output === nothing || @test find_input_values(shift, nothing, output) == input
        end
        for j in -1:8
            output = Dict{Symbol,Any}(:i => j)
            input = find_input_values(shift, nothing, output)
            @test (input === nothing) == (j < 3)
            input === nothing || @test find_output_values(shift, nothing, input) == output
        end

        keys = [:alpha, :beta, :gamma]
        table = TableValueRelation(:f, :k, identity)
        for (index, key) in enumerate(keys)
            input = Dict{Symbol,Any}(:f => String(key), :e => 4)
            output = find_output_values(table, keys, input)
            @test output == Dict{Symbol,Any}(:k => index, :e => 4)
            @test find_input_values(table, keys, output) == input
        end
        @test find_output_values(table, keys, Dict{Symbol,Any}(:f => "delta")) === nothing
        @test find_input_values(table, keys, Dict{Symbol,Any}(:k => 0)) === nothing
        @test find_input_values(table, keys, Dict{Symbol,Any}(:k => 4)) === nothing
    end

    @testset "the backward map of each place that the forward map reaches gives the place back" begin
        node = _make_toy_node_pairs()
        F, E, R = _pair_field, _pair_element, _pair_range
        inputs = Reference[EmptyReference(),
                           Reference(F("label")), Reference(F("label"), R(1, 3)),
                           Reference(F("label"), R(2, 2))]
        for i in 1:3
            push!(inputs, Reference(F("items"), E(i)), Reference(F("items"), E(i), F("name")),
                  Reference(F("items"), E(i), F("name"), R(0, 2)))
        end
        for s in 0:3, e in s:3
            push!(inputs, Reference(F("items"), R(s, e)))
            s < e && push!(inputs, Reference(F("items"), R(s, e, :backward)))
        end
        unmatched = String[]
        for input in inputs
            output = find_output_reference(node, 3, input; map_child = _map_toy_child_forward)
            back = output === nothing ? nothing :
                   find_input_reference(node, 3, output; map_child = _map_toy_child_backward)
            back == input || push!(unmatched, "$input -> $output -> $back")
        end
        @test isempty(unmatched)

        forward(input) = find_output_reference(node, 3, input; map_child = _map_toy_child_forward)
        backward(output) = find_input_reference(node, 3, output; map_child = _map_toy_child_backward)
        @test forward(Reference(F("label"))) == Reference(F("children"), E(1))
        @test forward(Reference(F("label"), R(1, 3))) == Reference(F("children"), E(1), F("text"), R(1, 3))
        @test forward(Reference(F("items"), E(2), F("name"), R(0, 2))) ==
              Reference(F("children"), E(3), F("text"), R(0, 2))
        @test forward(Reference(F("items"), R(1, 3))) == Reference(F("children"), R(2, 4))
        @test forward(Reference(F("items"), R(2, 2))) == Reference(F("children"), R(3, 3))
        @test forward(Reference(F("items"), R(1, 3, :backward))) == Reference(F("children"), R(2, 4, :backward))
        @test forward(Reference(F("items"), R(1, 2, :backward))) == Reference(F("children"), R(2, 3, :backward))
        @test forward(Reference(F("items"), R(1, 2, :backward), F("name"))) ==
              forward(Reference(F("items"), E(2), F("name")))
        @test forward(Reference(F("label"), R(1, 3, :backward))) ==
              Reference(F("children"), E(1), F("text"), R(1, 3, :backward))
        @test forward(Reference(F("items"), E(4))) === nothing
        @test forward(Reference(F("items"), E(2), F("other"))) === nothing
        @test forward(Reference(F("other"))) === nothing
        @test backward(Reference(F("children"), E(1), F("other"))) === nothing
        @test backward(Reference(F("children"), R(0, 2))) === nothing
    end

    # A rest that a pair copies keeps the node types below its first node, which a typing
    # from the root can not always read, such as the end of a range of the flat text of a
    # block. Its first node stands on a node of one document only, so it has no type.
    @testset "a rest that a pair copies keeps the node types below its first node" begin
        node = _make_toy_node_pairs()
        F, E, R = _pair_field, _pair_element, _pair_range
        typed_rest = ConcreteReference(String, R(1, 3), EmptyReference(String))
        output = find_output_reference(node, 3, concat_references(Reference(F("label")), typed_rest);
                                       map_child = _map_toy_child_forward)
        @test strip_reference_types(output) == Reference(F("children"), E(1), F("text"), R(1, 3))
        @test _get_pair_types(output) == [nothing, nothing, nothing, nothing, String]
        input = find_input_reference(node, 3, concat_references(Reference(F("children"), E(1), F("text")), typed_rest);
                                     map_child = _map_toy_child_backward)
        @test strip_reference_types(input) == Reference(F("label"), R(1, 3))
        @test _get_pair_types(input) == [nothing, nothing, String]
        @test _get_pair_types(find_output_reference(node, 3, EmptyReference(Int);
                                                    map_child = _map_toy_child_forward)) == [nothing]
    end

    @testset "a table relation names a section by the index of its field" begin
        sections = [ReferencePair(@reference_pattern(field(f)), @reference_pattern(children[k]);
                                  relation = TableValueRelation(:f, :k, identity)),
                    ReferencePair(@reference_pattern(field(f)[e]), @reference_pattern(children[k].children[e]);
                                  relation = TableValueRelation(:f, :k, identity))]
        keys = [:alpha, :gamma]
        no_child(child, rest) = error("a pair of sections has no child")
        F, E = _pair_field, _pair_element
        for (input, output) in ((Reference(F("alpha")), Reference(F("children"), E(1))),
                                (Reference(F("gamma"), E(2)),
                                 Reference(F("children"), E(2), F("children"), E(2))))
            @test find_output_reference(sections, keys, input; map_child = no_child) == output
            @test find_input_reference(sections, keys, output; map_child = no_child) == input
        end
        @test find_output_reference(sections, keys, Reference(F("beta")); map_child = no_child) === nothing
        @test find_input_reference(sections, keys, Reference(F("children"), E(3)); map_child = no_child) === nothing
    end

    # Fact 3 of the redesign of the template engine: the backward map comes back to the
    # pair that built the output.
    @testset "the check of a list finds a pair that shadows a later one" begin
        @test find_shadowed_pair(_make_toy_node_pairs(), 3) === nothing
        keys = [:alpha, :gamma]
        sections = [ReferencePair(@reference_pattern(field(f)), @reference_pattern(children[k]);
                                  relation = TableValueRelation(:f, :k, identity)),
                    ReferencePair(@reference_pattern(field(f)[e]), @reference_pattern(children[k].children[e]);
                                  relation = TableValueRelation(:f, :k, identity))]
        @test find_shadowed_pair(sections, keys; names = String.(keys)) === nothing
        leaf = [ReferencePair(@reference_pattern(∅), @reference_pattern(∅))]
        unshifted = [ReferencePair(@reference_pattern(items[i]), @reference_pattern(children[i]); rest = :child,
                                   find_child = (state, values) -> leaf),
                     ReferencePair(@reference_pattern(label), @reference_pattern(children[1]))]
        shadowed = find_shadowed_pair(unshifted, nothing)
        @test shadowed !== nothing
        @test (shadowed.earlier, shadowed.later) == (1, 2)
        @test shadowed.input == Reference(_pair_field("label"))
        @test shadowed.output == Reference(_pair_field("children"), _pair_element(1))
    end

    @testset "a pair refuses a side that it can not build" begin
        @test_throws ArgumentError ReferencePair(@reference_pattern(items[_]), @reference_pattern(children[i]))
        @test_throws ArgumentError ReferencePair(@reference_pattern(items[i]), @reference_pattern(children[j]))
        @test_throws ArgumentError ReferencePair(@reference_pattern(items[i]), @reference_pattern(children[i]);
                                                 rest = :child)
        @test_throws ArgumentError ReferencePair(@reference_pattern(∅), @reference_pattern(∅); rest = :other)
        @test_throws ArgumentError ReferencePair(@reference_pattern(field(f)), @reference_pattern(children[k]);
                                                 relation = TableValueRelation(:g, :k, identity))
        @test_throws ArgumentError ReferencePair(@reference_pattern(items[i]), @reference_pattern(children[i]);
                                                 relation = ShiftValueRelation([:j], 1, 1))
    end

end
end # test_reference_pair
