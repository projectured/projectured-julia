# Random graphs of cells with random steps: writes, reads, new computations and invalidations.
# A seed gives the graph, so one graph can run again alone, and a run gives a text with each
# value and with the count of the computations after each step.
#
# The converter takes this file to Giulia, and `tool/converter/compare-cell-graphs.jl` compares
# the texts of both languages. So the file draws its numbers itself, and it uses only forms that
# both languages have. The test asks a question that needs one language only: whether each cell
# holds the value that a new graph with the same definitions computes.

using Test
using ProjecturedKernel.CellModule

# The kinds of a cell of a graph.
const _ANY_CELL = 1
const _INTEGER_CELL = 2
const _FLOAT_CELL = 3
const _TEXT_CELL = 4
const _UNTRACKED_CELL = 5
const _MUTABLE_CELL = 6
const _IMMUTABLE_CELL = 7

# The definitions of a cell of a graph: a value, or one of the computations.
const _VALUE = 0
const _SUM = 1
const _CHOICE = 2                 # reads one of two cells, as a third one says
const _PARITY = 3                 # gives the same value again after many writes
const _PEEK = 4
const _UNTRACKED_READ = 5
const _FAILURE = 6                # throws for some values of a cell
const _CATCH = 7                  # takes the exception of a cell that it reads
const _REPEATED_READ = 8
const _READ_OF_ALL = 9            # reads each cell before it
const _PROVISIONAL_VALUE = 10
const _PROVISIONAL_QUESTION = 11
const _INNER_CELL = 12            # makes a cell and reads it
const _LAST_COMPUTATION = 12

# The steps of a graph.
const _WRITE = 1
const _READ = 2
const _READ_EACH = 3
const _INVALIDATE = 4
const _NEW_COMPUTATION = 5
const _AROUND_COMPUTATION = 6     # puts a computation around the one that the cell has
const _RECOMPUTE_PROVISIONAL = 7
const _REPLACE_CELL = 8           # the readers of the old cell keep it
const _WRITE_SAME_VALUE = 9
const _COLLECT = 10

"The random numbers of a graph. Both languages get the same ones from the same seed."
mutable struct _GraphRandom
    state::UInt64
end

"""
A graph of cells as data. `cells` has the kind, the definition and the three numbers of each
cell, and `steps` has the kind, the cell, the definition and the three numbers of each step. The
numbers of a computation are the places of the cells that it reads. In a graph with `is_pure`,
each cell depends on all that it reads, so its value follows from the definitions alone.
"""
struct _CellGraph
    is_pure::Bool
    cells::Vector{Vector{Int}}
    steps::Vector{Vector{Int}}
end

"""
A graph that runs: its cells, the definition of each cell now, and the count of the
computations of each cell. `has_cycle` says that a computation met a cycle. The cells of a cycle
are readers of each other, and the walk of a write from a cell that they read has no end there,
so a run with a cycle does only reads.
"""
mutable struct _GraphRun
    kinds::Vector{Int}
    definitions::Vector{Vector{Int}}
    cells::Vector{AbstractCell}
    counts::Vector{Int}
    has_cycle::Bool
end

# ── a graph from a seed ──────────────────────────────────────────────────────

"A number from 0 up to `count - 1`."
function _draw_number!(random::_GraphRandom, count::Int)::Int
    state = random.state
    state = xor(state, state << 13)
    state = xor(state, state >>> 7)
    state = xor(state, state << 17)
    random.state = state
    return Int((state >>> 11) % UInt64(count))
end

function _draw_cell_kind!(random::_GraphRandom, is_pure::Bool)::Int
    drawn = _draw_number!(random, 12)
    drawn < 4 && return _ANY_CELL
    drawn < 7 && return _INTEGER_CELL
    drawn < 8 && return _FLOAT_CELL
    drawn < 9 && return _TEXT_CELL
    is_pure && return _INTEGER_CELL
    drawn < 10 && return _UNTRACKED_CELL
    drawn < 11 && return _MUTABLE_CELL
    return _IMMUTABLE_CELL
end

"""
The definition of the cell at `place`: a kind of computation and the places of three cells
before it. In a graph that is not pure, a reactive cell can read a later cell too, so there can
be a cycle. An untracked cell keeps no state that finds a cycle, so it reads only cells before it.
"""
function _draw_computation!(random::_GraphRandom, is_pure::Bool, cell_kind::Int, place::Int, cell_count::Int)::Vector{Int}
    kind = 1 + _draw_number!(random, _LAST_COMPUTATION)
    # These three answer by what ran before, not by the definitions alone.
    if is_pure && (kind == _PEEK || kind == _UNTRACKED_READ || kind == _PROVISIONAL_QUESTION)
        kind = _SUM
    end
    definition = [kind]
    for _ in 1:3
        is_free = !is_pure && _is_reactive_kind(cell_kind) && _draw_number!(random, 16) == 0
        push!(definition, 1 + _draw_number!(random, is_free ? cell_count : place - 1))
    end
    return definition
