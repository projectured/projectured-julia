# Fragment of `GraphModule` — `LayeredLayout`, the layered placement of a directed
# graph, after Sugiyama, Tagawa and Toda ("Methods for Visual Understanding of
# Hierarchical System Structures", IEEE Transactions on Systems, Man, and
# Cybernetics 11(2), 1981), in seven steps:
#
# 1. It turns back each edge that a depth-first walk, from the vertices in their
#    order, finds going back to a vertex on its path, so the graph has no cycle.
# 2. It gives each vertex the rank of the longest path that reaches it.
# 3. It puts a dummy vertex on each rank that a longer edge crosses. When an edge
#    has a label, each rank is two: an edge goes over at least one rank, and the
#    label of an edge is a dummy vertex of its size on its middle rank, as dagre
#    places it.
# 4. It orders each rank with barycenter sweeps down and up, a fixed count of
#    them, and keeps the order with the fewest crossings. A tie keeps the order
#    before the sweep. The vertices of a group stay next to each other in each
#    rank, the vertices of a group inside it too.
# 5. It puts each vertex across its rank as near to the median of its neighbours
#    as `node_sep` lets it. The dummy vertices of a long edge stand on one line
#    first, as Brandes and Köpf align the inner segments of a long edge ("Fast and
#    Simple Horizontal Coordinate Assignment", Graph Drawing 2001), so a long edge
#    runs straight. A group gets room for its box and its title.
# 6. It routes each long edge through its dummy vertices. Each edge leaves the box
#    before it at the side that faces the flow and enters the box after it at the
#    opposite side, at a port of that side, and goes a stub straight out of it.
# 7. It turns the result to the direction of the graph.
#
# The steps work in two coordinates: `across` a rank and `along` the ranks. For
# `:tb` across is x and along is y, `:bt` turns along around, and `:lr` and `:rl`
# swap the two. A vertex is an item of its rank, and so is a dummy vertex.
#
# The label of an edge gets its place on that middle rank, so a label covers no box,
# and the engine answers it in `positions` by the `objectid` of the edge.
#
# A group keeps its vertices together with two borders on each rank that it spans:
# a left border before its items and a right border after them. The left borders
# of a group on all its ranks are one place, and so are its right borders, so the
# box of the group is the band between the two, and an item of another group or of
# no group stands outside the band on each rank. Two groups that one group holds
# stand in the same order on every rank, so two bands never cross.

"""
    LayeredLayout(; node_sep = 40, rank_sep = 60)

The layered engine of this package: the vertices stand on ranks in the direction
of the graph (`GraphGraph.direction`, `:tb` when it names none), each edge goes
from a rank to a later rank, and an edge that would close a cycle goes back. A
long edge bends where it crosses a rank. `node_sep` is the gap between two boxes
on one rank, and `rank_sep` the gap between two ranks. A long edge runs straight
past the ranks between its ends. Each edge leaves its box at the side that faces
the flow and enters the box of its target at the opposite side: the bottom and the
top in `:tb`, the right and the left in `:lr`. The edges of one side stand at
ports that share the side, so two edges between two boxes take two lines; the
edges of a `:diamond` stand at its corner. The vertices of a
`GraphGroup` stay together, inside the box of the group, and the engine answers
that box in `positions`, by the `objectid` of the group. The label of an edge,
whose size `sizes` holds by the edge, gets a place between the ranks of its ends,
and the engine answers the box of the label by the `objectid` of the edge.

It implements no constraint kind, and it does not take the extent: a layered
drawing keeps its gaps, and starts at the border. The same graph gives the same
layout.
"""
struct LayeredLayout <: GraphLayoutEngine
    node_sep::Int
    rank_sep::Int
end

LayeredLayout(; node_sep::Integer = 40, rank_sep::Integer = 60) =
    LayeredLayout(Int(node_sep), Int(rank_sep))

layout_engine_name(::LayeredLayout) = :layered

# The count of the sweeps that order the ranks, and of the rounds of sweeps down
# and up that place the items across their ranks.
const _LAYERED_ORDER_SWEEPS = 12
const _LAYERED_PLACEMENT_ROUNDS = 8

const _LAYERED_DIRECTIONS = (:tb, :bt, :lr, :rl)

# The direction of `graph`, `:tb` when it names none.
function _get_layered_direction(graph::GraphGraph)
    direction = something(graph.direction, :tb)
    direction in _LAYERED_DIRECTIONS || throw(ArgumentError(
        "GraphGraph: the direction is one of $(join(repr.(_LAYERED_DIRECTIONS), ", ")) " *
        "or nothing, got $(repr(direction))."))
    direction
end

