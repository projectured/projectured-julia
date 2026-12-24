# Fragment of `ResearchModule` — the outline of a study as widgets: a row for each
# item, built of the parts of the outline kit, and the sections of a study.
#
# The output holds the documents of the input that are not prose — the design of
# an experiment, the content of a result — and the renderer draws each of them
# through the view of its own domain. So text, Markdown, syntax and widgets mix in
# one outline, and an edit in any of them edits the document itself. The maps of
# this file translate a path between the input and the output by the places where
# those documents sit.
#
# The row of an item needs no study, so an item draws the same in a Markdown page,
# a workflow element or a vertex of a graph. What needs the study — the fold of a
# row, the links into an item, the date of a row — is drawn only in the outline.

# ── The projections ──────────────────────────────────────────────────────

"""
    ResearchItemToWidget(; outline)

Draw an item of a study as one row of an outline.

The column of its facts holds its mark, the icon of its kind in the colour of its
status, its id, its author and its local time. Its text, the statement, the title
or the citation, stands beside them, and under it only the fields that hold a
value, each after the word of its meaning, the links of the item as chips, and
the prediction, the design, the method or the content through the view of its own
domain. `outline` holds the values of an `OutlineTheme`.
"""
@projection UntrackedCell struct ResearchItemToWidget <: Projection
    outline::NamedTuple = make_outline_values_field(nothing, nothing)
end

"""
    ResearchStudyToWidget(; outline)

Draw a study as its outline: the title, the counts of the statuses, then a section
for each kind of item that has items, in the order of the work, with a row for
each item.

A row shows its fold and its menu while the pointer is on it or the caret is in
it, the links into its item beside the links out of it, and its date where the
day differs from the day of the row above.
"""
@projection UntrackedCell struct ResearchStudyToWidget <: Projection
    outline::NamedTuple = make_outline_values_field(nothing, nothing)
end

"""
    make_research_projections(; theme = nothing, widget_theme = nothing) -> NamedTuple

The projections of a study, `item` for the row of an item and `study` for the
outline, with the values of the `OutlineTheme` `theme` and the roles of the
`WidgetTheme` `widget_theme`, each scaled or not, or of the default theme for `nothing`. Each one makes widgets; a renderer chains it with
`VerticalLayoutToGraphicsCanvas`, as `make_research_graphics_entries` does.
"""
function make_research_projections(; theme = nothing, widget_theme = nothing)
    outline = make_outline_values_field(theme, widget_theme)
    (; item = ResearchItemToWidget(; outline), study = ResearchStudyToWidget(; outline))
end

"""
    make_research_graphics_entries(; measure, appearance) -> Vector{Pair{Type,Any}}

The rows of the renderer for the documents of a study: the outline of a study and
the row of each kind of item, each chained with `VerticalLayoutToGraphicsCanvas`,
so the widgets that it makes come back through the renderer, and the map of a
study through `make_research_map_projection`. The styles are those of the
`OutlineTheme` and the `WidgetTheme` of `appearance`.
"""
function make_research_graphics_entries(; measure, appearance)
    projections = make_research_projections(; theme = get_scaled_theme!(appearance, OutlineTheme),
                                            widget_theme = get_scaled_theme!(appearance, WidgetTheme))
    item = ChainingProjection(projections.item, VerticalLayoutToGraphicsCanvas())
    # The view of a study is a vertical layout, and in the map view a grid that gives
    # the map the rest of the height.
    view = TypeDispatchingProjection(VerticalLayout => VerticalLayoutToGraphicsCanvas(),
                                     GridLayout => GridLayoutToGraphicsCanvas())
    entries = Pair{Type,Any}[ResearchStudy => ChainingProjection(projections.study, view)]
    for kind in RESEARCH_KINDS
        push!(entries, kind.type => item)
    end
    push!(entries, ResearchMap => make_research_map_projection(; measure,
                                      outline_theme = get_scaled_theme!(appearance, OutlineTheme),
                                      widget_theme = get_scaled_theme!(appearance, WidgetTheme)))
    entries
end

# ── The IO map ───────────────────────────────────────────────────────────

# The places of the documents of the input in the output are `OutlineSlot`s of
# the outline kit, which one build makes with its output.
@iomap struct ResearchToWidgetIoMap
    projection::Any
    input::Any
    output::Any
    slots::Any
end

_make_field_step(name::AbstractString) = FieldReferenceStep(String(name))
_make_field_step(name::Symbol) = FieldReferenceStep(String(name))
_make_element_step(index::Integer) = RangeReferenceStep(index - 1, index)

# The steps of a child of a container in the output: its `children` field and its
# 1-based index.
_get_child_steps(index::Integer) = Any[_make_field_step("children"), _make_element_step(index)]

const _ResearchProjection = Union{ResearchItemToWidget, ResearchStudyToWidget}

map_reference_forward(p::_ResearchProjection, iomap::ResearchToWidgetIoMap, reference) =
    map_outline_view_forward(p, iomap.slots, reference)

# A caret in a text that the view drew in the row of a record, such as its id, is
# the step of the view at the record; any other part that the view drew is the
# record, or the part of the view.
function map_reference_backward(p::_ResearchProjection, iomap::ResearchToWidgetIoMap, reference)
    reference isa Reference || return nothing
    found = map_outline_backward(iomap.slots, reference;
                                 introduce = (record, path) -> make_outline_row_text_reference(p, iomap, record, path))
    found === nothing &&
        return invoke(map_reference_backward, Tuple{Projection, Any, Any}, p, iomap, reference)
    try
        annotate_reference_types(iomap.input, found)
    catch
        found
    end
end

# A plain click on a text that the view drew in the row of a record, such as its
# id, chooses the record; an Alt+click puts the caret there.
read_gesture(p::_ResearchProjection, iomap::ResearchToWidgetIoMap, click::MouseClick; answer = nothing) =
    read_outline_row_click(p, iomap, click; answer)

# Every document that one build made holds its part of the image of the selection
# and of the part under the pointer of the input, by the slots of the same build.
_route_research_paths!(p, input, slots, output, embedded) =
    route_outline_paths!(input, output, path -> map_outline_view_forward(p, slots, path); embedded)

# The IO map of a view whose output and slots one computation builds: a change of
# what the build reads builds a new output, and the stage after this one prints it
# again.
function _make_research_iomap(p, input, build)
    built = Cell(@computation build())
    ResearchToWidgetIoMap(p, input, Cell(@computation built[].output), Cell(@computation built[].slots))
end

# ── Texts ────────────────────────────────────────────────────────────────

