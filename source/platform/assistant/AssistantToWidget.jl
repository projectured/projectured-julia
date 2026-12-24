# Fragment of `AssistantModule`.
#
# What the assistant looks like: a split pane of the transcript over the composer,
# and a card of the same two for a page that embeds one.
#
# The layout tokens and the two helpers below are this module's own. They are
# literals and a step comparison; sharing them would mean one package reaching
# into another's private surface.
# ── Layout tokens ───────────────────────────────────────────────────────────
# The transcript's share of what is left over on the split axis.
const _MAIN_WEIGHT = 1.0

"""
    AssistantToWidgetSplitPane(theme; slot_padding, button_gap, label_gap)
    AssistantToWidgetSplitPane(; composer_min_height, button_gap, label_gap, slot_padding)

The assistant as a split pane: the transcript over the composer. The composer
keeps the least height that the `ConversationTheme` gives, and the transcript
takes the rest. A row under the composer holds the button that stops the turn
that runs, and for an external agent the menus of its options. The slot of the
row takes the height of its content, and the space that a slot of the split
pane gives at its top and its bottom is `slot_padding` of the `WidgetTheme`; the
gap of its items is the `button_gap` of that theme. With no theme it takes the
values of the default themes.
"""
@projection UntrackedCell struct AssistantToWidgetSplitPane
    composer_min_height::Int = get_conversation_style(nothing, :composer_min_height)
    button_gap::Int = get_widget_style(nothing, :button_gap)
    label_gap::Int = get_widget_style(nothing, :label_gap)
    slot_padding::Inset = get_widget_style(nothing, :slot_padding)
end

AssistantToWidgetSplitPane(theme::Union{ConversationTheme,ScaledConversationTheme};
                           slot_padding = get_widget_style(nothing, :slot_padding),
                           button_gap = get_widget_style(nothing, :button_gap),
                           label_gap = get_widget_style(nothing, :label_gap)) =
    AssistantToWidgetSplitPane(; composer_min_height = get_conversation_style(theme, :composer_min_height),
                                 button_gap, label_gap, slot_padding)

"""
    AssistantToWidgetCard(; title, transcript_height, cell_height)

The same assistant, as a card of a fixed height rather than a pane that fills a
window. It is what an assistant embedded in a DOCUMENT needs: a page of prose
carrying one grows every time a turn lands, and a card that grew with its
transcript would push the rest of the page down on every keystroke.

So each half scrolls inside the card, and the page stays the length it was.
The card has no width of its own: it is as wide as its page, and so are the two
halves. The halves touch: the card gives no gap between them.

The output is a `VerticalLayout`, so a renderer row can end in
`VerticalLayoutToGraphicsCanvas` and everything inside re-enters the renderer
that asked for the card — which is what lets a part's content draw in its own
domain without this projection naming any domain.
"""
struct AssistantToWidgetCard <: Projection
    title::String
    transcript_height::Int
    cell_height::Int
end

AssistantToWidgetCard(; title::AbstractString = ASSISTANT_TITLE,
                               transcript_height::Integer = 460,
                               cell_height::Integer = 120) =
    AssistantToWidgetCard(String(title), Int(transcript_height), Int(cell_height))

# The IO map of the split pane: `wakes` is the spin box of the count of wakes, so
# the reader turns its write into the operation that sets the count.
@iomap struct AssistantToWidgetSplitPaneIoMap
    projection::Any
    input::Any
    output::Any
    wakes::Any
end

