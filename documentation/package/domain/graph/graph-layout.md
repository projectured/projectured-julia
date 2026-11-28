# Graph layout

> **Kind:** reference · **For:** developer · **Status:** current · **Stands on:** [graph.md](graph.md), [domain-inventory.md](../../../design/domain-inventory.md)

How a graph gets from a list of vertices and edges to a picture: which engines
exist, what each one is, what a caller can ask of them, and which one runs when
the caller does not say.

## The seam

```julia
layout_graph(engine, graph, sizes, constraints; extent = nothing, border = 0)
    -> (positions, routes)
```

`sizes` maps a vertex to `(w, h)`; `positions` maps it to `(x, y, w, h)` with
`(x, y)` the top-left corner; `routes` maps an edge to a polyline. Every key is
an `objectid`, which keeps the call free of any reactive cell so
`GraphGraphToGraphLayout` can memoize it on topology, sizes and constraints.

The size of a vertex is the box that its shape holds its content in, so an
engine places the whole outline. `sizes` also maps each `GraphGroup` of the graph
to the size of its title. An engine that places groups answers the box of each
group in `positions`, its title included; for an engine that does not, the first
stage puts the box of a group around its vertices. An engine reads
`graph.direction` and `graph.groups` from the graph that it gets.

The drawing uses only the bends of a route. It starts the line at the centre of
the box of the source, passes through the bends, ends it at the centre of the
box of the target, and cuts it at the painted rim of each box. So an engine can
end a route on the border of a box or at its centre, and the arrowhead still
touches the box. [graph.md](graph.md) says how, under "The edges".

`extent` is the box the caller has room for and `border` is the inset kept
inside it. They are arguments rather than engine fields because the same graph,
shown in two panes, needs two different layouts. The layouters of a C++ network
simulator take the same pair, as `setSize(width, height, border)`.

This package has no notion of what a domain is. An engine is told **what to satisfy**,
never **why**: that a module pinned by a display string must not move is the
caller's business, and what `:pin` means to an algorithm is this package's.

## The engines

| engine | what it is | node sizes | cost |
| --- | --- | --- | --- |
| `GridEmbedding` | rows and columns, or a ring inside an extent. No simulation. | honoured, never changed | instant |
| `FruchtermanReingoldLayout` | the force-directed placement of Fruchterman and Reingold (1991), written from the paper | carried: `k` and the distances come from the boxes | 0.13 s at 300 vertices |
| `AdaptagramsLayout` | libcola placement and libavoid routing, through a C shim | carried | native |
| `DeferredLayout` | becomes one of the above, or a registered engine, when the layout runs | — | — |

`AdaptagramsLayout` has a native dependency, so it lives in its own package. A
projection that wants it names it as its engine. When its shim is not built
it says so once and hands each layout to the engine of this package. A package
can register any engine with `register_layout_engine!`, for example one that
reproduces the pictures of another program.

## The force-directed engine

`FruchtermanReingoldLayout` follows the paper: an edge pulls its two ends
together with `d²/k`, every pair of bodies closer than `2k` pushes apart with
`k²/d`, as in the grid variant of the paper, and a temperature that falls each
round caps how far a body moves. Two bodies farther apart do not push each
other, so a large group keeps the room of its neighbours only: a tree of 40 cards
of 228 × 150 px takes about 3600 × 4300 px. Four things are added for the boxes
that this package draws:

- **Sizes.** `k`, the ideal distance, is the mean size of a box plus `spacing`,
  and the forces read the distance between the rims of two bodies, so a large
  card gets the room it needs.
- **Constraints.** A pinned vertex is a body that does not move. A cluster is
  one body that carries its members at their offsets.
- **Parts that are not connected** feel a weak pull to the centre of the
  drawing. The push reaches only `2k`, so the pull holds every part beside the
  others, a vertex with no edge among them.
- **No overlap.** After the simulation, a pass pushes each two boxes that still
  overlap apart, along the axis where they overlap less.

With an extent and no pin, the centres are scaled into it, as every engine
here does. With a pin, the pin is a place in the extent, so the drawing keeps
its scale and every other body is moved just far enough to lie inside it. A
start is a place in the extent too.

A body with a start stays at its start: it pushes and pulls the others, and the
forces do not move it. A body without a start begins on the spiral, so a new
vertex finds its place among the others. When two boxes still overlap, the body
that holds its place less moves: a pinned body never moves, a body with a start
yields only to a pin, and a free body yields first.