end

function make_cell_graph(seed::Int)::_CellGraph
    random = _GraphRandom(UInt64(seed) * UInt64(2654435761))
    is_pure = seed % 2 == 0
    # A cell with more than 32 dependencies finds its repeated reads in another way.
    cell_count = _draw_number!(random, 25) == 0 ? 36 + _draw_number!(random, 8) : 3 + _draw_number!(random, 10)
    cells = Vector{Int}[]
    for place in 1:cell_count
        kind = _draw_cell_kind!(random, is_pure)
        is_value = place < 3 || kind == _MUTABLE_CELL || kind == _IMMUTABLE_CELL || _draw_number!(random, 4) == 0
        definition = is_value ? [_VALUE, _draw_number!(random, 10), 0, 0] : _draw_computation!(random, is_pure, kind, place, cell_count)
        push!(cells, Int[kind; definition])
    end
    steps = Vector{Int}[]
    for _ in 1:(8 + _draw_number!(random, 25))
        push!(steps, _draw_step!(random, is_pure, cells))
    end
    # A collection of the old cells takes much longer than a graph, so few graphs have one.
    if _draw_number!(random, 40) == 0
        push!(steps, [_COLLECT, 1, 0, 0, 0, 0])
        push!(steps, [_WRITE, 1, _VALUE, 11, 0, 0])
        push!(steps, [_READ_EACH, 1, 0, 0, 0, 0])
    end
    return _CellGraph(is_pure, cells, steps)
end

function _draw_step!(random::_GraphRandom, is_pure::Bool, cells::Vector{Vector{Int}})::Vector{Int}
    place = 1 + _draw_number!(random, length(cells))
    drawn = _draw_number!(random, 32)
    drawn < 12 && return [_WRITE, place, _VALUE, _draw_number!(random, 10), 0, 0]
    drawn < 19 && return [_READ, place, 0, 0, 0, 0]
    drawn < 22 && return [_READ_EACH, place, 0, 0, 0, 0]
    drawn < 24 && return [_INVALIDATE, place, 0, 0, 0, 0]
    if drawn < 27
        return place == 1 ? [_READ, place, 0, 0, 0, 0] : Int[_NEW_COMPUTATION; place; _draw_computation!(random, is_pure, cells[place][1], place, length(cells))]
    end
    drawn < 28 && return [_AROUND_COMPUTATION, place, 0, 0, 0, 0]
    drawn < 29 && return [_RECOMPUTE_PROVISIONAL, place, 0, 0, 0, 0]
    drawn < 30 && !is_pure && return [_REPLACE_CELL, place, _VALUE, _draw_number!(random, 10), 0, 0]
    return [_WRITE_SAME_VALUE, place, 0, 0, 0, 0]
end

"""
The graph with some parts taken away, to find the smallest graph with a difference. A positive
number in `removed` names a step, and a negative one a cell, which then holds a value.
"""
function make_smaller_graph(graph::_CellGraph, removed::Vector{Int})::_CellGraph
    cells = Vector{Int}[]
    for place in 1:length(graph.cells)
        cell = graph.cells[place]
        push!(cells, -place in removed ? [cell[1], _VALUE, 0, 0, 0] : cell)
    end
    steps = Vector{Int}[]
    for place in 1:length(graph.steps)
        place in removed || push!(steps, graph.steps[place])
    end
    return _CellGraph(graph.is_pure, cells, steps)
end

# ── the values and the computations ──────────────────────────────────────────

"The value that a cell of a kind holds for a number. A cell of the type `Any` gets values of different types, and one of them can change inside."
function _make_graph_value(kind::Int, number::Int)
    kind == _FLOAT_CELL && return number / 2
    kind == _TEXT_CELL && return string("text", number)
    kind == _ANY_CELL || return number
    form = number % 5
    form == 1 && return string("any", number)
    form == 2 && return number % 2 == 0 ? :even : :odd
    form == 3 && return [number]
    form == 4 && return nothing
    return number
end

_get_graph_number(value::Int)::Int = value
_get_graph_number(value::Float64)::Int = Int(2 * value)
_get_graph_number(value::String)::Int = ncodeunits(value)
_get_graph_number(value::Symbol)::Int = value === :even ? 20 : 21
_get_graph_number(value::Vector{Int})::Int = value[1]
_get_graph_number(value::Nothing)::Int = 7

_read_graph_number(run::_GraphRun, place::Int)::Int = _get_graph_number(run.cells[place][])

"Compute the value of the cell at `place`, which `definition` describes, and count the computation."
function _compute_graph_value(run::_GraphRun, place::Int, definition::Vector{Int})
    run.counts[place] = run.counts[place] + 1
    return _make_graph_value(run.kinds[place], _compute_graph_number(run, place, definition) % 50)