function print_document(projection::AssistantToWidgetSplitPane,
                           recursion, a::Assistant, ctx::PrinterContext)
    # Both children are WidgetScrollPanes whose `content` is the underlying
    # document. `WidgetScrollPaneToGraphicsCanvas.print_document` calls
    # `print_child(recursion, content, …)` directly, so the outer
    # TypeDispatchingProjection routes `ConversationDocument` to
    # `ConversationToWidget` and `PrimitiveDocument` (the input) to the
    # Primitive→Syntax→Text→Graphics chain. This is also what makes the
    # `PrimitiveStringToSyntaxLeaf` reader receive `KeyPress` events.
    # Stick to the bottom: as streamed turns/parts are appended, the latest
    # message stays in view instead of scrolling below the fold (standard chat UX).
    conv_pane  = WidgetScrollPane(a.conversation; follow_end=true, grows = (width = false, height = true))
    # The input pane is the composer on `a.draft` (a `ConversationDraft`, so it
    # dispatches to the composer rather than the history presentation; it already
    # back-links the assistant for submit).
    input_pane = WidgetScrollPane(a.draft)
    # Conversation takes the main weight; the input box stays at its minimum
    # (≈3 monospace rows) and does not grow with the window.
    panes = Any[
        LayoutConstraint(conv_pane;
                         min_height=0, preferred_height=0, weight_height=_MAIN_WEIGHT),
        LayoutConstraint(input_pane;
                         min_height=projection.composer_min_height,
                         preferred_height=projection.composer_min_height),
    ]
    # A row under the composer holds the button that stops the turn that runs,
    # and the button that puts a picture into the draft. An external agent has
    # options of its own: a button turns its Remote Control on and off, a row of
    # menus beside it shows the others, and a line says how much of its context
    # the session uses. The row is the last child, so the maps below, which name the first
    # two, stay as they are, and a click on it is a click on a part that the view
    # drew. The row is a slot of the height of its content.
    wakes = make_assistant_wakes_box(a)
    # The label of the spin box stands closer to it than to the buttons, and the
    # row puts the middle of each item on one line.
    wake_group = HorizontalLayout(Any[WidgetLabel("Wakes left:"), wakes];
                                  vertical_align = :center, gap = projection.label_gap)
    items = Any[make_assistant_stop_button(a), make_assistant_picture_button(a), wake_group]
    if a.backend === :acp
        append!(items, Any[_make_assistant_work_button(a), _make_remote_control_button(a)])
        # One line, cut with "…" where the row ends: a narrow pane shows its start,
        # and the tooltip says the usage in full.
        usage = WidgetLabel(""; max_lines = 1)
        set_cell_computation!(getfield(usage, :content), () -> format_agent_usage(a.agent_usage))
        set_cell_computation!(getfield(usage, :tooltip), () -> describe_agent_usage(a.agent_usage))
        append!(items, Any[make_agent_option_bar(a), usage])
    end
    row = HorizontalLayout(items; vertical_align = :center, gap = projection.button_gap)
    push!(panes, LayoutConstraint(row; height = Content))
    column = WidgetSplitPane(:vertical, panes)
    iomap = AssistantToWidgetSplitPaneIoMap(projection, a, column, wakes)
    # A key is routed by selection: the split pane sends it to the pane that the
    # assistant's selection names. The part under the pointer follows the same map.
    set_output_path_computations!(column, a, path -> map_reference_forward(projection, iomap, path);
                                  dormant = false)
    # Each widget of the row holds its part of the paths of the split pane, so a
    # control lights while the pointer is on it.
    row_steps = (FieldReferenceStep("elements"), RangeReferenceStep(length(panes) - 1, length(panes)),
                 FieldReferenceStep("child"))
    follow_widget_output!(row, a, path -> begin
        image = map_reference_forward(projection, iomap, path)
        image === nothing ? nothing : find_drawn_child_path(strip_reference_types(image), row_steps)
    end)
    iomap
end

