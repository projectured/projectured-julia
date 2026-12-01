# ═══════════════════════════════════════════════════════════════════════════
# test/editor/ExampleSweeps.jl
#
# The all-examples sweeps over the generic drivers (`ProjecturedKernelTest`)
# and the navigation presets (`ProjecturedPlatformTest`). They stay in the
# umbrella because only the umbrella depends on `ProjecturedExample` — the
# generic `(label, document, projection)` driver forms are layer-agnostic and
# imported from the lower test packages (see plan/done/test-package-split.md).
# ═══════════════════════════════════════════════════════════════════════════

# ── @broken bookkeeping ───────────────────────────────────────────────────────
#
# Several sweeps carry pre-existing failures that are not yet fixed. Rather than
# leave them as unmarked `Fail`s — which would drown the one signal that matters,
# "a NEW failure = a regression" — each is recorded `@test_broken` keyed on its
# root-cause error signature. The rule the whole suite relies on: **an unmarked
# `Fail`/`Error` is always a regression.** `grep -rn "@broken:"` enumerates them.
#
# Signature-keying (not blanket per-example marking) keeps that rule honest two
# ways: a *different* error on a known-broken example is unrecognised and stays a
# `Fail`; and when the bug is fixed the `@test_broken` flips to an "Unexpected
# Pass" error, forcing the stale marker to be removed. `_all_known` is for the
# sweeps whose whole example is one `@test isempty(errors)` assertion: mark it
# broken only when EVERY collected error is a recognised signature.
_all_known(errors, sigs) =
    !isempty(errors) && all(e -> any(s -> occursin(s, e), sigs), errors)

# ── printer ──────────────────────────────────────────────────────────────────

function test_printers(; only = nothing, skip = nothing)
    @testset "Printers" begin
        for example in select_by_name(examples; only, skip)
            @testset "$(example.name)" begin
                test_printer(example)
            end
        end
    end
end

# ── a text run holds no break, and a text block holds only lines ─────────────

const _RUN_WALK_MAX_NODES = 200_000
const _RUN_WALK_MAX_DEPTH = 300

# A value that holds no text, and so ends the walk.
const _RunWalkScalar = Union{Number, Symbol, AbstractString, Nothing, Function, Module, DataType, Char}

# Each text document that `value` reaches — the documents, the output of each stage
# and the IO maps between them — given to `visit`. The walk stops at a node it saw
# and at a cap of nodes and of depth. A vector of scalars, such as a range, holds no
# text, and its length can be any. A run is a leaf of the walk.
function _visit_text_documents!(visit, value, visited::Set{UInt64}, depth::Int)
    (depth > _RUN_WALK_MAX_DEPTH || length(visited) >= _RUN_WALK_MAX_NODES) && return
    value isa _RunWalkScalar && return
    value isa AbstractVector && eltype(value) <: _RunWalkScalar && return
    id = objectid(value)
    id in visited && return
    push!(visited, id)
    value isa TextDocument && visit(value)
    if value isa TextString
        return
    elseif value isa Cell || value isa UntrackedCell
        _visit_text_documents!(visit, value[], visited, depth + 1)
    elseif value isa AbstractVector
        for i in eachindex(value)
            isassigned(value, i) && _visit_text_documents!(visit, value[i], visited, depth + 1)
        end
    else
        for name in fieldnames(typeof(value))
            isdefined(value, name) || continue
            _visit_text_documents!(visit, getfield(value, name), visited, depth + 1)
        end
    end
end

# What `find` gives for each text document that the printer of each example reaches:
# one test set for each example, which asserts that it gives nothing.
function _test_example_texts(find, title::AbstractString; only = nothing, skip = nothing)
    @testset "$title" begin
        for example in select_by_name(examples; only, skip)
            @testset "$(example.name)" begin
                found = String[]
                iomap = print_document(example.projection, example.document)
                _visit_text_documents!(document -> find(found, document), iomap, Set{UInt64}(), 0)
                @test isempty(found)
            end
        end
    end
end

# A text run holds no break, rule 1 of the text domain: a break is the start of a
# line. The walk covers the document of every example and the output of every
# stage that prints it; a run that holds a `'\n'` is reported by the head of its
# text.
test_text_runs_hold_no_break(; only = nothing, skip = nothing) =
    _test_example_texts("A text run holds no break"; only, skip) do found, document
        document isa TextString || return
        content = document.content
        (content isa AbstractString && occursin('\n', content)) && push!(found, first(content, 60))
    end

# A text block holds only lines (L1 of the text domain): the elements of a block are
# `TextLine`s. A lazy list of lines is not walked, because it can be endless; an
# element that is no line is reported by its type.
test_text_blocks_hold_only_lines(; only = nothing, skip = nothing) =
    _test_example_texts("A text block holds only lines"; only, skip) do found, document
        document isa TextBlock || return
        elements = document.elements
        elements isa CellVector || return
        for element in elements
            element isa TextLine || push!(found, string(typeof(element)))
        end
    end

