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
engine places the whole outline. `sizes` also maps each `GraphEdge` with a label to
the size of its label, and each `GraphGroup` of the graph to the size of its
title. An engine that places labels answers the box of each label in
`positions`, by the edge; the drawing puts any other label at the middle of its
line. An engine that places groups answers the box of each group in `positions`,
its title included; for an engine that does not, the first stage puts the box of
a group around its vertices. An engine that places neither ignores those entries. An engine reads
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
| `LayeredLayout` | the layered placement of Sugiyama, Tagawa and Toda (1981): ranks in the direction of the graph, and groups | honoured, never changed | see "The layered engine" |
| `AdaptagramsLayout` | libcola placement and libavoid routing, through a C shim | carried | native |
| `DeferredLayout` | becomes one of the above, or a preferred engine, when the layout runs | — | — |

`AdaptagramsLayout` has a native dependency, so it lives in its own package. A
projection that wants it names it as its engine. When its shim is not built
it says so once and hands each layout to the engine of this package. A package
can prefer any engine with a method of `make_preferred_layout_engine`, for example one that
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

## The layered engine

`LayeredLayout(; node_sep = 40, rank_sep = 60)` draws a directed graph as a flow:
each edge goes from a rank to a later rank, in the direction of the graph
(`GraphGraph.direction`, `:tb` when the graph names none). A projection names it
as its engine; it is not the choice of `DeferredLayout`. It works in seven steps:

1. It turns back each edge that a depth-first walk, from the vertices in their
   order, finds going back to a vertex on its path, so the graph has no cycle. An
   edge that goes back is still drawn from its source to its target.
2. It gives each vertex the rank of the longest path that reaches it.
3. It puts a dummy vertex on each rank that a longer edge crosses. A dummy
   vertex belongs to the innermost group that holds both ends of its edge. When
   an edge of the graph has a label, each rank becomes two, `rank_sep / 2` apart,
   as dagre does: each edge then crosses at least one rank, and the label of an
   edge is a dummy vertex of the size of the label on the middle rank of the edge.
   So a label gets room between the boxes, and covers none, in each direction. A
   graph with no label keeps its ranks.
4. It orders each rank with barycenter sweeps, down and up, twelve of them, and
   keeps the order with the fewest crossings. A tie keeps the order before the
   sweep, which starts from the order of the vertices. The vertices of a group
   stand next to each other on each rank, and so do the vertices of a group
   inside it. Two groups that one group holds stand in the same order on every
   rank.
5. It puts each vertex across its rank as near to the median of its neighbours
   as `node_sep` lets it, in eight rounds down and up. First the dummy vertices
   of each long edge join one block, as Brandes and Köpf (2001) align the inner
   segments of long edges first: a block keeps one place across all its ranks,
   and moves as one to the middle of the two items at its ends. So a long edge
   runs straight past the ranks between its ends. A segment of two dummy vertices
   joins its block only where it crosses no segment that joined before it and no
   border of a group, so the blocks keep the order of each rank. A group has a left and a
   right border on each rank that it spans, and the borders of a group are one
   place on all its ranks, so a vertex of no group, and a vertex of another
   group, stands outside the box of a group. A group keeps `node_sep / 2` around
   what it holds, and its title gets room at the top of its box: before its first
   rank in a layout from the top, after its last rank in a layout from the
   bottom, and before its first item across in a layout from the left or from the
   right. The box of a group is at least as wide as its title.
6. It routes each long edge through its dummy vertices. Each edge leaves the box
   before it at the side that faces the flow, and enters the box after it at the
   opposite side: the bottom and the top in `:tb`, the right and the left in
   `:lr`. The ends of one side stand at ports at `1/(k+1)`, …, `k/(k+1)` of it,
   in the order of the places across of the items that the edges go to, so the
   edges do not cross at a box, and two edges between two boxes, in either
   direction, take two lines. The ports of a `:diamond` stand at its corner. A
   route goes from the centre of its source to its port, a stub of `rank_sep / 4`
   straight out of the side, the dummy vertices, the stub and the port of its
   target, and the centre of the target. The drawing cuts the route at the
   outlines with their padding, so while the padding is shorter than a stub, an
   edge leaves and enters a box at a right angle, and an arrowhead points
   straight into its box.
7. It turns the result to the direction of the graph, and moves it so that the
   boxes, the groups, the labels and the bends start at the border.

A vertex with an edge to itself gets `node_sep` more room on the side of its box
after it across the rank, the side where the drawing draws the loop, and the
size of the label of the loop more, because the label stands beside the loop. The engine answers the box of each group
in `positions`, its title included, and the box of each label by its edge. Two dummy
vertices, or a dummy vertex and a box, stand `node_sep / 2` apart.

It implements no constraint kind, so the vertices of its layout do not drag, and
it does not take the extent: a layered drawing keeps its gaps.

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
`make_graph_projection_example`, so a graph in a tab gets it. It never becomes
`LayeredLayout`: a projection that draws a flow names that engine.

With no preferred engine it is `FruchtermanReingoldLayout`, for a graph of any
size. A preferred engine takes over; `resolve_layout_engine(engine,
vertex_count)` passes the size of the graph, so a preferred engine can draw a
small graph and a large one differently.

The layout says which one ran. `GraphLayout.engine` is `:grid`,
`:fruchterman_reingold`, `:layered`, or the name of a preferred engine such as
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
- `LayeredLayout` walks, ranks and sorts in that order, and each sort breaks a
  tie by the place before it;
- no engine here stops on elapsed time; a bound on the rounds bounds the work.

## Measuring

`graphlayoutbench()`, in `test/bench/graphlayoutbench.jl` and exported by [ProjecturedBench](../../../../package/ProjecturedBench/), times every engine
over 10, 60 and 300 vertices and prints the answer as characters beside the
numbers. Run it before changing a constant, and again after.
