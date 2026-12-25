# The tests of the methods that the key press of `EditorThinChain.jl` runs. They run in Julia and
# in Giulia, and the day report compares the results. A test set has the name of its method.

module EditorThinChainTest

using Test
using ProjecturedJSON.JsonModule: JsonBool, JsonNumber, JsonObject, JsonObjectEntry, JsonString,
    JsonStringToSyntaxLeaf
using ProjecturedKernel: SelectionModule
using ProjecturedKernel.CellModule: Cell, ImmutableCell, ReactiveCell
using ProjecturedKernel.ClockModule: Clock, _get_clock_seconds, get_reactive_clock_time
using ProjecturedKernel.DocumentModule: _refuse_cell_value, get_document, get_document_cell_type,
    is_element_collection, unwrap_selection
using ProjecturedKernel.EventModule: KeyPress, ModifierKeys, SystemColors, get_modifier_keys
using ProjecturedKernel.GestureBindingModule: _gesture_bindings
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.IoMapModule: SimpleIoMap, get_iomap_projection, make_reconciled_child_iomap_cell
using ProjecturedKernel.OperationModule: operation_reference, reroot_operation, retarget_operation
using ProjecturedKernel.ProjectionModule: Collection, Project, TemplateIoMap, _carries_marker, _find_collection,
    _find_conditional, _find_fixed_children, _find_node_child, _find_output_child, _find_sections, _find_tokens,
    _focused_child, _is_fixed_children, _is_marker, _make_reference_cell, _override, _project_output_cell,
    _typed_generic, bound, collection, find_introduced_path, find_template_output_child, get_content_iomap,
    has_introduced_step, is_introduced_reference, is_live_place, project
using ProjecturedKernel.ReferenceModule: ConcreteReference, EmptyReference, FieldReferenceStep, PatStep,
    PatStepField, PatStepIndex, PatStepRange, PatValueBind, PatValueLiteral, Position, RangeReferenceStep,
    ReferenceStep, _NotReached, _accept_anything, _add_binder!, _is_buildable_step, _is_buildable_value,
    _leftover_acceptor, _make_copied_rest, _pattern_binder_names, _pattern_binder_names!, _step_binder_names!,
    _type_step_node_type, _value_binder_names!, annotate_reference_types, concat_references, evaluate_reference_step,
    get_range_direction, get_reference_head, get_reference_node_type, get_reference_steps, get_reference_tail,
    is_element_reference_step, is_fully_typed_reference, is_position_reference_step, is_reference_equal,
    strip_reference_types
using ProjecturedKernel.SelectionModule: _get_selection_value, _is_live_value, _read_selection_field,
    _write_selection_field!, get_selection, get_stored_selection, is_live_selection
using ProjecturedPlatform: TextModule
using ProjecturedPlatform.CollectionModule: CellVector
using ProjecturedPlatform.GraphicsModule: _make_pixel_cell, _make_shape_cell, _round_pixel
using ProjecturedPlatform.PrimitiveModule: ReplaceStringRangeOperation
using ProjecturedPlatform.StyleModule: ACStyleColor, ACStyleFont, ColorRole, FontMetrics, FontRole, FontStep,
    LineWidth, Radius, SingleSpacing, _natural_distance, _rank_font_weight, compute_baseline_offset,
    compute_line_distance, compute_line_metrics, is_presentation_selector, scale_theme_value
using ProjecturedPlatform.SyntaxModule: SyntaxDelimitation, SyntaxLeaf, SyntaxNode, _LineBreak, _LineIndentation,
    _LineRecord, _children, _flat_text_path, _get_span_bounds, _get_text_lines, _is_line_shown,
    _make_first_line_record, _make_output_line_key, _make_value_text, _span_len, _text, _text_elem_path_to_flat,
    get_indentation, get_separator, get_syntax_children, is_syntax_collapsed, is_syntax_collapsible
using ProjecturedPlatform.TextModule: SegmentCoordinate, TextDocument, TextRangeReferenceStep, TextString,
    _compute_flat_lengths, _is_live_selection, _plget, is_text_element_write, make_flat_caret_reference,
    make_flat_range_reference

"Whether two values have the same type and the same parts. Two cells are the same when their values are."
function has_same_parts(a, b)::Bool
    a isa Tuple && return b isa Tuple && has_same_items(a, b)
    a isa Vector && return b isa Vector && has_same_items(a, b)
    a isa NamedTuple && return b isa NamedTuple && keys(a) == keys(b) && all(name -> has_same_parts(getfield(a, name), getfield(b, name)), keys(a))
    a isa ReactiveCell && return b isa ReactiveCell && has_same_parts(peek(a), peek(b))
    a isa Union{Number, String, Symbol, Char, Type, Function, Nothing} && return a === b
    typeof(a) === typeof(b) || return false
    for name in fieldnames(typeof(a))
        has_same_parts(getfield(a, name), getfield(b, name)) || return false
    end
    return true
end

"Whether two lists or two tuples have the same count of items and the same items, as [`has_same_parts`](@ref) says. Each has a method, so Giulia knows the list for each index."
function has_same_items(a::Vector, b::Vector)::Bool
    length(a) == length(b) || return false
    for place in 1:length(a)
        has_same_parts(a[place], b[place]) || return false
    end
    return true
end
function has_same_items(a::Tuple, b::Tuple)::Bool
    length(a) == length(b) || return false
    for place in 1:length(a)
        has_same_parts(a[place], b[place]) || return false
    end
    return true
end