"""
The same two panes as the split pane above, bounded and wrapped in a card. Both
children carry the DOCUMENT rather than a projection of it, exactly as there, so
the renderer around the card routes the conversation to the chat bubbles and the
draft to the composer.

A key reaches the draft by selection, as in the split pane: a click in the cell
puts the caret in the draft, and the containers below carry that selection down.
The card's reader also hands a key that nothing below took to the composer's own
table, which answers only the composer's keys, such as `Return`.
"""
function print_document(p::AssistantToWidgetCard,
                        recursion, a::Assistant, ctx::PrinterContext)
    # Stick to the bottom: an evaluated cell lands at the end of the transcript,
    # and the reader should be looking at it rather than at where they started.
    # Each half authors its height and a width of 0, so it is as wide as the card,
    # and the card is as wide as the page.
    transcript = WidgetScrollPane(a.conversation; follow_end=true,
                                  size=Point2D(0, p.transcript_height), grows = (width = false, height = true))
    cell = WidgetScrollPane(a.draft; size=Point2D(0, p.cell_height))
    card = WidgetCard(; title=p.title,
                      content=VerticalLayout(Any[transcript, cell]; gap=0, child_width=Fill))
    column = VerticalLayout(Any[card]; child_width=Fill)
    iomap = SimpleIoMap(p, a, column)
    # A keystroke is routed by SELECTION, and every container between the root
    # and the cell has to carry one or the key stops at the first that does not.
    # There are four here, and each sees the same path with its own prefix
    # already spent — the same suffix walk a catalog shell does for its panes.
    # The part under the pointer is carried down the same way.
    image(path) = map_reference_forward(p, iomap, path)
    suffix(n) = path -> begin
        r = image(path)
        r === nothing && return nothing
        steps = get_reference_steps(r)
        length(steps) > n ? _steps_to_reference(steps[(n + 1):end]) : nothing
    end
    set_output_path_computations!(column, a, image; dormant = false)
    set_output_path_computations!(card, a, suffix(2); dormant = false)
    set_output_path_computations!(card.content, a, suffix(3); dormant = false)
    # Only the pane the path names carries a path. Both panes sit at the same
    # depth, so a bare suffix would tell each of them it held the caret.
    pane_suffix(i) = path -> begin
        r = image(path)
        r === nothing && return nothing
        steps = get_reference_steps(r)
        length(steps) > 5 || return nothing
        step = steps[5]
        (step isa RangeReferenceStep && step.start + 1 == i) || return nothing
        _steps_to_reference(steps[6:end])
    end
    set_output_path_computations!(transcript, a, pane_suffix(1); dormant = false)
    set_output_path_computations!(cell, a, pane_suffix(2); dormant = false)
    iomap
end

_steps_to_reference(steps) =
    foldr((step, tail) -> ConcreteReference(step, tail), steps; init = EmptyReference())

# Where the two panes sit in this card's output. The transcript is the first
# child of the card's interior and the cell is the second, so a path into either
# is that walk plus whatever the pane's own document said.
_CARD_PANE_PREFIX(i) = Any[FieldReferenceStep("children"), RangeReferenceStep(0, 1),
                           FieldReferenceStep("content"),
                           FieldReferenceStep("children"), RangeReferenceStep(i - 1, i),
                           FieldReferenceStep("content")]

# The whole assistant → the whole column. `conversation.<rest>` / `draft.<rest>` →
# the pane that holds it, plus `<rest>`. A part that the view drew is the path in the
# column that its introduced reference holds.
function map_reference_forward(p::AssistantToWidgetCard, iomap::SimpleIoMap, reference)
    introduced = find_introduced_path(p, reference)
    introduced === nothing || return introduced
    reference isa EmptyReference && return EmptyReference(get_reference_node_type(iomap.output))
    reference isa ConcreteReference || return nothing
    head = reference.head
    head isa FieldReferenceStep || return nothing
    pane = head.name == "conversation" ? 1 : head.name == "draft" ? 2 : 0
    pane == 0 && return nothing
    _steps_to_reference(vcat(_CARD_PANE_PREFIX(pane),
                             get_reference_steps(reference.tail)))
end