# The state of one layout. An item is a vertex, `1:n`, or a dummy vertex after
# them. A token of a rank is an item, the left border of group `k`, `item_count +
# k`, or its right border, `item_count + group_count + k`.
mutable struct _LayeredState
    n::Int
    rank::Vector{Int}
    rank_sep::Float64                   # the gap between two ranks that follow each other
    across::Vector{Float64}
    along::Vector{Float64}
    loop_room::Vector{Float64}
    chain::Vector{Vector{Int}}          # the groups of an item, the outer one first
    up::Vector{Vector{Int}}
    down::Vector{Vector{Int}}
    edge_items::Vector{Vector{Int}}     # the items of each edge, from its source
    label_items::Vector{Int}            # the item of the label of each edge, or 0
    ranks::Vector{Vector{Int}}          # the items of each rank, in order
    group_parent::Vector{Int}
    group_children::Vector{Vector{Int}}
    group_span::Vector{Tuple{Int,Int}}  # the first and the last rank, (0, 0) for none
    title_across::Vector{Float64}       # the room of the title across, and along
    title_along::Vector{Float64}
end

_get_item_count(state::_LayeredState) = length(state.rank)
_get_group_count(state::_LayeredState) = length(state.group_parent)

function layout_graph(engine::LayeredLayout, graph::GraphGraph, sizes::Dict,
                      constraints::Vector; extent = nothing, border::Real = 0)
    check_constraints(engine, constraints)
    vertices = layout_vertices(graph)
    n = length(vertices)
    positions = Dict{UInt,NTuple{4,Int}}()
    routes = Dict{UInt,Vector{Tuple{Int,Int}}}()
    n == 0 && return (positions, routes)
    direction = _get_layered_direction(graph)
    vertical = direction in (:tb, :bt)
    widths, heights = get_vertex_sizes(vertices, sizes, constraints)
    index_of = Dict{UInt,Int}(objectid(vertices[i]) => i for i in 1:n)

    edges = _collect_layered_edges(graph, index_of)
    turned = _find_turned_edges(n, edges)
    rank = _compute_layered_ranks(n, edges, turned)
    groups = _collect_layout_groups(graph)
    state = _make_layered_state(engine, vertical ? widths : heights, vertical ? heights : widths,
                                rank, edges, turned, groups, index_of, sizes, vertical)
    _order_layered_ranks!(state)
    tokens = _make_layered_tokens(state)
    across = _place_layered_across(engine, state, tokens, vertical)
    along, rank_starts, rank_depths = _place_layered_along(engine, state, vertical, direction)

    # The centre of each item, and the band of each group, in the frame of the
    # direction: a box along, and a box across.
    turn(a, l) = direction === :tb ? (a, l) : direction === :bt ? (a, -l) :
                 direction === :lr ? (l, a) : (-l, a)
    centres = [turn(across[i], rank_starts[state.rank[i]] + rank_depths[state.rank[i]] / 2)
               for i in 1:_get_item_count(state)]
    group_boxes = Dict{Int,NTuple{4,Float64}}()
    item_count, group_count = _get_item_count(state), _get_group_count(state)
    for k in 1:group_count
        state.group_span[k] == (0, 0) && continue
        a0, a1 = across[item_count + k], across[item_count + group_count + k]
        l0, l1 = along[k]
        x0, y0 = turn(a0, l0)
        x1, y1 = turn(a1, l1)
        group_boxes[k] = (min(x0, x1), min(y0, y1), abs(x1 - x0), abs(y1 - y0))
    end

    # The drawing starts at the border.
    left = minimum(i -> centres[i][1] - widths[i] / 2, 1:n)
    top = minimum(i -> centres[i][2] - heights[i] / 2, 1:n)
    for i in (n + 1):item_count
        left = min(left, centres[i][1]); top = min(top, centres[i][2])
    end
    for box in values(group_boxes)
        left = min(left, box[1]); top = min(top, box[2])
    end
    for (j, (_, _, edge)) in enumerate(edges)
        item = state.label_items[j]
        item == 0 && continue
        w, h = sizes[objectid(edge)]
        left = min(left, centres[item][1] - w / 2); top = min(top, centres[item][2] - h / 2)
    end
    shift = (border - left, border - top)
    point(i) = (round(Int, centres[i][1] + shift[1]), round(Int, centres[i][2] + shift[2]))

    for i in 1:n
        cx, cy = centres[i] .+ shift
        positions[objectid(vertices[i])] =
            (round(Int, cx - widths[i] / 2), round(Int, cy - heights[i] / 2),
             round(Int, widths[i]), round(Int, heights[i]))
    end
    for (k, box) in group_boxes
        positions[objectid(groups[k].group)] =
            (round(Int, box[1] + shift[1]), round(Int, box[2] + shift[2]),
             round(Int, box[3]), round(Int, box[4]))
    end
    for (j, (_, _, edge)) in enumerate(edges)
        item = state.label_items[j]
        item == 0 && continue
        w, h = sizes[objectid(edge)]
        cx, cy = centres[item] .+ shift
        positions[objectid(edge)] = (round(Int, cx - w / 2), round(Int, cy - h / 2), Int(w), Int(h))
    end
    boxes = [positions[objectid(vertices[i])] for i in 1:n]
    ports = _compute_layered_ports(engine, state, boxes, [_get_vertex_shape(v) for v in vertices],
                                   direction, point)
    for (j, (source, target, edge)) in enumerate(edges)
        if source == target
            routes[objectid(edge)] = _make_straight_route(boxes[source], boxes[target])
            continue
        end
        # From the box of the item before the edge on its ranks to the box after it.
        items = state.edge_items[j]
        line = vcat(Tuple{Int,Int}[_round_point(_get_box_centre(boxes[items[1]]))], ports[j][1],
                    Tuple{Int,Int}[point(item) for item in items[2:(end - 1)]], ports[j][2],
                    Tuple{Int,Int}[_round_point(_get_box_centre(boxes[items[end]]))])
        turned[j] && reverse!(line)
        # A box of no size has its port at its centre.
        routes[objectid(edge)] = [p for (k, p) in enumerate(line) if k == 1 || p != line[k - 1]]
    end
    (positions, routes)