# ── reader ───────────────────────────────────────────────────────────────────

# @broken registry for the reader sweep. `reader_broken(name)` returns a
# `(event, message) -> Bool` predicate (or `nothing`) that recognises the KNOWN
# reader failures of `name` by their root-cause error signature — so those events
# land in the `Broken` column while any *other* error stays an unmarked `Fail`.
# Update these as the underlying projections are fixed (a `@test_broken` that
# starts passing becomes an "Unexpected Pass" error, flagging the stale marker).
function reader_broken(name)
    # @broken: xml's selection reader still `::SyntaxNode`-asserts the container,
    # but block content is now a SyntaxConcatenation; every seed/click trips it.
    # plan/pending/simplest-syntax-document.md
    name == "xml" && return (ev, msg) -> occursin("SyntaxConcatenation", msg)
    # @broken: a caret on a projection-introduced token yields an under-typed
    # ProjectionReferenceStep path the graph selection map cannot wrap.
    name == "graph" && return (ev, msg) -> occursin("under-typed @reference", msg)
    nothing
end

function test_readers(; only = nothing, skip = nothing)
    @testset "Readers" begin
        for example in select_by_name(examples; only, skip)
            @testset "$(example.name)" begin
                test_reader(example.name, example.document, example.projection;
                            broken=reader_broken(example.name))
            end
        end
    end
end

# ── repl ─────────────────────────────────────────────────────────────────────

# @broken registry for the repl sweep — same shape as `reader_broken`. A failing
# read-eval-print cycle whose error signature is recognised here lands in the
# `Broken` column; any other error stays an unmarked `Fail`.
function repl_broken(name)
    # @broken: clicking maps to a selection that fails to re-apply on these
    # domains (SelectionMismatchException) — a whole class the introduced-token / phantom-
    # caret work resolves. plan/pending/simplest-syntax-document.md
    name in ("conversation_widget", "filesystem", "files",
             "widget", "widget_tree") && return (ev, msg) -> occursin("SelectionMismatchException", msg)
    # @broken: caret on a projection-introduced token → under-typed
    # ProjectionReferenceStep path the graph map cannot wrap. And a key of the
    # sweep reaches the vertex of an XML document, for which the graph has no
    # projection registered (on main 2026-11-20, not studied).
    name == "graph" && return (ev, msg) -> occursin("under-typed @reference", msg) ||
                                           occursin("no projection registered for type ProjecturedXML", msg)
    # @broken: a key of the sweep types 0 in place of an entry of a mapping, and the
    # mapping has no projection registered for an Int64 (on main 2026-11-20, not studied).
    name == "yaml" && return (ev, msg) -> occursin("no projection registered for type Int64", msg) ||
                                          (occursin("FieldError", msg) && occursin("YamlNumber", msg))
    # @broken: a key of the sweep gives an under-typed @reference in the plot of a chart
    # or a sequence chart (on main 2026-11-20, not studied).
    name in ("chart_bar", "chart_histogram", "chart_line", "chart_scatter", "chart_strip",
             "sequencechart", "sequencechart_linear", "sequencechart_vertical") &&
        return (ev, msg) -> occursin("under-typed @reference", msg)
    # @broken: sql_update selection cell throws when re-projecting after a
    # backspace/whole-cell edit (a stale iomap `.output` and a missing
    # read_intent method); two distinct signatures.
    name == "sql_update_syntax" && return (ev, msg) ->
        occursin("FieldError(Nothing, :output)", msg) ||
        (occursin("MethodError", msg) && occursin("read_intent", msg))
    # @broken: Return on a node of a tree that no navigator holds opens its page
    # in a new tab, and the editor of the sweep has no pane tree to open it in
    # (`open_pane!` throws). A window of `run_example` has none either.
    name in ("document_tree", "system_process_tree") &&
        return (ev, msg) -> occursin("no pane tree has the focus", msg)
    nothing
end

function test_repls(; only = nothing, skip = nothing)
    @testset "Repls" begin
        for example in select_by_name(examples; only, skip)
            @testset "$(example.name)" begin
                if example.name in ("focusing", "xml")
                    # @broken: pre-existing runtime bug — walk_repl_loop hits an
                    # infinite recursion (StackOverflowError) on these two examples,
                    # which then corrupts Julia's stack state and destabilises every
                    # subsequent test in the run. @test_skip (unlike @test_broken)
                    # never runs the destructive code path, keeping the rest of the
                    # umbrella suite green.
                    @test_skip false
                else
                    test_repl(example.name, example.document, example.projection;
                              broken=repl_broken(example.name))
                end
            end
        end
    end
end

# ── text navigation ──────────────────────────────────────────────────────────