# The slots of a text field at `place` that shows the field `field` of the item at
# `prefix`: a path into its value is a path into the content of the field, and the
# whole text is the whole field.
function _push_text_slots!(slots, prefix, field, place)
    push!(slots, OutlineSlot(vcat(prefix, Any[_make_field_step(field), _make_field_step("value")]),
                              vcat(place, Any[_make_field_step("content")])))
    push!(slots, OutlineSlot(vcat(prefix, Any[_make_field_step(field)]), place))
end

# The widget that shows the text field `field` of `document` at `place`, with its
# slots: a quiet field of prose for a `PrimitiveString`, and the document itself,
# drawn through the view of its domain, for any other document.
function _make_text_part!(slots, embedded, outline, document, prefix, field::Symbol, place;
                          role::Symbol = :text, line::Union{Nothing, Symbol} = :text_line,
                          placeholder = nothing)
    text = getproperty(document, field)
    if text isa PrimitiveString
        _push_text_slots!(slots, prefix, field, place)
        return make_outline_text(outline, () -> something(text.value, ""); role, line, placeholder)
    end
    push!(slots, OutlineSlot(vcat(prefix, Any[_make_field_step(field)]), place))
    text isa Document && push!(embedded, text)
    text
end

# Whether the text field `field` of `item` holds a value. The answer is a cell of
# its own, which stops at the same answer, so a key that adds a character to a
# value that has one builds no outline.
function _is_filled(item, field::Symbol)
    filled = Cell(@computation !isempty(_format_plain_text(getproperty(item, field))))
    filled[]
end

# ── Times ────────────────────────────────────────────────────────────────

# The local time of the moment that the text `text` names, or `nothing`.
function _find_research_local_time(text::AbstractString)
    time = find_research_time(text)
    time === nothing ? nothing : Libc.TmStruct(Dates.datetime2unix(time))
end

# The local time of an item to the minute, as "07:12".
function _format_research_clock(text::AbstractString)
    local_time = _find_research_local_time(text)
    local_time === nothing ? "" : Libc.strftime("%H:%M", local_time)
end

# The local day of an item, as a key that compares, or `nothing`.
function _get_research_day(text::AbstractString)
    local_time = _find_research_local_time(text)
    local_time === nothing ? nothing : Libc.strftime("%Y-%m-%d", local_time)
end

# The local day of an item as a person reads it, as "22 Oct".
function _format_research_day(text::AbstractString)
    local_time = _find_research_local_time(text)
    local_time === nothing ? "" : lstrip(Libc.strftime("%d %b", local_time), '0')
end

# ── The row of an item ───────────────────────────────────────────────────

# The field that names an item on the first line of its row, and the word that
# its empty field shows.
_get_name_field(::Union{ResearchExperiment, ResearchAnalysis, ResearchResult}) = (:title, "Title")
_get_name_field(::ResearchSource) = (:citation, "Citation")
_get_name_field(::ResearchItem) = (:statement, "Statement")

# The other texts of an item, each with the word before it and the name that its
# empty field shows, in the order of the row.
const _RESEARCH_TEXT_ROWS = ((:criterion, "answered by", "Criterion"), (:purpose, "decides", "Purpose"),
                             (:summary, "says", "Summary"), (:reason, "because", "Reason"),
                             (:caveats, "but", "Caveats"))

# The document of an item that the row shows under its texts.
const _RESEARCH_CONTENT_FIELDS = (:prediction, :design, :method, :content)

# The word for a link, as the row says it before the linked item.
_get_link_word(::ResearchAnswer, ::Val{:question}) = "answers"
_get_link_word(::ResearchItem, ::Val{:question}) = "addresses"
_get_link_word(::ResearchItem, ::Val{:parent}) = "refines"
_get_link_word(::ResearchItem, ::Val{:origin}) = "from"
_get_link_word(::ResearchItem, ::Val{:basis}) = "rests on"
_get_link_word(::ResearchItem, ::Val{name}) where {name} = string(name)

# The word for a link into an item, as the row of the linked item says it before
# the item that links to it.
_get_back_link_word(::ResearchAnswer, ::Val{:question}) = "answered in"
_get_back_link_word(::ResearchItem, ::Val{:question}) = "addressed by"
_get_back_link_word(::ResearchItem, ::Val{:parent}) = "refined by"
_get_back_link_word(::ResearchItem, ::Val{:origin}) = "gives"
_get_back_link_word(::ResearchItem, ::Val{:basis}) = "basis of"
_get_back_link_word(::ResearchItem, ::Val{:tests}) = "tested by"
_get_back_link_word(::ResearchItem, ::Val{:uses}) = "used by"
_get_back_link_word(::ResearchItem, ::Val{:supports}) = "supported by"
_get_back_link_word(::ResearchItem, ::Val{:opposes}) = "opposed by"
_get_back_link_word(::ResearchItem, ::Val{:accepts}) = "accepted by"
_get_back_link_word(::ResearchItem, ::Val{:rejects}) = "rejected by"
_get_back_link_word(::ResearchItem, ::Val{name}) where {name} = string(name) * " of"

"""
    describe_research_link(item, name, linked) -> String

The line that a reader of `item` says for its link `name` to `linked`: the word of
the link, the id of the linked item and its text, as in
`"supports H1 A queue capacity of 13 is enough."`.

Use it to say in one line how an item refers to another.

# Example

    question_1 = ResearchQuestion(id = "Q1", statement = PrimitiveString("Which buffer is enough?"))
    hypothesis_1 = ResearchHypothesis(id = "H1", statement = PrimitiveString("13 packets are enough."), question = question_1)
    line_1 = describe_research_link(hypothesis_1, :question, question_1)

See also `collect_research_links` and `describe_research_expectation`.

For the assistant.
"""
function describe_research_link end

describe_research_link(item::ResearchItem, name::Symbol, linked) =
    _get_link_word(item, Val(name)) * " " *
    (linked isa ResearchItem ? linked.id * " " * _format_plain_text(get_research_item_text(linked)) :
                               string(nameof(typeof(linked))))
describe_research_link(item::ReferencedDocument, name::Symbol, linked) =
    describe_research_link(get_document(item), name, linked)

"""
    describe_research_expectation(expectation) -> String

The line that a row shows for an expectation: the bounds, and what the check
reads, as in `"expects a value ≤ 0.01 of drop rate at K = 13"`.

Use it to say in one line what a prediction of a hypothesis expects.

# Example

    expectation_1 = ResearchExpectation(upper = 0.01)
    line_1 = describe_research_expectation(expectation_1)

See also `describe_research_link` and `ResearchExpectation`.

For the assistant.
"""
function describe_research_expectation end