end

_round_point(point) = (round(Int, point[1]), round(Int, point[2]))

# The ends of each edge `j` that is no loop, as `(out, in)`: the port of the box
# before it on its ranks and the end of the stub out of that port, and the end of
# the stub into the box after it and the port there. The port of an edge stands on
# the side of its box that faces the flow, and the port of its other end on the
# opposite side. The ports of one side stand at `1/(k+1)`, …, `k/(k+1)` of it, in
# the order of the places across of the items that the edges go to, so two edges
# do not cross at a box, and two edges between two boxes take two lines. The ports
# of a `:diamond` stand at its corner. A stub is a quarter of `rank_sep` long, so
# the drawing, which cuts an edge at the outline with its padding, draws the edge
# out of the side at a right angle.
function _compute_layered_ports(engine::LayeredLayout, state::_LayeredState, boxes, shapes,
                                direction::Symbol, point)
    vertical = direction in (:tb, :bt)
    across(p) = vertical ? p[1] : p[2]
    # The side after a box along the flow, and the side before it.
    outward = direction === :tb ? (0, 1) : direction === :bt ? (0, -1) : direction === :lr ? (1, 0) : (-1, 0)
    stub = engine.rank_sep / 4
    sides = Dict{Tuple{Int,Int},Vector{Tuple{Float64,Float64,Int}}}()    # (vertex, ±1) → ends
    for (j, items) in enumerate(state.edge_items)
        items[1] == items[end] && continue
        from, to = items[1], items[end]
        push!(get!(Vector{Tuple{Float64,Float64,Int}}, sides, (from, 1)),
              (across(point(items[2])), across(point(to)), j))
        push!(get!(Vector{Tuple{Float64,Float64,Int}}, sides, (to, -1)),
              (across(point(items[end - 1])), across(point(from)), j))
    end
    ports = [(Tuple{Int,Int}[], Tuple{Int,Int}[]) for _ in state.edge_items]
    for ((vertex, side), ends) in sort!(collect(sides))
        sort!(ends)
        x, y, w, h = boxes[vertex]
        normal = side .* outward
        # The side of the box: its middle, and its length across.
        middle = (x + w / 2 + normal[1] * w / 2, y + h / 2 + normal[2] * h / 2)
        span = vertical ? w : h
        k = length(ends)
        for (index, (_, _, j)) in enumerate(ends)
            offset = shapes[vertex] === :diamond ? 0.0 : span * (index / (k + 1) - 0.5)
            port = vertical ? (middle[1] + offset, middle[2]) : (middle[1], middle[2] + offset)
            out = _round_point(port .+ stub .* normal)
            port = _round_point(port)
            ports[j] = side == 1 ? (Tuple{Int,Int}[port, out], ports[j][2]) :
                                   (ports[j][1], Tuple{Int,Int}[out, port])
        end
    end
    ports
end

# ── Steps 1 and 2: the edges, the edges turned back, the ranks ────────────────

# The edges of `graph` between two of its vertices, in their order, as `(source,
# target, edge)` with the indices of the vertices.
function _collect_layered_edges(graph::GraphGraph, index_of)
    edges = Tuple{Int,Int,Any}[]
    for k in 1:length(graph.edges)
        edge = graph.edges[k]
        edge isa GraphEdge || continue
        source = get(index_of, objectid(getfield(edge, :source)[]), 0)
        target = get(index_of, objectid(getfield(edge, :target)[]), 0)
        (source == 0 || target == 0) && continue
        push!(edges, (source, target, edge))
    end
    edges
end