# @broken registry for the position-nav sweep. These examples are NOT skipped
# (they are text pipelines that ought to seed), but Ctrl+Home yields no initial
# selection today — either the seed reader throws or it returns nothing / a raw
# gesture. `posnav_seed_broken(name)` returns the seed-error signatures so the
# `state_count > 0` assertion is recorded @test_broken; if the seed later starts
# working the marker flips to an Unexpected Pass and must be removed.
function posnav_seed_broken(name)
    # @broken: seed reader throws — xml `::SyntaxNode` type-asserts a
    # SyntaxConcatenation; graph builds an under-typed ProjectionReferenceStep path.
    name == "xml"   && return ("SyntaxConcatenation",)
    name == "graph" && return ("under-typed @reference",)
    # @broken: seed produces no selection — Ctrl+Home returns nothing (these
    # domains have no whole-document caret seed yet) or a raw gesture.
    name in ("conversation_editor", "natural", "sequencechart_inspector", "sequencechart_pair") &&
        return ("returned nothing",)
    name == "rotating_vector" &&
        return ("returned nothing", "KeyDown instead of ReplaceSelectionOperation")
    nothing
end

# @broken registry of a state of the position-nav sweep, keyed on the message:
# `(path, message) -> Bool`, or `nothing`.
function posnav_state_broken(name)
    # @broken: the reader of a chart or a sequence chart gives an under-typed
    # @reference at its title (on main 2026-11-20, not studied).
    name in ("chart_bar", "chart_histogram", "chart_line", "chart_scatter", "chart_strip",
             "sequencechart", "sequencechart_linear", "sequencechart_vertical") &&
        return (_path, msg) -> occursin("under-typed @reference", msg)
    nothing
end

function test_position_navigations(; only = nothing, skip = nothing)
    @testset "PositionNavigation" begin
        for example in select_by_name(examples; only, skip)
            # Skip widget / layout examples and assistant — the
            # widget-to-graphics layer doesn't route keyboard events to its
            # children, so Ctrl+Home can't seed an initial selection.
            #
            # Skip the database-backed catalog / SQL examples too: their
            # projections are read-only (v1), so they map no references back and
            # Ctrl+Home can't seed a selection.
            # Skip every widget example except the editable widget_text, whose
            # content recurses through TextToGraphics and so seeds a selection.
            (startswith(example.name, "widget") && example.name != "widget_text") && continue
            # The layout cases are widgets in layouts, for the same reason.
            startswith(example.name, "layout_") && continue
            # Widget-presentation pipelines (…ToWidget → Graphics), e.g.
            # `json_widget`, `xml_widget`, the `*_catalog_widget`s, and
            # `conversation_widget`: the widget/graphics layer doesn't route
            # keyboard events to its children, so Ctrl+Home can't seed an initial
            # selection (same reason the bare widget examples above are skipped).
            endswith(example.name, "_widget") && continue
            # Every workflow example: a card of widgets for each node, or the
            # WidgetTable of a journal, for the widget-container reason as well.
            startswith(example.name, "workflow") && continue
            # `table` / `math_table`: Stage 2 made coordless keyboard routing
            # selection-only (no default-child fallback), so Ctrl+Home can no
            # longer seed an initial selection from an unselected document — the
            # bootstrap selection now comes from a click or a Tab. The other
            # examples below were already on this list for the same kind of
            # widget/graphics-keyboard-routing limitation.
            example.name in ("layout", "constraint_layout",
                             # `text_view_places`, `syntax_leaf_view`,
                             # `syntax_node_view`, `json_string_view`,
                             # `json_array_view`, `json_view_places`,
                             # `json_object_view` and `markdown_json_view` are
                             # vertical layouts of places, and `json_file_view`
                             # is a horizontal layout of two file views, here
                             # for the reason of `layout`.
                             "text_view_places", "syntax_leaf_view", "syntax_node_view",
                             "json_string_view", "json_array_view", "json_view_places",
                             "json_object_view", "json_file_view", "markdown_json_view",
                             # `chart` is a WidgetTable of charts and
                             # `chart_inspector` a WidgetSplitPane, so both are
                             # here for the widget-container reason, not a chart
                             # one — the four standalone chart examples navigate.
                             "table", "math_table", "chart", "chart_inspector",
                             # `pivot` is a bar of widgets above a WidgetTable,
                             # here for the widget-container reason as well.
                             "pivot",
                             # `research` and the studies at its stages are a card
                             # of widgets for each item, here for the
                             # widget-container reason as well.
                             "research", "research_framed", "research_grounded",
                             "research_planned", "research_contested",
                             "assistant",
                             # The tree of documents, the plan, the tree of
                             # processes and the work page are a widget tree and
                             # cards of widgets, here for the widget-container
                             # reason as well.
                             "document_tree", "work_plan", "system_process_tree",
                             "assistant_work",
                             # `fsm` is the twelve-state TCP machine. It
                             # navigates correctly — it is simply far too big
                             # for an exhaustive caret walk (tens of minutes,
                             # where every other example is seconds). The walk
                             # of `fsm_crossing` takes 1m42s and that of
                             # `fsm_alternating_bit` 4m55s.
                             # `fsm_toggle` exercises the same notation on a
                             # small machine and stays in the sweep.
                             # `fsm_diagram` and `fsm_alternating_bit_diagram`
                             # are graph pipelines, here for the
                             # widget/graphics keyboard-routing reason above.
                             "fsm", "fsm_crossing", "fsm_alternating_bit",
                             "fsm_diagram", "fsm_alternating_bit_diagram",
                             # The pane trees print through `PaneToWidget`, so
                             # they are here for the widget-container reason
                             # above: the strip and the split pane hold the
                             # content, and Ctrl+Home reaches no caret in it.
                             "pane", "empty_pane", "pane_json",
                             # `formula_report` is a Markdown page whose blocks
                             # the natural renderer stacks, here for the
                             # widget-container reason as well.
                             "formula_report",
                             "dbcatalog", "sql_syntax", "sql_table") && continue
            @testset "$(example.name)" begin
                sigs = posnav_seed_broken(example.name)
                test_position_navigation(example.name, example.document, example.projection;
                    seed_broken = sigs === nothing ? nothing : (errs -> _all_known(errs, sigs)),
                    broken = posnav_state_broken(example.name))
            end
        end
    end
