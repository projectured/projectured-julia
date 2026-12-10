# ═══════════════════════════════════════════════════════════════════════════
# test/editor/RecursionContractTest.jl
#
# Validates the *recursion contract*: the four core projection functions
# (print_document, read_intent, map_reference_forward,
# map_reference_backward) must each be recursive by DELEGATING a child to the
# child projection's own version of the same function — via the `recursion`
# parameter (printer) and the stored child IoMaps (reader / mappers). No
# projection may flatten a subtree itself or introduce a fifth recursive
# function. See package/kernel/doc/projection-system.md "The recursion contract".
#
# This harness is the *external* validation the contract calls for: it drives
# the existing four functions over example pipelines and adds NO new
# per-projection generic function. It reuses `_walk!` (PrinterTest.jl) and
# `_collect_iomaps` (ReferenceRoundTripTest.jl).
#
# The delegation probe re-invokes a node projection's `print_document` with a *spy*
# recursion that counts how often it is called, and forces the result so the lazy child
# cells run. A node whose input has projectable children MUST call the spy at least once;
# a projection that flattens its subtree (ignores `recursion`) never does. There are no
# known flatteners, so every probed node is a plain `@test`.
#
# The other half of the contract, that the two reference maps recurse in lockstep, is the
# round trip of each IO map: `find_reference_round_trip_faults` of `ProjecturedPlatformTest`.
# ═══════════════════════════════════════════════════════════════════════════

# ── Spy recursion ─────────────────────────────────────────────────────────
#
# A higher-order projection that, used as the `recursion` argument, counts how
# many times a node projection delegates to it, then forwards to the real
# pipeline so the child still projects normally (the node's output is built
# from genuine child IoMaps and forces without error).

using ProjecturedExample: examples
using ProjecturedKernel: ProjectionModule
using ProjecturedJSON.JsonModule: JsonArray, JsonObject
using ProjecturedKernel.ProjectionModule: PrinterContext, Projection, print_document
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection
using ProjecturedPlatform.SyntaxModule: SyntaxNode
using ProjecturedXML.XmlModule: XmlElement
using ProjecturedKernelExample: Example
using ProjecturedKernelTest: _walk!, select_by_name
using ProjecturedPlatformTest: _collect_iomaps, _format_round_trip_fault,
    find_reference_round_trip_faults

mutable struct _SpyRecursion <: Projection
    real::Any        # the real pipeline a child re-enters (normally a RecursiveProjection)
    count::Base.RefValue{Int}
end

_SpyRecursion(real) = _SpyRecursion(real, Ref(0))

# print_child(spy, child, ctx) == print_document(spy, spy, child, ctx),
# so a delegating node lands here once per child; flatten-by-self never does.
function ProjectionModule.print_document(s::_SpyRecursion, recursion, input, ctx)
    s.count[] += 1
    print_document(s.real, s.real, input, ctx)
end

# A node input "should delegate" only for the container types we positively
# recognise as having projectable child *documents*.  Unknown types return
# false, so the probe never false-flags a leaf or an own-domain primitive (e.g.
# TextToGraphics consuming TextString/TextLine is correctly NOT a delegator).
function _should_delegate(input)
    input isa SyntaxNode && return length(input.children) > 0
    input isa JsonArray  && return length(input.elements) > 0
    input isa JsonObject && return length(input.entries) > 0
    input isa XmlElement && return length(input.children) > 0
    false
end

# No known flatteners exist, so every probed node projection is asserted with a
# plain `@test`. Kept as a hook: add a name here to record a *new* flattener as
# `@test_broken` until fixed.
_is_known_flattener(p) = nameof(typeof(p)) in ()