# Which edges a depth-first walk turns back: the walk starts at each vertex that it
# has not reached, in the order of the vertices, and follows the edges of a vertex
# in their order. An edge to a vertex on the path of the walk goes back. An edge
# from a vertex to itself is no part of the ranks.
function _find_turned_edges(n::Int, edges)
    turned = falses(length(edges))
    out = [Int[] for _ in 1:n]
    for (j, (source, target, _)) in enumerate(edges)
        source == target || push!(out[source], j)
    end
    state = zeros(Int8, n)                  # 0 not reached, 1 on the path, 2 done
    for root in 1:n
        state[root] == 0 || continue
        stack = [(root, 1)]
        state[root] = 1
        while !isempty(stack)
            vertex, next = stack[end]
            if next > length(out[vertex])
                state[vertex] = 2
                pop!(stack)
                continue
            end
            stack[end] = (vertex, next + 1)
            j = out[vertex][next]
            target = edges[j][2]
            if state[target] == 1
                turned[j] = true
            elseif state[target] == 0
                state[target] = 1
                push!(stack, (target, 1))
            end
        end
    end
    turned
end

# The rank of each vertex: 1 for a vertex that no edge reaches, and else one more
# than the rank of each vertex that an edge to it leaves.
function _compute_layered_ranks(n::Int, edges, turned)
    rank = ones(Int, n)
    into = [Int[] for _ in 1:n]
    remaining = zeros(Int, n)
    out = [Int[] for _ in 1:n]
    for (j, (source, target, _)) in enumerate(edges)
        source == target && continue
        from, to = turned[j] ? (target, source) : (source, target)
        push!(out[from], to)
        remaining[to] += 1
    end
    queue = [v for v in 1:n if remaining[v] == 0]
    head = 1
    while head <= length(queue)
        vertex = queue[head]
        head += 1
        for to in out[vertex]
            rank[to] = max(rank[to], rank[vertex] + 1)
            remaining[to] -= 1
            remaining[to] == 0 && push!(queue, to)
        end
    end
    rank
end

# ── Step 3: the items, the dummy vertices, the groups ────────────────────────

# The innermost group of each vertex, by the index of the group in `groups`, or 0.
# A group inside another comes after it, so the innermost one is the last.
function _find_vertex_groups(n::Int, groups, index_of)
    group_of = zeros(Int, n)
    for (k, entry) in enumerate(groups)
        for vertex in entry.group.vertices
            i = get(index_of, objectid(vertex), 0)
            i == 0 || (group_of[i] = k)
        end
    end
    group_of
end

# The groups from the outermost to `k`.
function _get_group_chain(parent::Vector{Int}, k::Int)
    chain = Int[]
    while k != 0
        pushfirst!(chain, k)
        k = parent[k]
    end
    chain
end

# The innermost group that holds both chains, or 0.
function _find_common_group(a::Vector{Int}, b::Vector{Int})
    common = 0
    for d in 1:min(length(a), length(b))
        a[d] == b[d] || break
        common = a[d]
    end
    common
end

function _make_layered_state(engine::LayeredLayout, across_sizes, along_sizes, rank, edges,
                             turned, groups, index_of, sizes, vertical::Bool)
    n = length(rank)
    group_count = length(groups)
    # The label of an edge needs a rank of its own between the ranks of the ends of
    # the edge: each rank becomes two, half as far apart.
    labelled = any(edge -> edge[1] != edge[2] && haskey(sizes, objectid(edge[3])), edges)
    rank = labelled ? 2 .* rank .- 1 : rank
    parent = Int[entry.parent for entry in groups]
    children = [Int[] for _ in 1:group_count]
    for k in 1:group_count
        parent[k] == 0 || push!(children[parent[k]], k)
    end
    group_of = _find_vertex_groups(n, groups, index_of)
    state = _LayeredState(n, copy(rank), labelled ? engine.rank_sep / 2 : Float64(engine.rank_sep),
                          Float64.(across_sizes), Float64.(along_sizes), zeros(n),
                          [_get_group_chain(parent, group_of[i]) for i in 1:n],
                          [Int[] for _ in 1:n], [Int[] for _ in 1:n], Vector{Int}[], Int[],
                          Vector{Int}[],
                          parent, children, fill((0, 0), group_count), zeros(group_count),
                          zeros(group_count))
    for (k, entry) in enumerate(groups)
        w, h = get(sizes, objectid(entry.group), (0, 0))
        state.title_across[k], state.title_along[k] = vertical ? (w, h) : (h, w)
    end
    for (j, (source, target, edge)) in enumerate(edges)
        label = get(sizes, objectid(edge), nothing)
        label_across, label_along = label === nothing ? (0.0, 0.0) :
                                    vertical ? Float64.(label) : Float64.(reverse(label))
        if source == target
            # A loop stands out on the side of the box after it across the rank, with
            # its label in the middle of it.
            state.loop_room[source] = max(state.loop_room[source], engine.node_sep + label_across / 2)
            push!(state.edge_items, [source, target])
            push!(state.label_items, 0)
            continue
        end
        from, to = turned[j] ? (target, source) : (source, target)
        chain = _get_group_chain(parent, _find_common_group(state.chain[from], state.chain[to]))
        middle = label === nothing ? 0 : state.rank[from] + (state.rank[to] - state.rank[from]) ÷ 2
        items = [from]
        label_item = 0
        for r in (state.rank[from] + 1):(state.rank[to] - 1)
            push!(state.rank, r)
            push!(state.across, r == middle ? label_across : 0.0)
            push!(state.along, r == middle ? label_along : 0.0)
            push!(state.loop_room, 0.0); push!(state.chain, chain)
            push!(state.up, Int[]); push!(state.down, Int[])
            push!(items, length(state.rank))
            r == middle && (label_item = length(state.rank))
        end
        push!(state.label_items, label_item)
        push!(items, to)
        for k in 1:(length(items) - 1)
            push!(state.down[items[k]], items[k + 1])
            push!(state.up[items[k + 1]], items[k])
        end
        push!(state.edge_items, items)
    end
    rank_count = maximum(state.rank)
    state.ranks = [Int[] for _ in 1:rank_count]
    for i in 1:_get_item_count(state)
        push!(state.ranks[state.rank[i]], i)
        for k in state.chain[i]
            first, last = state.group_span[k]
            r = state.rank[i]
            state.group_span[k] = first == 0 ? (r, r) : (min(first, r), max(last, r))
        end
    end
    state