# And back. A click in a pane is a click in the document that pane holds, so the
# caret lands where it was aimed rather than on the card as a whole — which is
# the difference between a card a reader can click into and one they can only
# click at. Any other part of the card is a part that the view drew, as the
# default map names it, so the drag of a bar of a pane comes back to the pane.
function map_reference_backward(p::AssistantToWidgetCard, iomap::SimpleIoMap, reference)
    reference isa Reference || return nothing
    steps = get_reference_steps(reference)
    for (pane, name) in ((1, "conversation"), (2, "draft"))
        prefix = _CARD_PANE_PREFIX(pane)
        length(steps) >= length(prefix) || continue
        matched = all(_same_step(steps[i], prefix[i]) for i in eachindex(prefix))
        matched || continue
        return _steps_to_reference(vcat(Any[FieldReferenceStep(name)],
                                        steps[(length(prefix) + 1):end]))
    end
    invoke(map_reference_backward, Tuple{Projection,Any,Any}, p, iomap, reference)
end

# A click that named no pane is still a click on the card, and the card takes it
# rather than letting it fall through to whatever the card is embedded in.
function map_operation_backward(p::AssistantToWidgetCard, iomap::SimpleIoMap,
                                op::ReplacePathOperation)
    inner = map_reference_backward(p, iomap, op.path)
    make_path_operation(op, inner === nothing ? EmptyReference() : inner)
end

# Assistant → vertical WidgetSplitPane(conversation | input), each a scroll pane.
# A part that the view drew, such as a pane with its bar, is the path in the split
# pane that its introduced reference holds, so the drag of a thumb comes back to
# the pane, also through a view that wraps this one.
function map_reference_forward(p::AssistantToWidgetSplitPane, iomap, reference)
    introduced = find_introduced_path(p, reference)
    introduced === nothing || return introduced
    @reference_case reference begin
        ∅                                => @reference ::WidgetSplitPane
        ::Assistant.conversation.rest... => @reference ::WidgetSplitPane.elements::CellVector[1]::LayoutConstraint.child::WidgetScrollPane.content.^(rest)
        ::Assistant.draft.rest...        => @reference ::WidgetSplitPane.elements::CellVector[2]::LayoutConstraint.child::WidgetScrollPane.content.^(rest)
    end
end

function map_reference_backward(p::AssistantToWidgetSplitPane,
                                 iomap,
                                 reference)
    # The assistant projects to a vertical WidgetSplitPane with the
    # conversation pane at slot 0 and the composer at slot 1, each
    # wrapped in a LayoutConstraint and then a WidgetScrollPane.
    # So bubbled paths look like `elements[i].child.content.<rest>`.
    #
    # Slot 1 is the `draft` and not the `input`: the composer types into the
    # draft, as the printer above says. Naming `input` here spliced a path
    # through a `ConversationDraft` under a `PrimitiveString`, and the strict
    # check refused it — so a CLICK in the composer threw where a KEY worked,
    # because the reader routes keys by itself and only a click goes through
    # this mapper.
    #
    # The tail is typed against the document it descends from. What comes back
    # from a pane is a path in the widget domain with no node types on it, and a
    # spliced path must be typed all the way down or the strict check refuses it.
    assistant = iomap === nothing ? nothing : iomap.input
    typed(document, tail) = document === nothing ? tail : annotate_reference_types(document, tail)
    # Any other part, such as the divider or a pane with its bar, is a part that
    # the view drew, as the default map names it, so a drag there comes back.
    answer = @reference_case reference begin
        ::WidgetSplitPane.elements{s:e}.child.content.rest... => begin
            i = s + 1
            if i == 1
                @reference ::Assistant.conversation.^(typed(assistant === nothing ? nothing : assistant.conversation, rest))
            elseif i == 2
                @reference ::Assistant.draft.^(typed(assistant === nothing ? nothing : assistant.draft, rest))
            else
                nothing
            end
        end
    end
    answer === nothing || return answer
    invoke(map_reference_backward, Tuple{Projection,Any,Any}, p, iomap, reference)
end

