# The transcript is READ, not written. This file holds the two halves of that:
# a click names the PART it landed in, and an edit that reaches the transcript is
# declined.
#
# Naming the part is what makes a copy possible. The clipboard copies what the
# selection names, so a selection that could only say "somewhere in this
# conversation" could only ever copy the whole conversation.

using ProjecturedConversationExample: ProjecturedConversationExample
using ProjecturedExample: paths
using ProjecturedJulia.JuliaModule: JuliaIdentifier
using ProjecturedKernel.CellModule: Cell, ReactiveCell
using ProjecturedKernel.DocumentModule: copy_document
using ProjecturedKernel.EventModule: KeyDown, ModifierKeys
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: CompoundOperation, ReplaceReferencedValueOperation,
    ReplaceSelectionOperation, ToggleCollapseOperation, evaluate_operation
using ProjecturedKernel.ProjectionModule: PrinterContext, map_reference_backward,
    map_reference_forward, print_document, read_intent
using ProjecturedKernel.ReferenceModule: ConcreteReference, EmptyReference,
    FieldReferenceStep, RangeReferenceStep, Reference, evaluate_reference,
    get_reference_steps, strip_reference_types
using ProjecturedKernel.SelectionModule: clear_selection!, replace_selection!
using ProjecturedPlatform.ClipboardModule: ClipboardSlice, ClipboardSliceToAnyProjection
using ProjecturedPlatform.ConversationModule: ConversationConversation, ConversationNote,
    ConversationPart, ConversationSettings, ConversationTheme, ConversationToWidget,
    ConversationTurn, EvaluatorForm, ReplaceConversationFoldOperation,
    ToggleEvaluatorSectionOperation, compute_transcript_walk, get_evaluation_section_labels,
    get_evaluation_title, make_conversation_row, make_conversation_thinking_part,
    make_evaluator_arguments_text, make_evaluator_result_text
using ProjecturedPlatform.DomainModule: accepts_pasted_document, accepts_pasted_text
using ProjecturedPlatform.FocusModule: compute_selection_walk
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsRect, GraphicsText,
    GraphicsTheme, GraphicsViewport
using ProjecturedPlatform.PrimitiveModule: PrimitiveString, ReplaceNumberRangeOperation,
    ReplaceStringRangeOperation
using ProjecturedPlatform.ProjectionAlgebraModule: RecursiveProjection
using ProjecturedPlatform.SettingsModule: get_settings_group!, make_settings
using ProjecturedPlatform.StyleModule: Appearance, AppearanceScale, FixedMeasure,
    get_scaled_theme!, get_theme_defaults
using ProjecturedPlatform.TextModule: TextBlock, get_flat_string
using ProjecturedPlatform.WidgetModule: WidgetCard, WidgetLabel

const _TRANSCRIPT_MEASURE = FixedMeasure(10, 15, 5, 0)

function _transcript_render()
    doc = ProjecturedConversationExample.make_conversation_document_example()
    proj = ProjecturedConversationExample.make_conversation_widget_projection_example(
        measure = _TRANSCRIPT_MEASURE)
    (doc, proj, print_document(proj, proj, doc, PrinterContext()))
end

# The text of every GraphicsText under a printed tree, through cells, canvases
# and viewports.
function _transcript_texts(node, out = String[])
    node isa ReactiveCell && return _transcript_texts(node[], out)
    node isa GraphicsText && (push!(out, String(node.text)); return out)
    for field in (:elements, :content)
        hasproperty(node, field) || continue
        value = getproperty(node, field)
        value isa ReactiveCell && (value = value[])
        if value isa AbstractVector
            for child in value
                _transcript_texts(child, out)
            end
        elseif value !== nothing && !(value isa AbstractString)
            _transcript_texts(value, out)
        end
    end
    out
end

# Every fold a scan of the left edge produces: each distinct operation a header
# click answers with, in the order the scan meets them.
function _scan_folds(proj, io)
    found = Any[]
    for y in 2:2:900, x in 16:6:120
        op = try
            read_intent(proj, nothing, Intent(MouseClick(:left, x, y; time = 0.0)), io).operation
        catch
            nothing
        end
        op isa Union{ToggleCollapseOperation,ToggleEvaluatorSectionOperation,
                     ReplaceConversationFoldOperation} || continue
        any(q -> q === op || (typeof(q) == typeof(op) && _same_fold(q, op)), found) || push!(found, op)
    end
    found
