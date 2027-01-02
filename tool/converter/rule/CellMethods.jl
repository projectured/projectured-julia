"""
    CellMethods

A method with a type in its text, because Leia does not have the more general form.
"""
module CellMethods

using ProjecturedKernel.CellModule: UntrackedCell, run_without_cell_tracking

"The value of a cell with a tuple with names. Leia has no test of a value against the open type `NamedTuple` when the type comes as a type parameter and a part of the value is a tuple."
Base.getindex(c::UntrackedCell{NamedTuple}) = run_without_cell_tracking(c.computation)::NamedTuple

end
