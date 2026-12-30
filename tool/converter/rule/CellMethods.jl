"""
    CellMethods

Two methods with a type parameter in their text, because Giulia does not have the more general form.
"""
module CellMethods

using ProjecturedKernel.CellModule: UntrackedCell, run_without_cell_tracking
using ProjecturedPlatform.CollectionModule: CellVector

export make_similar_list

"The value of a cell with a tuple with names. Giulia has no test of a value against the open type `NamedTuple` when the type comes as a type parameter and a part of the value is a tuple."
Base.getindex(c::UntrackedCell{NamedTuple}) = run_without_cell_tracking(c.computation)::NamedTuple

"A list with `items` and with the type of the elements that `list` has. A replacement calls it in the place of `wrapper{element_type}(items)`."
make_similar_list(::CellVector{T}, items::Vector{Any}) where {T} = CellVector{T}(items)

end