end

# ── completeness: navigation reaches every enumerated caret ──────────────────

# Curated examples whose every input-domain text leaf is navigable content, so
# the subset assertion (enumerated ⊆ reachable) is meaningful.
#
# Excluded on purpose:
#   * projections that hide / reorder / wrap content (filtering, sorting,
#     word-wrapping, …);
#   * `syntax` — its *input domain* is a syntax tree carrying explicit delimiter
#     TextStrings (`.open` / `.close` / `.sep`). Plain text navigation only enters
#     `.value` content, not those decorative delimiters, so enumerating every
#     TextString over-reaches. (`json` / `text` don't hit this: their delimiters,
#     e.g. JSON quotes, are projection-added and absent from the input document.)
#     `syntax` is covered structurally by the tree-navigation completeness suite.
const _position_navigation_complete_examples = ["text", "json"]

# Every enumerated position/tree selection is reachable for `json` (including its
# placeholder insertion slot). `text` is the one exception: its default
# projection routes the block's content through `WordWrapping` — the same
# wrap/reorder the exclusion note above already flags — and the BFS never
# canonicalizes a reached state to the ground truth's raw
# `.elements[1].elements[1].content{…}` path, so every position enumerated in that
# field comes back unreached. Cause not investigated further.
_complete_unreached_broken(name) =
    name == "text" ? (s -> startswith(s, ".elements[1].elements[1].content{")) : nothing

function test_position_navigations_complete(; only = nothing, skip = nothing)
    @testset "PositionNavigationComplete" begin
        for example in select_by_name(examples; only, skip)
            example.name in _position_navigation_complete_examples || continue
            test_position_navigation(example.name, example.document, example.projection;
                check_reaches_all=true,
                unreached_broken=_complete_unreached_broken(example.name))
        end
    end
end

# ── tree navigation ──────────────────────────────────────────────────────────

# @broken registry for the tree-nav sweep: name -> the error signatures its walk
# is known to produce. `nothing` means "expected clean".
function tree_broken(name)
    # @broken: the tree-nav walk re-projects into a stale iomap whose `.output`
    # is nothing on these syntax-tree domains. plan/pending/simplest-syntax-document.md
    name in ("focusing", "formula", "julia", "markdown", "markdown_rendered") &&
        return ("FieldError(Nothing, :output)",)
    # @broken: xml tree selections route through an XmlElementToSyntaxNode
    # ProjectionReferenceStep the reader cannot resolve, and the block container's
    # `::SyntaxNode` type-assert trips on the SyntaxConcatenation.
    name == "xml" && return ("ProjectionReferenceStep", "SyntaxConcatenation")
    nothing
end

function test_tree_navigations(; only = nothing, skip = nothing)
    # Only examples whose root projects to a SyntaxNode (not a lone leaf)
    # support tree navigation — Ctrl+Alt+Home must produce a result.
    @testset "TreeNavigation" begin
        for example in select_by_name(examples; only, skip)
            (startswith(example.name, "widget") && example.name != "widget_text") && continue
            example.name in ("layout",
                             "assistant",
                             "text", "text_with_image", "graphics_image",
                             "lazy", "lazy_bidirectional") && continue
            @testset "$(example.name)" begin
                result = explore_tree_selections(example.document, example.projection)
                known = tree_broken(example.name)
                if result.state_count == 0 && !isempty(result.errors) &&
                   occursin("seed gesture", result.errors[1])
                    @info "[$(example.name)] skipped — no tree navigation support"
                elseif known !== nothing && _all_known(result.errors, known)
                    # @broken: see tree_broken above for the root cause per example.
                    @test_broken isempty(result.errors)
                    # xml errors on every state, so it reaches none — mark the
                    # count broken too; the others still explore some states.
                    if result.state_count == 0
                        @test_broken result.state_count > 0
                    else
                        @test result.state_count > 0
                    end
                else
                    for e in result.errors
                        @warn "[$(example.name)] $e"
                    end
                    @test isempty(result.errors)
                    @test result.state_count > 0
                end
            end
        end
    end