# The write of the spin box of the wakes sets the count; any other operation takes
# the way below.
function map_operation_backward(p::AssistantToWidgetSplitPane, iomap::AssistantToWidgetSplitPaneIoMap,
                                op::ReplaceReferencedValueOperation)
    count = op.document === iomap.wakes ? _parse_wake_count(op.value) : nothing
    count === nothing ? invoke(map_operation_backward, Tuple{AssistantToWidgetSplitPane,Any,Any}, p, iomap, op) :
                        SetAssistantWakesOperation(iomap.input, count)
end

_parse_wake_count(value::Real) = isfinite(value) ? Int(round(value)) : nothing
_parse_wake_count(value) = tryparse(Int, strip(string(value)))

function map_operation_backward(p::AssistantToWidgetSplitPane,
                                iomap, op)
    # The specific handlers of the composer's operations live in
    # `AssistantModule` (loaded later in the include chain) and
    # take precedence via multiple dispatch. For everything else that
    # reaches us, translate path-bearing ops to the assistant's input
    # domain and let widget-target ops (an identity-rooted ReplaceReferencedValueOperation)
    # pass through.
    if op isa Operation
        return _retarget_panel_op(p, iomap, op)
    end
    nothing
end

# A raw event or a gesture has no reader in the split pane.
read_gesture(::AssistantToWidgetSplitPane, iomap::AssistantToWidgetSplitPaneIoMap, gesture; answer = nothing) = nothing


# ── The two helpers this module keeps its own copy of ──────────────────────

_same_step(a::FieldReferenceStep, b::FieldReferenceStep) = a.name == b.name
_same_step(a::RangeReferenceStep, b::RangeReferenceStep) = a.start == b.start && a.stop == b.stop
_same_step(::Any, ::Any) = false

# Translate a path-bearing operation through `map_reference_backward` and pass
# every other one through unchanged. It is the kernel's default reader with one
# difference: an operation this projection cannot place travels rather than being
# dropped.
function _retarget_panel_op(p, iomap, op)
    op === nothing && return nothing
    if op isa ReplacePathOperation
        new_path = map_reference_backward(p, iomap, get_operation_path(op))
        return new_path === nothing ? nothing : make_path_operation(op, new_path)
    elseif op isa ReplaceStringRangeOperation
        new_ref = map_reference_backward(p, iomap, op.reference)
        return new_ref === nothing ? nothing : ReplaceStringRangeOperation(new_ref, op.replacement)
    elseif op isa ReplaceNumberRangeOperation
        new_ref = map_reference_backward(p, iomap, op.reference)
        return new_ref === nothing ? nothing : ReplaceNumberRangeOperation(new_ref, op.replacement)
    elseif op isa ReplaceReferencedValueOperation
        op.document === nothing || return op
        new_ref = map_reference_backward(p, iomap, op.reference)
        return new_ref === nothing ? nothing : ReplaceReferencedValueOperation(nothing, new_ref, op.value)
    elseif op isa CompoundOperation
        mapped = Any[_retarget_panel_op(p, iomap, o) for o in op.operations]
        return any(isnothing, mapped) ? nothing : CompoundOperation(mapped)
    elseif op isa WrappingOperation
        inner = _retarget_panel_op(p, iomap, get_wrapped_operation(op))
        return inner === nothing ? nothing : rewrap_operation(op, inner)
    else
        return op
    end
end

# ── Natural-projection rows ──────────────────────────────────────────────────
#
# The rows that let a tab draw an assistant and the list of the assistants.
# Without them a person who opens one sees its field names, because the
# render-anything projection falls through to the reflection tail for a document
# no row claims.
#
# Each call builds its own projection instance. An
# assistant reached as a pane tab's own content needs its own chained instance
# rather than this bare row — see the caveat on `PaneToWidget`.

