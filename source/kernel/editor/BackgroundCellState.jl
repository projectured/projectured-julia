# Fragment of `EditorModule` — the data of the background cells that the editor
# holds: the source of a batch of work, the state of a cell outside the graph, the
# demands of the frames, and the records of the works.

"""
    BackgroundSource(work; description = "")

The work that computes the values of background cells off the loop, and the
batch of cells that one task computes together: in each frame, one task for each
source computes every value that its cells demanded in that frame.

`work(inputs)` takes the inputs of the demanded cells, a vector of the values
that the loop read for them, and answers a vector of their values in the same
order. It runs on a task of its own and reads no document. An exception that it
throws is the answer of each cell of the batch, and so is an answer that is no
vector of that count; a read of such a cell throws it. A source is one object: two
sources with the same work are two batches.

# Example

    # One source for each folder: one task reads the heads of the demanded files.
    records = BackgroundSource(inputs -> [read_run_record(path) for (path, _, _) in inputs];
                               description = "the records of a folder")

See also [`make_background_cell`](@ref).
"""
mutable struct BackgroundSource
    const work::Function
    const description::String
end

BackgroundSource(work::Function; description::AbstractString = "") = BackgroundSource(work, String(description))

# A source holds a function, whose closure can reach the editor, so a walk of the
# documents, such as the search of a roster, does not enter it.
DocumentModule.is_walk_opaque(::BackgroundSource) = true

# The answer of a work that threw, which a read of its cell throws.
struct _BackgroundFailure
    exception::Any
end

# What a background cell keeps outside the graph: its source, the cell of its last
# answer, which only the write of an answer changes, the inputs of the demand that
# waits or runs, and the numbers of the last demand and of the demand that the
# answer belongs to, so an answer that comes after a newer one is dropped; and the
# cell that says that its work runs, and the function that stores an answer in the
# document that owns the cell, each `nothing` when the cell has none.
mutable struct _BackgroundCellState
    source::BackgroundSource
    answer::Cell                      # (inputs = ..., value = ...), or nothing
    has_demand::Bool
    demanded::Any                     # the inputs of the demand, while `has_demand`
    demand_count::Int                 # the number of the last demand
    answered_demand::Int              # the number of the demand of the answer
    working::Any                      # Cell{Bool}, or nothing
    apply::Any                        # (inputs, value) -> Operation or nothing, or nothing
end

"""
    BackgroundDemands()

The demands of the frames of one editor, a field of the editor: each
background cell whose value a computation asked for, with its inputs, in the
order of the asks. [`start_background_cell_work!`](@ref) takes them after the
print of a frame. A computation adds to it, as to a collector outside the graph,
which no computation reads.
"""
mutable struct BackgroundDemands
    lock::ReentrantLock
    entries::Vector{Tuple{_BackgroundCellState,Any,Int}}
end

BackgroundDemands() = BackgroundDemands(ReentrantLock(), Tuple{_BackgroundCellState,Any,Int}[])

"""
    BackgroundWorkRecord

What an editor keeps of one work of a [`BackgroundSource`](@ref): its number in
the order of the works of the editor, the description of its source, the count
of its values, its first three inputs as text, the time of its start, the time of
its end or `nothing` while it runs, the count of its values that failed, and the
message of the first failure, or an empty text. A plain value: it holds no input
and no answer, so it keeps no document alive.

The text of an input has at most 80 characters. A longer text loses its middle, so
a path keeps the name of its file, and a tuple gives each of its parts a share of
the 80 characters, so a long part does not push the others out.
"""
struct BackgroundWorkRecord
    number::Int
    description::String
    value_count::Int
    inputs::Vector{String}
    started::Float64
    finished::Union{Nothing,Float64}
    failure_count::Int
    failure::String
end

"""
    BackgroundWorkStore(; capacity = 100)

The records of the works of the background cells of one editor, oldest first:
the last `capacity` records of works that ended, and each record of a work that
runs. `change_count` grows at each change, so a reader that copies the records
knows when they changed. It is a plain store, with no cell: what shows the
records, and as which document, is not for the kernel to decide.

See also [`get_background_work_store`](@ref).
"""
mutable struct BackgroundWorkStore
    records::Vector{BackgroundWorkRecord}
    capacity::Int
    change_count::Int
    work_count::Int
end

BackgroundWorkStore(; capacity::Integer = 100) = BackgroundWorkStore(BackgroundWorkRecord[], Int(capacity), 0, 0)