end

# ── completeness: navigation reaches every enumerated whole-element selection ─

# Examples whose every structural selection is enumerable as ground truth.
# `syntax` is a *native* SyntaxDocument tree, so the `is_node = SyntaxDocument`
# predicate reproduces the Alt+arrow-reachable set exactly. `json` is
# projected *to* syntax, so it uses a projection-aware enumerator instead
# (selected automatically by document type via `_default_tree_collector`).
# xml / math still expose no tree navigation in this harness (Ctrl+Alt+Home
# yields no selection).
const _tree_navigation_complete_examples = ["syntax", "json"]

function test_tree_navigations_complete(; only = nothing, skip = nothing)
    @testset "TreeNavigationComplete" begin
        for example in select_by_name(examples; only, skip)
            example.name in _tree_navigation_complete_examples || continue
            # The enumerator is chosen by document type via _default_tree_collector
            # (native syntax → is_node predicate; json / ned → projection-aware).
            test_tree_navigation(example; check_reaches_all=true,
                unreached_broken=_complete_unreached_broken(example.name))
        end
    end
end

# ── typein ───────────────────────────────────────────────────────────────────

function test_typeins(; only = nothing, skip = nothing)
    @testset "Typeins" begin
        # The walk builds input-domain cursor targets by field/index name and
        # anchors them at the right slot for each domain's selection convention,
        # including document-domain `TextString` (e.g. `SyntaxLeaf.value`) and
        # `TextBlock` (e.g. `BookParagraph.content`). Domains whose projection has
        # no string-edit reader (sorting/primitive/object) are covered elsewhere.
        #
        # Every character boundary of every string is typed at (`positions=:all`,
        # the default): ~2200 cursor positions over these six examples, half a
        # minute. `test_typein(ex; positions=:ends)` buys the time back if that
        # ever stops being worth it.
        for name in select_by_name(("json", "text", "xml", "book", "syntax"); only, skip)
            idx = findfirst(e -> e.name == name, examples)
            idx === nothing && continue
            ex = examples[idx]
            @testset "$(ex.name)" begin
                test_typein(ex)
            end
        end
    end
end

# ── click roundtrip ──────────────────────────────────────────────────────────

# @broken registry for the click-roundtrip sweep: name -> the error signatures
# its clicks are known to produce (passed to `test_click_roundtrip`'s `broken`).
function click_broken(name)
    # @broken: clicking inside the formula grid produces no ReplaceSelection
    # operation (the grid cell has no text-cursor reader yet).
    name == "formula" && return ("produced no ReplaceSelectionOperation",)
    nothing
end

"""
    test_click_roundtrips(; only = nothing, skip = nothing)

Run `test_click_roundtrip` against every example that produces a
`TextToGraphicsIoMap` somewhere in its pipeline. Examples whose pipeline
does not include a `TextToGraphics` step (pure widget / table / graphics
chains) are skipped with a warning.
"""
function test_click_roundtrips(; only = nothing, skip = nothing)
    @testset "ClickRoundtrips" begin
        for example in select_by_name(examples; only, skip)
            # Skip examples whose top-level pipeline does not feed a
            # TextToGraphics step (handled by other readers entirely).
            # Skip:
            #   - widget/layout/table/tooltip/files/assistant: no
            #     TextToGraphics at the top, MouseClick is consumed elsewhere
            #   - xml/filesystem/graphics_image: no selection model on output yet
            #   - book/conversation/object/math/julia/line_numbering/word_wrapping:
            #     domain projections do not yet propagate selection through every
            #     intermediate cell so the cursor does not always re-render; see
            #     plan/pending/json-navigation-and-clicks.md §3 (out of scope)
            startswith(example.name, "widget") && continue
            startswith(example.name, "layout_") && continue
            example.name in ("filesystem", "xml", "table", "math_table", "pivot",
                              "graphics_image", "layout", "tooltip",
                              "files", "assistant",
                              "book", "object",
                              "math", "julia",
                              "line_numbering", "word_wrapping",
                              # pre-existing: CollectionToSyntax lacks
                              # read_intent; tracked in
                              # plan/pending/fix-selection-tests.md
                              "collection", "reversing", "filtering",
                              "sorting",
                              # pre-existing: on the multi-line nested SELECT a
                              # click lands one-to-two lines off the rendered
                              # caret (dy exceeds the one-band slack); a click-to-
                              # position accuracy gap in the nested layout, tracked
                              # separately from the selection-map typing.
                              "sql_nested_syntax",
                              # the FSM notation prints thousands of characters,
                              # and a click reads the whole text (about a
                              # second), so a click per character takes hours;
                              # its navigation sweeps cover the carets.
                              "fsm", "fsm_toggle", "fsm_crossing", "fsm_alternating_bit") && continue
            @testset "$(example.name)" begin
                # A fresh document, as the navigation sweep below: a walk before this
                # one, such as the repl sweep, edits the cached `example.document`.
                test_click_roundtrip(example.name, example.make_document(), example.make_projection();
                                     broken=click_broken(example.name))
            end
        end
    end