end
_same_fold(a::ToggleCollapseOperation, b::ToggleCollapseOperation) = a.target === b.target
_same_fold(a::ReplaceConversationFoldOperation, b::ReplaceConversationFoldOperation) =
    a.node === b.node && a.field === b.field
_same_fold(a::ToggleEvaluatorSectionOperation, b::ToggleEvaluatorSectionOperation) =
    a.form === b.form && a.section === b.section

# `turns[i].parts[j]`, the shape a click on a part must produce.
_part_path(i::Int, j::Int) =
    ConcreteReference(FieldReferenceStep("turns"),
        ConcreteReference(RangeReferenceStep(i - 1, i),
            ConcreteReference(FieldReferenceStep("parts"),
                ConcreteReference(RangeReferenceStep(j - 1, j), EmptyReference()))))

# Every distinct selection a vertical scan produces, down four columns: a part's
# body starts past its card's padding and its chevron column, and a section of
# an evaluation sits further in than a paragraph.
function _scan_selections(proj, io)
    found = Any[]
    for y in 2:2:600, x in (40, 70, 100, 130)
        op = try
            read_intent(proj, nothing, Intent(MouseClick(:left, x, y; time = 0.0)), io).operation
        catch
            nothing
        end
        op isa ReplaceSelectionOperation || continue
        p = op.path
        # A click in the padding between two parts names the conversation
        # itself. That is honest, and it is not a part, so the scan skips it.
        # `EmptyReference` is not a singleton, so this is a type test and not an
        # identity one.
        p isa EmptyReference && continue
        any(q -> string(q) == string(p), found) || push!(found, p)
    end
    found
end

const _TRANSCRIPT_ALT = ModifierKeys(alt = true)

# Every distinct selection an Alt+double click scan produces, with one press point for
# each.
function _scan_whole_selections(proj, io)
    found = Dict{String,Any}()
    for y in 2:2:900, x in 10:10:150
        op = try
            read_intent(proj, nothing, Intent(MouseClick(:left, x, y, 2, _TRANSCRIPT_ALT; time = 0.0)), io).operation
        catch
            nothing
        end
        op isa ReplaceSelectionOperation || continue
        haskey(found, string(op.path)) || (found[string(op.path)] = (op.path, x, y))
    end
    found
end

# The absolute box of every selection ring that draws.
function _transcript_rings(node, x = 0, y = 0, out = Tuple{Int,Int,Int,Int}[])
    node isa ReactiveCell && return _transcript_rings(node[], x, y, out)
    if node isa GraphicsCanvas
        nx, ny = x + Int(node.x), y + Int(node.y)
        for element in node.elements
            _transcript_rings(element, nx, ny, out)
        end
    elseif node isa GraphicsViewport
        _transcript_rings(node.content, x + Int(node.x), y + Int(node.y), out)
    elseif node isa GraphicsRect && Int(node.border_width) > 0 &&
           node.border_color.blue == get_theme_defaults(GraphicsTheme).selection_ring.blue &&
           node.border_color.red == get_theme_defaults(GraphicsTheme).selection_ring.red
        push!(out, (x + Int(node.x), y + Int(node.y), Int(node.w), Int(node.h)))
    end
    out
end

_turn_path(i::Int) = ConcreteReference(FieldReferenceStep("turns"),
                         ConcreteReference(RangeReferenceStep(i - 1, i), EmptyReference()))
_section_path(i::Int, j::Int, name) =
    ConcreteReference(FieldReferenceStep("turns"),
        ConcreteReference(RangeReferenceStep(i - 1, i),
            ConcreteReference(FieldReferenceStep("parts"),
                ConcreteReference(RangeReferenceStep(j - 1, j),
                    ConcreteReference(FieldReferenceStep("content"),
                        ConcreteReference(FieldReferenceStep(name), EmptyReference()))))))
_is_same_path(a, b) = string(strip_reference_types(a)) == string(strip_reference_types(b))

# The path in the drawing of a transcript to `children[i]`, then one
# `content.children[k]` for each index after the first.
function _drawn_path(i::Int, ks::Int...)
    steps = Any[FieldReferenceStep("children"), RangeReferenceStep(i - 1, i)]
    for k in ks
        append!(steps, Any[FieldReferenceStep("content"), FieldReferenceStep("children"),
                           RangeReferenceStep(k - 1, k)])
    end
    foldr((step, rest) -> ConcreteReference(step, rest), steps; init = EmptyReference())
end

# A conversation of one user message that holds a plain text.
_plain_text_conversation() =
    ConversationConversation([ConversationTurn(:user, [
        ConversationPart(PrimitiveString("first line\nsecond line"))])])