function describe_research_expectation(expectation::ResearchExpectation)
    bounds = if expectation.reference !== nothing
        "within " * string(something(expectation.tolerance, 0)) * " of " *
            (expectation.reference isa FormulaFormula ? expectation.reference.name : "its reference")
    elseif expectation.lower !== nothing && expectation.upper !== nothing
        "in [" * string(expectation.lower) * ", " * string(expectation.upper) * "]"
    elseif expectation.upper !== nothing
        "≤ " * string(expectation.upper)
    elseif expectation.lower !== nothing
        "≥ " * string(expectation.lower)
    else
        "with no bound"
    end
    selection = expectation.result_selection
    what = selection === nothing ? "nothing yet" :
           selection isa Document ? _format_plain_text(selection) : string(selection)
    "expects a value " * bounds * " of " * (isempty(what) ? string(nameof(typeof(selection))) : what)
end

describe_research_expectation(expectation::ReferencedDocument) =
    describe_research_expectation(get_document(expectation))

# The links of `item` as groups of a word and the linked documents, in the order of
# its fields, then the links into it from the other items of `study`, which the
# outline shows and the row of an item alone does not.
function _collect_relation_groups(item::ResearchItem, study)
    groups = Pair{String, Vector{Any}}[]
    add!(word, linked) = (index = findfirst(group -> group.first == word, groups);
                          index === nothing ? push!(groups, word => Any[linked]) : push!(groups[index].second, linked))
    for (name, linked) in collect_research_links(item)
        add!(_get_link_word(item, Val(name)), linked)
    end
    study === nothing && return groups
    for other in collect_study_items(study)
        other === item && continue
        for (name, linked) in collect_research_links(other)
            linked === item && add!(_get_back_link_word(other, Val(name)), other)
        end
    end
    groups
end

# The chip of a linked document: the id of an item, whose text the pointer shows,
# and a press on which selects the item and brings its row into view; or the name
# of the type of any other document.
# The text of the tooltip is a live label, so an edit of the linked text draws
# the tooltip again and builds no outline.
_make_relation_chip(outline, linked::ResearchItem) =
    make_outline_chip(outline, linked.id, "Go to " * linked.id, () -> SelectDocumentOperation(linked);
                      tooltip = TooltipNote(; title = linked.id,
                                            text = WidgetLabel(() -> _format_plain_text(get_research_item_text(linked)))))
_make_relation_chip(outline, linked) =
    make_outline_label(outline, string(nameof(typeof(linked))), :relation_text)

# The role of the colour that shows `status`, in the mark of a row and in the badge
# of the explorer: an accepted item draws as a success, a rejected one as an error.
# An open item has none, and its badge draws as an outline.
_get_status_badge_role(status::Symbol) =
    status === :accepted ? :success :
    status === :rejected ? :error : nothing

# The mark of an item: the icon of its kind in the colour of its status, with a dot
# once a decision settled it.
function _make_research_icon(item::ResearchItem)
    icon = _RESEARCH_ICONS[get_research_kind(typeof(item)).field]
    has_research_status(item) || return WidgetIcon(icon)
    role = _get_status_badge_role(item.status)
    WidgetIcon(icon; role, bottom_right = item.status === :open ? nothing : WidgetIconMark(:dot; role))
end

# The author of an item as an avatar, and its local time.
function _make_research_when(outline, item::ResearchItem)
    avatar = item.author === :assistant ?
        make_outline_avatar(outline, :sparkle; color = outline.assistant_color,
                            tooltip = TooltipNote(; title = "The assistant")) :
        make_outline_avatar(outline, :user; tooltip = TooltipNote(; title = "The person"))
    Any[avatar, make_outline_label(outline, _format_research_clock(item.time), :time_text)]
end