"Each value and each result here comes from the key press: a run in Julia recorded them."
function test_recorded_calls()
    @testset "_get_clock_seconds(time)" begin
        @test has_same_parts(_get_clock_seconds(0.0), 0.0)
    end
    @testset "get_reactive_clock_time(clock::Clock)" begin
        @test has_same_parts(get_reactive_clock_time(Clock()), 0.0)
    end
    @testset "ModifierKeys(; ctrl::Bool = false, shift::Bool = false, alt::Bool = false, meta::Bool = false)" begin
        @test has_same_parts(ModifierKeys(; ctrl = false, shift = false, alt = false, meta = false), ModifierKeys())
    end
    @testset "KeyPress(char::Char; time::Real)" begin
        @test has_same_parts(KeyPress('x'; time = 0.0), KeyPress('x', "x", ModifierKeys(), 0.0))
    end
    @testset "get_modifier_keys(event::Union{KeyDown, KeyUp, KeyPress})" begin
        @test has_same_parts(get_modifier_keys(KeyPress('x', "x", ModifierKeys(), 0.0)), ModifierKeys())
    end
    @testset "SystemColors(; mode::Symbol = :light, contrast::Symbol = :normal, accent::Union{Nothing, NTuple{3, UInt8}} = nothing)" begin
        @test has_same_parts(SystemColors(; mode = :light, contrast = :normal, accent = nothing), SystemColors())
    end
    @testset "is_element_collection(value)" begin
        @test !is_element_collection(0)
        @test !is_element_collection(false)
        @test !is_element_collection(nothing)
    end
    @testset "get_document(x)" begin
        @test get_document(2) === 2
        @test get_document(30) === 30
        @test get_document(95) === 95
    end
    @testset "get_document_cell_type(x)" begin
        @test has_same_parts(get_document_cell_type("Alice"), String)
        @test has_same_parts(get_document_cell_type(JsonString("Alice")), JsonString)
        @test has_same_parts(get_document_cell_type(Position(2)), Position)
    end
    @testset "_refuse_cell_value(document, name::Symbol, value)" begin
        @test has_same_parts(_refuse_cell_value(JsonString("Alice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))), :value, "Alxice"), "Alxice")
    end
    @testset "unwrap_selection(value)" begin
        @test has_same_parts(unwrap_selection(ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference())), ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference()))
        @test has_same_parts(unwrap_selection(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "is_element_reference_step(r::ARangeReferenceStep)" begin
        @test is_element_reference_step(RangeReferenceStep(0, 1))
    end
    @testset "is_position_reference_step(r::ARangeReferenceStep)" begin
        @test is_position_reference_step(RangeReferenceStep(2, 2))
        @test !is_position_reference_step(RangeReferenceStep(0, 1))
        @test is_position_reference_step(RangeReferenceStep(3, 3))
    end
    @testset "==(a::ARangeReferenceStep, b::ARangeReferenceStep)" begin
        @test (RangeReferenceStep(0, 1) == RangeReferenceStep(0, 1))
        @test !(RangeReferenceStep(2, 2) == RangeReferenceStep(3, 3))
    end
    @testset "==(a::AFieldReferenceStep, b::AFieldReferenceStep)" begin
        @test (FieldReferenceStep("value") == FieldReferenceStep("value"))
        @test (FieldReferenceStep("entries") == FieldReferenceStep("entries"))
    end
    @testset "evaluate_reference_step(step::AFieldReferenceStep, document, default)" begin
        @test has_same_parts(evaluate_reference_step(FieldReferenceStep("value"), JsonString("Alice"), _NotReached()), "Alice")
        @test has_same_parts(evaluate_reference_step(FieldReferenceStep("value"), JsonObjectEntry("name", JsonString("Alice")), _NotReached()), JsonString("Alice"))
        @test has_same_parts(evaluate_reference_step(FieldReferenceStep("value"), JsonString("Alxice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))), _NotReached()), "Alxice")
    end
    @testset "evaluate_reference_step(step::ReferenceStep, document)" begin
        @test has_same_parts(evaluate_reference_step(FieldReferenceStep("value"), JsonObjectEntry("name", JsonString("Alice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))), ConcreteReference(JsonObjectEntry, FieldReferenceStep("value"), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))))), JsonString("Alice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))))
    end
    @testset "ConcreteReference(head, tail)" begin
        @test has_same_parts(ConcreteReference(RangeReferenceStep(2, 2), EmptyReference()), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference()))
        @test has_same_parts(ConcreteReference(RangeReferenceStep(0, 1), EmptyReference()), ConcreteReference(nothing, RangeReferenceStep(0, 1), EmptyReference()))
        @test has_same_parts(ConcreteReference(RangeReferenceStep(1, 2), EmptyReference()), ConcreteReference(nothing, RangeReferenceStep(1, 2), EmptyReference()))
    end
    @testset "get_reference_head(p::ConcreteReference)" begin
        @test has_same_parts(get_reference_head(ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference())), RangeReferenceStep(2, 2))
        @test has_same_parts(get_reference_head(ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference())), RangeReferenceStep(3, 3))
        @test has_same_parts(get_reference_head(ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference())), TextRangeReferenceStep(15, 15))
    end
    @testset "get_reference_tail(p::ConcreteReference)" begin
        @test has_same_parts(get_reference_tail(ConcreteReference(nothing, RangeReferenceStep(7, 8), EmptyReference())), EmptyReference())
        @test has_same_parts(get_reference_tail(ConcreteReference(JsonString, FieldReferenceStep("value"), EmptyReference(String))), EmptyReference(String))
        @test has_same_parts(get_reference_tail(ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))), EmptyReference(Position))
    end
    @testset "get_range_direction(reference::ConcreteReference)" begin
        @test get_range_direction(ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference())) === :forward
        @test get_range_direction(ConcreteReference(nothing, TextRangeReferenceStep(16, 16), EmptyReference())) === :forward
    end
    @testset "==(a::EmptyReference, b::EmptyReference)" begin
        @test (EmptyReference(String) == EmptyReference(String))
    end
    @testset "==(a::ConcreteReference, b::ConcreteReference)" begin
        @test (ConcreteReference(JsonString, FieldReferenceStep("value"), EmptyReference(String)) == ConcreteReference(JsonString, FieldReferenceStep("value"), EmptyReference(String)))
        @test !(ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)) == ConcreteReference(String, RangeReferenceStep(3, 3), EmptyReference(Position)))
    end
    @testset "is_reference_equal(a::Reference, b::Reference)" begin
        @test !is_reference_equal(ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)), ConcreteReference(String, RangeReferenceStep(3, 3), EmptyReference(Position)))
    end
    @testset "concat_references(a::ConcreteReference, b::Reference)" begin
        @test has_same_parts(concat_references(ConcreteReference(nothing, RangeReferenceStep(7, 8), EmptyReference()), ConcreteReference(JsonObjectEntry{ReactiveCell{Any}, ReactiveCell{Any}, ReactiveCell{Any}, ReactiveCell{Any}}, FieldReferenceStep("value"), EmptyReference())), ConcreteReference(nothing, RangeReferenceStep(7, 8), ConcreteReference(JsonObjectEntry{ReactiveCell{Any}, ReactiveCell{Any}, ReactiveCell{Any}, ReactiveCell{Any}}, FieldReferenceStep("value"), EmptyReference())))
    end
    @testset "concat_references(a::EmptyReference, b::ConcreteReference)" begin
        @test has_same_parts(concat_references(EmptyReference(), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference(Position))), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference(Position)))
        @test has_same_parts(concat_references(EmptyReference(), ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference(Position))), ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference(Position)))
        @test has_same_parts(concat_references(EmptyReference(SyntaxDelimitation), ConcreteReference(SyntaxDelimitation, FieldReferenceStep("content"), EmptyReference(SyntaxLeaf))), ConcreteReference(SyntaxDelimitation, FieldReferenceStep("content"), EmptyReference(SyntaxLeaf)))
    end
    @testset "get_reference_steps(path::Reference)" begin
        @test has_same_parts(get_reference_steps(ConcreteReference(nothing, FieldReferenceStep("entries"), ConcreteReference(nothing, RangeReferenceStep(0, 1), ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference())))))), ReferenceStep[FieldReferenceStep("entries"), RangeReferenceStep(0, 1), FieldReferenceStep("value"), FieldReferenceStep("value"), RangeReferenceStep(2, 2)])
    end
    @testset "get_reference_node_type(document)" begin
        @test has_same_parts(get_reference_node_type("Alice"), String)
        @test has_same_parts(get_reference_node_type(JsonString("Alice")), JsonString)
        @test has_same_parts(get_reference_node_type(Position(2)), Position)
    end
    @testset "annotate_reference_types(document, ::EmptyReference)" begin
        @test has_same_parts(annotate_reference_types(Position(2), EmptyReference()), EmptyReference(Position))
    end
    @testset "annotate_reference_types(document, path::ConcreteReference)" begin
        @test has_same_parts(annotate_reference_types("Alice", ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference())), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))
        @test has_same_parts(annotate_reference_types(JsonString("Alice"), ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference()))), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "strip_reference_types(::EmptyReference)" begin
        @test has_same_parts(strip_reference_types(EmptyReference()), EmptyReference())
        @test has_same_parts(strip_reference_types(EmptyReference(Position)), EmptyReference())
    end
    @testset "strip_reference_types(path::ConcreteReference)" begin
        @test has_same_parts(strip_reference_types(ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference())), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference()))
        @test has_same_parts(strip_reference_types(ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference())), ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference()))
        @test has_same_parts(strip_reference_types(ConcreteReference(nothing, TextRangeReferenceStep(3, 3), EmptyReference())), ConcreteReference(nothing, TextRangeReferenceStep(3, 3), EmptyReference()))
    end
    @testset "is_fully_typed_reference(p::ConcreteReference)" begin
        @test !is_fully_typed_reference(ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference(Position))))
        @test !is_fully_typed_reference(ConcreteReference(nothing, FieldReferenceStep("children"), ConcreteReference(nothing, RangeReferenceStep(0, 1), ConcreteReference(nothing, FieldReferenceStep("children"), ConcreteReference(nothing, RangeReferenceStep(1, 2), ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference(Position))))))))
        @test !is_fully_typed_reference(ConcreteReference(nothing, FieldReferenceStep("children"), ConcreteReference(nothing, RangeReferenceStep(0, 1), ConcreteReference(nothing, FieldReferenceStep("children"), ConcreteReference(nothing, RangeReferenceStep(1, 2), ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference(Position))))))))
    end
    @testset "_add_binder!(names::Vector{Symbol}, name::Symbol)" begin
        value_1 = Symbol[]
        @test has_same_parts(_add_binder!(value_1, :i), Symbol[:i])
        @test has_same_parts(value_1, Symbol[:i])
        value_1 = Symbol[]
        @test has_same_parts(_add_binder!(value_1, :s), Symbol[:s])
        @test has_same_parts(value_1, Symbol[:s])
        value_1 = Symbol[:s]
        @test has_same_parts(_add_binder!(value_1, :e), Symbol[:s, :e])
        @test has_same_parts(value_1, Symbol[:s, :e])
    end
    @testset "_value_binder_names!(names::Vector{Symbol}, ::PatValue)" begin
        @test has_same_parts(_value_binder_names!(Symbol[], PatValueLiteral(1)), Symbol[])
        @test has_same_parts(_value_binder_names!(Symbol[], PatValueLiteral(2)), Symbol[])
        @test has_same_parts(_value_binder_names!(Symbol[], PatValueLiteral("key")), Symbol[])
    end
    @testset "_value_binder_names!(names::Vector{Symbol}, p::PatValueBind)" begin
        value_1 = Symbol[]
        @test has_same_parts(_value_binder_names!(value_1, PatValueBind(:i)), Symbol[:i])
        @test has_same_parts(value_1, Symbol[:i])
        value_1 = Symbol[]
        @test has_same_parts(_value_binder_names!(value_1, PatValueBind(:s)), Symbol[:s])
        @test has_same_parts(value_1, Symbol[:s])
        value_1 = Symbol[:s]
        @test has_same_parts(_value_binder_names!(value_1, PatValueBind(:e)), Symbol[:s, :e])
        @test has_same_parts(value_1, Symbol[:s, :e])
    end
    @testset "_step_binder_names!(names::Vector{Symbol}, s::PatStepField)" begin
        @test has_same_parts(_step_binder_names!(Symbol[], PatStepField(PatValueLiteral("key"))), Symbol[])
        @test has_same_parts(_step_binder_names!(Symbol[], PatStepField(PatValueLiteral("value"))), Symbol[])
        @test has_same_parts(_step_binder_names!(Symbol[], PatStepField(PatValueLiteral("entries"))), Symbol[])
    end
    @testset "_step_binder_names!(names::Vector{Symbol}, s::PatStepIndex)" begin
        value_1 = Symbol[]
        @test has_same_parts(_step_binder_names!(value_1, PatStepIndex(PatValueBind(:i))), Symbol[:i])
        @test has_same_parts(value_1, Symbol[:i])
        @test has_same_parts(_step_binder_names!(Symbol[], PatStepIndex(PatValueLiteral(1))), Symbol[])
        @test has_same_parts(_step_binder_names!(Symbol[], PatStepIndex(PatValueLiteral(2))), Symbol[])
    end
    @testset "_step_binder_names!(names::Vector{Symbol}, s::PatStepRange)" begin
        value_1 = Symbol[]
        @test has_same_parts(_step_binder_names!(value_1, PatStepRange(PatValueBind(:s), PatValueBind(:e), :gap)), Symbol[:s, :e])
        @test has_same_parts(value_1, Symbol[:s, :e])
    end
    @testset "_pattern_binder_names!(names::Vector{Symbol}, steps::Vector{PatStep})" begin
        @test has_same_parts(_pattern_binder_names!(Symbol[], PatStep[]), Symbol[])
        value_1 = Symbol[]
        @test has_same_parts(_pattern_binder_names!(value_1, PatStep[PatStepField(PatValueLiteral("entries")), PatStepIndex(PatValueBind(:i))]), Symbol[:i])
        @test has_same_parts(value_1, Symbol[:i])
        value_1 = Symbol[]
        @test has_same_parts(_pattern_binder_names!(value_1, PatStep[PatStepField(PatValueLiteral("entries")), PatStepRange(PatValueBind(:s), PatValueBind(:e), :gap)]), Symbol[:s, :e])
        @test has_same_parts(value_1, Symbol[:s, :e])
    end
    @testset "_pattern_binder_names(steps::Vector{PatStep})" begin
        @test has_same_parts(_pattern_binder_names(PatStep[]), Symbol[])
        @test has_same_parts(_pattern_binder_names(PatStep[PatStepField(PatValueLiteral("entries")), PatStepIndex(PatValueBind(:i))]), Symbol[:i])
        @test has_same_parts(_pattern_binder_names(PatStep[PatStepField(PatValueLiteral("entries")), PatStepRange(PatValueBind(:s), PatValueBind(:e), :gap)]), Symbol[:s, :e])
    end
    @testset "_type_step_node_type(p::Reference)" begin
        @test _type_step_node_type(ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference()))) === nothing
        @test _type_step_node_type(ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference()))) === nothing
    end
    @testset "_accept_anything(leftover::Reference)" begin
        @test _accept_anything(ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))
        @test _accept_anything(ConcreteReference(String, RangeReferenceStep(3, 3), EmptyReference(Position)))
        @test _accept_anything(ConcreteReference(TextString, RangeReferenceStep(2, 2), EmptyReference(Position)))
    end
    @testset "_leftover_acceptor(mode::Symbol)" begin
        @test has_same_parts(_leftover_acceptor(:within), _accept_anything)
    end
    @testset "_is_buildable_value(::Union{PatValueLiteral, PatValueBind, PatValueTypedBind})" begin
        @test _is_buildable_value(PatValueBind(:i))
        @test _is_buildable_value(PatValueBind(:s))
        @test _is_buildable_value(PatValueBind(:e))
    end
    @testset "_is_buildable_step(step::PatStepField)" begin
        @test _is_buildable_step(PatStepField(PatValueLiteral("key")))
        @test _is_buildable_step(PatStepField(PatValueLiteral("value")))
        @test _is_buildable_step(PatStepField(PatValueLiteral("entries")))
    end
    @testset "_is_buildable_step(step::Union{PatStepIndex, PatStepPosition})" begin
        @test _is_buildable_step(PatStepIndex(PatValueBind(:i)))
        @test _is_buildable_step(PatStepIndex(PatValueLiteral(1)))
        @test _is_buildable_step(PatStepIndex(PatValueLiteral(2)))
    end
    @testset "_is_buildable_step(step::PatStepRange)" begin
        @test _is_buildable_step(PatStepRange(PatValueBind(:s), PatValueBind(:e), :gap))
    end
    @testset "_make_copied_rest(rest::ConcreteReference)" begin
        @test has_same_parts(_make_copied_rest(ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference(Position)))
        @test has_same_parts(_make_copied_rest(ConcreteReference(String, RangeReferenceStep(3, 3), EmptyReference(Position))), ConcreteReference(nothing, RangeReferenceStep(3, 3), EmptyReference(Position)))
        @test has_same_parts(_make_copied_rest(ConcreteReference(TextString, RangeReferenceStep(2, 2), EmptyReference(Position))), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference(Position)))
    end
    @testset "get_selection(document::Document)" begin
        @test has_same_parts(get_selection(JsonString("Alice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "_get_stored_path(value)" begin
        @test SelectionModule._get_stored_path(nothing) === nothing
        @test has_same_parts(SelectionModule._get_stored_path(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "_is_live_value(value)" begin
        @test _is_live_value(ConcreteReference(JsonObject, FieldReferenceStep("entries"), ConcreteReference(CellVector, RangeReferenceStep(0, 1), ConcreteReference(JsonObjectEntry, FieldReferenceStep("value"), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))))))
    end
    @testset "_read_selection_field(document)" begin
        @test has_same_parts(_read_selection_field(JsonString("Alxice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "_write_selection_field!(document, path)" begin
        value_1 = JsonString("Alice")
        @test _write_selection_field!(value_1, ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))) === nothing
        @test has_same_parts(value_1, JsonString("Alice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))))
        value_1 = JsonObjectEntry("name", JsonString("Alice"))
        @test _write_selection_field!(value_1, ConcreteReference(JsonObjectEntry, FieldReferenceStep("value"), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))) === nothing
        @test has_same_parts(value_1, JsonObjectEntry("name", JsonString("Alice"), ConcreteReference(JsonObjectEntry, FieldReferenceStep("value"), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))))
        value_1 = JsonString("Alxice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
        @test _write_selection_field!(value_1, ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(3, 3), EmptyReference(Position)))) === nothing
        @test has_same_parts(value_1, JsonString("Alxice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(3, 3), EmptyReference(Position)))))
    end
    @testset "reroot_operation(::Nothing, steps::Tuple)" begin
        @test reroot_operation(nothing, (FieldReferenceStep("value"),)) === nothing
        @test reroot_operation(nothing, (FieldReferenceStep("entries"), RangeReferenceStep(0, 1))) === nothing
    end
    @testset "Intent(gesture)" begin
        @test has_same_parts(Intent(KeyPress('x', "x", ModifierKeys(), 0.0)), Intent(KeyPress('x', "x", ModifierKeys(), 0.0)))
    end
    @testset "is_live_place(::Nothing)" begin
        @test is_live_place(nothing)
    end
    @testset "is_introduced_reference(reference)" begin
        @test !is_introduced_reference(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
        @test !is_introduced_reference(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(3, 3), EmptyReference(Position))))
        @test !is_introduced_reference(ConcreteReference(JsonObjectEntry, FieldReferenceStep("value"), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))))
    end
    @testset "is_introduced_reference(reference, projection)" begin
        @test !is_introduced_reference(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))), JsonStringToSyntaxLeaf())
    end
    @testset "has_introduced_step(reference::ConcreteReference)" begin
        @test !has_introduced_step(ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))
        @test !has_introduced_step(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "has_introduced_step(::Any)" begin
        @test !has_introduced_step(EmptyReference(Position))
    end
    @testset "find_introduced_path(projection, reference)" begin
        @test find_introduced_path(JsonStringToSyntaxLeaf(), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))) === nothing
    end
    @testset "project(input::Symbol; as = nothing)" begin
        @test has_same_parts(project(:value; as = nothing), Project(:value, nothing))
    end
    @testset "collection(input::Symbol)" begin
        @test has_same_parts(collection(:entries), Collection(:entries, nothing))
        @test has_same_parts(collection(:elements), Collection(:elements, nothing))
    end
    @testset "_override(as, v)" begin
        @test _override(nothing, JsonNumber(2)) === nothing
        @test _override(nothing, JsonNumber(30)) === nothing
        @test _override(nothing, JsonBool(true)) === nothing
    end
    @testset "_is_fixed_children(x)" begin
        @test !_is_fixed_children(0)
    end
    @testset "_is_marker(v)" begin
        @test !_is_marker(TextString("\"", ACStyleFont("Ubuntu Mono", 14, Int16(400), false), ACStyleColor(0.22745098039215686, 0.3568627450980392, 0.7803921568627451)))
    end
    @testset "_typed_generic(r, doc)" begin
        @test has_same_parts(_typed_generic(ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference(Position))), JsonString("Alice", ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "operation_reference(op::ReplaceStringRangeOperation)" begin
        @test has_same_parts(operation_reference(ReplaceStringRangeOperation(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))), "x")), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))
    end
    @testset "retarget_operation(op::ReplaceStringRangeOperation, reference::Reference)" begin
        @test has_same_parts(retarget_operation(ReplaceStringRangeOperation(ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))), "x"), ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position))))), ReplaceStringRangeOperation(ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(JsonString, FieldReferenceStep("value"), ConcreteReference(String, RangeReferenceStep(2, 2), EmptyReference(Position)))), "x"))
    end
    @testset "ColorRole(role::Symbol; alpha::Real = 1.0)" begin
        @test has_same_parts(ColorRole(:text; alpha = 1.0), ColorRole(:text))
        @test has_same_parts(ColorRole(:field; alpha = 1.0), ColorRole(:field))
        @test has_same_parts(ColorRole(:caret; alpha = 1.0), ColorRole(:caret))
    end
    @testset "is_presentation_selector(character::UInt32)" begin
        @test !is_presentation_selector(UInt32(32))
        @test !is_presentation_selector(UInt32(34))
        @test !is_presentation_selector(UInt32(97))
    end
    @testset "_rank_font_weight(wanted::Int, candidate::Int)" begin
        @test has_same_parts(_rank_font_weight(700, 700), (0, 0))
        @test has_same_parts(_rank_font_weight(700, 400), (1, 300))
        @test has_same_parts(_rank_font_weight(400, 700), (2, 200))
    end
    @testset "_natural_distance(metrics::FontMetrics)" begin
        @test has_same_parts(_natural_distance(FontMetrics(11.620000000000001, 2.38, 0.0)), 14.0)
    end
    @testset "compute_line_distance(::SingleSpacing, metrics::FontMetrics)" begin
        @test has_same_parts(compute_line_distance(SingleSpacing(), FontMetrics(11.620000000000001, 2.38, 0.0)), 14.0)
    end
    @testset "compute_baseline_offset(spacing::LineSpacing, metrics::FontMetrics)" begin
        @test has_same_parts(compute_baseline_offset(SingleSpacing(), FontMetrics(11.620000000000001, 2.38, 0.0)), 11.620000000000001)
    end
    @testset "compute_line_metrics(boxes)" begin
        @test has_same_parts(compute_line_metrics(FontMetrics[FontMetrics(11.620000000000001, 2.38, 0.0)]), FontMetrics(11.620000000000001, 2.38, 0.0))
        @test has_same_parts(compute_line_metrics(FontMetrics[FontMetrics(11.620000000000001, 2.38, 0.0), FontMetrics(11.620000000000001, 2.38, 0.0)]), FontMetrics(11.620000000000001, 2.38, 0.0))
        @test has_same_parts(compute_line_metrics(FontMetrics[FontMetrics(11.620000000000001, 2.38, 0.0), FontMetrics(11.620000000000001, 2.38, 0.0), FontMetrics(11.620000000000001, 2.38, 0.0)]), FontMetrics(11.620000000000001, 2.38, 0.0))
    end
    @testset "FontStep(family::Symbol, size::Integer; weight::Integer = 400, italic::Bool = false)" begin
        @test has_same_parts(FontStep(:mono, 14; weight = 400, italic = false), FontStep(:mono, 14))
    end
    @testset "FontRole(role::Symbol; weight::Union{Nothing, Integer} = nothing, italic::Union{Nothing, Bool} = nothing)" begin
        @test has_same_parts(FontRole(:document_code; weight = nothing, italic = nothing), FontRole(:document_code))
        @test has_same_parts(FontRole(:document_code; weight = nothing, italic = true), FontRole(:document_code, nothing, true))
        @test has_same_parts(FontRole(:document_code; weight = 700, italic = nothing), FontRole(:document_code, Int16(700), nothing))
    end
    @testset "scale_theme_value(length::ThemeLength, ::Nothing)" begin
        @test scale_theme_value(Radius(4), nothing) === 4
        @test scale_theme_value(LineWidth(2), nothing) === 2
    end
    @testset "_round_pixel(value)" begin
        @test has_same_parts(_round_pixel(0), Int32(0))
        @test has_same_parts(_round_pixel(14), Int32(14))
        @test has_same_parts(_round_pixel(21), Int32(21))
    end
    @testset "_make_pixel_cell(value::Real)" begin
        @test has_same_parts(_make_pixel_cell(0), ReactiveCell{Any}(Int32(0)))
        @test has_same_parts(_make_pixel_cell(14), ReactiveCell{Any}(Int32(14)))
        @test has_same_parts(_make_pixel_cell(21), ReactiveCell{Any}(Int32(21)))
    end
    @testset "_make_shape_cell(shape::Symbol)" begin
        @test has_same_parts(_make_shape_cell(:ibeam), ReactiveCell{Any}(:ibeam))
    end
    @testset "TextRangeReferenceStep(start::Int, stop::Int)" begin
        @test has_same_parts(TextRangeReferenceStep(3, 3), TextRangeReferenceStep(3, 3))
        @test has_same_parts(TextRangeReferenceStep(4, 4), TextRangeReferenceStep(4, 4))
        @test has_same_parts(TextRangeReferenceStep(11, 11), TextRangeReferenceStep(11, 11))
    end
    @testset "get_range_direction(step::TextRangeReferenceStep)" begin
        @test get_range_direction(TextRangeReferenceStep(15, 15)) === :forward
        @test get_range_direction(TextRangeReferenceStep(16, 16)) === :forward
    end
    @testset "make_flat_caret_reference(pos::Int)" begin
        @test has_same_parts(make_flat_caret_reference(16), ConcreteReference(nothing, TextRangeReferenceStep(16, 16), EmptyReference()))
    end
    @testset "make_flat_range_reference(start::Int, stop::Int; direction::Symbol = :forward)" begin
        @test has_same_parts(make_flat_range_reference(15, 15; direction = :forward), ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference()))
    end
    @testset "is_text_element_write(op)" begin
        @test !is_text_element_write(ReplaceStringRangeOperation(ConcreteReference(nothing, FieldReferenceStep("elements"), ConcreteReference(nothing, RangeReferenceStep(1, 2), ConcreteReference(nothing, FieldReferenceStep("elements"), ConcreteReference(nothing, RangeReferenceStep(6, 7), ConcreteReference(nothing, FieldReferenceStep("content"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference())))))), "x"))
    end
    @testset "_get_stored_path(value)" begin
        @test has_same_parts(TextModule._get_stored_path(ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference())), ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference()))
        @test has_same_parts(TextModule._get_stored_path(ConcreteReference(nothing, TextRangeReferenceStep(16, 16), EmptyReference())), ConcreteReference(nothing, TextRangeReferenceStep(16, 16), EmptyReference()))
    end
    @testset "_is_live_selection(value)" begin
        @test _is_live_selection(ConcreteReference(nothing, TextRangeReferenceStep(15, 15), EmptyReference()))
        @test _is_live_selection(ConcreteReference(nothing, TextRangeReferenceStep(16, 16), EmptyReference()))
    end
    @testset "_plget(layout, key)" begin
        @test has_same_parts(_plget(ReactiveCell{Any}((; spans = Any[(; kind = :text, key = (UInt64(7104739804277045943), 1), text = "}", x = 0, y = 0, font = ACStyleFont("Ubuntu Mono", 14, Int16(700), false), span = TextString("}", ACStyleFont("Ubuntu Mono", 14, Int16(700), false), ACStyleColor(0.3764705882352941, 0.39215686274509803, 0.4235294117647059)))], by_key = Dict{Any, Any}((UInt64(7104739804277045943), 1) => (; kind = :text, key = (UInt64(7104739804277045943), 1), text = "}", x = 0, y = 0, font = ACStyleFont("Ubuntu Mono", 14, Int16(700), false), span = TextString("}", ACStyleFont("Ubuntu Mono", 14, Int16(700), false), ACStyleColor(0.3764705882352941, 0.39215686274509803, 0.4235294117647059)))), coord_map = SegmentCoordinate[SegmentCoordinate(Int64[1, 1], 0, 1, 0, 0, ACStyleFont("Ubuntu Mono", 14, Int16(700), false), "}", 7, 14)], width = 7, height = 15, distance = 14.0, cursor = nothing, first_baseline = 12)), (UInt64(7104739804277045943), 1)), (; kind = :text, key = (UInt64(7104739804277045943), 1), text = "}", x = 0, y = 0, font = ACStyleFont("Ubuntu Mono", 14, Int16(700), false), span = TextString("}", ACStyleFont("Ubuntu Mono", 14, Int16(700), false), ACStyleColor(0.3764705882352941, 0.39215686274509803, 0.4235294117647059))))
    end
    @testset "_text(::Nothing)" begin
        @test _text(nothing) === nothing
    end
    @testset "_children(c)" begin
        @test has_same_parts(_children(Collection(:entries, nothing)), Collection(:entries, nothing))
        @test has_same_parts(_children(Collection(:elements, nothing)), Collection(:elements, nothing))
    end
    @testset "_get_span_bounds(path)" begin
        @test _get_span_bounds(ConcreteReference(nothing, TextRangeReferenceStep(3, 3), EmptyReference())) === nothing
        @test _get_span_bounds(ConcreteReference(nothing, TextRangeReferenceStep(4, 4), EmptyReference())) === nothing
        @test _get_span_bounds(ConcreteReference(nothing, TextRangeReferenceStep(11, 11), EmptyReference())) === nothing
    end
    @testset "_LineRecord(spans::Vector{TextDocument}, indentation::Int, is_chrome::Bool)" begin
        @test has_same_parts(_LineRecord(TextDocument[], 2, true), _LineRecord(TextDocument[], 2, true))
        @test has_same_parts(_LineRecord(TextDocument[], 0, true), _LineRecord(TextDocument[], 0, true))
        @test has_same_parts(_LineRecord(TextDocument[], 4, true), _LineRecord(TextDocument[], 4, true))
    end
    @testset "_make_first_line_record()" begin
        @test has_same_parts(_make_first_line_record(), _LineRecord(TextDocument[], 0, false))
    end
    @testset "_span_len(::_LineBreak)" begin
        @test _span_len(_LineBreak()) === 1
    end
    @testset "_span_len(indentation::_LineIndentation)" begin
        @test _span_len(_LineIndentation(2)) === 2
    end
    @testset "_is_line_shown(part::Symbol, n::Int, count::Int)" begin
        @test _is_line_shown(:all, 1, 2)
        @test _is_line_shown(:all, 2, 2)
    end
    @testset "_get_text_lines(text)" begin
        @test has_same_parts(_get_text_lines(TextString("\"", ACStyleFont("Ubuntu Mono", 14, Int16(400), false), ACStyleColor(0.22745098039215686, 0.3568627450980392, 0.7803921568627451))), Array{TextDocument, 1}[TextDocument[TextString("\"", ACStyleFont("Ubuntu Mono", 14, Int16(400), false), ACStyleColor(0.22745098039215686, 0.3568627450980392, 0.7803921568627451))]])
        @test has_same_parts(_get_text_lines(TextString("\"", ACStyleFont("Ubuntu Mono", 14, Int16(400), false), ACStyleColor(0.3764705882352941, 0.39215686274509803, 0.4235294117647059))), Array{TextDocument, 1}[TextDocument[TextString("\"", ACStyleFont("Ubuntu Mono", 14, Int16(400), false), ACStyleColor(0.3764705882352941, 0.39215686274509803, 0.4235294117647059))]])
    end
    @testset "_flat_text_path(flat::Int)" begin
        @test has_same_parts(_flat_text_path(3), ConcreteReference(nothing, TextRangeReferenceStep(3, 3), EmptyReference()))
        @test has_same_parts(_flat_text_path(4), ConcreteReference(nothing, TextRangeReferenceStep(4, 4), EmptyReference()))
        @test has_same_parts(_flat_text_path(11), ConcreteReference(nothing, TextRangeReferenceStep(11, 11), EmptyReference()))
    end
    @testset "_text_elem_path_to_flat(spans, span_idx::Int, char_idx::Int)" begin
        @test _text_elem_path_to_flat(TextDocument[TextString("\"", ACStyleFont("Ubuntu Mono", 14, Int16(400), false), ACStyleColor(0.3764705882352941, 0.39215686274509803, 0.4235294117647059)), TextString(ReactiveCell{Any}("Alice"), ImmutableCell(ACStyleFont("Ubuntu Mono", 14, Int16(400), false)), ReactiveCell{Any}(ACStyleColor(0.1293024362302294, 0.5127415339152018, 0.34451039865905164)), ReactiveCell{Any}(nothing), ReactiveCell{Any}(nothing), ReactiveCell{Any}(nothing), ReactiveCell{Any}(nothing), ReactiveCell{Any}(nothing), ReactiveCell{Any}(nothing)), TextString("\"", ACStyleFont("Ubuntu Mono", 14, Int16(400), false), ACStyleColor(0.3764705882352941, 0.39215686274509803, 0.4235294117647059))], 2, 2) === 3
    end
    return nothing