end

# ── Step 4: the order of each rank ───────────────────────────────────────────

# The items `members` of one rank, which `node` holds (0 for the whole rank), in
# order: each item that `node` holds itself, and the items of each group inside
# `node` next to each other, sorted by `key` and on a tie by `tie`. A group sorts
# by the mean key of its items, or by `group_key` when it is given. With
# `tokens`, the borders of each group stand around its items, and a group that
# spans the rank `rank` with no item on it stands there by its `group_key`.
function _arrange_rank_members!(out, state::_LayeredState, members, node::Int, depth::Int,
                                key, tie; group_key = nothing, tokens::Bool = false,
                                rank::Int = 0)
    entries = Tuple{Float64,Float64,Int,Int}[]
    held = Dict{Int,Vector{Int}}()
    order = Int[]
    for i in members
        chain = state.chain[i]
        child = length(chain) > depth ? chain[depth + 1] : 0
        if child == 0
            push!(entries, (key[i], tie[i], 0, i))
        else
            haskey(held, child) || (held[child] = Int[]; push!(order, child))
            push!(held[child], i)
        end
    end
    for child in order
        items = held[child]
        child_key = group_key === nothing ? sum(key[i] for i in items) / length(items) : group_key[child]
        push!(entries, (child_key, minimum(tie[i] for i in items), 1, child))
    end
    if tokens
        siblings = node == 0 ? [k for k in 1:_get_group_count(state) if state.group_parent[k] == 0] :
                   state.group_children[node]
        for child in siblings
            first, last = state.group_span[child]
            (first != 0 && first <= rank <= last && !haskey(held, child)) || continue
            push!(entries, (group_key[child], Inf, 1, child))
        end
    end
    sort!(entries)
    item_count, group_count = _get_item_count(state), _get_group_count(state)
    for (_, _, kind, id) in entries
        if kind == 0
            push!(out, id)
            continue
        end
        tokens && push!(out, item_count + id)
        _arrange_rank_members!(out, state, get(held, id, Int[]), id, depth + 1, key, tie;
                               group_key, tokens, rank)
        tokens && push!(out, item_count + group_count + id)
    end
    out
end

# The place of each item in its rank, from 1 / (count + 1) to count / (count + 1).
function _get_rank_places(state::_LayeredState)
    place = zeros(Float64, _get_item_count(state))
    for items in state.ranks, (k, i) in enumerate(items)
        place[i] = k / (length(items) + 1)
    end
    place
end

# The crossings between the edges of two ranks that follow each other.
function _count_layered_crossings(state::_LayeredState)
    index = zeros(Int, _get_item_count(state))
    for items in state.ranks, (k, i) in enumerate(items)
        index[i] = k
    end
    crossings = 0
    for r in 1:(length(state.ranks) - 1)
        pairs = Tuple{Int,Int}[(index[a], index[b]) for a in state.ranks[r] for b in state.down[a]]
        sort!(pairs)
        width = length(state.ranks[r + 1])
        tree = zeros(Int, width)
        for (seen, (_, b)) in enumerate(pairs)
            below = 0
            k = b
            while k > 0
                below += tree[k]
                k -= k & -k
            end
            crossings += seen - 1 - below
            k = b
            while k <= width
                tree[k] += 1
                k += k & -k
            end
        end
    end
    crossings
end