end


# ── keyboard nav invariants ──────────────────────────────────────────────────

# @broken: the leftward walk visits fewer carets than the rightward one
# (`:same_length`) and does not arrive back at the start (`:left_reaches_start`).
# No example is known to.
const NAV_LEFT_WALK_STALLS = ()

# @broken: the rightward walk ends somewhere other than where Ctrl+End lands
# (`:right_reaches_end`). No example is known to.
const NAV_RIGHT_WALK_MISSES_END = ()

# @broken: right and left visit a different number of carets (`:same_length`)
# and the rightward walk does not end where Ctrl+End lands
# (`:right_reaches_end`); the leftward walk still lands correctly where
# Ctrl+Home does (`:left_reaches_start` passes). Cause not investigated.
const NAV_LENGTH_AND_RIGHT_END_MISMATCH = ("json", "json_sorted")

# @broken: neither direction moves past its seed caret — both walks have a
# single path entry, so the per-direction `length(result.paths) > 1` check
# fails for `:moved_right` and `:moved_left`. Cause not investigated.
const NAV_STUCK_AT_SEED = ("json_insertion",)

# @broken: these examples cannot complete a walk at all — the seed gesture or a
# reader throws partway through. Pre-existing and unrelated to navigation
# direction (they surface as uncaught errors before the walk can proceed).
# @broken: the reader of a chart or a sequence chart gives an under-typed @reference
# at its title, so the walk of each direction ends with an error (on main
# 2026-11-20, not studied).
const NAV_WALK_THROWS = Dict{String, Tuple{Vararg{Symbol}}}(
    name => (:walk_right, :walk_left)
    for name in ("chart_bar", "chart_histogram", "chart_line", "chart_scatter", "chart_strip",
                 "sequencechart", "sequencechart_linear", "sequencechart_vertical"))

# The invariants a given example is known to fail, for `test_text_navigation_invariants`.
# A bare `test_text_navigation_invariants(example)` runs unannotated and will report the
# known failures above as plain `Fail`s; pass `broken=get_navigation_broken(example.name)`
# to see it the way the sweep does.
function get_navigation_broken(name)
    broken = Symbol[]
    append!(broken, get(NAV_WALK_THROWS, name, ()))
    name in NAV_LEFT_WALK_STALLS && append!(broken, (:same_length, :left_reaches_start))
    name in NAV_RIGHT_WALK_MISSES_END && push!(broken, :right_reaches_end)
    name in NAV_LENGTH_AND_RIGHT_END_MISMATCH && append!(broken, (:same_length, :right_reaches_end))
    name in NAV_STUCK_AT_SEED && append!(broken, (:moved_right, :moved_left))
    broken
end

function test_text_navigation_invariants_all(; only = nothing, skip = nothing)
    @testset "TextNavInvariants" begin
        for example in select_by_name(examples; only, skip)
            # Skip:
            #   - widget/layout/table/tooltip/files/assistant: no
            #     TextToGraphics at the top, MouseClick is consumed elsewhere
            #   - xml/filesystem/graphics_image: no selection model on output yet
            #   - book/conversation/object/math/julia/line_numbering/word_wrapping:
            #     domain projections do not yet propagate selection through every
            #     intermediate cell so the cursor does not always re-render; see
            #     plan/pending/json-navigation-and-clicks.md §3 (out of scope)
            startswith(example.name, "widget") && continue
            startswith(example.name, "layout_") && continue
            example.name in ("filesystem", "xml", "table", "math_table", "pivot",
                              "graphics_image", "layout", "tooltip",
                              "files", "assistant",
                              "book", "object",
                              "math", "julia",
                              "line_numbering", "word_wrapping",
                              # pre-existing: CollectionToSyntax lacks
                              # read_intent; tracked in
                              # plan/pending/fix-selection-tests.md
                              "collection", "reversing", "filtering",
                              "sorting",
                              # pre-existing: the rightward walk revisits a
                              # projection-introduced (`ProjectionReferenceStep`)
                              # caret, so it is not a chain — an unmarkable
                              # `result.cycle === nothing` failure, not a walk
                              # error. Tracked with the introduced-token-caret work.
                              "sql_nested_syntax",
                              # the FSM example prints 4432 characters, and a walk
                              # prints the whole text again for each of them (half
                              # an hour); the walk of fsm_crossing takes 1m15s and
                              # that of fsm_alternating_bit 3m37s. fsm_toggle walks
                              # the same notation.
                              "fsm", "fsm_crossing", "fsm_alternating_bit") && continue
            @testset "$(example.name)" begin
                # Walk a FRESH document, not the cached `example.document`: the
                # repl sweep mutates the shared instance in place, and a mutated
                # doc changes the caret walk enough to flip a `@test_broken`
                # left/right-stall marker into an Unexpected Pass. A fresh build
                # matches the isolated behaviour the markers were calibrated on.
                test_text_navigation_invariants(example.name, example.make_document(),
                                         example.make_projection(); broken=get_navigation_broken(example.name))
            end
        end
    end
