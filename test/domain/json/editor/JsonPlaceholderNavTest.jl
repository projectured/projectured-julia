# ═══════════════════════════════════════════════════════════════════════════
# test/editor/JsonPlaceholderNavTest.jl
#
# Pins the JSON authoring-placeholder behaviour across the full graphics pipeline:
#   * Ctrl+Space toggles a text (character) cursor ⇄ a whole-element (structural)
#     selection, both ways;
#   * the empty JsonInsertion buffer is reachable by navigation (so it can be
#     typed into), and Ctrl+Space on it selects the whole insertion and back;
#   * a JsonInsertion / JsonNothing value is navigable and structurally selectable
#     in context.
#
# The position / tree completeness sweeps (umbrella) already assert reachability of
# every enumerated caret/tree selection; this file pins the specific gestures and
# the JsonNothing case (which is not present in `json_example`).
# ═══════════════════════════════════════════════════════════════════════════

using ProjecturedJSON.JsonModule: JsonArray, JsonInsertion, JsonNothing, JsonNull, JsonNumber,
    JsonObject, JsonString
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: CompoundOperation, ReplaceSelectionOperation, evaluate_operation
using ProjecturedKernel.ProjectionModule: print_document, read_intent
using ProjecturedKernel.ReferenceModule: ConcreteReference, EmptyReference,
    FieldReferenceStep, RangeReferenceStep, strip_reference_types
using ProjecturedKernel.SelectionModule: clear_selection!, set_selection!

_jpn_str(p) = string(strip_reference_types(p))
const _JPN_CS       = KeyDown(:space, ModifierKeys(ctrl=true); time = 0.0)
const _JPN_CTRL_END = KeyDown(:end, ModifierKeys(ctrl=true); time = 0.0)
const _JPN_CTRL_HOME = KeyDown(:home, ModifierKeys(ctrl=true); time = 0.0)
const _JPN_CTRL_A   = KeyDown(:a, ModifierKeys(ctrl=true); time = 0.0)
const _JPN_RIGHT    = KeyDown(:right, ModifierKeys(); time = 0.0)
const _JPN_BACKSPACE = KeyDown(:backspace, ModifierKeys(); time = 0.0)

# Press `keys` one after the other on `editor`, as the window does: each key is read
# against the print of the document that the key before it left.
function _press_jpn_keys!(editor, projection, keys)
    for key in keys
        iomap = print_document(projection, editor.document)
        operation = read_intent(projection, nothing, Intent(key), iomap).operation
        operation === nothing || evaluate_operation(editor, operation)
    end
    print_document(projection, editor.document)
    editor.document
end