# `turns[1].parts[1].content.value{s:e}`: a place in the plain text of the first part.
_plain_text_place(s::Int, e::Int) =
    ConcreteReference(FieldReferenceStep("turns"),
        ConcreteReference(RangeReferenceStep(0, 1),
            ConcreteReference(FieldReferenceStep("parts"),
                ConcreteReference(RangeReferenceStep(0, 1),
                    ConcreteReference(FieldReferenceStep("content"),
                        ConcreteReference(FieldReferenceStep("value"),
                            ConcreteReference(RangeReferenceStep(s, e), EmptyReference())))))))

# Whether `path` names a place inside the text of `turns[i].parts[j]`.
function _is_text_place(path, i::Int, j::Int)
    steps = get_reference_steps(strip_reference_types(path))
    length(steps) > 5 && steps[1:4] == get_reference_steps(_part_path(i, j)) &&
        steps[5] == FieldReferenceStep("content")
end

function test_conversation_transcript()
    @testset "a fold names its node, and a section fold names its section" begin
        doc, proj, io = _transcript_render()
        folds = _scan_folds(proj, io)
        # Every fold the scan finds is the transcript's own: a domain node or a
        # section of a form, never a widget. A turn flips its fold, and a part
        # writes the choice of a person.
        for op in folds
            if op isa ToggleCollapseOperation
                @test op.target isa ConversationTurn
            elseif op isa ReplaceConversationFoldOperation
                @test (op.node isa ConversationPart && op.field === :fold) ||
                      (op.node isa ConversationTurn && op.field === :work_fold)
            else
                @test op isa ToggleEvaluatorSectionOperation
            end
        end
        ef = doc.turns[3].parts[1].content
        @test ef isa EvaluatorForm
        sections = [op for op in folds if op isa ToggleEvaluatorSectionOperation && op.form === ef]
        @test Set(op.section for op in sections) == Set([:form, :result])

        # The result section starts open and draws its text; a fold closes it,
        # and the text goes with it. The form section is untouched.
        @test ef.result_collapsed == false
        @test "120" in _transcript_texts(io.output)
        evaluate_operation((document = doc,), only(op for op in sections if op.section === :result))
        @test ef.result_collapsed == true
        @test ef.form_collapsed == false
        @test !("120" in _transcript_texts(io.output))
        @test "code" in _transcript_texts(io.output)
        @test "result" in _transcript_texts(io.output)

        # A failed evaluation starts with its error folded, and says so.
        failed = EvaluatorForm(JuliaIdentifier("sqrt(-1)");
                               result = make_evaluator_result_text("DomainError"), is_error = true)
        @test failed.result_collapsed == true
        @test failed.form_collapsed == false
        @test get_evaluation_section_labels(failed) == ("code", "error")
    end

    @testset "a part follows the default of its fold until a person chooses" begin
        read = EvaluatorForm(make_evaluator_arguments_text(Dict("uri" => "resource://guide/orientation"));
                             tool_name = "read_resource", result = make_evaluator_result_text("# Orientation"),
                             input = Dict{String,Any}("uri" => "resource://guide/orientation"))
        call = EvaluatorForm(JuliaIdentifier("1 + 1"); result = make_evaluator_result_text("2"))
        turn = ConversationTurn(:assistant, [ConversationPart(read), ConversationPart(call)];
                                start_time = time())
        doc = ConversationConversation([turn])
        proj = RecursiveProjection(ConversationToWidget())
        io = print_document(proj, proj, doc, PrinterContext())
        card(j) = io.output.children[1].content.children[j]
        # The producer chose no fold. A resource read starts folded, and any
        # other tool call starts open.
        @test all(part -> part.fold === :default, turn.parts)
        @test card(1).collapsed === true
        @test card(2).collapsed === false
        # A choice wins over the default, both ways.
        evaluate_operation((document = doc,), ReplaceConversationFoldOperation(turn.parts[1], :fold, :open))
        @test turn.parts[1].fold === :open
        @test card(1).collapsed === false
        evaluate_operation((document = doc,), ReplaceConversationFoldOperation(turn.parts[2], :fold, :folded))
        @test turn.parts[2].fold === :folded
        @test card(2).collapsed === true
    end

    @testset "a finished turn folds its work into one line before its message" begin
        thinking = make_conversation_thinking_part("I read the file first.")
        call = ConversationPart(EvaluatorForm(JuliaIdentifier("1 + 1"); result = make_evaluator_result_text("2")))
        turn = ConversationTurn(:assistant, [ConversationPart("I look."), thinking, call,
                                             ConversationPart("The answer is 2.")];
                                start_time = 100.0)
        doc = ConversationConversation([turn])
        proj = RecursiveProjection(ConversationToWidget())
        io = print_document(proj, proj, doc, PrinterContext())
        body() = io.output.children[1].content
        # While the turn runs, every part shows, and the thinking is open.
        @test length(body().children) == 4
        @test body().children[2].collapsed === false
        @test body().children[3].collapsed === false
        # When it finishes, the work folds into one line before the message.
        turn.finish_time = 230.0
        @test length(body().children) == 2
        work = body().children[1]
        @test work isa WidgetCard && work.collapsed === true
        @test work.title.content == "Work: 1 tool call · 1 thinking · 1 text · 2 min 10 s"
        @test get_flat_string(body().children[2]) == "The answer is 2."
        # The places of the parts follow, both ways: the message after the work
        # line, and a part of the work inside it.
        place(j) = map_reference_forward(io.projection, io, _part_path(1, j))
        @test _is_same_path(place(4), _drawn_path(1, 2))
        @test _is_same_path(place(2), _drawn_path(1, 1, 2))
        for j in 1:4
            @test _is_same_path(map_reference_backward(io.projection, io, place(j)), _part_path(1, j))
        end
        # The work opens to its parts, and each of them stays folded.
        evaluate_operation((document = doc,), ReplaceConversationFoldOperation(turn, :work_fold, :open))
        @test work.collapsed === false
        @test length(work.content.children) == 3
        @test work.content.children[2].collapsed === true
        @test work.content.children[3].collapsed === true
        @test get_flat_string(work.content.children[1]) == "I look."
        # A part that a person opened stays open.
        evaluate_operation((document = doc,), ReplaceConversationFoldOperation(thinking, :fold, :open))
        @test work.content.children[2].collapsed === false
    end

    @testset "a turn of the person, a turn with no work and a note show no work line" begin
        proj = RecursiveProjection(ConversationToWidget())
        call() = ConversationPart(EvaluatorForm(JuliaIdentifier("1 + 1"); result = make_evaluator_result_text("2")))
        person = ConversationTurn(:user, [call(), ConversationPart("Is it 2?")])
        plain = ConversationTurn(:assistant, [ConversationPart("It is 2.")])
        noted = ConversationTurn(:assistant, [call(), ConversationPart(ConversationNote("The turn reached its 40 rounds.")),
                                              call(), ConversationPart("Done.")])
        doc = ConversationConversation([person, plain, noted])
        io = print_document(proj, proj, doc, PrinterContext())
        body(i) = io.output.children[i].content
        @test length(body(1).children) == 2
        @test !(body(1).children[1] isa WidgetCard && startswith(body(1).children[1].title.content, "Work"))
        @test length(body(2).children) == 1
        # The note speaks to the person, so it stays out of the work line.
        @test length(body(3).children) == 3
        @test body(3).children[1].title.content == "Work: 2 tool calls"
        @test body(3).children[2].children[1].content == "The turn reached its 40 rounds."
    end

    @testset "a finished turn with no message shows every part" begin
        proj = RecursiveProjection(ConversationToWidget())
        call() = ConversationPart(EvaluatorForm(JuliaIdentifier("1 + 1"); result = make_evaluator_result_text("2")))
        is_work_line(widget) = widget isa WidgetCard && widget.title isa WidgetLabel &&
                               startswith(widget.title.content, "Work")
        # A turn that stopped on a tool call, and a turn that used its rounds and
        # ends on the note of the editor: neither has a text after its work.
        stopped = ConversationTurn(:assistant, [ConversationPart("I look."), call(), call()];
                                   start_time = 100.0, finish_time = 130.0)
        limited = ConversationTurn(:assistant, [ConversationPart("I look."), call(),
                                                ConversationPart(ConversationNote("The turn reached its 40 rounds."))];
                                   start_time = 200.0, finish_time = 230.0)
        doc = ConversationConversation([stopped, limited])
        io = print_document(proj, proj, doc, PrinterContext())
        body(i) = io.output.children[i].content
        for i in 1:2
            @test length(body(i).children) == 3
            @test !any(is_work_line, body(i).children)
        end
        # The parts open as while the turn runs.
        @test body(1).children[2].collapsed === false
        @test body(1).children[3].collapsed === false
        # A text after the work gives the turn its message and its work line.
        push!(stopped.parts, Cell(ConversationPart("It is 2.")))
        @test length(body(1).children) == 2
        @test is_work_line(body(1).children[1])
        @test body(1).children[1].title.content == "Work: 2 tool calls · 1 text · 30 s"
    end

    @testset "the setting says what a finished turn shows, and a change reaches it" begin
        thinking = make_conversation_thinking_part("I read the file first.")
        call = ConversationPart(EvaluatorForm(JuliaIdentifier("1 + 1"); result = make_evaluator_result_text("2")))
        turn = ConversationTurn(:assistant, [thinking, call, ConversationPart("It is 2.")];
                                start_time = 100.0, finish_time = 130.0)
        doc = ConversationConversation([turn])
        setting = Cell(:message)
        proj = RecursiveProjection(ConversationToWidget(; finished_turn = setting))
        io = print_document(proj, proj, doc, PrinterContext())
        body() = io.output.children[1].content
        @test length(body().children) == 2
        # Everything: every part shows, as while the turn runs.
        setting[] = :everything
        @test length(body().children) == 3
        @test body().children[1].collapsed === false
        # A part that a person folded stays folded.
        evaluate_operation((document = doc,), ReplaceConversationFoldOperation(call, :fold, :folded))
        @test body().children[2].collapsed === true
        setting[] = :message
        @test length(body().children) == 2
        @test body().children[1].collapsed === true
    end

    @testset "the row of a conversation follows the setting of the editor" begin
        settings = make_settings()
        group = get_settings_group!(settings, ConversationSettings)
        @test group.finished_turn === :message
        row = make_conversation_row(; measure = _TRANSCRIPT_MEASURE, settings)
        turn = ConversationTurn(:assistant, [make_conversation_thinking_part("I read the file first."),
                                             ConversationPart("It is 2.")];
                                start_time = 100.0, finish_time = 130.0)
        projection = row.second
        io = print_document(projection, projection, ConversationConversation([turn]), PrinterContext())
        @test "Work: 1 thinking · 30 s" in _transcript_texts(io.output)
        group.finished_turn = :everything
        @test !("Work: 1 thinking · 30 s" in _transcript_texts(io.output))
        @test "thinking" in _transcript_texts(io.output)
    end

    @testset "the header of a form names the tool or the resource" begin
        read = EvaluatorForm(make_evaluator_arguments_text(Dict("uri" => "resource://guide/orientation"));
                             tool_name = "read_resource",
                             input = Dict{String,Any}("uri" => "resource://guide/orientation"))
        @test get_evaluation_title(read) == "resource · resource://guide/orientation"
        @test get_evaluation_section_labels(read) == ("arguments", "result")
        listing = EvaluatorForm(TextBlock(); tool_name = "list_resources")
        @test get_evaluation_title(listing) == "resources"
        search = EvaluatorForm(TextBlock(); tool_name = "search_api",
                               input = Dict{String,Any}("query" => "make_child_context", "kind" => "function"))
        @test get_evaluation_title(search) == "tool · search_api \"make_child_context\""
        bare = EvaluatorForm(TextBlock(); tool_name = "search_guides")
        @test get_evaluation_title(bare) == "tool · search_guides"
        long = EvaluatorForm(TextBlock(); tool_name = "search_api",
                             input = Dict{String,Any}("query" => "x"^80))
        @test endswith(get_evaluation_title(long), "…\"") && length(get_evaluation_title(long)) < 90
        @test get_evaluation_title(EvaluatorForm(JuliaIdentifier("1"))) == "eval"
        # The arguments of a call draw one line each, in key order.
        arguments = make_evaluator_arguments_text(Dict("uri" => "u", "depth" => 2))
        @test length(arguments.elements) == 2
        @test get_flat_string(arguments) == "depth: 2\nuri: u"
    end

    @testset "a click names the part it landed in, or the place in a text part" begin
        (doc, proj, io) = _transcript_render()
        # A folded part shows its header and nothing else, and the header is
        # the fold. The work of the finished turn and its thinking part are
        # opened first, as a person opens them; a click on the thinking then names
        # it like a click on any other part.
        doc.turns[2].work_fold = :open
        doc.turns[2].parts[1].fold = :open
        found = _scan_selections(proj, io)
        # The example is [user: 1 part], [assistant: 4 parts], [user: 1 part].
        # The code and the evaluation are named exactly; the three text parts and
        # the text of the thinking part each give places in their text.
        wanted = [_part_path(2, 3), _part_path(3, 1)]
        texts = [(1, 1), (2, 1), (2, 2), (2, 4)]
        for w in wanted
            @test any(f -> string(f) == string(w), found)
        end
        for (i, j) in texts
            @test any(f -> _is_text_place(f, i, j), found)
        end
        # A place in the thinking text is a place of its value, `content.text.value{…}`.
        @test any(f -> _is_text_place(f, 2, 1) &&
                       get_reference_steps(strip_reference_types(f))[6:7] ==
                       [FieldReferenceStep("text"), FieldReferenceStep("value")], found)
        # And nothing else. A click in the padding of the card of a turn selects
        # the turn, and a click between the turns says `EmptyReference` (the
        # conversation itself), which the scan skips.
        @test all(f -> any(w -> string(f) == string(w), wanted) ||
                       any(((i, j),) -> _is_text_place(f, i, j) || _is_same_path(f, _part_path(i, j)), texts) ||
                       any(i -> _is_same_path(f, _turn_path(i)), 1:3),
                  found)
    end

    @testset "a selection round-trips through both maps" begin
        doc = ProjecturedConversationExample.make_conversation_document_example()
        proj = RecursiveProjection(ConversationToWidget())
        io = print_document(proj, proj, doc, PrinterContext())
        for (i, j) in ((1, 1), (2, 1), (2, 4), (3, 1))
            path = _part_path(i, j)
            forward = map_reference_forward(io.projection, io, path)
            @test forward !== nothing
            back = map_reference_backward(io.projection, io, forward)
            @test string(back) == string(path)
        end
    end

    @testset "a plain text part draws in the message style of its theme" begin
        conversation = _plain_text_conversation()
        for scale in (1.0, 2.0)
            theme = get_scaled_theme!(Appearance(scale = AppearanceScale(font_scale = scale)), ConversationTheme)
            proj = RecursiveProjection(ConversationToWidget(; theme))
            io = print_document(proj, proj, conversation, PrinterContext())
            # The card of the turn, the layout of its parts, and the first part.
            block = io.output.children[1].content.children[1]
            @test block isa TextBlock
            @test get_flat_string(block) == "first line\nsecond line"
            font = block.elements[1].elements[1].font
            @test font.family == "Ubuntu"
            @test font.size == round(Int, 14 * scale)
        end
    end

    @testset "a selection in a plain text round-trips through both maps" begin
        conversation = _plain_text_conversation()
        proj = RecursiveProjection(ConversationToWidget())
        io = print_document(proj, proj, conversation, PrinterContext())
        for (s, e) in ((3, 3), (3, 5), (11, 17))
            place = _plain_text_place(s, e)
            forward = map_reference_forward(io.projection, io, place)
            @test forward isa Reference
            @test _is_same_path(map_reference_backward(io.projection, io, forward), place)
        end
    end

    @testset "a press in a plain text names a place in it, and an Alt+double click the part" begin
        conversation = _plain_text_conversation()
        proj = ProjecturedConversationExample.make_conversation_widget_projection_example(
            measure = _TRANSCRIPT_MEASURE)
        io = print_document(proj, proj, conversation, PrinterContext())
        found = _scan_selections(proj, io)
        places = filter(p -> _is_text_place(p, 1, 1), found)
        # A press on each line names a place of its own, and every press in the
        # text names a place in its value.
        @test length(places) >= 2
        @test all(p -> get_reference_steps(strip_reference_types(p))[6] == FieldReferenceStep("value"), places)
        # A press in the padding of the card of the turn selects the turn.
        @test all(p -> _is_text_place(p, 1, 1) || _is_same_path(p, _part_path(1, 1)) ||
                       _is_same_path(p, _turn_path(1)), found)
        wholes = [v[1] for v in values(_scan_whole_selections(proj, io))]
        @test any(p -> _is_same_path(p, _part_path(1, 1)), wholes)
        @test !any(p -> _is_text_place(p, 1, 1), wholes)
        # The text stays as it was said: an edit at a place in it is declined.
        place = first(places)
        for op in (ReplaceReferencedValueOperation(nothing, place, "x"),
                   ReplaceStringRangeOperation(place, "x"))
            @test read_intent(proj, nothing, Intent(op), io).operation === nothing
        end
    end

    @testset "the transcript declines an edit" begin
        (doc, proj, io) = _transcript_render()
        # Each of the three edit operations, aimed at a part that exists. A
        # transcript records what was said; nothing here rewrites it.
        path = _part_path(2, 2)
        for op in (ReplaceReferencedValueOperation(nothing, path, "x"),
                   ReplaceStringRangeOperation(path, "x"),
                   ReplaceNumberRangeOperation(path, "1"))
            @test read_intent(proj, nothing, Intent(op), io).operation === nothing
        end
        # A selection is not an edit, and it passes.
        @test read_intent(proj, nothing, Intent(ReplaceSelectionOperation(EmptyReference())), io).operation isa
              ReplaceSelectionOperation
    end

    @testset "an Alt+double click names the innermost object" begin
        (doc, proj, io) = _transcript_render()
        doc.turns[2].work_fold = :open
        doc.turns[2].parts[1].fold = :open
        found = _scan_whole_selections(proj, io)
        paths = [v[1] for v in values(found)]
        ef = doc.turns[3].parts[1].content
        # A message, from its header; a part; and both sections of the evaluation.
        for wanted in (_turn_path(1), _turn_path(2), _turn_path(3),
                       _part_path(2, 2), _part_path(3, 1),
                       _section_path(3, 1, "form"), _section_path(3, 1, "result"))
            @test any(p -> _is_same_path(p, wanted), paths)
        end
        @test evaluate_reference(doc, _section_path(3, 1, "form")) === ef.form
        @test evaluate_reference(doc, _section_path(3, 1, "result")) === ef.result
        # Nothing deeper than a section, and no text position.
        for p in paths
            steps = get_reference_steps(strip_reference_types(p))
            @test length(steps) in (0, 2, 4, 6)
        end
        # A plain press on the result still names the part that holds it.
        (_, x, y) = found[string(first(p for p in paths if _is_same_path(p, _section_path(3, 1, "result"))))]
        plain = read_intent(proj, nothing, Intent(MouseClick(:left, x, y; time = 0.0)), io).operation
        @test plain isa ReplaceSelectionOperation
        @test _is_same_path(plain.path, _part_path(3, 1))
    end

    @testset "the selected object draws a ring, and nothing else does" begin
        (doc, proj, io) = _transcript_render()
        @test isempty(_transcript_rings(io.output))
        found = _scan_whole_selections(proj, io)
        for wanted in (_turn_path(2), _part_path(2, 2), _section_path(3, 1, "result"))
            (path, x, y) = found[string(first(v[1] for v in values(found) if _is_same_path(v[1], wanted)))]
            replace_selection!(doc, path)
            rings = _transcript_rings(io.output)
            @test length(rings) == 1
            # The ring holds the point that was pressed.
            (rx, ry, rw, rh) = only(rings)
            @test rx <= x < rx + rw && ry <= y < ry + rh
        end
        # The result's ring holds the text of the result.
        replace_selection!(doc, _section_path(3, 1, "result"))
        (rx, ry, rw, rh) = only(_transcript_rings(io.output))
        @test rw > 0 && rh > 0
        clear_selection!(doc)
        @test isempty(_transcript_rings(io.output))
    end

    @testset "Alt and an arrow walk the objects of the transcript" begin
        doc = ProjecturedConversationExample.make_conversation_document_example()
        walk(path, direction) = compute_transcript_walk(doc, path, direction)
        # The conversation: down to the first message, and nothing above it.
        @test _is_same_path(walk(EmptyReference(), :down), _turn_path(1))
        @test walk(EmptyReference(), :up) === nothing
        # Messages: up is the conversation, sideways the neighbours, down a part.
        @test walk(_turn_path(1), :up) isa EmptyReference
        @test _is_same_path(walk(_turn_path(1), :right), _turn_path(2))
        @test _is_same_path(walk(_turn_path(1), :left), _turn_path(1))
        @test _is_same_path(walk(_turn_path(3), :right), _turn_path(3))
        @test _is_same_path(walk(_turn_path(2), :down), _part_path(2, 1))
        # Parts: sideways inside their message, up to it.
        @test _is_same_path(walk(_part_path(2, 1), :right), _part_path(2, 2))
        @test _is_same_path(walk(_part_path(2, 4), :right), _part_path(2, 4))
        @test _is_same_path(walk(_part_path(2, 2), :up), _turn_path(2))
        @test _is_same_path(walk(_part_path(2, 2), :down), _part_path(2, 2))
        # An evaluation: down to its form, sideways to its result, and back up.
        @test _is_same_path(walk(_part_path(3, 1), :down), _section_path(3, 1, "form"))
        @test _is_same_path(walk(_section_path(3, 1, "form"), :right), _section_path(3, 1, "result"))
        @test _is_same_path(walk(_section_path(3, 1, "result"), :right), _section_path(3, 1, "result"))
        @test _is_same_path(walk(_section_path(3, 1, "result"), :left), _section_path(3, 1, "form"))
        @test _is_same_path(walk(_section_path(3, 1, "result"), :down), _section_path(3, 1, "result"))
        @test _is_same_path(walk(_section_path(3, 1, "result"), :up), _part_path(3, 1))
        @test walk(nothing, :up) === nothing

        # The generic walk, which answers when the keys do not reach the
        # transcript, gives the same objects: it passes through the evaluation.
        generic(path, direction) = compute_selection_walk(doc, path, direction)
        @test _is_same_path(generic(_part_path(3, 1), :down), _section_path(3, 1, "form"))
        @test _is_same_path(generic(_section_path(3, 1, "form"), :right), _section_path(3, 1, "result"))
        @test _is_same_path(generic(_section_path(3, 1, "result"), :up), _part_path(3, 1))
        @test _is_same_path(generic(_part_path(2, 1), :right), _part_path(2, 2))
        @test _is_same_path(generic(_part_path(2, 2), :up), _turn_path(2))
        @test _is_same_path(generic(_turn_path(2), :left), _turn_path(1))

        # The reader answers the keys from the document's selection.
        (doc, proj, io) = _transcript_render()
        replace_selection!(doc, _part_path(3, 1))
        op = read_intent(proj, nothing, Intent(KeyDown(:down, _TRANSCRIPT_ALT; time = 0.0)), io).operation
        @test op isa ReplaceSelectionOperation
        @test _is_same_path(op.path, _section_path(3, 1, "form"))
    end

    @testset "a paste over the transcript is refused" begin
        conversation = ProjecturedConversationExample.make_conversation_document_example()
        # The stored object is a part, which the transcript's chain can draw.
        slice = ClipboardSlice(conversation, copy_document(conversation.turns[1].parts[1]))
        projection = ClipboardSliceToAnyProjection()
        inner = ProjecturedConversationExample.make_conversation_widget_projection_example(
            measure = _TRANSCRIPT_MEASURE)
        io = print_document(projection, inner, slice, PrinterContext())
        ctrl = ModifierKeys(ctrl = true)
        content = FieldReferenceStep("content")
        for target in (EmptyReference(), _turn_path(2), _part_path(2, 2), _section_path(3, 1, "result"))
            slice.selection = ConcreteReference(content, target)
            @test !(read_intent(projection, nothing, Intent(KeyDown(:v, ctrl; time = 0.0)), io).operation isa CompoundOperation)
            @test !(read_intent(projection, nothing, Intent(KeyDown(:x, ctrl; time = 0.0)), io).operation isa CompoundOperation)
        end
        @test !accepts_pasted_document(conversation)
        @test !accepts_pasted_text(conversation)
    end

    @testset "a message alone in a tab still folds from its chevron" begin
        turn = ProjecturedConversationExample.make_conversation_document_example().turns[2]
        proj = ProjecturedConversationExample.make_conversation_widget_projection_example(
            measure = _TRANSCRIPT_MEASURE)
        io = print_document(proj, proj, turn, PrinterContext())
        folds = _scan_folds(proj, io)
        @test any(op -> op isa ToggleCollapseOperation && op.target === turn, folds)
    end

    # Copy needs nothing new. `ClipboardSlice` copies whatever the slice's
    # selection names, and the selection now names a part — so the two compose,
    # and a transcript wrapped in a slice can be copied out of message by
    # message. This asserts the composition, because it is the whole of the
    # copy story: no code in this package takes part in it.
    @testset "a selected part copies into a clipboard slice" begin
        conversation = ProjecturedConversationExample.make_conversation_document_example()
        slice = ClipboardSlice(conversation)
        # `content.turns[2].parts[2]`: the prose part of the assistant turn. The
        # extra `content` step is the slice's own — the conversation hangs off it.
        slice.selection = ConcreteReference(FieldReferenceStep("content"), _part_path(2, 2))
        projection = ClipboardSliceToAnyProjection()
        inner = ProjecturedConversationExample.make_conversation_widget_projection_example(
            measure = _TRANSCRIPT_MEASURE)
        io = print_document(projection, inner, slice, PrinterContext())

        op = read_intent(projection, nothing, Intent(KeyDown(:c, ModifierKeys(ctrl = true); time = 0.0)), io).operation
        @test op isa CompoundOperation
        evaluate_operation((document = slice,), op)

        # What landed in the slice is that part, deep-copied — the part itself,
        # not the turn around it and not the whole conversation.
        stored = slice.slice
        @test stored isa ConversationPart
        @test stored !== conversation.turns[2].parts[2]
        @test stored.content isa PrimitiveString
    end
end