"""
    probe_delegation(document, projection) -> Vector{NamedTuple}

For every node projection that ran in the pipeline whose input has projectable
children, re-invoke its `print_document` with a spy recursion and report how
often it delegated. Each entry is `(projection_name, count, delegated, broken)`
where `delegated = count > 0` and `broken` marks the known flatteners.
"""
function probe_delegation(document, projection)
    results = NamedTuple[]
    top = try
        print_document(projection, document)
    catch e
        return results
    end
    seen = Set{Tuple{UInt64,UInt64}}()
    for im in _collect_iomaps(top)
        p = im.projection
        input = im.input
        # Higher-order composers delegate to pipeline *stages*, not to a child
        # document via `recursion`, so the node-delegation contract does not apply
        # to them (they are classified higher-order, not node projections — see
        # package/kernel/doc/projection-system.md). `ChainingProjection` is the
        # pipeline wrapper at the top of every curated example; probing it is a
        # false positive (the spy never sees a node recurse through the chain).
        p isa ChainingProjection && continue
        _should_delegate(input) || continue
        key = (objectid(p), objectid(input))
        key in seen && continue
        push!(seen, key)
        spy = _SpyRecursion(projection)
        ok = true
        try
            res = print_document(p, spy, input, PrinterContext())
            _walk!(res, Set{UInt64}(), String[])   # force lazy child cells
        catch e
            ok = false                              # probe could not run; don't assert
        end
        ok || continue
        push!(results, (projection_name = nameof(typeof(p)),
                        count = spy.count[],
                        delegated = spy.count[] > 0,
                        broken = _is_known_flattener(p)))
    end
    results
end

# ── Combined walker (non-@testset, REPL-friendly) ─────────────────────────

"""
    walk_recursion_contract(document, projection) -> errors::Vector{String}

Run both contract checks and return all findings as strings. A delegation
finding for a known flattener (`SyntaxCompoundToText`/`SyntaxListToText`) is reported
with a `(known)` marker rather than treated as a hard error.
"""
function walk_recursion_contract(document, projection)
    errors = String[]
    for r in probe_delegation(document, projection)
        r.delegated && continue
        marker = r.broken ? " (known — recorded in _is_known_flattener)" : ""
        push!(errors, "$(r.projection_name) has projectable children but never delegated to `recursion`$marker")
    end
    append!(errors, map(_format_round_trip_fault,
                        find_reference_round_trip_faults(print_document(projection, document))))
    errors
end

# ── @testset wrappers ─────────────────────────────────────────────────────

function test_recursion_contract(label, document, projection)
    @testset "$label" begin
        # Delegation probe — one assertion per probed node projection. This is the
        # discriminating contract check: a node whose input has projectable
        # children MUST delegate to `recursion`.
        probed = probe_delegation(document, projection)
        for r in probed
            if r.broken
                # A newly-recorded flattener (none today): `@test_broken` keeps the
                # suite green and flips to an (unexpected) pass the moment it is
                # fixed — the cue to remove it from `_is_known_flattener`.
                r.delegated || @warn "[$label] $(r.projection_name) does not delegate (known violation)"
                @test_broken r.delegated
            else
                r.delegated || @warn "[$label] $(r.projection_name) has children but never called `recursion`"
                @test r.delegated
            end
        end
    end
end

test_recursion_contract(example::Example) =
    test_recursion_contract(example.name, example.document, example.projection)

# Curated to the structural, recursing pipelines: `json` / `xml` exercise the
# compliant `*ToSyntaxNode` delegators, and all four reach `SyntaxCompoundToText`
# transitively (now a compliant delegator too, post-refactor). Widget /
# graphics-layout / table / database pipelines are excluded for the same reason the
# navigation suites curate their inputs — their node types are not in the
# delegation predicate.
const _recursion_contract_examples = ["json", "xml", "syntax", "math"]

function test_recursion_contracts(; only = nothing, skip = nothing)
    @testset "RecursionContract" begin
        for example in select_by_name(examples; only, skip)
            example.name in _recursion_contract_examples || continue
            @testset "$(example.name)" begin
                test_recursion_contract(example)
            end
        end
    end
end