# The row of `item`, at `place` in the output, with its slots: the column of its
# facts, its text and what stands under it, and its menu. `prefix` is the path of
# the item from the input. `study` is `nothing` for the row of an item alone, which
# has no fold, no menu, no links into it and no date. `shows_date` puts the local
# day of the item among its facts.
function _make_research_row!(slots, embedded, outline, item::ResearchItem, study, prefix, place;
                             folded::Bool = false, shows_date::Bool = false)
    body_place = vcat(place, Any[_make_field_step("content")], _get_child_steps(2), Any[_make_field_step("child")])
    body_rows = Any[]
    next_body_place() = vcat(body_place, _get_child_steps(length(body_rows) + 1))

    # What stands under the text: the fields that hold a value, the links and the
    # documents. A folded row shows none of them.
    editing = study !== nothing && !folded && study.editing == item.id && _is_caret_in_item(study, prefix)
    fields = folded ? Any[] : Any[(field, word, name) for (field, word, name) in _RESEARCH_TEXT_ROWS
                                   if hasfield(typeof(item), field) && (editing || _is_filled(item, field))]
    groups = folded ? Pair{String, Vector{Any}}[] : _collect_relation_groups(item, study)
    contents = folded ? Any[] : Any[field for field in _RESEARCH_CONTENT_FIELDS
                                    if hasfield(typeof(item), field) && getproperty(item, field) !== nothing]
    has_link = !folded && item isa ResearchSource && !isempty(item.link)
    elements = folded ? Any[] : collect(item.elements)
    has_under = !isempty(fields) || !isempty(groups) || !isempty(contents) || has_link || !isempty(elements)

    # The facts: the fold, the mark and the id on the first line; the author and
    # the time on the second, and the day on the third. A row of one line keeps
    # only the first, and its author, time and day follow its text.
    revealed = Any[]
    fold = if study === nothing
        nothing
    elseif has_under || folded
        control = make_outline_control(outline, folded ? :chevron_right : :chevron_down,
                                       (folded ? "Unfold " : "Fold ") * item.id,
                                       () -> _make_fold_operation(study, item))
        push!(revealed, control)
        control
    else
        make_outline_spacer(outline)
    end
    compute_menu = study === nothing ? nothing : () -> _make_research_menu(study, item, folded)
    open_menu = compute_menu === nothing ? (() -> nothing) : () -> make_outline_menu_operation(item.id, compute_menu)
    mark = make_outline_mark(outline, _make_research_icon(item), "The menu of " * item.id, open_menu)
    id = make_outline_label(outline, item.id, :id_text)
    first_line = Any[part for part in (fold, mark, id) if part !== nothing]
    when = _make_research_when(outline, item)
    day = shows_date ? Any[make_outline_label(outline, _format_research_day(item.time), :time_text)] : Any[]
    lines = has_under ? filter(!isempty, Any[first_line, when, day]) : Any[first_line]
    trailing = nothing
    if !has_under
        trailing_parts = vcat(when, day)
        trailing = HorizontalLayout(trailing_parts; gap = outline.item_gap, vertical_align = :center)
        set_outline_children_paths!(trailing_parts, trailing, FieldReferenceStep("children"))
    end

    # The text, with the author and the time after it when nothing stands under it.
    (name_field, placeholder) = _get_name_field(item)
    role = has_research_status(item) && item.status === :rejected ? :quiet_text : :text
    line_place = next_body_place()
    if trailing === nothing
        push!(body_rows, _make_text_part!(slots, embedded, outline, item, prefix, name_field, line_place;
                                          role, placeholder))
    else
        text = _make_text_part!(slots, embedded, outline, item, prefix, name_field,
                                vcat(line_place, _get_child_steps(1)); role, placeholder)
        line_parts = Any[text, trailing]
        line = FlowLayout(line_parts; horizontal_gap = outline.column_gap, vertical_align = :center)
        set_outline_children_paths!(line_parts, line, FieldReferenceStep("children"); embedded)
        push!(body_rows, line)
    end

    draft = study === nothing ? nothing : study.deciding
    draft isa ResearchDecisionDraft && draft.item === item &&
        push!(body_rows, _make_decision_panel!(slots, embedded, outline, study, draft, next_body_place()))

    for (field, word, name) in fields
        value_place = vcat(next_body_place(), _get_child_steps(2), Any[_make_field_step("child")])
        value = _make_text_part!(slots, embedded, outline, item, prefix, field, value_place;
                                 role = :field_text, line = :field_line, placeholder = name)
        push!(body_rows, make_outline_field(outline, word, value; embedded))
    end
    has_link && push!(body_rows, make_outline_field(outline, "at",
                                                    make_outline_label(outline, item.link, :field_text;
                                                                       line = :field_line)))
    if editing
        for name in _collect_link_fields(item)
            push!(body_rows, make_outline_field(outline, _get_link_word(item, Val(name)),
                                                _make_link_editor(outline, study, item, name)))
        end
    elseif !isempty(groups)
        push!(body_rows, make_outline_relations(outline,
            [word => Any[_make_relation_chip(outline, linked) for linked in linked_items]
             for (word, linked_items) in groups]))
    end
    for field in contents
        value = getproperty(item, field)
        if value isa ResearchExpectation
            push!(body_rows, make_outline_field(outline, "predicts",
                make_outline_label(outline, () -> replace(describe_research_expectation(value), r"^expects " => ""),
                                   :field_text; line = :field_line)))
        elseif value isa Document
            push!(slots, OutlineSlot(vcat(prefix, Any[_make_field_step(field)]), next_body_place()))
            push!(embedded, value)
            push!(body_rows, value)
        else
            push!(body_rows, make_outline_label(outline, string(value), :field_text))
        end
    end
    # The elements, each through the view of its own domain, in a light inset.
    for (index, element) in enumerate(elements)
        block_place = next_body_place()
        element_path = vcat(prefix, Any[_make_field_step("elements"), _make_element_step(index)])
        push!(slots, OutlineSlot(element_path, vcat(block_place, get_outline_element_steps())))
        push!(slots, OutlineSlot(element_path, block_place; whole = true))
        element isa Document && push!(embedded, element)
        kind = string(nameof(typeof(element)))
        control = make_outline_control(outline, :ellipsis, "The menu of the element",
                                       () -> make_outline_menu_operation(kind, () -> make_element_menu(item, index));
                                       size = :avatar_size)
        push!(body_rows, make_outline_element(outline; content = element, menu = control, revealed = Any[control]))
    end

    menu = nothing
    if study !== nothing
        menu = make_outline_control(outline, :ellipsis, "The menu of " * item.id, open_menu;
                                    size = :avatar_size)
        push!(revealed, menu)
    end
    isempty(prefix) || push!(slots, OutlineSlot(prefix, place; whole = true))
    keys = study === nothing ? GestureBinding[] : _make_research_row_keys(study, item)
    body = VerticalLayout(body_rows; child_width = Fill)
    set_outline_children_paths!(body_rows, body, FieldReferenceStep("children"); embedded)
    make_outline_row(outline; facts = make_outline_facts(outline, lines), body, menu, revealed,
                     title = item.id, compute_menu, keys)
end

# Whether the caret of `study` is in the item at `prefix`. The answer is a cell of
# its own, which stops at the same answer, so a key in the row builds no outline.
function _is_caret_in_item(study, prefix)
    inside = Cell(@computation begin
        selection = get_selection(study)
        selection isa Reference || return false
        steps = collect(get_reference_steps(strip_reference_types(selection)))
        length(steps) >= length(prefix) &&
            all(_is_same_research_step(steps[i], prefix[i]) for i in eachindex(prefix))
    end)
    inside[]
end

_is_same_research_step(a::FieldReferenceStep, b::FieldReferenceStep) = a.name == b.name
_is_same_research_step(a::RangeReferenceStep, b::RangeReferenceStep) = a.start == b.start && a.stop == b.stop
_is_same_research_step(::Any, ::Any) = false

# The fields of `item` that link it to other items, in the order of the type.
_collect_link_fields(item::ResearchItem) =
    Symbol[name for name in fieldnames(typeof(item))
           if name in _RESEARCH_LINK_FIELDS || name in _RESEARCH_LINK_LIST_FIELDS]

# A link field in the full form of a row: the chips of its items and a "+" that
# opens the list of the items of the study, which a person types into to match by
# id and text.
function _make_link_editor(outline, study, item, name::Symbol)
    value = getproperty(item, name)
    linked = name in _RESEARCH_LINK_LIST_FIELDS ? collect(value) : value === nothing ? Any[] : Any[value]
    word = _get_link_word(item, Val(name))
    add = make_outline_mark(outline, WidgetIcon(:plus), "Link " * item.id * " " * word * " an item",
                            () -> make_choice_list_operation(item.id * " " * word, _make_link_choice_list(study, item, name)))
    parts = vcat(Any[_make_relation_chip(outline, other) for other in linked], Any[add])
    editor = HorizontalLayout(parts; gap = outline.item_gap, vertical_align = :center)
    set_outline_children_paths!(parts, editor, FieldReferenceStep("children"))
    editor
end