function _order_layered_ranks!(state::_LayeredState)
    place = _get_rank_places(state)
    tie = Float64.(1:_get_item_count(state))
    for r in eachindex(state.ranks)
        state.ranks[r] = _arrange_rank_members!(Int[], state, state.ranks[r], 0, 0, place, tie)
    end
    best = deepcopy(state.ranks)
    fewest = _count_layered_crossings(state)
    for sweep in 1:_LAYERED_ORDER_SWEEPS
        fewest == 0 && break
        downward = isodd(sweep)
        neighbours = downward ? state.up : state.down
        for r in (downward ? (2:length(state.ranks)) : ((length(state.ranks) - 1):-1:1))
            place = _get_rank_places(state)
            key = copy(place)
            for i in state.ranks[r]
                isempty(neighbours[i]) && continue
                key[i] = sum(place[j] for j in neighbours[i]) / length(neighbours[i])
            end
            for (k, i) in enumerate(state.ranks[r])
                tie[i] = k
            end
            state.ranks[r] = _arrange_rank_members!(Int[], state, state.ranks[r], 0, 0, key, tie)
        end
        crossings = _count_layered_crossings(state)
        if crossings < fewest
            fewest = crossings
            best = deepcopy(state.ranks)
        end
    end
    state.ranks = best
    nothing
end

# The tokens of each rank: its items in their order, and the borders of each group
# that spans the rank around the items of the group. Two groups that one group
# holds stand in one order on every rank: the order of the mean place of their
# items over all their ranks.
function _make_layered_tokens(state::_LayeredState)
    place = _get_rank_places(state)
    group_count = _get_group_count(state)
    total = zeros(Float64, group_count)
    count = zeros(Int, group_count)
    for i in 1:_get_item_count(state), k in state.chain[i]
        total[k] += place[i]
        count[k] += 1
    end
    group_key = [count[k] == 0 ? 0.0 : total[k] / count[k] for k in 1:group_count]
    tie = zeros(Float64, _get_item_count(state))
    for items in state.ranks, (k, i) in enumerate(items)
        tie[i] = k
    end
    tokens = Vector{Vector{Int}}(undef, length(state.ranks))
    for r in eachindex(state.ranks)
        tokens[r] = _arrange_rank_members!(Int[], state, state.ranks[r], 0, 0, place, tie;
                                           group_key, tokens = true, rank = r)
        state.ranks[r] = [token for token in tokens[r] if token <= _get_item_count(state)]
    end
    tokens
end

# ── Step 5: the places across the ranks ──────────────────────────────────────

# What a token is: `(:item, i)`, `(:left, k)` or `(:right, k)`.
function _get_token_kind(state::_LayeredState, token::Int)
    item_count, group_count = _get_item_count(state), _get_group_count(state)
    token <= item_count && return (:item, token)
    token <= item_count + group_count && return (:left, token - item_count)
    (:right, token - item_count - group_count)
end

# The least distance from the place of the token `a` to the place of the token `b`
# that follows it on a rank. The place of an item is its centre, and the place of a
# border is the side of the box of its group.
function _get_token_gap(engine::LayeredLayout, state::_LayeredState, a::Int, b::Int,
                        vertical::Bool)
    margin = engine.node_sep ÷ 2
    kind_a, id_a = _get_token_kind(state, a)
    kind_b, id_b = _get_token_kind(state, b)
    gap = kind_a === :item ? state.across[id_a] / 2 + state.loop_room[id_a] : 0.0
    kind_b === :item && (gap += state.across[id_b] / 2)
    if kind_a === :left || kind_b === :right
        # The title of a group in a layout from the left stands on the side of its
        # box before the items.
        kind_a === :left && (gap += margin + (vertical ? 0.0 : state.title_across[id_a]))
        kind_b === :right && (gap += margin)
    elseif kind_a === :item && kind_b === :item
        dummy = id_a > state.n || id_b > state.n
        gap += dummy ? engine.node_sep ÷ 2 : engine.node_sep
    else
        gap += engine.node_sep
    end
    gap
end

_get_median(values::Vector{Float64}) =
    (sorted = sort(values); m = length(sorted); isodd(m) ? sorted[(m + 1) ÷ 2] :
                                                        (sorted[m ÷ 2] + sorted[m ÷ 2 + 1]) / 2)

# The block of each token. The dummy vertex of a long edge joins the block of the
# dummy vertex before it on the edge, so the chain of dummy vertices of the edge
# keeps one place across, as Brandes and Köpf align the inner segments of long
# edges before the other segments. A segment joins only where it crosses no
# segment that joined before it on its two ranks, and no border of a group, so the
# blocks keep the order of every rank. Each other token is a block of its own. A
# block is named by its first token.
function _align_layered_chains(state::_LayeredState, tokens)
    item_count = _get_item_count(state)
    block = collect(1:(item_count + 2 * _get_group_count(state)))
    places = [Dict{Int,Int}(token => k for (k, token) in enumerate(line)) for line in tokens]
    for r in 1:(length(tokens) - 1)
        upper, lower = places[r], places[r + 1]
        held = Tuple{Int,Int}[(k, lower[token]) for (k, token) in enumerate(tokens[r])
                              if token > item_count && haskey(lower, token)]
        for (k, item) in enumerate(tokens[r])
            state.n < item <= item_count || continue
            next = only(state.down[item])
            next > state.n || continue
            place = lower[next]
            all((k < a) == (place < b) for (a, b) in held) || continue
            push!(held, (k, place))
            block[next] = block[item]
        end
    end
    block