## Start positions

A drop of a dragged vertex writes a `:pin` for it and a `:start` for every other
vertex, at the place where it is drawn, into `GraphGraph.constraints`. The next
layout begins from what the person saw.

`GraphGraphToGraphLayout` also gives a `:start` to each vertex that the engine
placed by itself in its last run, at that corner, when the engine takes a start.
So an edit that changes the size of a box does not lay out the graph from the
start: the boxes stay, and only the boxes that overlap after it move. These starts
come before the constraints of the projection and of the graph, and the stage
does not write them into the document. A vertex that a constraint placed gets
none, so the undo of a drop gives the engine its free choice again.

| engine | what a `:start` does |
| --- | --- |
| `FruchtermanReingoldLayout` | the vertex stays there; only the pass that removes overlaps and the rule of the extent move it |
| `GridEmbedding` | the vertex is placed there, as a pin: a grid has nothing to refine |
| `AdaptagramsLayout` | the vertex is placed there on the way out, as a pin: the shim takes no constraint |
| `SpringEmbedderLayout`, `ForceDirectedLayout` (a package that builds on the editor) | a fixed node, as a pin: the originals have no start positions |

The forces do not move a start, because an FR result is not a balanced state.
Forces that refine one move every vertex at each drop, the vertices that the
drop does not touch as much as its neighbours, and the moves add up over drops:
on a chain of 12, five such layouts moved a vertex by 1.24 `k`. So after a drop,
only the dropped vertex moves, as in a diagram editor. The plan of the drag
holds the measurement.

## Which engine runs

`DeferredLayout` is what a caller names when it has no reason to name a specific
engine, and it determines **when the layout runs** rather than when the projection
is built. A projection is usually constructed at module load, long before an
optional engine package can be loaded.
It is the default engine of `GraphGraphToGraphLayout`, `GraphToGraphics` and
`make_graph_projection_example`, so a graph in a tab gets it.

With nothing registered it is `FruchtermanReingoldLayout`, for a graph of any
size. A registered engine takes over; `resolve_layout_engine(engine,
vertex_count)` passes the size of the graph, so a registered engine can draw a
small graph and a large one differently.

The layout says which one ran. `GraphLayout.engine` is `:grid`,
`:fruchterman_reingold`, or the name of a registered engine such as
`:adaptagrams`, so a view can tell a reader what it is looking at and a test can
assert the choice went the way it should have.

## Constraints

A `GraphConstraint` wraps a vertex with a `kind` and a `payload`.

| kind | payload | what the layout must do |
| --- | --- | --- |
| `:pin` | `(x, y)` | place this vertex at this corner and never move it |
| `:start` | `(x, y)` | begin to place this vertex at this corner; an engine can move it from there. A pin of the same vertex wins |
| `:fixed_size` | `(w, h)` or `nothing` | use this size, and do not resize it |
| `:cluster` | `group` or `(group, offx, offy)` | this vertex belongs to a family that moves as one body, with its centre at this offset from the family |
| `:align` | — | not implemented by anything |
| `:same_rank` | — | not implemented by anything |
| `:min_separation` | — | not implemented by anything |

`:cluster` is how a vector of modules is laid out: 57 vertices and one anchor
point, so the row or the ring keeps its shape while the whole family finds its
place. Those C++ layouters have the same pair, as `addAnchoredNode` and
`addFixedNode`.

**An engine that does not implement a kind raises an error naming it**, and
the error lists what it does implement. That is deliberate: a caller cannot tell a satisfied pin from
an ignored one by looking at the picture, so accepting and dropping a constraint
is the worst of the three possible answers. Ask an engine what it takes with
`get_supported_constraint_kinds`.

## Determinism

The same graph answers the same positions, or nothing downstream can compare,
cache or screenshot a drawing:

- vertex order is the graph's own order (`layout_vertices`), and no `Dict`
  iteration reaches a coordinate;
- `FruchtermanReingoldLayout` starts on a sunflower spiral in that order, so it
  needs no random numbers, and two bodies on one point are pushed apart by the
  order of their indices;
- no engine here stops on elapsed time; a bound on the rounds bounds the work.

## Measuring

`graphlayoutbench()`, in `test/bench/graphlayoutbench.jl` and exported by [ProjecturedBench](../../../../package/ProjecturedBench/), times every engine
over 10, 60 and 300 vertices and prints the answer as characters beside the
numbers. Run it before changing a constant, and again after.