# The list of the items that `item` can link to in the field `name`: every other
# item of the study, matched by its id and its text.
function _make_link_choice_list(study, item, name::Symbol)
    find = query -> begin
        words = lowercase(strip(query))
        WidgetChoice[WidgetChoice(other.id; value = other,
                                  note = _cut_research_note(_format_plain_text(get_research_item_text(other))))
                     for other in collect_study_items(study)
                     if other !== item && occursin(words, lowercase(other.id * " " *
                                                   _format_plain_text(get_research_item_text(other))))]
    end
    WidgetChoiceList(; prompt = "Link", placeholder = "type an id or a word", empty = "No item matches", find,
                     choose = other -> _make_link_operation(item, name, other))
end

# The write of a link from `item` to `other` in the field `name`: the end of a list,
# or the one item of a field.
_make_link_operation(item, name::Symbol, other) =
    name in _RESEARCH_LINK_LIST_FIELDS ?
        make_insert_elements_operation(Reference(FieldReferenceStep(String(name))),
                                       length(getproperty(item, name)) + 1, Any[other]; root = item) :
        ReplaceReferencedValueOperation(item, String(name), other)

# A short note of a text: its first 40 characters.
_cut_research_note(text::AbstractString) = length(text) <= 40 ? String(text) : String(first(text, 39)) * "…"

# Whether the caret of `item` stands at the end of the text that names it.
function _is_caret_at_name_end(item::ResearchItem)
    selection = get_selection(item)
    selection isa Reference || return false
    steps = collect(get_reference_steps(strip_reference_types(selection)))
    field = first(_get_name_field(item))
    count = length(_format_plain_text(getproperty(item, field)))
    length(steps) == 3 && steps[1] isa FieldReferenceStep && steps[1].name == string(field) &&
        steps[3] isa RangeReferenceStep && steps[3].start == steps[3].stop == count
end

# The move of `item` in the list of its kind from `index` to `at`, with the caret
# where it was in the item.
function _make_move_item_operation(study, item, index, at)
    field = Reference(FieldReferenceStep(String(get_research_kind(item).field)))
    caret = something(get_selection(item), EmptyReference())
    CompoundOperation(Any[make_delete_elements_operation(field, index; root = study),
                          make_insert_elements_operation(field, at, Any[item]; root = study),
                          SelectDocumentOperation(item, copy_reference(strip_reference_types(caret)))])
end

# The keys of the row of an item: Return at the end of its text adds an item of the
# same kind with the caret in it, and Alt+Up and Alt+Down move it in the list of
# its kind.
function _make_research_row_keys(study, item::ResearchItem)
    kind = get_research_kind(item)
    items() = getproperty(study, kind.field)
    place() = something(findfirst(other -> other === item, collect(items())), 0)
    add = (_, _, _) -> _is_caret_at_name_end(item) ?
        _make_add_and_type_operation(study, make_research_item(study, kind.type; author = :person)) : nothing
    move_up = (_, _, _) -> (index = place(); index > 1 ? _make_move_item_operation(study, item, index, index - 1) : nothing)
    move_down = (_, _, _) -> (index = place();
                           0 < index < length(items()) ? _make_move_item_operation(study, item, index, index + 1) : nothing)
    binding(pattern, make, description) = GestureBinding(pattern, make; description, domain = "research")
    GestureBinding[
        binding(KeyPressPattern('\n'; modifiers = Symbol[]), add, "Add an item of the same kind"),
        binding(KeyDownPattern(:up; modifiers = [:alt]), move_up, "Move the item up"),
        binding(KeyDownPattern(:down; modifiers = [:alt]), move_down, "Move the item down"),
    ]
end

print_document(p::ResearchItemToWidget, recursion, item::ResearchItem,
               ctx::PrinterContext) =
    _make_research_iomap(p, item, () -> _build_item_view(p, item))

function _build_item_view(p::ResearchItemToWidget, item::ResearchItem)
    outline = unwrap_cell(p.outline)
    slots = Any[]
    embedded = Base.IdSet{Any}()
    row = _make_research_row!(slots, embedded, outline, item, nothing, Any[], _get_child_steps(1))
    rows = Any[row]
    output = VerticalLayout(rows; child_width = Fill)
    set_outline_children_paths!(rows, output, FieldReferenceStep("children"))
    _route_research_paths!(p, item, slots, output, embedded)
    (; output, slots)
end

# ── The outline of a study ───────────────────────────────────────────────

"The title of the section of each kind of item in the outline of a study."
_get_section_title(kind) =
    kind.field === :analyses ? "Analyses" :
    kind.field === :evidence ? "Evidence" :
    kind.field === :hypotheses ? "Hypotheses" :
    uppercase(kind.name[1:1]) * kind.name[2:end] * "s"

# The operation of a press on an add button: a new item of `type` by the person,
# with an empty text and the links of `fields`, at the end of its list.
_make_add_operation(study, type, fields...) =
    _make_add_and_type_operation(study, make_research_item(study, type; author = :person, fields...))

# The add of `item` to `study`, with the caret at the end of its name, so the
# person types the new item in place.
function _make_add_and_type_operation(study, item::ResearchItem)
    field = first(_get_name_field(item))
    text = getproperty(item, field)
    length_of_text = text isa PrimitiveString ? length(something(text.value, "")) : 0
    caret = Reference(FieldReferenceStep(string(field)), FieldReferenceStep("value"),
                      RangeReferenceStep(length_of_text, length_of_text))
    CompoundOperation(Any[make_add_research_item_operation(study, item), SelectDocumentOperation(item, caret)])
end

# The operation of a press on Record: a decision of the person that names the item,
# with the reason of the person and the items of `basis`.
function _make_decide_operation(study, item, status::Symbol; reason::AbstractString = "", basis = Any[])
    verb = status === :accepted ? "Accept " : "Reject "
    decision = make_research_item(study, ResearchDecision; author = :person,
                                  statement = verb * item.id, reason, basis = collect(Any, basis),
                                  accepts = status === :accepted ? Any[item] : Any[],
                                  rejects = status === :rejected ? Any[item] : Any[])
    make_record_decision_operation(study, decision)
end

# The evidence of `study` that bears on `item`: each that supports it or opposes it.
_collect_bearing_evidence(study, item) =
    Any[evidence for evidence in study.evidence
        if any(other -> other === item, collect(evidence.supports)) ||
           any(other -> other === item, collect(evidence.opposes))]

# The operation of "Accept…" and "Reject…": the panel of a decision in the row of
# `item`, with `status` as its verdict and the evidence that bears on the item as its
# basis. It is a write of view state.
_make_open_decision_operation(study, item, status::Symbol) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(study, "deciding",
        ResearchDecisionDraft(; item, verdict = status, basis = _collect_bearing_evidence(study, item))))