end

function _compute_graph_number(run::_GraphRun, place::Int, definition::Vector{Int})::Int
    kind, first, second, third = definition[1], definition[2], definition[3], definition[4]
    if kind == _SUM
        return _read_graph_number(run, first) + _read_graph_number(run, second) + _read_graph_number(run, third)
    elseif kind == _CHOICE
        return _read_graph_number(run, first) % 2 == 0 ? _read_graph_number(run, second) : _read_graph_number(run, third)
    elseif kind == _PARITY
        return _read_graph_number(run, first) % 2
    elseif kind == _PEEK
        return _read_graph_number(run, first) + _get_graph_number(peek(run.cells[second]))
    elseif kind == _UNTRACKED_READ
        return _read_graph_number(run, first) + run_without_cell_tracking(() -> _read_graph_number(run, second) + _read_graph_number(run, third))
    elseif kind == _FAILURE
        _read_graph_number(run, first) % 4 == 1 && error("the cell ", place, " fails")
        return _read_graph_number(run, second)
    elseif kind == _CATCH
        number = 30
        try
            number = _read_graph_number(run, first)
        catch exception
            exception isa CellCycleException && (run.has_cycle = true)
            number = 31
        end
        return number + _read_graph_number(run, second)
    elseif kind == _REPEATED_READ
        number = _read_graph_number(run, first) + _read_graph_number(run, second)
        number = number + _read_graph_number(run, first) + _read_graph_number(run, third)
        return number + _read_graph_number(run, second) + _read_graph_number(run, first)
    elseif kind == _READ_OF_ALL
        number = 0
        for before in 1:(place - 1)
            number = number + _read_graph_number(run, before)
        end
        return number + _read_graph_number(run, first)
    elseif kind == _PROVISIONAL_VALUE
        number = _read_graph_number(run, first)
        number % 3 == 0 && mark_computation_provisional!(ask_again = number % 2 == 0)
        return number
    elseif kind == _PROVISIONAL_QUESTION
        return (is_cell_provisional(run.cells[first]) ? 1 : 0) + _read_graph_number(run, second)
    end
    inner = ReactiveCell{Int}(Computation(() -> _read_graph_number(run, first) + 1))
    return inner[] + _read_graph_number(run, second)
end

_make_graph_computation(run::_GraphRun, place::Int, definition::Vector{Int}) = () -> _compute_graph_value(run, place, definition)

function _make_value_cell(kind::Int, number::Int)::AbstractCell
    kind == _ANY_CELL && return ReactiveCell{Any}(_make_graph_value(kind, number))
    kind == _FLOAT_CELL && return ReactiveCell{Float64}(number / 2)
    kind == _TEXT_CELL && return ReactiveCell{String}(string("text", number))
    kind == _UNTRACKED_CELL && return UntrackedCell{Int}(number)
    kind == _MUTABLE_CELL && return MutableCell{Int}(number)
    kind == _IMMUTABLE_CELL && return ImmutableCell{Int}(number)
    return ReactiveCell{Int}(number)
end

function _make_computed_cell(kind::Int, computation::Function)::AbstractCell
    kind == _ANY_CELL && return ReactiveCell{Any}(Computation(computation))
    kind == _FLOAT_CELL && return ReactiveCell{Float64}(Computation(computation))
    kind == _TEXT_CELL && return ReactiveCell{String}(Computation(computation))
    kind == _UNTRACKED_CELL && return UntrackedCell{Int}(Computation(computation))
    return ReactiveCell{Int}(Computation(computation))
end

# ── a run ────────────────────────────────────────────────────────────────────

"The cells for the definitions `definitions`, with nothing computed."
function _make_graph_run(kinds::Vector{Int}, definitions::Vector{Vector{Int}})::_GraphRun
    run = _GraphRun(kinds, definitions, AbstractCell[], Int[], false)
    for place in 1:length(kinds)
        definition = definitions[place]
        push!(run.counts, 0)
        push!(run.cells, definition[1] == _VALUE ? _make_value_cell(kinds[place], definition[2]) :
                         _make_computed_cell(kinds[place], _make_graph_computation(run, place, definition)))
    end
    return run
end

"The value of the cell at `place`, or its exception, as a text."
function _describe_read(run::_GraphRun, place::Int)::String
    try
        return repr(run.cells[place][])
    catch exception
        exception isa CellCycleException && (run.has_cycle = true)
        return _describe_graph_exception(exception)
    end
end

function _describe_graph_exception(exception)::String
    exception isa CellCycleException && return "a cycle"
    exception isa ErrorException && return string("error: ", exception.msg)
    exception isa ArgumentError && return "a wrong mark"     # a provisional mark in a computation that records no reads
    throw(exception)