end

function _place_layered_across(engine::LayeredLayout, state::_LayeredState, tokens, vertical::Bool)
    item_count, group_count = _get_item_count(state), _get_group_count(state)
    token_count = item_count + 2group_count
    gap(a, b) = _get_token_gap(engine, state, a, b, vertical)
    before = [Int[] for _ in 1:token_count]
    after = [Int[] for _ in 1:token_count]
    for line in tokens, k in 1:(length(line) - 1)
        push!(after[line[k]], line[k + 1])
        push!(before[line[k + 1]], line[k])
    end
    # The box of a group is as wide as its title, in a layout from the top.
    widths = [(item_count + k, item_count + group_count + k,
               vertical ? state.title_across[k] + engine.node_sep : 0.0)
              for k in 1:group_count if state.group_span[k] != (0, 0)]
    block = _align_layered_chains(state, tokens)
    chains = Dict{Int,Vector{Int}}()
    for i in (state.n + 1):item_count
        push!(get!(Vector{Int}, chains, block[i]), i)
    end
    filter!(entry -> length(entry.second) > 1, chains)
    x = _compact_layered_tokens(tokens, block, gap, widths, zeros(token_count))

    # The places of the borders that follow from the places of the items: the
    # tightest box around the items of a group, and how far its sides may go.
    left(k) = item_count + k
    right(k) = item_count + group_count + k
    function tight_left(k)
        place = Inf
        for b in after[left(k)]
            kind, id = _get_token_kind(state, b)
            kind === :right && continue
            place = min(place, (kind === :item ? x[b] : tight_left(id)) - gap(left(k), b))
        end
        place
    end
    function tight_right(k)
        place = -Inf
        for a in before[right(k)]
            kind, id = _get_token_kind(state, a)
            kind === :left && continue
            place = max(place, (kind === :item ? x[a] : tight_right(id)) + gap(a, right(k)))
        end
        place
    end
    function lowest(a)
        kind, id = _get_token_kind(state, a)
        kind === :item && return x[a]
        kind === :right && return tight_right(id)
        place = -Inf
        for q in before[a]
            place = max(place, lowest(q) + gap(q, a))
        end
        place
    end
    function highest(b)
        kind, id = _get_token_kind(state, b)
        kind === :item && return x[b]
        kind === :left && return tight_left(id)
        place = Inf
        for q in after[b]
            place = min(place, highest(q) - gap(b, q))
        end
        place
    end
    position = Dict{Int,Tuple{Int,Int}}()
    for (r, line) in enumerate(tokens), (k, token) in enumerate(line)
        token <= item_count && (position[token] = (r, k))
    end
    # The room of the item `i` across its rank, between the items beside it.
    function get_room(i)
        line, k = tokens[state.rank[i]], position[i][2]
        (k == 1 ? -Inf : lowest(line[k - 1]) + gap(line[k - 1], i),
         k == length(line) ? Inf : highest(line[k + 1]) - gap(i, line[k + 1]))
    end
    for _ in 1:_LAYERED_PLACEMENT_ROUNDS, downward in (true, false)
        placed = Set{Int}()
        for r in (downward ? eachindex(state.ranks) : reverse(eachindex(state.ranks)))
            for i in state.ranks[r]
                chain = get(chains, block[i], nothing)
                if chain === nothing
                    neighbours_up = Float64[x[j] for j in state.up[i]]
                    neighbours_down = Float64[x[j] for j in state.down[i]]
                    isempty(neighbours_up) && isempty(neighbours_down) && continue
                    target = isempty(neighbours_up) ? _get_median(neighbours_down) :
                             isempty(neighbours_down) ? _get_median(neighbours_up) :
                             (_get_median(neighbours_up) + _get_median(neighbours_down)) / 2
                    low, high = get_room(i)
                    low <= high && (x[i] = clamp(target, low, high))
                    continue
                end
                # A chain moves as one, to the middle of the two items at its ends, in
                # the room that each of its ranks leaves it.
                block[i] in placed && continue
                push!(placed, block[i])
                ends = Float64[x[j] for j in vcat(state.up[first(chain)], state.down[last(chain)])]
                rooms = [get_room(m) for m in chain]
                low, high = maximum(first, rooms), minimum(last, rooms)
                if low <= high
                    place = clamp(sum(ends) / length(ends), low, high)
                    for m in chain
                        x[m] = place
                    end
                end
            end
        end
    end
    # The borders where the items put them, and a push to the right for each place
    # that the width of a title needs.
    for k in 1:group_count
        state.group_span[k] == (0, 0) && continue
        x[left(k)] = tight_left(k)
        x[right(k)] = tight_right(k)
    end
    _compact_layered_tokens(tokens, block, gap, widths, x)