# The close of the panel of a decision, with nothing recorded.
_make_close_decision_operation(study) =
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(study, "deciding", nothing))

# The operation of Record: the decision of the draft, its status and its reason, and
# the close of the panel, in one edit.
function _make_record_draft_operation(study, draft::ResearchDecisionDraft)
    reason = _format_plain_text(draft.reason)
    CompoundOperation(Any[_make_decide_operation(study, draft.item, draft.verdict; reason, basis = draft.basis),
                          _make_close_decision_operation(study)])
end

# A button of the panel of a decision, which a press answers with `make()`.
_make_panel_button(name::AbstractString, make::Function) =
    WidgetButton(name; gestures = GestureBinding[GestureBinding(MouseClickPattern(:left), (_, _, _) -> make();
                                                                description = name, domain = "research")])

# The put of `other` in the basis of `draft`, or its take out of the basis.
function _make_basis_toggle_operation(draft::ResearchDecisionDraft, other)
    index = findfirst(element -> element === other, collect(draft.basis))
    path = Reference(FieldReferenceStep("basis"))
    index === nothing ?
        make_insert_elements_operation(path, length(draft.basis) + 1, Any[other]; root = draft) :
        make_delete_elements_operation(path, index; root = draft)
end

# The basis of the panel: a chip for each evidence that bears on the item of
# `draft`, on its ground while it is in the basis and with none while it is not.
# A press puts it in or takes it out, and the ground follows the basis, so a press
# builds no outline.
function _make_basis_line(outline, study, draft::ResearchDecisionDraft)
    candidates = _collect_bearing_evidence(study, draft.item)
    isempty(candidates) && return nothing
    chips = Any[]
    for other in candidates
        chip = make_outline_chip(outline, other.id, "Put " * other.id * " in the basis or take it out",
                                 () -> _make_basis_toggle_operation(draft, other);
                                 tooltip = TooltipNote(; title = other.id,
                                                       text = WidgetLabel(_format_plain_text(get_research_item_text(other)))))
        shown = chip.style.content_color
        for name in (:content_color, :padding_color)
            set_cell_computation!(getfield(chip.style, name), () ->
                any(element -> element === other, collect(draft.basis)) ? shown : color_transparent)
        end
        push!(chips, chip)
    end
    line = HorizontalLayout(chips; gap = outline.item_gap, vertical_align = :center)
    set_outline_children_paths!(chips, line, FieldReferenceStep("children"))
    make_outline_field(outline, "basis", line)
end

# The panel of the decision that the person writes in the row of an item, at
# `place` in the output: the verdict as a pair of toggles, the reason, the basis,
# and Record and Cancel. Escape cancels it. `prefix` is the path of the study from
# the input of the view.
function _make_decision_panel!(slots, embedded, outline, study, draft::ResearchDecisionDraft, place;
                               prefix = Any[])
    # The toggles write the draft, which keeps its own paths.
    push!(embedded, draft)
    verdict = WidgetToggleGroup(["Accept", "Reject"]; values = [:accepted, :rejected], target = draft,
                                field = "verdict")
    set_cell_computation!(getfield(verdict, :selected), () -> draft.verdict === :rejected ? 2 : 1)
    reason_place = vcat(place, Any[_make_field_step("content")], _get_child_steps(2))
    reason = _make_text_part!(slots, embedded, outline, draft, vcat(prefix, Any[_make_field_step("deciding")]), :reason,
                              reason_place; role = :field_text, line = :field_line, placeholder = "the reason")
    button_list = Any[_make_panel_button("Record", () -> _make_record_draft_operation(study, draft)),
                      _make_panel_button("Cancel", () -> _make_close_decision_operation(study))]
    buttons = HorizontalLayout(button_list; gap = outline.button_gap)
    set_outline_children_paths!(button_list, buttons, FieldReferenceStep("children"))
    cancel = GestureBinding(KeyDownPattern(:escape), (_, _, _) -> _make_close_decision_operation(study);
                            description = "Cancel the decision", domain = "research")
    basis = _make_basis_line(outline, study, draft)
    parts = basis === nothing ? Any[verdict, reason, buttons] : Any[verdict, reason, basis, buttons]
    column = VerticalLayout(parts; gap = outline.item_gap)
    set_outline_children_paths!(parts, column, FieldReferenceStep("children"); embedded)
    panel = WidgetCard(; variant = :muted, content = column,
                       margin = inset_default, border = inset_default, padding = outline.inset_padding,
                       gestures = GestureBinding[cancel])
    set_child_path_computations!(column, panel, FieldReferenceStep("content"))
    panel
end

# The operation of "Edit all fields": the row of `item` shows every field while the
# caret is in it, and the caret goes to the end of its text.
function _make_edit_all_operation(study, item)
    field = first(_get_name_field(item))
    count = length(_format_plain_text(getproperty(item, field)))
    caret = Reference(FieldReferenceStep(string(field)), FieldReferenceStep("value"), RangeReferenceStep(count, count))
    CompoundOperation(Any[ReplaceReferencedValueOperation(study, "editing", item.id),
                          SelectDocumentOperation(item, caret)])
end

# The operation of a press on the fold of the row of `item`: a write of view
# state, which a history does not record.
function _make_fold_operation(study, item)
    folded = String[id for id in study.folded if id != item.id]
    item.id in study.folded || push!(folded, item.id)
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(study, "folded", folded))
end

# The fold of every item of `items` with `fold`, or the unfold of each: a write of
# view state.
function _make_fold_all_operation(study, items, fold::Bool)
    ids = Set{String}(item.id for item in items)
    folded = String[id for id in study.folded if !(id in ids)]
    fold && append!(folded, (item.id for item in items))
    ReplaceViewStateOperation(ReplaceReferencedValueOperation(study, "folded", folded))
end

# The words of an add of a new item of `kind`, as "Add a question" and "Add evidence".
_describe_kind_add(kind) =
    kind.field === :evidence ? "Add evidence" :
    "Add " * (kind.name[1] in "aeiou" ? "an " : "a ") * kind.name

# The menu of a section of the outline of a study, whose rows are the items of
# `items`: the add of an item of `kind` for a section of a kind, the fold of all
# its items, and the other view.
function _make_section_menu(study, items, kind)
    elements = Any[]
    kind === nothing ||
        push!(elements, WidgetMenuItem(_describe_kind_add(kind); operation = _make_add_operation(study, kind.type)),
              WidgetSeparator())
    folded = Set{String}(study.folded)
    all_folded = all(item -> item.id in folded, items)
    push!(elements, WidgetMenuItem(all_folded ? "Unfold all" : "Fold all";
                                   operation = _make_fold_all_operation(study, items, !all_folded)))
    other = study.view === :time ? :kind : :time
    push!(elements, WidgetMenuItem(other === :time ? "View by time" : "View by kind";
                                   operation = ReplaceReferencedValueOperation(study, "view", other)))
    WidgetMenu(elements)