end


# ── a click reaches the innermost part ───────────────────────────────────────

# The known failures of the click test of the examples, by signature, as
# `find_part_click_mark` takes them; `_CATALOG_CLICK_MARKS` says the form. Each
# comment names the cause. Enumerate them with `grep "@click-broken"`.
const _EXAMPLE_CLICK_MARKS = (
    # @click-broken a plain click on a text that is no control does nothing: the view
    #   maps the point to no part, or to the part that was selected, such as a badge in
    #   the title of a card or a text that a view computes
    :plain_does_nothing => (
        "assistant_work", "filesystem_widget", "research", "research_contested",
          "research_framed", "research_grounded", "research_planned",
          "sequencechart_inspector", "system_process_tree", "widget", "widget_card",
          "widget_collapsible_card", "widget_disabled", "widget_focus", "widget_offered",
          "widget_select", "widget_shell", "widget_split_pane", "widget_title_pane",
          "widget_toggle_group", "widget_tooltip", "work_plan", "workflow",
          "workflow_complete", "workflow_elements", "workflow_explored", "workflow_goal",
          "workflow_open_decision", "workflow_recorded", "workflow_steps",
          "workflow_substeps",
    ),
    # @click-broken the caret of a plain click lies outside the innermost part that drew
    #   the text
    :plain_caret_outside => (
        "formula", "formula_queue",
    ),
    # @click-broken an Alt+click on a text gives a whole part and no caret, because the
    #   view draws the text from a value that no field holds, such as a label that the
    #   view computes, a tick of an axis or a glyph that a view adds
    :alt_no_caret => (
        "assistant_work", "chart", "chart_inspector", "filesystem", "math_table",
          "natural", "pivot", "sequencechart_inspector", "sequencechart_pair", "syntax",
          "widget", "widget_card", "widget_collapsible_card", "widget_disabled",
          "widget_offered", "widget_radio_group", "widget_select", "widget_shell",
          "widget_split_pane", "widget_title_pane", "widget_toggle", "widget_tooltip",
          "work_plan",
    ),
    # @click-broken the caret of an Alt+click lies outside the innermost part that drew
    #   the text
    :alt_caret_outside => (
        "document_tree", "formula", "formula_queue", "system_process_tree", "widget",
          "widget_tabbed_pane", "work_plan",
    ),
    # @click-broken the caret of an Alt+click has no drawn image, because the forward
    #   map of the view takes no caret in that text
    :alt_caret_not_drawn => (
        "formula_report", "pivot", "widget", "widget_text", "widget_textarea",
          "workflow_goal",
    ),
    # @click-broken the caret of an Alt+click is drawn off the character under the point
    :alt_caret_off => (
        "graphics_image", "json", "json_insertion", "json_sorted", "natural",
    ),
    # @click-broken an Alt+double click selects a part around the innermost part that
    #   drew the point, because the view names a whole row, card or page there
    :double_outside => (
        "document_tree", "graph", "graphics_image", "json", "json_sorted",
          "layout_fill_in_scroll_area", "layout_row_edge", "layout_rows_in_slot_and_page",
          "layout_scroll_area_in_page", "layout_shares", "layout_text_above_table",
          "natural", "rotating_vector", "syntax", "system_process_tree", "widget",
          "widget_split_pane", "widget_tabbed_pane", "widget_title_pane", "work_plan",
          "workflow_recorded",
    ),
    # @click-broken an Alt+double click selects a part that does not hold the caret of
    #   the Alt+click
    :double_not_caret_part => (
        "filesystem", "filtering", "pivot", "sorting",
    ),
    # @click-broken a whole part that a view drew shows no ring or band when an
    #   Alt+double click selects it, because a part that a projection step names draws
    #   no mark (the plan "a projection step evaluates to what it names")
    :double_not_drawn => (
        "chart", "chart_inspector", "filtering", "formula_queue", "graph",
          "layout_fill_in_scroll_area", "layout_row_edge", "layout_rows_in_slot_and_page",
          "layout_scroll_area_in_page", "layout_shares", "layout_text_above_table",
          "natural", "pivot", "sequencechart_inspector", "sequencechart_pair", "sorting",
          "widget", "widget_menu", "widget_menu_item", "widget_offered",
          "widget_scroll_pane", "widget_shell", "widget_split_pane", "widget_tabbed_pane",
          "widget_table_frozen", "widget_toolbar", "widget_toolbar_item",
          "widget_transform_pane",
    ),
    # @click-broken a move names another part than the Alt+double click selects, because
    #   the view names the part under the pointer by a rule of its own, such as a scroll
    #   bar or the edge of a column of a data frame, which have no part in the view
    :move_differs => (
        "assistant_work", "chart_inspector", "filesystem", "graph",
          "layout_fill_in_scroll_area", "layout_rows_in_slot_and_page",
          "layout_scroll_area_in_page", "layout_text_above_table", "pivot", "research",
          "research_contested", "research_framed", "research_grounded", "research_planned",
          "sequencechart_inspector", "syntax", "widget", "widget_disabled", "widget_focus",
          "widget_offered", "widget_scroll_pane", "widget_split_pane",
          "widget_tabbed_pane", "widget_table_frozen", "widget_title_pane",
          "widget_toggle_group", "work_plan", "workflow_journal",
    ),
    # @click-broken the document has no forward image in the window, so the walk presses
    #   no element
    :no_image => (
        "assistant", "book", "chart_bar", "chart_histogram", "chart_line", "chart_scatter",
          "chart_strip", "conversation_editor", "conversation_widget", "files", "focusing",
          "fsm_alternating_bit_diagram", "fsm_diagram", "math", "sequencechart",
          "sequencechart_linear", "sequencechart_vertical", "text_filtering",
          "text_highlighting",
    ),
)