end

"The methods whose values in the key press hold a closure, a table or a large document. The values here are small ones of the same types."
function test_small_calls()
    @testset "the selection of a document" begin
        selection = ConcreteReference(nothing, FieldReferenceStep("value"), ConcreteReference(nothing, RangeReferenceStep(2, 2), EmptyReference()))
        @test _get_selection_value(JsonString("Alice")) === nothing
        @test _get_selection_value(3) === nothing
        @test _get_selection_value(JsonString("Alice", selection)) == selection
        @test get_stored_selection(JsonString("Alice", selection)) == selection
        @test is_live_selection(JsonString("Alice", selection))
    end
    @testset "_gesture_bindings(target)" begin
        @test isempty(_gesture_bindings(Position(2)))
    end
    @testset "get_iomap_projection(iomap::IoMap)" begin
        @test get_iomap_projection(SimpleIoMap(:projection, 1, 2)) === :projection
    end
    @testset "make_reconciled_child_iomap_cell(value_fn, make_iomap)" begin
        value = Cell("a")
        cell = make_reconciled_child_iomap_cell(() -> value[], text -> string(text, "!"))
        @test cell[] == "a!"
        value[] = "b"
        @test cell[] == "b!"
    end
    @testset "_make_reference_cell(f, reference::ImmutableCell{Any})" begin
        cell = _make_reference_cell(number -> number + 1, ImmutableCell{Any}(3))
        @test cell isa ImmutableCell && cell[] == 4
    end
    @testset "_make_reference_cell(f, reference::Cell)" begin
        number = Cell(3)
        cell = _make_reference_cell(value -> value + 1, number)
        @test cell[] == 4
        number[] = 7
        @test cell[] == 8
    end
    @testset "get_content_iomap(iomap)" begin
        iomap = SimpleIoMap(:projection, 1, 2)
        @test get_content_iomap(iomap) === iomap
    end
    @testset "bound(input::Symbol, T, render; retype = nothing)" begin
        part = bound(:value, String, string)
        @test part.input === :value && part.type === String && part.retype === nothing
    end
    @testset "_carries_marker(x::Document)" begin
        @test !_carries_marker(JsonString("Alice"))
        @test _carries_marker(SyntaxNode(project(:value)))
        @test _carries_marker(SyntaxNode(Any[SyntaxLeaf("a"), project(:value)]))
    end
    @testset "_find_conditional(out)" begin
        @test _find_conditional(JsonString("Alice")) == (nothing, nothing)
        @test _find_conditional(SyntaxNode(Any[SyntaxLeaf("a")])) == (nothing, nothing)
    end
    @testset "_find_tokens(out)" begin
        @test _find_tokens(JsonString("Alice")) == (nothing, nothing)
    end
    @testset "_find_sections(out)" begin
        @test _find_sections(JsonString("Alice")) == (nothing, nothing)
    end
    @testset "_find_collection(out)" begin
        @test _find_collection(JsonString("Alice")) == (nothing, nothing)
        name, marker = _find_collection(SyntaxNode(collection(:entries)))
        @test name === :children && marker.input === :entries
    end
    @testset "_find_fixed_children(out)" begin
        @test _find_fixed_children(SyntaxNode(Any[SyntaxLeaf("a"), project(:value)])) === :children
    end
    @testset "_project_output_cell(child_cell)" begin
        @test _project_output_cell(Cell(SimpleIoMap(:projection, 1, 2)))[] == 2
    end
    @testset "_find_node_child(iomap, values)" begin
        iomap = (child_iomaps = ["a", "b"],)
        @test _find_node_child(iomap, Dict{Symbol, Any}(:i => 2)) == "b"
        @test _find_node_child(iomap, Dict{Symbol, Any}(:i => 3)) === nothing
    end
    @testset "_focused_child(::Any, iomap, sel)" begin
        @test _focused_child(nothing, nothing, nothing) === nothing
    end
    @testset "_find_output_child(::Any, iomap, reference)" begin
        @test _find_output_child(nothing, nothing, EmptyReference()) === nothing
    end
    @testset "find_template_output_child(iomap::TemplateIoMap, reference)" begin
        @test find_template_output_child(TemplateIoMap(nothing, 1, 2, nothing, nothing, nothing), EmptyReference()) === nothing
    end
    @testset "_make_pixel_cell(value::Function)" begin
        width = Cell(2.6)
        cell = _make_pixel_cell(() -> width[])
        @test cell[] == 3
        width[] = 4.2
        @test cell[] == 4
    end
    @testset "_compute_flat_lengths(group)" begin
        lengths = _compute_flat_lengths((indentation = 2, spans = [(1, TextString("abc")), (2, TextString("de"))]))
        @test lengths.caret == 7 && lengths.box == 7
    end
    @testset "get_syntax_children(s::SyntaxSequence)" begin
        @test length(get_syntax_children(SyntaxNode(Any[SyntaxLeaf("a"), SyntaxLeaf("b")]))) == 2
    end
    @testset "the parts of a SyntaxCompound" begin
        node = SyntaxNode(Any[SyntaxLeaf("a")])
        @test get_separator(node) === nothing
        @test get_indentation(node) == 0
        @test !is_syntax_collapsed(node)
        @test is_syntax_collapsible(node)
    end
    @testset "_make_value_text(value)" begin
        @test _make_value_text(5) === 5
    end
    @testset "_make_output_line_key(line::_LineRecord)" begin
        key = _make_output_line_key(_LineRecord(TextDocument[], 2, false))
        @test key[1] === :line && key[2] == 2 && isempty(key[4])
    end
end

end # module