end

# The items of the menu that add an item linked to `item`, each with the operation
# that adds it, worded by the link.
_make_linked_add_items(study, item::ResearchQuestion) = Any[
    WidgetMenuItem("Add a hypothesis for " * item.id;
                   operation = _make_add_operation(study, ResearchHypothesis, :question => item)),
    WidgetMenuItem("Add an answer to " * item.id;
                   operation = _make_add_operation(study, ResearchAnswer, :question => item)),
]
_make_linked_add_items(study, item::ResearchHypothesis) = Any[
    WidgetMenuItem("Add an experiment that tests " * item.id;
                   operation = _make_add_operation(study, ResearchExperiment, :tests => Any[item])),
    WidgetMenuItem("Add evidence that supports " * item.id;
                   operation = _make_add_operation(study, ResearchEvidence, :supports => Any[item])),
]
_make_linked_add_items(study, item::Union{ResearchExperiment, ResearchAnalysis}) = Any[
    WidgetMenuItem("Add a result of " * item.id;
                   operation = _make_add_operation(study, ResearchResult, :origin => item)),
]
_make_linked_add_items(study, item::Union{ResearchResult, ResearchSource}) = Any[
    WidgetMenuItem("Add evidence from " * item.id;
                   operation = _make_add_operation(study, ResearchEvidence, :basis => Any[item])),
]
_make_linked_add_items(study, ::ResearchItem) = Any[]

# The menu of the row of `item`, in one order: what changes its status, what adds
# a linked item or an element, what changes the view, and last the delete. The
# operations are made when the menu opens, so each names the study as it is then.
# `in_map` makes the menu of the item on the map: an add of an element and Edit all
# fields show the outline of the study and act there, a vertex has no fold, and
# "Show in the outline" takes the place of "Open in the map".
function _make_research_menu(study, item::ResearchItem, folded::Bool; in_map::Bool = false)
    in_outline(operation) = in_map ? _make_in_outline_operation(study, operation) : operation
    groups = Any[]
    has_research_status(item) && push!(groups, Any[
        WidgetMenuItem("Accept " * item.id * "…"; operation = _make_open_decision_operation(study, item, :accepted),
                       enabled = item.status !== :accepted),
        WidgetMenuItem("Reject " * item.id * "…"; operation = _make_open_decision_operation(study, item, :rejected),
                       enabled = item.status !== :rejected)])
    adds = _make_linked_add_items(study, item)
    isempty(adds) || push!(groups, adds)
    push!(groups, Any[WidgetMenuItem("Add an element"; operation = in_outline(make_new_element_operation(item)))])
    view_items = Any[WidgetMenuItem("Edit all fields"; operation = in_outline(_make_edit_all_operation(study, item)))]
    in_map || push!(view_items, WidgetMenuItem(folded ? "Unfold" : "Fold"; operation = _make_fold_operation(study, item)))
    push!(groups, view_items)
    shown = in_map ?
        WidgetMenuItem("Show in the outline"; operation = _make_in_outline_operation(study, SelectDocumentOperation(item))) :
        WidgetMenuItem("Open in the map"; operation = CompoundOperation(Any[ReplaceReferencedValueOperation(study, "view", :map),
                                                                          SelectDocumentOperation(item)]))
    push!(groups, Any[shown, WidgetMenuItem("Copy the id"; operation = WriteOsClipboardOperation(item.id))])
    delete = try
        make_delete_research_item_operation(study, item)
    catch exception
        exception isa ArgumentError || rethrow()
        nothing
    end
    push!(groups, Any[WidgetMenuItem("Delete " * item.id; operation = delete, enabled = delete !== nothing)])
    elements = Any[]
    for group in groups
        isempty(elements) || push!(elements, WidgetSeparator())
        append!(elements, group)
    end
    WidgetMenu(elements)
end

# `operation` after the switch of `study` to its outline by kind, where its effect
# shows, such as the full form of Edit all fields.
_make_in_outline_operation(study, operation) =
    CompoundOperation(Any[ReplaceReferencedValueOperation(study, "view", :kind), operation])

# The question of a study and its answer, as the header says them: the first
# question, and the latest answer to it with its status.
function _describe_study_question(study::ResearchStudy)
    isempty(study.questions) && return ""
    question = study.questions[1]
    said = question.id * " " * _format_plain_text(get_research_item_text(question))
    answers = [answer for answer in study.answers if answer.question === question]
    isempty(answers) && return said * " — no answer yet"
    answer = answers[end]
    said * " — " * answer.id * " " * _format_plain_text(get_research_item_text(answer)) *
        (has_research_status(answer) ? " (" * string(answer.status) * ")" : "")
end

# The counts of the statuses of the items of `study`, as the header says them.
function _describe_study_counts(study::ResearchStudy)
    items = collect_study_items(study)
    counts = Dict{Symbol, Int}()
    for item in items
        has_research_status(item) && (counts[item.status] = get(counts, item.status, 0) + 1)
    end
    parts = String[string(length(items), length(items) == 1 ? " item" : " items")]
    for status in RESEARCH_STATUSES
        count = get(counts, status, 0)
        count > 0 && push!(parts, string(count, " ", status))
    end
    join(parts, " · ")
end

print_document(p::ResearchStudyToWidget, recursion, study::ResearchStudy,
               ctx::PrinterContext) =
    _make_research_iomap(p, study, () -> _build_study_view(p, study))