# The groups of the parts of the click test of the examples, by the start of a name,
# each about ten minutes of a walk in a process alone (2026-11-26). One more part takes
# every other example, so a new example has its part.
const _EXAMPLE_CLICK_GROUPS = (
    ("fsm",),
    ("formula",),
    ("research", "workflow"),
    ("natural", "mixed", "json", "graphics", "xml"),
)

"""
    get_example_domain(name) -> String

The domain of an example by its name: the word before the first `_`, such as `json` for
`json_sorted`.
"""
get_example_domain(name::AbstractString) = String(first(split(name, '_')))

"""
    make_example_walk_parts(walk, title; items = examples, level = :fast, limit = 0)
        -> Vector{TestPart}

The parts of `walk`, a walk over the examples `items` that takes `only`, one for each
domain of the examples ([`get_example_domain`](@ref)). The part `title(json)` runs
`walk(; only = r"^json(_|\$)")`. So a change in one domain chooses the part of its domain
of each walk, and a new example gets a part with no change here.
"""
function make_example_walk_parts(walk, title::AbstractString; items = examples, level::Symbol = :fast,
                                 limit::Real = 0)
    domains = sort!(unique(get_example_domain(example.name) for example in items))
    [TestPart(() -> walk(; only = Regex("^" * domain * "(_|\$)")); name = "$title($domain)", level, limit)
     for domain in domains]
end

"""
    make_example_click_parts() -> Vector{TestPart}

The parts of the suite that run [`test_part_clicks`](@ref): one for each group of
`_EXAMPLE_CLICK_GROUPS`, and one for every other example.
"""
function make_example_click_parts()
    pattern(starts) = Regex("^(" * join(starts, "|") * ")")
    parts = [TestPart(() -> test_part_clicks(; only = pattern(group));
                      name = "test_part_clicks($(join(group, ", ")))", level = :slow, limit = 1800)
             for group in _EXAMPLE_CLICK_GROUPS]
    others = pattern(Iterators.flatten(_EXAMPLE_CLICK_GROUPS))
    push!(parts, TestPart(() -> test_part_clicks(; skip = others);
                          name = "test_part_clicks(other examples)", level = :slow, limit = 1800))
    parts
end

"""
    test_part_clicks(; only = nothing, skip = nothing)

The click test (`test_part_click`) over each example: a plain click, an Alt+click,
an Alt+double click and a move on each drawn element reach the innermost part, with
the known failures of this file. The suite runs it in parts, each over a group of
examples, so each part ends in its limit.
"""
function test_part_clicks(; only = nothing, skip = nothing)
    @testset "PartClicks" begin
        for example in select_by_name(examples; only, skip)
            @testset "$(example.name)" begin
                test_part_click(example; broken = find_part_click_mark(_EXAMPLE_CLICK_MARKS, example.name))
            end
        end
    end
end

# ── JSON content clicks ──────────────────────────────────────────────────────

function test_json_content_clicks_clean_all()
    @testset "JsonContentClicksClean" begin
        for name in ("json", "json_sorted")
            ex = examples[findfirst(e -> e.name == name, examples)]
            test_json_content_clicks_clean(ex.name, ex.document, ex.projection)
        end
    end
end