"""
    build_assistant_graphics_entry(; measure = nothing, appearance) -> Vector{Pair{Type,Any}}

The rows of the natural renderer that draw an assistant, the Assistants pane
([`AssistantListToWidgetPane`](@ref)), the work page of an assistant
([`AssistantWorkToWidget`](@ref)), the page of a subagent
([`AgentWorkToWidget`](@ref)) and the card of a command
([`AgentTerminalCommandToWidget`](@ref)), each with the scaled `ConversationTheme`
of `appearance`, the `Appearance` of the window. `measure` is what the renderer
gives every row; these rows draw widgets, which the renderer measures.
"""
function build_assistant_graphics_entry(; measure = nothing, appearance)
    theme = get_scaled_theme!(appearance, ConversationTheme)
    # The pane is a vertical layout of widgets: its own canvas draws it, and the
    # renderer draws the widgets inside, as for the MCP log.
    widget_theme = get_scaled_theme!(appearance, WidgetTheme)
    slot_padding = get_widget_style(widget_theme, :slot_padding)
    button_gap = get_widget_style(widget_theme, :button_gap)
    label_gap = get_widget_style(widget_theme, :label_gap)
    Pair{Type,Any}[Assistant => AssistantToWidgetSplitPane(theme; slot_padding, button_gap, label_gap),
                   AssistantList => ChainingProjection(AssistantListToWidgetPane(theme; widget_theme),
                                                       VerticalLayoutToGraphicsCanvas()),
                   AssistantWork => ChainingProjection(AssistantWorkToWidget(theme; widget_theme),
                                                       VerticalLayoutToGraphicsCanvas()),
                   AgentWork => ChainingProjection(AgentWorkToWidget(theme; widget_theme),
                                                   VerticalLayoutToGraphicsCanvas()),
                   AgentTerminalCommand => ChainingProjection(AgentTerminalCommandToWidget(theme; widget_theme,
                                                          task_theme = get_scaled_theme!(appearance, TaskTheme)),
                                                      VerticalLayoutToGraphicsCanvas())]
end

make_natural_graphics_rows(::Val{:assistant}; measure, appearance) =
    build_assistant_graphics_entry(; measure, appearance)

"""
    make_assistant_wakes_box(assistant) -> WidgetSpinBox

The spin box of the wakes that `assistant` has left, "Wakes left: [ 3 ]". It
follows `wakes_left`; an edit makes `SetAssistantWakesOperation`, and 0 stops the
wakes.
"""
function make_assistant_wakes_box(a::Assistant)
    box = WidgetSpinBox(a.wakes_left; min = 0, width = 56,
                        tooltip = "How many turns the assistant may start on its own, such as when a task group that it started ends. A message of yours gives at least three; 0 stops them.")
    set_cell_computation!(getfield(box, :value), () -> a.wakes_left)
    box
end

# ── The options of an external agent ───────────────────────────────────────

"""
    make_assistant_stop_button(assistant) -> WidgetButton

The button that stops the turn of `assistant` that runs, with
`CancelAssistantTurnOperation`. It is enabled only while a turn runs. It shows
the stop icon and no word, so the row of the options of an agent keeps its
room; its tooltip says what it does.
"""
function make_assistant_stop_button(a::Assistant)
    button = WidgetButton(""; icon = :stop, tooltip = "Stop the turn.",
                          action = editor -> evaluate_operation(editor, CancelAssistantTurnOperation(a)))
    set_cell_computation!(getfield(button, :enabled), () -> is_assistant_turn_running(a))
    button
end

"""
    make_assistant_picture_button(assistant) -> WidgetButton

The button that puts a picture into the draft of `assistant`, with
`AddDraftPictureOperation`: a picture of the part that the person selected with
Alt+double click, or else of the window. It shows the camera icon and no word; its
tooltip says what it does.
"""
make_assistant_picture_button(a::Assistant) =
    WidgetButton(""; icon = :camera,
                 tooltip = "Add a picture of the selected part, or of the window, to the message.",
                 action = editor -> evaluate_operation(editor, AddDraftPictureOperation(a)))

# The button that shows the work page of the agent of an assistant in a tab.
_make_assistant_work_button(a::Assistant) =
    WidgetButton(""; icon = :list,
                 tooltip = "Show the plans, the subagents and the tasks of the agent.",
                 action = editor -> (show_assistant_work!(a; editor); nothing))

