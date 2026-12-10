# Fragment of `GraphModule`.
#
# Which engine a caller gets when it names none, and when that is decided.
#
# `DeferredLayout` decides **when the layout runs**, not when the projection is
# built. With no preferred engine it is `FruchtermanReingoldLayout`. A package
# with an engine of its own can add a method of `make_preferred_layout_engine` and
# take over; the method may answer an engine that decides by the size of the
# graph, which is why the vertex count travels with the choice.
# `ProjecturedAdaptagrams` adds none: a projection that wants its engine names
# `AdaptagramsLayout`.
#
# This module sits above the engines rather than beside the interface, because
# choosing between them means naming them.
"""
    make_preferred_layout_engine(::Val{key}; orthogonal) -> GraphLayoutEngine

The engine that the package `key` prefers, which a `DeferredLayout` becomes when
the layout runs. A package with a better engine adds a method for its own key, so
it replaces no method of another package. When more than one package gives an
engine, the first key in the order of the keys gives it. No package of this
repository adds a method, so loading a package of it changes no default.
"""
function make_preferred_layout_engine end

"""
    DeferredLayout(; orthogonal = false)

The engine that decides which engine to be **when the layout runs**, rather than
when the projection is built. That distinction is the whole point: a projection
is usually constructed once at module load — an `Example` builds its projection
in its constructor — which is long before an optional engine package can be
loaded. An engine chosen at construction would be the grid forever.

`orthogonal` is what a caller *asks for*, not an engine it picks. Right-angled
routes are what a flowchart wants — an arrow is read as flow, and a diagonal
between two boxes reads as a relation instead of a direction — while a plain
relationship graph reads better with direct lines. An engine that cannot honour
the request ignores it (every pure-Julia engine here draws straight lines), so
asking is always safe.
"""
struct DeferredLayout <: GraphLayoutEngine
    orthogonal::Bool
end

DeferredLayout(; orthogonal::Bool = false) = DeferredLayout(orthogonal)

"""
    make_deferred_layout_engine(; orthogonal = false) -> DeferredLayout

The engine a caller names when it has no reason to name a specific one.
"""
make_deferred_layout_engine(; orthogonal::Bool = false) = DeferredLayout(orthogonal)

"""
    make_pure_julia_layout_engine(vertex_count; orthogonal = false) -> GraphLayoutEngine

The engine to use for a graph of this size when nothing is installed:
[`FruchtermanReingoldLayout`](@ref), for every size.

`orthogonal` is accepted and ignored, because it routes edges as straight lines.
"""
make_pure_julia_layout_engine(::Integer; orthogonal::Bool = false) =
    FruchtermanReingoldLayout()

"""
    resolve_layout_engine(engine[, vertex_count]) -> GraphLayoutEngine

What a `DeferredLayout` is right now: the preferred engine, itself resolved
for a graph of `vertex_count` vertices, or the pure-Julia choice. Any other
engine is itself, unless it adds a method that decides by the size of the
graph, so a layout records the engine that really ran.

Without a count it answers the choice for an empty graph, which is what a caller
asking "what would I get?" outside a layout means.
"""
resolve_layout_engine(engine::GraphLayoutEngine, ::Integer = 0) = engine

function resolve_layout_engine(engine::DeferredLayout, vertex_count::Integer = 0)
    keys = collect_method_keys(make_preferred_layout_engine)
    isempty(keys) &&
        return make_pure_julia_layout_engine(vertex_count; orthogonal = engine.orthogonal)
    preferred = make_preferred_layout_engine(Val(first(keys)); orthogonal = engine.orthogonal)
    # A method that answers a deferred engine would answer it again forever.
    preferred isa DeferredLayout &&
        return make_pure_julia_layout_engine(vertex_count; orthogonal = engine.orthogonal)
    resolve_layout_engine(preferred, vertex_count)
end

get_supported_constraint_kinds(engine::DeferredLayout) =
    get_supported_constraint_kinds(resolve_layout_engine(engine))

layout_engine_name(engine::DeferredLayout) =
    layout_engine_name(resolve_layout_engine(engine))

# Resolution happens per layout call, and reads the vertex count, so an engine
# that a package prefers can draw a small graph and a large one differently.
#
# `GraphGraphToGraphLayout` memoizes on topology, sizes and constraints — not on
# the engine — so a graph already laid out keeps its old picture until something
# about it changes. Loading an engine package mid-session is a session-start
# concern, not a live-editing one.
layout_graph(engine::DeferredLayout, graph::GraphGraph, sizes::Dict,
             constraints::Vector; extent = nothing, border::Real = 0) =
    layout_graph(resolve_layout_engine(engine, length(layout_vertices(graph))),
                 graph, sizes, constraints; extent = extent, border = border)
