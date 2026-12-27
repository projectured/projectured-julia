"""
    CellReads

The read of a cell whose value is a tuple with names. Giulia has no test of a value against the open type `NamedTuple` when the type comes as a type
parameter and a part of the value is a tuple. This method has the type in its text, and it gives the same value in Julia.
"""
module CellReads

using ProjecturedKernel.CellModule: UntrackedCell, run_without_cell_tracking

Base.getindex(c::UntrackedCell{NamedTuple}) = run_without_cell_tracking(c.computation)::NamedTuple

end