end

# The places of the tokens, pushed to the right from `start` until each token is
# its gap after the token before it on each rank of `tokens`, and the right border
# of each group in `widths` is its width after the left border. The tokens of one
# block of `block` keep the place of the block. A block that no other block comes
# before stays at its start.
function _compact_layered_tokens(tokens, block, gap, widths, start)
    token_count = length(block)
    need = Dict{Tuple{Int,Int},Float64}()
    for line in tokens, k in 1:(length(line) - 1)
        a, b = line[k], line[k + 1]
        key = (block[a], block[b])
        need[key] = max(get(need, key, -Inf), gap(a, b))
    end
    for (a, b, width) in widths
        key = (block[a], block[b])
        need[key] = max(get(need, key, -Inf), width)
    end
    after = [Tuple{Int,Float64}[] for _ in 1:token_count]
    remaining = zeros(Int, token_count)
    for ((a, b), distance) in sort!(collect(need))
        push!(after[a], (b, distance))
        remaining[b] += 1
    end
    x = copy(start)
    roots = [t for t in 1:token_count if block[t] == t]
    queue = [t for t in roots if remaining[t] == 0]
    done = falses(token_count)
    head = 1
    while true
        while head <= length(queue)
            a = queue[head]
            head += 1
            done[a] = true
            for (b, distance) in after[a]
                x[b] = max(x[b], x[a] + distance)
                remaining[b] -= 1
                remaining[b] == 0 && push!(queue, b)
            end
        end
        # Two groups whose bands cross would make a cycle: the first block left goes
        # on, so every block gets a place.
        rest = findfirst(t -> !done[t] && !(t in queue), roots)
        rest === nothing && break
        push!(queue, roots[rest])
    end
    [x[block[t]] for t in 1:token_count]
end

# ── Step 5, along: the places of the ranks ───────────────────────────────────

# The start and the depth of each rank along, and the band along of each group,
# with room for its title on the side of the box that is at the top of the
# drawing: before the first rank of a layout from the top, after the last rank of a
# layout from the bottom. In a layout from the left or the right, the box is as
# long as its title.
function _place_layered_along(engine::LayeredLayout, state::_LayeredState, vertical::Bool,
                              direction::Symbol)
    margin = engine.node_sep ÷ 2
    rank_count = length(state.ranks)
    group_count = _get_group_count(state)
    depths = [isempty(items) ? 0.0 : maximum(state.along[i] for i in items) for items in state.ranks]
    title_before(k) = direction === :tb ? state.title_along[k] : 0.0
    title_after(k) = direction === :bt ? state.title_along[k] : 0.0
    # A group inside another comes after it, so the loop goes from the end.
    need_before = zeros(Float64, group_count)
    for k in group_count:-1:1
        first = state.group_span[k][1]
        first == 0 && continue
        inner = maximum((need_before[c] for c in state.group_children[k]
                         if state.group_span[c][1] == first); init = 0.0)
        need_before[k] = margin + title_before(k) + inner
    end
    room_before = zeros(Float64, rank_count)
    for k in 1:group_count
        first = state.group_span[k][1]
        first == 0 || (room_before[first] = max(room_before[first], need_before[k]))
    end
    starts = zeros(Float64, rank_count)
    need_after = zeros(Float64, group_count)
    place = room_before[1]
    for r in 1:rank_count
        starts[r] = place
        room_after = 0.0
        for k in group_count:-1:1
            state.group_span[k] == (0, 0) && continue
            state.group_span[k][2] == r || continue
            inner = maximum((need_after[c] for c in state.group_children[k]
                             if state.group_span[c][2] == r); init = 0.0)
            need_after[k] = margin + title_after(k) + inner
            if !vertical
                first = state.group_span[k][1]
                length_now = starts[r] + depths[r] + need_after[k] - (starts[first] - need_before[k])
                need_after[k] += max(0.0, state.title_along[k] + engine.node_sep - length_now)
            end
            room_after = max(room_after, need_after[k])
        end
        r < rank_count && (place = starts[r] + depths[r] + room_after + state.rank_sep +
                                   room_before[r + 1])
    end
    bands = Vector{Tuple{Float64,Float64}}(undef, group_count)
    for k in 1:group_count
        first, last = state.group_span[k]
        bands[k] = first == 0 ? (0.0, 0.0) :
                   (starts[first] - need_before[k], starts[last] + depths[last] + need_after[k])
    end
    (bands, starts, depths)
end