function _build_study_view(p::ResearchStudyToWidget, study::ResearchStudy)
    outline = unwrap_cell(p.outline)
    slots = Any[]
    embedded = Base.IdSet{Any}()
    rows = Any[]
    next_place() = _get_child_steps(length(rows) + 1)

    push!(rows, _make_text_part!(slots, embedded, outline, study, Any[], :title, next_place();
                                 role = :title_text, line = nothing, placeholder = "Title of the study"))
    header_parts = Any[make_outline_label(outline, () -> _describe_study_counts(study), :relation_text),
                       _make_study_view_switch(study)]
    header = HorizontalLayout(header_parts; gap = outline.column_gap, vertical_align = :center)
    set_outline_children_paths!(header_parts, header, FieldReferenceStep("children"))
    push!(rows, header)
    isempty(study.questions) ||
        push!(rows, make_outline_label(outline, () -> _describe_study_question(study), :field_text;
                                       line = :field_line, max_lines = 2))

    view = study.view
    if view === :report
        _push_study_report!(rows, slots, embedded, outline, study, next_place)
    elseif view === :map
        _push_study_map!(rows, slots, study, next_place)
    else
        _push_study_rows!(rows, slots, embedded, outline, study, next_place; by_time = view === :time)
    end

    # The map takes the rest of the height of the view, so its own pane scrolls it
    # while the title and the switch of the views stay. A grid keeps its children
    # in `children`, as the vertical layout does, so a path into a row is the same.
    output = view === :map ?
        GridLayout(rows, 1; column_policy = Fill,
                   row_policies = Any[fill(Content, length(rows) - 1)..., Fill]) :
        VerticalLayout(rows; child_width = Fill)
    set_outline_children_paths!(rows, output, FieldReferenceStep("children"); embedded)
    _route_research_paths!(p, study, slots, output, embedded)
    (; output, slots)
end

# The views of a study, in the order of the switch, with the words of each.
const _STUDY_VIEWS = (:kind => "By kind", :time => "By time", :map => "Map", :report => "Report")

# The switch of the views of a study: by kind, by time, the map and the report. A
# pick writes `view` of the study, which is view state.
_make_study_view_switch(study::ResearchStudy) =
    WidgetToggleGroup(collect(String, last.(_STUDY_VIEWS)); values = collect(Symbol, first.(_STUDY_VIEWS)),
                      target = study, field = "view",
                      selected = something(findfirst(view -> first(view) === study.view, _STUDY_VIEWS), 1))

# The map of the study in place of its rows: a `ResearchMap` of the study, which the
# renderer draws as a graph. The study is the study of the map, so a path into the
# study is a path into the map, and a press on a vertex selects its item.
function _push_study_map!(rows, slots, study, next_place)
    place = next_place()
    push!(slots, OutlineSlot(Any[], vcat(place, Any[_make_field_step("study")])))
    push!(slots, OutlineSlot(Any[], place; whole = true))
    push!(rows, ResearchMap(; study))
    nothing
end

# The rows of the items: a section for each kind with items, in the order of the
# work, or with `by_time` a group for each local day, in the order of the time. A
# study with no item shows its quiet first row.
function _push_study_rows!(rows, slots, embedded, outline, study, next_place; by_time::Bool)
    folded = Set{String}(study.folded)
    listed = [(kind, index, item) for kind in RESEARCH_KINDS
              for (index, item) in enumerate(collect(getproperty(study, kind.field)))]
    isempty(listed) && return _push_first_row!(rows, slots, embedded, outline, study, next_place)
    by_time && sort!(listed; by = entry -> entry[3].time)
    days = [_get_research_day(item.time) for (_, _, item) in listed]
    shown_dates = by_time ? fill(false, length(listed)) : compute_shown_dates(days)
    current = missing
    for ((kind, index, item), day, shows_date) in zip(listed, days, shown_dates)
        group = by_time ? day : kind
        if !isequal(group, current)
            title = by_time ? (day === nothing ? "No date" : _format_research_day(item.time)) : _get_section_title(kind)
            members = [listed[i][3] for i in eachindex(listed) if isequal(by_time ? days[i] : listed[i][1], group)]
            add_kind = by_time ? nothing : kind
            # The header of a section is a place of the study, so a press on its "⋯"
            # reaches it.
            push!(slots, OutlineSlot(Any[], next_place(); whole = true))
            push!(rows, make_outline_section(outline, title;
                                             compute_menu = () -> _make_section_menu(study, members, add_kind)))
            current = group
        end
        prefix = Any[_make_field_step(kind.field), _make_element_step(index)]
        push!(rows, _make_research_row!(slots, embedded, outline, item, study, prefix, next_place();
                                        folded = item.id in folded, shows_date))
    end
end

# The quiet row of a study with no item: the mark of a question and the field
# `first_text`, where the first key makes the first question.
function _push_first_row!(rows, slots, embedded, outline, study, next_place)
    place = next_place()
    body_place = vcat(place, Any[_make_field_step("content")], _get_child_steps(2), Any[_make_field_step("child")])
    text = _make_text_part!(slots, embedded, outline, study, Any[], :first_text, body_place;
                            role = :quiet_text, placeholder = "The first question")
    mark = WidgetIcon(_RESEARCH_ICONS[:questions]; size = outline.mark_size)
    push!(rows, make_outline_row(outline; facts = make_outline_facts(outline, [Any[make_outline_spacer(outline), mark]]),
                                 body = text, title = "The first question", embedded))
    nothing
end

# The first key in the quiet row of a study with no item adds the first question,
# whose statement is what the key typed, and the caret goes on after it.
function map_operation_backward(p::ResearchStudyToWidget, iomap::ResearchToWidgetIoMap, operation::ReplaceStringRangeOperation)
    answer = invoke(map_operation_backward, Tuple{Projection, Any, Any}, p, iomap, operation)
    study = iomap.input
    (answer isa ReplaceStringRangeOperation && study isa ResearchStudy && _is_first_text_reference(answer.reference)) ||
        return answer
    isempty(answer.replacement) && return nothing
    question = make_research_item(study, ResearchQuestion; author = :person, statement = answer.replacement)
    _make_add_and_type_operation(study, question)
end

# An Escape in the type-in of a new element of an item removes the element.
map_operation_backward(p::_ResearchProjection, iomap::ResearchToWidgetIoMap, operation::CompoundOperation) =
    make_element_cancel_operation(iomap.input, invoke(map_operation_backward, Tuple{Projection, Any, Any}, p, iomap, operation))

function _is_first_text_reference(reference)
    steps = collect(get_reference_steps(strip_reference_types(reference)))
    !isempty(steps) && first(steps) isa FieldReferenceStep && first(steps).name == "first_text"
end

# The report of a study through the view of its own domain, or a quiet line that
# says the study has none.
function _push_study_report!(rows, slots, embedded, outline, study, next_place)
    report = study.report
    if report isa Document
        push!(slots, OutlineSlot(Any[_make_field_step("report")], next_place()))
        push!(embedded, report)
        push!(rows, report)
    else
        push!(rows, make_outline_label(outline, "No report yet", :quiet_text))
    end
end

# A document that is pasted while the item is selected, or while the caret is in
# its row, is an element of the item: the document itself after a note, or a copy.
make_pasted_document_operation(item::ResearchItem, path, value) =
    value isa Document ? make_add_element_operation(item, value) : nothing