# The category of the option of an external agent that turns its Remote Control on
# and off, so a person goes on with the session from another device. Its first
# value is off and its second on. ACP leaves a category that starts with `_`
# free, and ClaudeCodeACP gives it to its option.
const _REMOTE_CONTROL_CATEGORY = :_remote_control

# The button that turns the Remote Control of the agent of an assistant on or off:
# a click sets the other value of its option with `SetAgentOptionOperation`. It
# shows while the agent offers the option. A button has no look for a state that
# stays, so the icon says it: the crossed waves while Remote Control is off.
function _make_remote_control_button(a::Assistant)
    button = WidgetButton(""; icon = :broadcast_off,
                          action = editor -> _switch_remote_control!(editor, a))
    set_cell_computation!(getfield(button, :visible),
                          () -> _find_agent_option(a, _REMOTE_CONTROL_CATEGORY) !== nothing)
    set_cell_computation!(getfield(button.action, :icon),
                          () -> _is_remote_control_on(a) ? :broadcast : :broadcast_off)
    set_cell_computation!(getfield(button, :tooltip), () -> _is_remote_control_on(a) ?
        "Remote Control is on: the session goes on from claude.ai/code or the Claude app too. Turn it off." :
        "Turn Remote Control on, to go on with the session from claude.ai/code or the Claude app.")
    button
end

# Whether the option of Remote Control holds its second value, which is on.
function _is_remote_control_on(a::Assistant)
    option = _find_agent_option(a, _REMOTE_CONTROL_CATEGORY)
    option !== nothing && length(option.values) == 2 && option.current_value == option.values[2].value
end

function _switch_remote_control!(editor, a::Assistant)
    option = _find_agent_option(a, _REMOTE_CONTROL_CATEGORY)
    (option === nothing || length(option.values) != 2) && return nothing
    value = option.values[_is_remote_control_on(a) ? 1 : 2].value
    evaluate_operation(editor, SetAgentOptionOperation(a, option.id, value))
end

# The options of an external agent that the bar shows, in this order, with the
# word that names each one.
const _AGENT_OPTION_BAR = ((:model, "Model"), (:thought_level, "Effort"), (:mode, "Mode"))

"""
    make_agent_option_bar(assistant) -> WidgetMenu

A row of menus for the options of the external agent of `assistant`: its model,
how much it reasons (its effort), and its mode. Each menu says the value that
holds, and a pick sets the option with `SetAgentOptionOperation`. Before a
session is open there are no options, and the row is one item, "Start the
agent", which starts the agent with `StartExternalAgentOperation`. A menu whose
option the agent does not have is hidden.

A last menu, "Commands", lists the commands that the agent offers, each with
its description as the tooltip. A pick writes `/name ` into the draft with
`ComposerInputOperation`, and the person completes and sends it. The agent
gives its commands with the first prompt, so the menu shows from then on.
"""
function make_agent_option_bar(a::Assistant)
    items = Any[]
    for (index, (category, word)) in enumerate(_AGENT_OPTION_BAR)
        item = WidgetMenuItem(word; action = editor -> evaluate_operation(editor, StartExternalAgentOperation(a)))
        set_cell_computation!(item, () -> _get_agent_option_label(a, category, word, index))
        set_cell_computation!(getfield(item, :tooltip), () -> _make_agent_option_note(a, category))
        set_cell_computation!(getfield(item, :visible),
                              () -> isempty(a.agent_options) ? index == 1 :
                                    _find_agent_option(a, category) !== nothing)
        set_cell_computation!(getfield(item, :submenu), () -> _make_agent_option_menu(a, category))
        push!(items, item)
    end
    commands = WidgetMenuItem("Commands")
    set_cell_computation!(getfield(commands, :visible), () -> !isempty(a.agent_commands))
    set_cell_computation!(getfield(commands, :submenu), () -> _make_agent_command_menu(a))
    push!(items, commands)
    sign_out = WidgetMenuItem("Sign out"; tooltip = "Sign the agent out.",
                              action = editor -> evaluate_operation(editor, SignOutAgentOperation(a)))
    set_cell_computation!(getfield(sign_out, :visible), () -> !isempty(a.agent_options) && _has_agent_sign_out(a))
    push!(items, sign_out)
    WidgetMenu(items; orientation = :horizontal)