end

"Whether a write can stand for the cell at `place`: the untracked and the immutable kind take none."
_takes_write(run::_GraphRun, place::Int)::Bool = run.kinds[place] != _UNTRACKED_CELL && run.kinds[place] != _IMMUTABLE_CELL

_is_reactive_kind(kind::Int)::Bool = kind <= _TEXT_CELL

"Do one step of a graph, and give what it answers."
function _do_graph_step!(run::_GraphRun, step::Vector{Int})::String
    kind, place = step[1], step[2]
    cell = run.cells[place]
    is_read = kind == _READ || kind == _READ_EACH || kind == _RECOMPUTE_PROVISIONAL
    run.has_cycle && !is_read && return "left out"
    if kind == _WRITE && _takes_write(run, place)
        run.definitions[place] = _get_definition(step, 3)
        cell[] = _make_graph_value(run.kinds[place], step[4])
    elseif kind == _READ
        return _describe_read(run, place)
    elseif kind == _READ_EACH
        return join([_describe_read(run, each) for each in 1:length(run.cells)], ", ")
    elseif kind == _INVALIDATE
        invalidate_cell!(cell)
    elseif kind == _NEW_COMPUTATION && cell isa ReactiveCell
        run.definitions[place] = _get_definition(step, 3)
        set_cell_computation!(cell, _make_graph_computation(run, place, _get_definition(step, 3)))
    elseif kind == _AROUND_COMPUTATION && cell isa ReactiveCell
        inner = get_cell_computation(cell)
        inner === nothing || set_cell_computation!(cell, () -> inner())
    elseif kind == _RECOMPUTE_PROVISIONAL
        return run_recomputing_provisional_cells() do
            return repr(ReactiveCell{Any}(Computation(() -> _describe_read(run, place)))[])
        end
    elseif kind == _REPLACE_CELL
        run.definitions[place] = _get_definition(step, 3)
        run.cells[place] = _make_value_cell(run.kinds[place], step[4])
    elseif kind == _WRITE_SAME_VALUE && _takes_write(run, place) && !is_computed_cell(cell)
        cell[] = peek(cell)
    elseif kind == _COLLECT
        GC.gc()
    end
    return "done"
end

"One line for a step: what it answers, which cells are valid, and the count of the computations of each cell since the start."
function _describe_graph_state(run::_GraphRun)::String
    valid = join([is_cell_valid(cell) ? "v" : "-" for cell in run.cells], "")
    return string(valid, " ", join([string(count) for count in run.counts], " "))
end

"Run a graph, and give a text with a line for each cell, for each step and for the last read of each cell."
function run_cell_graph(graph::_CellGraph)::String
    lines = String[]
    run = _start_graph_run(graph)
    for place in 1:length(graph.cells)
        push!(lines, string("cell ", place, ": ", join([string(number) for number in graph.cells[place]], " ")))
    end
    for step in graph.steps
        answer = _do_graph_step!(run, step)
        push!(lines, string("step ", join([string(number) for number in step], " "), ": ", answer, " | ", _describe_graph_state(run)))
    end
    for place in 1:length(run.cells)
        push!(lines, string("last ", place, ": ", _describe_read(run, place), " | ", _describe_graph_state(run)))
    end
    return join(lines, "\n")
end

"The kind of a computation and its three numbers, which stand in a cell or in a step from the place `from` on."
_get_definition(numbers::Vector{Int}, from::Int)::Vector{Int} = [numbers[place] for place in from:(from + 3)]

_start_graph_run(graph::_CellGraph)::_GraphRun = _make_graph_run([cell[1] for cell in graph.cells], [_get_definition(cell, 2) for cell in graph.cells])

"Whether each cell of a pure graph has the value of a new graph with the same definitions, at the end of all steps."
function _has_fresh_values(graph::_CellGraph)::Bool
    run = _start_graph_run(graph)
    for step in graph.steps
        _do_graph_step!(run, step)
    end
    fresh = _make_graph_run(run.kinds, run.definitions)
    fresh_values = [_describe_read(fresh, place) for place in 1:length(fresh.cells)]
    # The old cells answer from the last one down, so the order of the reads is another one.
    for place in length(run.cells):-1:1
        _describe_read(run, place) == fresh_values[place] || return false
    end
    return true
end

function test_cell_graph()
@testset "random graphs of cells" begin

@testset "each cell has the value that its definition computes now" begin
    stale = [seed for seed in 2:2:600 if !_has_fresh_values(make_cell_graph(seed))]
    @test stale == Int[]
end

@testset "a graph runs again with the same values and the same computations" begin
    changed = [seed for seed in 1:100 if run_cell_graph(make_cell_graph(seed)) != run_cell_graph(make_cell_graph(seed))]
    @test changed == Int[]
end

end
end