function test_json_placeholder_navigation()
@testset "json placeholder nav & Ctrl+Space" begin
    proj = make_json_projection_example()

    @testset "Ctrl+Space toggles text ⇄ structural" begin
        doc = make_json_document_example()
        clear_selection!(doc); io = print_document(proj, doc)
        seed = read_intent(proj, nothing, Intent(_JPN_CTRL_END), io).operation
        @test seed isa ReplaceSelectionOperation                       # a text cursor
        set_selection!(doc, seed.path); io = print_document(proj, doc)
        s = read_intent(proj, nothing, Intent(_JPN_CS), io).operation                             # → structural
        @test s isa ReplaceSelectionOperation
        @test strip_reference_types(s.path) isa EmptyReference     # ∅ (whole root)
        set_selection!(doc, s.path); io = print_document(proj, doc)
        t = read_intent(proj, nothing, Intent(_JPN_CS), io).operation                             # → text
        @test t isa ReplaceSelectionOperation
        @test !(strip_reference_types(t.path) isa EmptyReference)  # a cursor again
    end

    @testset "Ctrl+Space toggles a lone leaf value (inherited from the syntax layer)" begin
        # A single-leaf JSON document — not nested in an object — toggles between a
        # text cursor and a whole-element (∅) selection exactly like the root above.
        # This is the syntax-layer leaf gesture (`@gestures SyntaxLeaf`) reaching JSON
        # purely through the backward selection map, so it needs no JSON-specific reader.
        # JsonNothing (an authoring placeholder with a projection-introduced label) is
        # included — it is the case the editor most needs the toggle for.
        for doc in (JsonNull(), JsonString("hi"), JsonNumber(5), JsonNothing())
            clear_selection!(doc); io = print_document(proj, doc)
            seed = read_intent(proj, nothing, Intent(_JPN_CTRL_END), io).operation
            @test seed isa ReplaceSelectionOperation                       # a text cursor
            set_selection!(doc, seed.path); io = print_document(proj, doc)
            s = read_intent(proj, nothing, Intent(_JPN_CS), io).operation                             # → structural
            @test s isa ReplaceSelectionOperation
            @test strip_reference_types(s.path) isa EmptyReference     # ∅ (whole leaf)
            set_selection!(doc, s.path); io = print_document(proj, doc)
            t = read_intent(proj, nothing, Intent(_JPN_CS), io).operation                             # → text again
            @test t isa ReplaceSelectionOperation
            @test !(strip_reference_types(t.path) isa EmptyReference)  # a cursor again
        end
    end

    @testset "Ctrl+A selects the whole document" begin
        # No part of the syntax holds the range of the whole text that the text table
        # answers, so the syntax table answers: the root node, as Ctrl+Alt+Home
        # selects it, also from a caret inside a nested value.
        ctrl_a = KeyDown(:a, ModifierKeys(ctrl=true); time = 0.0)
        nested = first(filter(s -> occursin("entries[1].", _jpn_str(s)),
                              collect_position_selections(make_json_document_example())))
        for (doc, caret) in ((make_json_document_example(), nothing),
                             (make_json_document_example(), nested),
                             (JsonString("hi"), nothing))
            clear_selection!(doc); io = print_document(proj, doc)
            caret === nothing && (caret = read_intent(proj, nothing, Intent(_JPN_CTRL_END), io).operation.path)
            set_selection!(doc, caret); io = print_document(proj, doc)
            selected = read_intent(proj, nothing, Intent(ctrl_a), io).operation
            @test selected isa ReplaceSelectionOperation
            @test strip_reference_types(selected.path) isa EmptyReference
        end
    end

    @testset "an empty number takes Ctrl+A, and the next digit is its value" begin
        eight = KeyPress('8', "8", ModifierKeys(); time = 0.0)
        for (document, keys) in ((JsonNumber(42), [_JPN_CTRL_A, eight, _JPN_BACKSPACE, _JPN_CTRL_A]),
                                 (JsonNumber(nothing), [_JPN_CTRL_END, _JPN_CTRL_A]),
                                 (JsonNumber(nothing), [_JPN_CTRL_HOME, _JPN_CTRL_A]))
            clear_selection!(document)
            editor = (; document)
            _press_jpn_keys!(editor, proj, vcat([_JPN_CTRL_END], keys))
            @test document.value === nothing
            _press_jpn_keys!(editor, proj, [eight])
            @test document.value == 8
            _press_jpn_keys!(editor, proj, [_JPN_CTRL_A, _JPN_BACKSPACE, _JPN_CTRL_A, _JPN_BACKSPACE])
            @test document.value === nothing
        end
    end

    @testset "a selection inside the hint of an empty value is a selection of the document" begin
        # The hint has letters on the screen, and the value has none.
        extensions = [KeyDown(name, ModifierKeys(; shift = true, ctrl); time = 0.0)
                      for name in (:left, :right, :home, :end) for ctrl in (false, true)]
        for (make_document, place) in ((() -> JsonNumber(nothing), "value{3}"),
                                       (() -> JsonString(""), "value{3}"),
                                       (() -> JsonArray(JsonNumber(nothing)), "value{3}"),
                                       (() -> JsonArray(JsonString("")), "value{0}"),
                                       (() -> JsonObject("" => JsonNumber(5)), "key{3}")),
            extension in extensions

            editor = (; document = make_document())
            clear_selection!(editor.document)
            _press_jpn_keys!(editor, proj, [_JPN_CTRL_HOME])
            for _ in 1:60
                occursin(place, _jpn_str(editor.document.selection)) && break
                _press_jpn_keys!(editor, proj, [_JPN_RIGHT])
            end
            @test occursin(place, _jpn_str(editor.document.selection))
            @test _press_jpn_keys!(editor, proj, [extension, extension]) === editor.document
        end
    end

    @testset "empty insertion buffer: navigable + Ctrl+Space selects the whole insertion" begin
        doc = make_json_document_example()
        buf = only(filter(s -> occursin("entries[8].value.value{0}", _jpn_str(s)),
                          collect_position_selections(doc)))
        # The empty buffer caret is reachable by navigation (so it can be typed into).
        @test _jpn_str(buf) in explore_position_selections(doc, proj).visited
        # Ctrl+Space on it selects the whole JsonInsertion, and toggles back to it.
        clear_selection!(doc); set_selection!(doc, buf); io = print_document(proj, doc)
        sel = read_intent(proj, nothing, Intent(_JPN_CS), io).operation
        @test sel isa ReplaceSelectionOperation
        @test _jpn_str(sel.path) == ".entries[8].value"
        set_selection!(doc, sel.path); io = print_document(proj, doc)
        back = read_intent(proj, nothing, Intent(_JPN_CS), io).operation
        @test back isa ReplaceSelectionOperation
        @test _jpn_str(back.path) == ".entries[8].value.value{0}"
    end

    @testset "JsonInsertion is structurally (tree) selectable in context" begin
        doc = make_json_document_example()
        @test ".entries[8].value" in explore_tree_selections(doc, proj).visited
    end

    @testset "JsonNothing is navigable + structurally selectable in context" begin
        doc = JsonObject("x" => JsonNothing())
        pr = make_json_projection_example()
        # Every enumerated character position stays reachable (the placeholder does
        # not strand navigation).
        enump = Set(_jpn_str(s) for s in collect_position_selections(doc))
        @test issubset(enump, explore_position_selections(doc, pr).visited)
        # The JsonNothing value itself is a reachable whole-element (tree) selection.
        @test ".entries[1].value" in explore_tree_selections(doc, pr).visited
    end

    @testset "JsonNothing label is char-navigable via ProjectionReferenceStep steps" begin
        # A bare `empty json` placeholder: the cursor steps through its display label
        # (each position a projection-introduced caret), like every literal leaf.
        reached = explore_position_selections(JsonNothing(), make_json_projection_example()).visited
        @test length(reached) == length("empty json") + 1          # 11 caret positions
        @test all(occursin("SyntaxLeaf.value", s) for s in reached) # all on the introduced label
    end

    @testset "type-to-replace fills a placeholder from any caret" begin
        # The `empty json` label is a prompt, not editable content: a printable key
        # creates the corresponding document whether the caret is a text cursor on
        # the label or a whole-element (∅) selection. (`{` → object here; the other
        # create keys route the same way.)
        for seed in (:text, :struct)
            doc = JsonNothing(); clear_selection!(doc); io = print_document(proj, doc)
            if seed === :text
                s = read_intent(proj, nothing, Intent(_JPN_CTRL_END), io).operation   # a cursor on the label
                set_selection!(doc, s.path)
            else
                set_selection!(doc, EmptyReference())
            end
            io = print_document(proj, doc)
            op = read_intent(proj, nothing, Intent(KeyPress('{', "{", ModifierKeys(); time = 0.0)), io).operation
            @test op isa CompoundOperation      # a create op, not a dead label edit / nothing
        end
    end

    @testset "an insertion commits (Enter) / cancels (Escape) with a value cursor" begin
        # After typing into a JsonInsertion the selection is a `value{k}` cursor — the
        # normal state. Enter must still commit and Escape must still abort; a caret in
        # the text must not swallow either (it did, via TextToGraphics returning the raw
        # key into the operation slot).
        vpath = ConcreteReference(FieldReferenceStep("value"),
                    ConcreteReference(RangeReferenceStep(6, 6), EmptyReference()))
        ins = JsonInsertion("object"); clear_selection!(ins); set_selection!(ins, vpath)
        io = print_document(proj, ins)
        @test read_intent(proj, nothing, Intent(KeyPress('\n'; time = 0.0)), io).operation isa CompoundOperation
        @test read_intent(proj, nothing, Intent(KeyDown(:escape, ModifierKeys(); time = 0.0)), io).operation isa CompoundOperation
    end
end
end
