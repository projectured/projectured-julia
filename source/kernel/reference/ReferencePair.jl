# Fragment of `ReferenceModule`: the **pairs** of a map between the places of two
# documents. A pair ties a place of an input to the place of an output that shows it: two
# patterns of the `@reference_rules` grammar, a relation between the values that they
# bind, and a kind of rest. One list of pairs gives the map in each direction, so the two
# maps are mirrors by their form:
#
# - a path built from a pattern splits back into its values and its rest
#   (`build_reference_from_pattern`, `split_reference_by_pattern`);
# - each relation is a bijection between the values that it accepts;
# - the backward map takes the first pair whose output side and kind of rest match, so it
#   comes back to the pair that built the output when no earlier pair matches that output;
# - a rest of a child goes through the map of the child, which keeps the same law.

# ------------------------------------------------------------
# The relations
# ------------------------------------------------------------

"""
    ValueRelation

How the values that the input side of a [`ReferencePair`](@ref) binds give the values
that its output side binds, and back: [`find_output_values`](@ref) and
[`find_input_values`](@ref). A relation is a bijection between the values that the two
functions accept.
"""
abstract type ValueRelation end

"""
    SameValueRelation()

The two sides bind the same names to the same values.
"""
struct SameValueRelation <: ValueRelation end

"""
    ShiftValueRelation(names, count, minimum)

The output side binds each of `names` to the value of the input side plus `count`, and
each other name to the same value: the children of a node that come after a prefix of
`count` children. A value of `names` on the input side is at least `minimum`.
"""
struct ShiftValueRelation <: ValueRelation
    names::Vector{Symbol}
    count::Int
    minimum::Int
end

"""
    TableValueRelation(input_name, output_name, get_keys)

The input side binds `input_name` to a field name, and the output side binds
`output_name` to the index of that name in `get_keys(state)`: the sections of a node that
shows only its sections that are not empty. Each other name keeps its value. The keys
are different `Symbol`s, so one index names one key.
"""
struct TableValueRelation{F} <: ValueRelation
    input_name::Symbol
    output_name::Symbol
    get_keys::F
end

"""
    find_output_values(relation, state, values) -> values | nothing

The values of the output side for the values `values` of the input side, or `nothing`
when `relation` does not accept `values`. `state` is the state of the map, which a table
reads.
"""
function find_output_values end

"""
    find_input_values(relation, state, values) -> values | nothing

The values of the input side for the values `values` of the output side, or `nothing`
when `relation` does not accept `values`: the inverse of [`find_output_values`](@ref).
"""
function find_input_values end

find_output_values(::SameValueRelation, _state, values::AbstractDict{Symbol}) = values
find_input_values(::SameValueRelation, _state, values::AbstractDict{Symbol}) = values

function find_output_values(relation::ShiftValueRelation, _state, values::AbstractDict{Symbol})
    all(name -> values[name] >= relation.minimum, relation.names) || return nothing
    _shift_values(values, relation.names, relation.count)
end

function find_input_values(relation::ShiftValueRelation, _state, values::AbstractDict{Symbol})
    all(name -> values[name] - relation.count >= relation.minimum, relation.names) || return nothing
    _shift_values(values, relation.names, -relation.count)
end

function _shift_values(values::AbstractDict{Symbol}, names::Vector{Symbol}, count::Int)
    shifted = copy(values)
    for name in names
        shifted[name] = values[name] + count
    end
    shifted
end

function find_output_values(relation::TableValueRelation, state, values::AbstractDict{Symbol})
    name = values[relation.input_name]
    index = findfirst(key -> String(key) == name, relation.get_keys(state))
    index === nothing && return nothing
    _rename_value(values, relation.input_name, relation.output_name, index)
end

function find_input_values(relation::TableValueRelation, state, values::AbstractDict{Symbol})
    keys = relation.get_keys(state)
    index = values[relation.output_name]
    1 <= index <= length(keys) || return nothing
    _rename_value(values, relation.output_name, relation.input_name, String(keys[index]))
end

function _rename_value(values::AbstractDict{Symbol}, old_name::Symbol, new_name::Symbol, value)
    renamed = copy(values)
    delete!(renamed, old_name)
    renamed[new_name] = value
    renamed
end

# The names that the output side binds, for the names that the input side binds.
_get_output_names(::SameValueRelation, names::Set{Symbol}) = names
_get_output_names(relation::ShiftValueRelation, names::Set{Symbol}) =
    issubset(relation.names, names) ? names : nothing
_get_output_names(relation::TableValueRelation, names::Set{Symbol}) =
    relation.input_name in names && !(relation.output_name in names) ?
    union(setdiff(names, (relation.input_name,)), (relation.output_name,)) : nothing