end

# The commands of the agent, each written into the draft when it is picked.
function _make_agent_command_menu(a::Assistant)
    commands = a.agent_commands
    isempty(commands) && return nothing
    WidgetMenu(Any[WidgetMenuItem("/" * command.name;
                                  tooltip = isempty(command.description) ? nothing : command.description,
                                  action = editor -> evaluate_operation(editor,
                                      ComposerInputOperation(a.draft, "/" * command.name * " ")))
                   for command in commands])
end

function _find_agent_option(a::Assistant, category::Symbol)
    options = a.agent_options
    index = findfirst(option -> option.category === category, options)
    index === nothing ? nothing : options[index]
end

function _get_agent_option_label(a::Assistant, category::Symbol, word::String, index::Int)
    option = _find_agent_option(a, category)
    option === nothing && return index == 1 && isempty(a.agent_options) ? "Start the agent" : word
    value = findfirst(value -> value.value == option.current_value, option.values)
    word * ": " * (value === nothing ? option.current_value : option.values[value].name)
end

# What the menu of an option says when the pointer rests: the description that the
# agent gives, or nothing when it gives none.
function _make_agent_option_note(a::Assistant, category::Symbol)
    option = _find_agent_option(a, category)
    (option === nothing || isempty(option.description)) && return nothing
    TooltipNote(; title = option.name, text = option.description)
end

# The values of one option, with a mark before the one that holds.
function _make_agent_option_menu(a::Assistant, category::Symbol)
    option = _find_agent_option(a, category)
    option === nothing && return nothing
    WidgetMenu(Any[WidgetMenuItem((value.value == option.current_value ? "✓ " : "   ") * value.name;
                                  tooltip = isempty(value.description) ? nothing : value.description,
                                  action = editor -> evaluate_operation(editor,
                                      SetAgentOptionOperation(a, option.id, value.value)))
                   for value in option.values])
end

"""
    format_agent_usage(usage) -> String

The short line that says how much of its context window a session of an external
agent uses, as `"36k / 1M"`, with what the session has cost when the agent says,
as `"2k / 200k · 0.46 USD"`. Empty for `nothing`. The tooltip of the line says
it in words; see [`describe_agent_usage`](@ref).
"""
function format_agent_usage(usage)
    usage === nothing && return ""
    text = _format_token_count(usage.used) * " / " * _format_token_count(usage.size)
    usage.cost === nothing ? text : text * " · " * _format_agent_cost(usage)
end

"""
    describe_agent_usage(usage) -> Union{Nothing,String}

What the short line of [`format_agent_usage`](@ref) means, for its tooltip: as
`"The session uses 36k of the 1M tokens of its context."`, with what it has
cost when the agent says. `nothing` for `nothing`.
"""
function describe_agent_usage(usage)
    usage === nothing && return nothing
    text = "The session uses " * _format_token_count(usage.used) * " of the " *
           _format_token_count(usage.size) * " tokens of its context."
    usage.cost === nothing ? text : text * " It has cost " * _format_agent_cost(usage) * "."
end

_format_agent_cost(usage) = string(round(usage.cost; digits = 2)) * " " * usage.currency

_format_token_count(count::Integer) =
    count >= 1_000_000 ? _format_one_decimal(count / 1_000_000) * "M" :
    count >= 1_000 ? string(round(Int, count / 1_000)) * "k" : string(count)

_format_one_decimal(value::Real) = (rounded = round(value; digits = 1);
                                    isinteger(rounded) ? string(Int(rounded)) : string(rounded))