# ------------------------------------------------------------
# The pairs
# ------------------------------------------------------------

const REFERENCE_PAIR_RESTS = (:whole, :place, :any, :child)

"""
    ReferencePair(input, output; rest = :whole, relation = SameValueRelation(), find_child = nothing)

A place of an input and the place of an output that shows it. `input` and `output` are
patterns of [`@reference_pattern`](@ref) whose steps each name one place, and
`relation` ties the values that they bind. `rest` says what follows the two sides:

- `:whole`: nothing.
- `:place`: nothing, or a path whose first step is a range: a place in a text value.
- `:any`: any path, the same on the two sides.
- `:child`: a path of a child, which the map of the child maps.
  `find_child(state, input_values)` answers the child, or `nothing`.

The constructor throws an `ArgumentError` when a side holds a step that names more than
one place, or when `relation` does not give the names that the output side binds from
the names that the input side binds.
"""
struct ReferencePair
    input::Vector{PatStep}
    output::Vector{PatStep}
    rest::Symbol
    relation::ValueRelation
    find_child::Any

    function ReferencePair(input::Vector{PatStep}, output::Vector{PatStep};
                           rest::Symbol = :whole, relation::ValueRelation = SameValueRelation(),
                           find_child = nothing)
        rest in REFERENCE_PAIR_RESTS ||
            throw(ArgumentError("the rest of a pair is one of $REFERENCE_PAIR_RESTS, not `$rest`"))
        (rest === :child) == (find_child !== nothing) ||
            throw(ArgumentError("a pair finds a child exactly when its rest is `:child`"))
        for side in (input, output), step in side
            _is_buildable_step(step) ||
                throw(ArgumentError("a pair builds each step of its sides, and a " *
                                    "`$(nameof(typeof(step)))` with these values names no one step"))
        end
        input_names = Set{Symbol}(_pattern_binder_names(input))
        output_names = Set{Symbol}(_pattern_binder_names(output))
        _get_output_names(relation, input_names) == output_names ||
            throw(ArgumentError("the relation `$(nameof(typeof(relation)))` does not give the names " *
                                "$(sort(collect(output_names))) of the output side from the names " *
                                "$(sort(collect(input_names))) of the input side"))
        new(input, output, rest, relation, find_child)
    end
end

"""
    find_output_reference(pairs, state, reference; map_child) -> Reference | nothing

The output place of the input place `reference`. The first pair of `pairs` whose input
side matches the front of `reference`, and whose kind of rest takes the rest after it,
decides: it builds its output side with the values that its relation gives and with
the rest, which the child maps for a `:child` pair. `map_child(child, rest)` maps that
rest forward. When no pair matches, when the relation does not accept the values, or
when there is no child or the child maps the rest to `nothing`, the answer is
`nothing`.
"""
find_output_reference(pairs::AbstractVector{ReferencePair}, state, reference::Reference; map_child) =
    _find_paired_reference(pairs, state, reference, map_child, true)

"""
    find_input_reference(pairs, state, reference; map_child) -> Reference | nothing

The input place of the output place `reference`: the mirror of
[`find_output_reference`](@ref), with the sides and the relation turned around.
`map_child(child, rest)` maps the rest of a `:child` pair backward.
"""
find_input_reference(pairs::AbstractVector{ReferencePair}, state, reference::Reference; map_child) =
    _find_paired_reference(pairs, state, reference, map_child, false)

function _find_paired_reference(pairs::AbstractVector{ReferencePair}, state, reference::Reference,
                                map_child, is_forward::Bool)
    for pair in pairs
        split = split_reference_by_pattern(:within, is_forward ? pair.input : pair.output, reference)
        split === nothing && continue
        values, rest = split
        _is_rest_of_pair(pair, rest) || continue
        other_values = is_forward ? find_output_values(pair.relation, state, values) :
                                    find_input_values(pair.relation, state, values)
        other_values === nothing && return nothing
        mapped_rest = rest
        if pair.rest === :child
            child = pair.find_child(state, is_forward ? values : other_values)
            child === nothing && return nothing
            mapped_rest = map_child(child, rest)
            mapped_rest === nothing && return nothing
        end
        return build_reference_from_pattern(is_forward ? pair.output : pair.input, other_values,
                                            mapped_rest)
    end
    nothing
end

_is_rest_of_pair(pair::ReferencePair, rest::Reference) =
    pair.rest === :whole ? rest isa EmptyReference :
    pair.rest === :place ? rest isa EmptyReference || get_reference_head(rest) isa ARangeReferenceStep :
    true
