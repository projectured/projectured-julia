# The methods of the list "thin chain"

- The program is `0608ff196`, Giulia is `316024ac`, and Julia is 1.14.0-beta2.37.
- The list has 564 methods. Giulia accepts 352 of them (62.4 %).
- Between 60 and 173 of them can run, because Giulia also accepts all that they need.

## The parts of the program

| Part | Methods | Accepted | Can run, lower limit | Can run, upper limit |
|---|---:|---:|---:|---:|
| `kernel/immutable` | 4 | 2 | 0 | 0 |
| `kernel/cell` | 38 | 38 | 4 | 38 |
| `kernel/clock` | 2 | 2 | 1 | 2 |
| `kernel/event` | 4 | 4 | 4 | 4 |
| `kernel/gesture` | 3 | 0 | 0 | 0 |
| `kernel/document` | 20 | 6 | 4 | 5 |
| `kernel/reference` | 75 | 49 | 8 | 38 |
| `kernel/selection` | 19 | 18 | 5 | 8 |
| `kernel/operation` | 5 | 2 | 1 | 1 |
| `kernel/intent` | 2 | 1 | 1 | 1 |
| `kernel/binding` | 10 | 7 | 0 | 1 |
| `kernel/iomap` | 5 | 2 | 0 | 2 |
| `kernel/projection` | 86 | 58 | 10 | 29 |
| `platform/collection` | 16 | 9 | 0 | 0 |
| `platform/domain` | 3 | 0 | 0 | 0 |
| `platform/primitive` | 7 | 3 | 1 | 2 |
| `platform/projection` | 11 | 7 | 0 | 1 |
| `platform/style` | 73 | 37 | 5 | 10 |
| `platform/graphics` | 9 | 8 | 1 | 4 |
| `platform/layout` | 5 | 1 | 0 | 0 |
| `platform/text` | 66 | 43 | 3 | 9 |
| `platform/syntax` | 95 | 54 | 12 | 18 |
| `platform/task` | 2 | 1 | 0 | 0 |
| `domain/json` | 4 | 0 | 0 | 0 |

## The refused methods with the same reasons

Each other refused method has reasons that no second method has in this form.

- 15 methods: a dictionary or a set: `Dict`
- 15 methods: a function of the library of Julia: `String`
- 9 methods: a function of the library of Julia: `enumerate`
- 8 methods: a type of the library of Julia: `Pair`
- 8 methods: an argument or a field with the type `Type{T}`
- 7 methods: `f(items...)`; a variable number of arguments
- 7 methods: a type of the library of Julia: `AbstractArray`
- 4 methods: `f(items...)`
- 4 methods: a function of the library of Julia: `first`
- 4 methods: a function of the library of Julia: `get!`
- 4 methods: a function of the library of Julia: `something`
- 4 methods: a union, a computed type, or a type without the types in its braces, as a value
- 3 methods: a closure or a local function in a form that Giulia does not have: `a default value`
- 3 methods: a dictionary or a set: `AbstractDict`
- 2 methods: a dictionary or a set: `Set`; code as a value
- 2 methods: a field whose name is a value, or a question about the fields of a type: `getproperty`; a field whose name is a value, or a question about the fields of a type: `setproperty!`
- 2 methods: a field whose name is a value, or a question about the fields of a type: `getproperty`; a function of the library of Julia: `String`
- 2 methods: a field whose name is a value, or a question about the fields of a type: `setproperty!`
- 2 methods: a function of the library of Giulia with values that it does not take: `collect with 2 values`; a variable number of arguments
- 2 methods: a function of the library of Julia: `append!`; a function of the library of Julia: `enumerate`
- 2 methods: a function of the library of Julia: `eltype`
- 2 methods: a function of the library of Julia: `reverse`
- 2 methods: a function of the library of Julia: `something`; a type of the library of Julia: `Some`
- 2 methods: a range as a value: `UnitRange`
- 2 methods: a type of the library of Julia: `Val`
- 2 methods: a union, a computed type, or a type without the types in its braces, as a value; the type ColorTheme as a value is not in the language yet: step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md gives it
- 2 methods: an operation that Giulia does not have for a value with an open type; an index needs a value of an exact type, b gives Any; test it with `isa` first

## The methods

### kernel/immutable

- `Base.get(table::ImmutableTable, key, default)`: accepted
- `Base.size(list::ImmutableList)`: refused, a function of the library of Julia: `size`; a method of a function of the library of Julia: `size`
- `Base.IndexStyle(::Type{<:ImmutableList})`: refused, a method of a function of the library of Julia: `IndexStyle`; a type of the library of Julia: `IndexLinear`; an argument or a field with the type `Type{T}`
- `Base.getindex(list::ImmutableList, index::Int)`: accepted

### kernel/cell

- `ProjecturedKernel.CellModule._get_dependencies!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._record_dependency!(observer::ReactiveCell, c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._remove_repeated_dependencies!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._get_dependents!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._get_computing_stack()`: accepted, can perhaps run
- `ProjecturedKernel.CellModule.run_without_cell_tracking(f)`: accepted, can perhaps run
- `Base.getindex(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._bring_up_to_date_for!(c::ReactiveCell, observer)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._record_read!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._bring_up_to_date!(c::ReactiveCell, in_check::Bool = false)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._run_computation(f)`: can run
- `ProjecturedKernel.CellModule._recompute!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._invalidate_dependents!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._mark_readers_maybe_invalid!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._invalidate_maybe_invalid_readers!(c::ReactiveCell)`: accepted, can perhaps run
- `Base.setindex!(c::ReactiveCell{T}, value)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._is_same_plain_value(c::ReactiveCell, value)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._is_plain_value(value)`: can run
- `ProjecturedKernel.CellModule.set_cell_computation!(c::ReactiveCell{T}, computation::Function)`: accepted, can perhaps run
- `Base.peek(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._detach_upstream!(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._register_dependent!(c::ReactiveCell, observer::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._sweep_dependents!(c::ReactiveCell, ds::Vector{WeakRef})`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._remove_dependent!(c::ReactiveCell, place::Int, reader::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._move_dependency_place!(reader::ReactiveCell, c::ReactiveCell, from::Int, to::Int)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._check_cell_writer(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._check_read_cell_writer(c::ReactiveCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._find_computation_writer_check(computation)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._find_reader_writer_check(c::ReactiveCell, task::Task)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._find_distant_writer_check(c::ReactiveCell, task::Task)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._get_computation_fault_scope(::Union{Function, Nothing})`: can run
- `ProjecturedKernel.CellModule.find_cell_fault_scope()`: accepted, can perhaps run
- `ProjecturedKernel.CellModule._capture_fault_scope(computation::Function)`: accepted, can perhaps run
- `Base.getindex(c::ImmutableCell)`: accepted, can perhaps run
- `ProjecturedKernel.CellModule.(constant::_UntrackedValue)()`: accepted, can perhaps run
- `Base.getindex(c::UntrackedCell{T})`: accepted, can perhaps run
- `ProjecturedKernel.CellModule.unwrap_cell(x)`: can run
- `ProjecturedKernel.CellModule.is_computed_cell(c::ReactiveCell)`: accepted, can perhaps run

### kernel/clock

- `ProjecturedKernel.ClockModule._get_clock_seconds(time)`: can run
- `ProjecturedKernel.ClockModule.get_reactive_clock_time(clock::Clock)`: accepted, can perhaps run

### kernel/event

- `ProjecturedKernel.EventModule.ModifierKeys(; ctrl::Bool = false, shift::Bool = false, alt::Bool = false, meta::Bool = false)`: can run
- `ProjecturedKernel.EventModule.KeyPress(char::Char; time::Real)`: can run
- `ProjecturedKernel.EventModule.get_modifier_keys(event::Union{KeyDown, KeyUp, KeyPress})`: can run
- `ProjecturedKernel.EventModule.SystemColors(; mode::Symbol = :light, contrast::Symbol = :normal, accent::Union{Nothing, NTuple{3, UInt8}} = nothing)`: can run

### kernel/gesture

- `ProjecturedKernel.GestureModule.matches_gesture_pattern(pattern::GesturePattern{E}, event)`: refused, a function of the library of Julia: `pairs`
- `ProjecturedKernel.GestureModule._match_modifiers(modifiers::Union{AbstractVector{Symbol}, Nothing}, held::ModifierKeys)`: refused, a type of the library of Julia: `AbstractArray`
- `ProjecturedKernel.GestureModule.build_gesture_field_bindings(rule::GesturePatternRule, event_symbol, body)`: refused, code as a value

### kernel/document

- `ProjecturedKernel.DocumentModule.is_element_collection(value)`: can run
- `ProjecturedKernel.DocumentModule.get_document(x)`: can run
- `ProjecturedKernel.DocumentModule.get_document_cell_type(x)`: accepted, can perhaps run
- `ProjecturedKernel.DocumentModule.get_document_cell_type(::Type{T})`: refused, a type parameter in a form that Giulia does not have: `typename`; an argument or a field with the type `Type{T}`
- `ProjecturedKernel.DocumentModule.get_document_native_type(::Type{T})`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedKernel.DocumentModule.get_document_schema_type(::Type{T})`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedKernel.DocumentModule._apply_schema_parameters(base, T::DataType)`: refused, a type parameter in a form that Giulia does not have: `typename`; a union, a computed type, or a type without the types in its braces, as a value
- `ProjecturedKernel.DocumentModule.find_declared_field_type(T::Type, name::Symbol)`: refused, a function of the library of Julia: `fieldindex`
- `ProjecturedKernel.DocumentModule._check_declared_write(document, name::Symbol, value)`: accepted
- `ProjecturedKernel.DocumentModule.convert_assigned_value(owner, declared_type::Type, value; name = nothing)`: refused, a union, a computed type, or a type without the types in its braces, as a value
- `ProjecturedKernel.DocumentModule._check_constructed_field(document, name::Symbol, cell::AbstractCell{T}, ::Type{D})`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedKernel.DocumentModule._check_constructed_value(document, name::Symbol, cell::AbstractCell, declared_type::Type)`: refused, a union, a computed type, or a type without the types in its braces, as a value
- `ProjecturedKernel.DocumentModule._get_cell_layout_value_type(T::Union)`: refused, a type of the library of Julia: `Union`; a union, a computed type, or a type without the types in its braces, as a value
- `ProjecturedKernel.DocumentModule._get_cell_layout_value_type(T::Union{DataType, UnionAll})`: refused, a type parameter in a form that Giulia does not have: `UnionAll`; a type parameter in a form that Giulia does not have: `typename`
- `ProjecturedKernel.DocumentModule._wrap_list_value(list_type, value)`: refused, a type of the library of Julia: `AbstractArray`
- `ProjecturedKernel.DocumentModule._wrap_list_write(document, name::Symbol, value)`: refused, a type of the library of Julia: `AbstractArray`
- `ProjecturedKernel.DocumentModule.get_stored_value(value)`: refused, a function of the library of Julia: `eachindex`; a function of the library of Julia: `eltype`; a function of the library of Julia: `isassigned`; a function of the library of Julia: `isbitstype`; a function of the library of Julia: `map`
- `ProjecturedKernel.DocumentModule._refuse_cell_value(document, name::Symbol, value)`: can run
- `ProjecturedKernel.DocumentModule.unwrap_selection(value)`: can run
- `ProjecturedKernel.DocumentModule._forward_defs(T, field, fns)`: refused, `f(items...)`; a function of the library of Julia: `map`; code as a value; code as a value: `Expr`; code as a value: `QuoteNode`

### kernel/reference

- `ProjecturedKernel.ReferenceModule.ElementReferenceStep(index::Int)`: accepted
- `ProjecturedKernel.ReferenceModule.PositionReferenceStep(index::Int)`: accepted
- `ProjecturedKernel.ReferenceModule.is_element_reference_step(r::ARangeReferenceStep)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.is_position_reference_step(r::ARangeReferenceStep)`: accepted, can perhaps run
- `Base.==(a::ARangeReferenceStep, b::ARangeReferenceStep)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.evaluate_reference_step(step::ARangeReferenceStep, document, default)`: refused, a function of the library of Julia: `applicable`
- `ProjecturedKernel.ReferenceModule.evaluate_reference_step(step::ARangeReferenceStep, document::AbstractString, default)`: refused, an operation that Giulia does not have for a value with an open type; length needs a value of an exact type, document gives AbstractString; test it with `isa` first
- `Base.==(a::AFieldReferenceStep, b::AFieldReferenceStep)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.evaluate_reference_step(step::AFieldReferenceStep, document, default)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.evaluate_reference_step(step::ReferenceStep, document)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.ConcreteReference(head, tail)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.Reference(steps::ReferenceStep...)`: refused, a method with the name of an abstract type; a variable number of arguments
- `ProjecturedKernel.ReferenceModule.get_reference_head(p::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.get_reference_tail(p::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.get_range_direction(reference::ConcreteReference)`: accepted, can perhaps run
- `Base.==(a::EmptyReference, b::EmptyReference)`: accepted, can perhaps run
- `Base.==(a::ConcreteReference, b::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.is_reference_equal(a::Reference, b::Reference)`: can run
- `ProjecturedKernel.ReferenceModule.concat_references(a::ConcreteReference, b::Reference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.concat_references(a::EmptyReference, b::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.get_reference_steps(path::Reference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._has_recorded_type(document, type)`: refused, a type parameter in a form that Giulia does not have: `UnionAll`; a union, a computed type, or a type without the types in its braces, as a value
- `ProjecturedKernel.ReferenceModule.evaluate_reference(document, path::EmptyReference)`: accepted
- `ProjecturedKernel.ReferenceModule.evaluate_reference(document, path::ConcreteReference)`: accepted
- `ProjecturedKernel.ReferenceModule.get_valid_reference_prefix(document, path::EmptyReference)`: accepted
- `ProjecturedKernel.ReferenceModule.get_valid_reference_prefix(document, path::ConcreteReference)`: accepted
- `ProjecturedKernel.ReferenceModule.is_valid_reference(document, path::Reference)`: accepted
- `ProjecturedKernel.ReferenceModule.get_reference_node_type(document)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.annotate_reference_types(document, ::EmptyReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.annotate_reference_types(document, path::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.strip_reference_types(::EmptyReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.strip_reference_types(path::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.is_fully_typed_reference(p::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._add_binder!(names::Vector{Symbol}, name::Symbol)`: can run
- `ProjecturedKernel.ReferenceModule._value_binder_names!(names::Vector{Symbol}, ::PatValue)`: can run
- `ProjecturedKernel.ReferenceModule._value_binder_names!(names::Vector{Symbol}, p::PatValueBind)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._step_binder_names!(names::Vector{Symbol}, s::PatStepField)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._step_binder_names!(names::Vector{Symbol}, s::PatStepIndex)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._step_binder_names!(names::Vector{Symbol}, s::PatStepRange)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._pattern_binder_names!(names::Vector{Symbol}, steps::Vector{PatStep})`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._pattern_binder_names(steps::Vector{PatStep})`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._gen_value_match(valex, pat::PatValueBind, success, bound::Set{Symbol})`: refused, a dictionary or a set: `Set`; a function of the library of Julia: `union`; code as a value
- `ProjecturedKernel.ReferenceModule._type_step_matches(nodetype, T)`: refused, an operation that Giulia does not have for these types; `<:` needs a type, T gives Any; test it with `isa DataType` first
- `ProjecturedKernel.ReferenceModule._type_step_node_type(p::Reference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._gen_step_match(hex, tex, step::PatStepField, rest_success, bound::Set{Symbol})`: refused, a dictionary or a set: `Set`; code as a value
- `ProjecturedKernel.ReferenceModule._gen_step_match(hex, tex, step::PatStepRange, rest_success, bound::Set{Symbol})`: refused, a dictionary or a set: `Set`; code as a value
- `ProjecturedKernel.ReferenceModule._gen_path_match(path_ex, steps::Vector{PatStep}, success, bound::Set{Symbol} = Set{Symbol}(), terminal::Symbol = :at)`: refused, a dictionary or a set: `Set`; a function of the library of Julia: `esc`; a function of the library of Julia: `gensym`; a function of the library of Julia: `union`; a range as a value; code as a value
- `ProjecturedKernel.ReferenceModule._rule_bind!(bindings::ReferenceRuleBindings, name::Symbol, value)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ReferenceModule._match_value(value, pat::PatValueLiteral, b::ReferenceRuleBindings)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ReferenceModule._match_value(value, pat::PatValueBind, b::ReferenceRuleBindings)`: refused, a dictionary or a set: `Dict`; a function of the library of Julia: `haskey`
- `ProjecturedKernel.ReferenceModule._match_step(h, step::PatStepField, b::ReferenceRuleBindings)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ReferenceModule._match_step(h, step::PatStepIndex, b::ReferenceRuleBindings)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ReferenceModule._accept_anything(leftover::Reference)`: can run
- `ProjecturedKernel.ReferenceModule._leftover_acceptor(mode::Symbol)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._consume(path::Reference, steps::Vector{PatStep}, b::ReferenceRuleBindings, accept::Function)`: refused, a dictionary or a set: `Dict`; a function of the library of Julia: `merge!`; a range as a value
- `ProjecturedKernel.ReferenceModule._match_pattern(mode::Symbol, pattern::Vector{PatStep}, path::Reference)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ReferenceModule.split_reference_by_pattern(mode::Symbol, pattern::Vector{PatStep}, reference::Reference)`: accepted
- `ProjecturedKernel.ReferenceModule._build_value(pat::PatValueLiteral, ::AbstractDict{Symbol})`: refused, a dictionary or a set: `AbstractDict`
- `ProjecturedKernel.ReferenceModule._build_value(pat::Union{PatValueBind, PatValueTypedBind}, bindings::AbstractDict{Symbol})`: refused, a dictionary or a set: `AbstractDict`; a function of the library of Julia: `haskey`
- `ProjecturedKernel.ReferenceModule._build_step(step::PatStepField, bindings, _direction)`: accepted
- `ProjecturedKernel.ReferenceModule._build_step(step::PatStepIndex, bindings, direction::Symbol)`: accepted
- `ProjecturedKernel.ReferenceModule._is_buildable_value(::Union{PatValueLiteral, PatValueBind, PatValueTypedBind})`: can run
- `ProjecturedKernel.ReferenceModule._is_buildable_step(step::PatStepField)`: can run
- `ProjecturedKernel.ReferenceModule._is_buildable_step(step::Union{PatStepIndex, PatStepPosition})`: can run
- `ProjecturedKernel.ReferenceModule._is_buildable_step(step::PatStepRange)`: can run
- `ProjecturedKernel.ReferenceModule.build_reference_from_pattern(pattern::Vector{PatStep}, bindings::AbstractDict{Symbol}; rest::Reference = EmptyReference(), direction::Symbol = :forward)`: refused, `f(items...)`; a dictionary or a set: `AbstractDict`; a function of the library of Julia: `enumerate`
- `ProjecturedKernel.ReferenceModule.find_output_values(::SameValueRelation, _state, values::AbstractDict{Symbol})`: refused, a dictionary or a set: `AbstractDict`
- `ProjecturedKernel.ReferenceModule.find_input_values(::SameValueRelation, _state, values::AbstractDict{Symbol})`: refused, a dictionary or a set: `AbstractDict`
- `ProjecturedKernel.ReferenceModule._get_output_names(::SameValueRelation, names::Set{Symbol})`: refused, a dictionary or a set: `Set`
- `ProjecturedKernel.ReferenceModule.find_output_reference(pairs::AbstractVector{ReferencePair}, state, reference::Reference; map_child)`: refused, a type of the library of Julia: `AbstractArray`
- `ProjecturedKernel.ReferenceModule.find_input_reference(pairs::AbstractVector{ReferencePair}, state, reference::Reference; map_child)`: refused, a type of the library of Julia: `AbstractArray`
- `ProjecturedKernel.ReferenceModule._find_paired_reference(pairs::AbstractVector{ReferencePair}, state, reference::Reference, map_child, is_forward::Bool)`: refused, a type of the library of Julia: `AbstractArray`
- `ProjecturedKernel.ReferenceModule._make_copied_rest(rest::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule._get_matched_direction(pattern::Vector{PatStep}, reference::Reference, rest::Reference)`: refused, a function of the library of Julia: `last`
- `ProjecturedKernel.ReferenceModule._is_rest_of_pair(pair::ReferencePair, rest::Reference)`: accepted

### kernel/selection

- `ProjecturedKernel.SelectionModule.get_selection(document::Document)`: accepted, can perhaps run
- `ProjecturedKernel.SelectionModule._get_stored_path(value)`: can run
- `ProjecturedKernel.SelectionModule._get_selection_value(document)`: can run
- `ProjecturedKernel.SelectionModule.is_live_selection(document)`: accepted, can perhaps run
- `ProjecturedKernel.SelectionModule._is_live_value(value)`: can run
- `ProjecturedKernel.SelectionModule.map_selection_forward(source, map; map_missing::Bool = false, live::Bool = true)`: accepted
- `ProjecturedKernel.SelectionModule.get_stored_selection(document)`: accepted, can perhaps run
- `ProjecturedKernel.SelectionModule._restore_selection(document, path)`: accepted
- `ProjecturedKernel.SelectionModule._matched_selection(document, path)`: accepted
- `ProjecturedKernel.SelectionModule._selection_matches(document, canonical)`: accepted
- `ProjecturedKernel.SelectionModule._drop_terminal_cursor(path::ConcreteReference)`: accepted
- `ProjecturedKernel.SelectionModule._read_selection_field(document)`: can run
- `ProjecturedKernel.SelectionModule._write_selection_field!(document, path)`: can run
- `ProjecturedKernel.SelectionModule.set_selection!(document, path)`: accepted
- `ProjecturedKernel.SelectionModule._set_selection_walk!(document, path)`: accepted
- `ProjecturedKernel.SelectionModule.replace_selection!(document, path)`: accepted
- `ProjecturedKernel.SelectionModule._sync_selection!(document, path, owner = nothing)`: accepted
- `ProjecturedKernel.SelectionModule._selection_child(document, path::ConcreteReference)`: accepted
- `ProjecturedKernel.SelectionModule._find_indexed_child(document, index::Integer)`: refused, a function of the library of Julia: `applicable`; the type of a function, or a function of the language that is no value

### kernel/operation

- `ProjecturedKernel.OperationModule.splice_string(old::AbstractString, s::Int, e::Int, replacement::AbstractString)`: refused, a function of the library of Julia: `String`; a function of the library of Julia: `first`; a function of the library of Julia: `last`
- `ProjecturedKernel.OperationModule.splice_value!(owner, field::Symbol, value::AbstractString, s::Int, e::Int, replacement::AbstractString)`: refused, a field whose name is a value, or a question about the fields of a type: `setproperty!`
- `ProjecturedKernel.OperationModule.reroot_reference(ref::Reference, steps::Tuple)`: refused, a function of the library of Julia: `reverse`
- `ProjecturedKernel.OperationModule.reroot_operation(::Nothing, steps::Tuple)`: can run
- `ProjecturedKernel.OperationModule.reroot_operation(op, steps::Tuple)`: accepted

### kernel/intent

- `ProjecturedKernel.IntentModule.Intent(gesture)`: can run
- `ProjecturedKernel.IntentModule.Intent(gesture, operation, description::AbstractString, domain::AbstractString)`: refused, a function of the library of Julia: `String`

### kernel/binding

- `ProjecturedKernel.GestureBindingModule._make_binding_operation(binding::GestureBinding, target, gesture, answer, place)`: accepted
- `ProjecturedKernel.GestureBindingModule.get_document_gesture_bindings_own(::Type)`: accepted
- `ProjecturedKernel.GestureBindingModule.collect_document_gesture_bindings(T::Type)`: refused, a function of the library of Julia: `append!`
- `ProjecturedKernel.GestureBindingModule.get_instance_gesture_bindings(document)`: accepted
- `ProjecturedKernel.GestureBindingModule.fire_gesture_bindings(bindings, target, event; selection, answer = nothing, place = selection)`: accepted
- `ProjecturedKernel.GestureBindingModule.read_bound_gesture(target, event; answer = nothing, place = nothing)`: accepted
- `ProjecturedKernel.GestureBindingModule._gesture_bindings(target)`: accepted, can perhaps run
- `ProjecturedKernel.GestureBindingModule.read_gesture(document::Document, event; answer = nothing, place = nothing)`: accepted
- `ProjecturedKernel.GestureBindingModule._parse_gesture_block(entries, domain::String; scope::Module, document_type = nothing)`: refused, a function of the library of Julia: `append!`; a module as a value: `Module`; code as a value; code as a value: `Expr`; code as a value: `LineNumberNode`
- `ProjecturedKernel.GestureBindingModule._parse_gesture_rule(e, domain::String; scope::Module, document_type = nothing, condition = nothing)`: refused, a function of the library of Julia: `esc`; a function of the library of Julia: `gensym`; a module as a value: `Module`; code as a value; code as a value: `Expr`

### kernel/iomap

- `ProjecturedKernel.IoMapModule.get_iomap_projection(iomap::IoMap)`: accepted, can perhaps run
- `ProjecturedKernel.IoMapModule.make_reconciled_child_iomaps_cell(elements_fn, make_iomap)`: refused, a dictionary or a set: `IdDict`; a function of the library of Julia: `enumerate`; a function of the library of Julia: `sizehint!`
- `ProjecturedKernel.IoMapModule._map_element_positions(elements)`: refused, a dictionary or a set: `IdDict`; a function of the library of Julia: `enumerate`; a function of the library of Julia: `haskey`
- `ProjecturedKernel.IoMapModule._get_element_index(places, element, placed::Int)`: refused, an operation that Giulia does not have for a value with an open type; `==` needs a value of an exact type, index gives Any; test it with `isa` first
- `ProjecturedKernel.IoMapModule.make_reconciled_child_iomap_cell(value_fn, make_iomap)`: accepted, can perhaps run

### kernel/projection

- `ProjecturedKernel.ProjectionModule.PrinterContext(reference::Reference, minimum_width, maximum_width, minimum_height, maximum_height, properties::Dict{Symbol, Any}, clock::Clock)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ProjectionModule.PrinterContext(reference::Reference, width::Union{Nothing, Cell}, height::Union{Nothing, Cell}, properties::Dict{Symbol, Any}, clock::Clock)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ProjectionModule.PrinterContext()`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ProjectionModule._with_ranges(ctx::PrinterContext, width, height; reference = ctx.reference, space::NTuple{4, Integer} = ctx.space, properties = ctx.properties, clock = ctx.clock)`: refused, a call with a point, `f.(items)`
- `ProjecturedKernel.ProjectionModule._get_width_range(ctx::PrinterContext)`: accepted
- `ProjecturedKernel.ProjectionModule._get_height_range(ctx::PrinterContext)`: accepted
- `ProjecturedKernel.ProjectionModule.make_reference_cell(f, ctx::PrinterContext)`: accepted
- `ProjecturedKernel.ProjectionModule._make_reference_cell(f, reference::ImmutableCell{Any})`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._make_reference_cell(f, reference::Cell)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.make_child_context(ctx::PrinterContext, current_doc::Document, first::ReferenceStep, rest::ReferenceStep...)`: refused, `f(items...)`; a variable number of arguments
- `ProjecturedKernel.ProjectionModule.make_child_context(ctx::PrinterContext, reference::Union{ImmutableCell{Any}, Cell})`: accepted
- `ProjecturedKernel.ProjectionModule._make_element_context(ctx::PrinterContext, index::AbstractCell, make_relative)`: accepted
- `ProjecturedKernel.ProjectionModule.with_property(ctx::PrinterContext, key::Symbol, value)`: accepted
- `ProjecturedKernel.ProjectionModule.get_property(ctx::PrinterContext, key::Symbol, default = nothing)`: accepted
- `ProjecturedKernel.ProjectionModule.is_live_place(::Nothing)`: can run
- `ProjecturedKernel.ProjectionModule.with_live_place(ctx::PrinterContext, is_live)`: accepted
- `ProjecturedKernel.ProjectionModule.is_introduced_reference(reference)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.is_introduced_reference(reference, projection)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.has_introduced_step(reference::ConcreteReference)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.has_introduced_step(::Any)`: can run
- `ProjecturedKernel.ProjectionModule.find_introduced_path(projection, reference)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.print_document(projection, input)`: accepted
- `ProjecturedKernel.ProjectionModule.print_child(recursion, input, ctx)`: accepted
- `ProjecturedKernel.ProjectionModule.read_intent(p::Projection, recursion, change::Intent, iomap)`: accepted
- `ProjecturedKernel.ProjectionModule.get_content_iomap(iomap)`: can run
- `ProjecturedKernel.ProjectionModule.make_output_path_cells(input, map_forward; dormant::Bool = true, context = nothing)`: refused, a function of the library of Julia: `map`
- `ProjecturedKernel.ProjectionModule._get_output_path_computations(input, map_forward, dormant::Bool, context)`: accepted
- `ProjecturedKernel.ProjectionModule.get_projection_gesture_bindings(::Projection, iomap)`: accepted
- `ProjecturedKernel.ProjectionModule.read_projection_gesture(projection, iomap, event; answer = nothing)`: accepted
- `ProjecturedKernel.GestureBindingModule.read_gesture(projection::Projection, iomap, gesture; answer = nothing)`: refused, a field whose name is a value, or a question about the fields of a type: `hasproperty`
- `ProjecturedKernel.ProjectionModule.bound(input::Symbol, T, render; retype = nothing)`: can run
- `ProjecturedKernel.ProjectionModule.project(input::Symbol; as = nothing)`: can run
- `ProjecturedKernel.ProjectionModule.collection(input::Symbol)`: can run
- `ProjecturedKernel.ProjectionModule._make_template_child_context(context, doc::Document, first::ReferenceStep, rest::ReferenceStep...)`: refused, `f(items...)`; a variable number of arguments
- `ProjecturedKernel.ProjectionModule._make_template_element_context(context, doc::Document, field::ReferenceStep, index::AbstractCell)`: accepted
- `ProjecturedKernel.ProjectionModule._override(as, v)`: can run
- `ProjecturedKernel.ProjectionModule._project_child_cell(doc, prj::Project; recursion, context)`: refused, a field whose name is a value, or a question about the fields of a type: `getproperty`; a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._make_template_iomap(p, doc, out, wiring, child_iomaps)`: accepted
- `ProjecturedKernel.ProjectionModule.print_template_document(p, recursion, doc, ctx, builder)`: accepted
- `ProjecturedKernel.ProjectionModule._dispatch_print(p, doc, out; recursion, context)`: refused, a field whose name is a value, or a question about the fields of a type: `getproperty`
- `ProjecturedKernel.ProjectionModule._is_fixed_children(x)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._carries_marker(x::Document)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._has_fixed_children(out)`: refused, an operation that Giulia does not have for a value with an open type; the name of a field needs a value of an exact type, fname gives Any; test it with `isa` first
- `ProjecturedKernel.ProjectionModule._find_conditional(out)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._is_marker(v)`: can run
- `ProjecturedKernel.ProjectionModule._is_marker_bearing_subnode(child)`: accepted
- `ProjecturedKernel.ProjectionModule._find_tokens(out)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._find_sections(out)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._key_leaf_path_cells(doc, in_field::Symbol, value_field::Symbol)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._find_collection(out)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._with_path_cells(node, cells::NamedTuple)`: refused, `f(items...)`; a function of the library of Julia: `haskey`; a list from a rule; a type parameter in a form that Giulia does not have: `typename`
- `ProjecturedKernel.ProjectionModule._make_node_path_cells(p, doc, iomap_cell)`: accepted
- `ProjecturedKernel.ProjectionModule._dtype(x)`: refused, a type parameter in a form that Giulia does not have: `typename`
- `ProjecturedKernel.ProjectionModule._atomic_print(p, doc, out)`: accepted
- `ProjecturedKernel.ProjectionModule._project_output_cell(child_cell)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._reconcile_element_iomaps(doc, field::Symbol; recursion, context)`: refused, a field whose name is a value, or a question about the fields of a type: `getproperty`; a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._node_print(p, doc, out; recursion, context, children_field, collection)`: refused, a field whose name is a value, or a question about the fields of a type: `getproperty`; a field whose name is a value, or a question about the fields of a type: `setproperty!`; a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._scan_atomic!(p, doc, out)`: refused, a field whose name is a value, or a question about the fields of a type: `setproperty!`
- `ProjecturedKernel.ProjectionModule._walk_markers(p, doc, markers; recursion, context)`: refused, a dictionary or a set: `Dict`
- `ProjecturedKernel.ProjectionModule._fixed_print(p, doc, out; recursion, context)`: refused, a field whose name is a value, or a question about the fields of a type: `getproperty`; a field whose name is a value, or a question about the fields of a type: `setproperty!`
- `ProjecturedKernel.ProjectionModule._find_fixed_children(out)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._typed_generic(r, doc)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.map_reference_forward(p::Projection, iomap::TemplateIoMap, reference)`: accepted
- `ProjecturedKernel.ProjectionModule.map_reference_backward(p::Projection, iomap::TemplateIoMap, reference)`: accepted
- `ProjecturedKernel.ProjectionModule._map_template_forward(p::Projection, iomap::TemplateIoMap, reference, is_typed::Bool)`: accepted
- `ProjecturedKernel.ProjectionModule._map_template_backward(p::Projection, iomap::TemplateIoMap, reference, is_typed::Bool)`: accepted
- `ProjecturedKernel.ProjectionModule._map_child_forward(child::TemplateIoMap, reference)`: accepted
- `ProjecturedKernel.ProjectionModule._make_reference_pairs(w::AtomicWiring, _child_iomaps)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._make_reference_pairs(w::NodeWiring, _child_iomaps)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._find_node_child(iomap, values)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._make_slot_pairs(slots, children::String, get_project_child)`: refused, a function of the library of Julia: `String`; a function of the library of Julia: `append!`; a function of the library of Julia: `enumerate`
- `ProjecturedKernel.ProjectionModule._make_reference_pairs(w::FixedNodeWiring, _child_iomaps)`: refused, a function of the library of Julia: `String`; a matrix
- `ProjecturedKernel.ProjectionModule._focused_child(::Any, iomap, sel)`: can run
- `ProjecturedKernel.ProjectionModule._focused_child(w::NodeWiring, iomap, sel)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._focused_child(w::FixedNodeWiring, iomap, sel)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule.find_template_output_child(iomap::TemplateIoMap, reference)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._find_output_child(::Any, iomap, reference)`: can run
- `ProjecturedKernel.ProjectionModule._split_output_child(reference, children_field::Symbol)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._find_output_child(w::NodeWiring, iomap, reference)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._find_slots_output_child(slots, reference; project_child, children_field)`: refused, a function of the library of Julia: `String`
- `ProjecturedKernel.ProjectionModule._find_output_child(w::FixedNodeWiring, iomap, reference)`: accepted
- `ProjecturedKernel.ProjectionModule.find_template_value_retype(iomap::TemplateIoMap, reference)`: accepted
- `ProjecturedKernel.ProjectionModule._read_template_override(p, iomap::TemplateIoMap, gesture, stage_answer)`: accepted
- `ProjecturedKernel.ProjectionModule._read_own_override(iomap, evt, stage_answer, replaced)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule._read_override_gesture(iomap::TemplateIoMap, evt, stage_answer)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.read_template_intent(p, recursion, change::Intent, iomap)`: accepted

### platform/collection

- `ProjecturedPlatform.CollectionModule.CellVector(elements, selection)`: accepted
- `ProjecturedPlatform.CollectionModule.CellVector()`: accepted
- `ProjecturedPlatform.CollectionModule.CellVector(items::AbstractVector)`: refused, a function of the library of Julia: `enumerate`; a type of the library of Julia: `AbstractArray`
- `ProjecturedPlatform.CollectionModule._check_element(::Type{Any}, x, i)`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedPlatform.CollectionModule._check_element(::Type{T}, x, i)`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedKernel.DocumentModule.is_element_collection(::CellVector)`: accepted
- `ProjecturedPlatform.CollectionModule.CellVector(cells::Vector{Cell}) (2)`: accepted
- `ProjecturedPlatform.CollectionModule.CellVector(items::AbstractVector) (2)`: refused, a type of the library of Julia: `AbstractArray`
- `ProjecturedPlatform.CollectionModule.CellVector(marker::Computation; element = nothing)`: accepted
- `ProjecturedPlatform.CollectionModule.CellVector(marker::Computation; element = nothing) (2)`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.CollectionModule._elems(cv::ReactiveCellVector)`: accepted
- `Base.iterate(cv::ReactiveCellVector, s...)`: refused, `f(items...)`; a variable number of arguments
- `Base.getindex(cv::ReactiveCellVector, i::Integer)`: accepted
- `Base.get(cv::CellVector, i::Integer, default)`: refused, an operation that Giulia does not have for a value with an open type; length needs a value of an exact type, cv gives CellVector; test it with `isa` first
- `ProjecturedKernel.ProjectionModule.make_children_container(cells::Vector)`: accepted
- `ProjecturedKernel.ProjectionModule.make_children_container(thunk::Function)`: accepted

### platform/domain

- `ProjecturedPlatform.DomainModule.InsertionCandidates()`: refused, a dictionary or a set: `Dict`
- `ProjecturedPlatform.DomainModule.make_name_completion(candidates::InsertionCandidates)`: refused, a closure or a local function in a form that Giulia does not have: `a default value`
- `ProjecturedPlatform.DomainModule.find_declared_place_type(reference)`: refused, a function of the library of Julia: `eltype`

### platform/primitive

- `ProjecturedPlatform.PrimitiveModule._split_replace_reference(path::Reference)`: refused, `f(items...)`; a range as a value
- `ProjecturedPlatform.PrimitiveModule._replace_terminal_with_cursor(path::Reference, replacement::AbstractString)`: refused, `f(items...)`
- `ProjecturedKernel.OperationModule.evaluate_operation(editor, op::ReplaceStringRangeOperation)`: refused, a field whose name is a value, or a question about the fields of a type: `getproperty`; a field whose name is a value, or a question about the fields of a type: `setproperty!`
- `ProjecturedPlatform.PrimitiveModule._get_field_holder(target, field::Symbol)`: refused, a field whose name is a value, or a question about the fields of a type: `getproperty`; a field whose name is a value, or a question about the fields of a type: `hasproperty`
- `ProjecturedPlatform.PrimitiveModule._replace_selection_with_cursor!(document, op)`: accepted
- `ProjecturedKernel.OperationModule.operation_reference(op::ReplaceStringRangeOperation)`: accepted, can perhaps run
- `ProjecturedKernel.OperationModule.retarget_operation(op::ReplaceStringRangeOperation, reference::Reference)`: can run

### platform/projection

- `ProjecturedPlatform.ProjectionAlgebraModule.ChainingProjection(ps...)`: refused, a function of the library of Giulia with values that it does not take: `collect with 2 values`; a variable number of arguments
- `ProjecturedKernel.ProjectionModule.print_document(seq::ChainingProjection, recursion, input, ctx::PrinterContext)`: accepted
- `ProjecturedPlatform.ProjectionAlgebraModule._seq_stage(p, recursion, prev::Cell, ctx)`: accepted
- `ProjecturedKernel.ProjectionModule.read_intent(seq::ChainingProjection, recursion, change::Intent, iomap::ChainingIoMap)`: accepted
- `ProjecturedPlatform.ProjectionAlgebraModule._read_chain_from(seq::ChainingProjection, recursion, change::Intent, iomap::ChainingIoMap, last_i::Int)`: accepted
- `ProjecturedPlatform.ProjectionAlgebraModule.TypeDispatchingProjection(pairs::Pair...)`: refused, a function of the library of Giulia with values that it does not take: `collect with 2 values`; a type of the library of Julia: `Pair`; a variable number of arguments
- `ProjecturedKernel.ProjectionModule.print_document(tdp::TypeDispatchingProjection, recursion, input, ctx::PrinterContext)`: refused, a union, a computed type, or a type without the types in its braces, as a value
- `ProjecturedKernel.ProjectionModule.read_intent(tdp::TypeDispatchingProjection, recursion, change::Intent, iomap)`: refused, a union, a computed type, or a type without the types in its braces, as a value
- `ProjecturedKernel.ProjectionModule.print_document(rp::RecursiveProjection, recursion, input, ctx::PrinterContext)`: accepted
- `ProjecturedKernel.ProjectionModule.read_intent(rp::RecursiveProjection, recursion, change::Intent, iomap)`: accepted, can perhaps run
- `ProjecturedKernel.ProjectionModule.map_operation_backward(p::Projection, iomap::TemplateIoMap, op::ReplaceStringRangeOperation)`: accepted

### platform/style

- `ProjecturedPlatform.StyleModule.make_style_color(red, green, blue, alpha)`: accepted
- `ProjecturedPlatform.StyleModule.is_color_equal(c1::StyleColor, c2::StyleColor)`: accepted
- `ProjecturedPlatform.StyleModule.color_interpolate(c1::StyleColor, c2::StyleColor, ratio::Real)`: accepted
- `ProjecturedPlatform.StyleModule.compute_relative_luminance(color::StyleColor)`: refused, an operation that Giulia does not have for these types; `^` needs Int, the value gives Float64
- `ProjecturedPlatform.StyleModule.compute_contrast_ratio(a::StyleColor, b::StyleColor)`: accepted
- `ProjecturedPlatform.StyleModule.PaletteColor(hue::Symbol, step::Integer; alpha::Real = 1.0, minimum_contrast::Real = 0.0, against::Union{Nothing, StyleColor} = nothing)`: accepted
- `ProjecturedPlatform.StyleModule.ColorRole(role::Symbol; alpha::Real = 1.0)`: can run
- `ProjecturedPlatform.StyleModule.find_palette_ramp(palette::TablePalette, hue::Symbol, mode::Symbol; neutral::Union{Nothing, Symbol} = nothing)`: refused, a function of the library of Julia: `first`
- `ProjecturedPlatform.StyleModule.find_palette(name::AbstractString)`: refused, a type of the library of Julia: `Val`
- `ProjecturedPlatform.StyleModule.compute_palette_color(palette::Palette, color::PaletteColor, mode::Symbol; neutral::Union{Nothing, Symbol} = nothing, accent::Symbol = :blue)`: refused, a function of the library of Julia: `something`
- `ProjecturedPlatform.StyleModule._compute_least_contrast(color::StyleColor, backgrounds)`: refused, a function of the library of Julia: `minimum`; a list from a rule
- `ProjecturedPlatform.StyleModule._compute_contrasting_color(color::StyleColor, ramp, backgrounds, minimum::Real)`: refused, a function of the library of Julia: `argmax`
- `ProjecturedPlatform.StyleModule.get_palette(::Val{:radix})`: refused, a type of the library of Julia: `Val`
- `ProjecturedPlatform.StyleModule.ACStyleFont(family::AbstractString, size::Integer; weight::Integer = 400, italic::Bool = false)`: refused, a function of the library of Julia: `String`
- `ProjecturedPlatform.StyleModule.font_logical_size(font::StyleFont)`: accepted
- `ProjecturedPlatform.StyleModule._u16(b, o)`: refused, an operation that Giulia does not have for a value with an open type; an index needs a value of an exact type, b gives Any; test it with `isa` first
- `ProjecturedPlatform.StyleModule._s16(b, o)`: accepted
- `ProjecturedPlatform.StyleModule._u32(b, o)`: refused, an operation that Giulia does not have for a value with an open type; an index needs a value of an exact type, b gives Any; test it with `isa` first
- `ProjecturedPlatform.StyleModule._s32(b, o)`: accepted
- `ProjecturedPlatform.StyleModule.font_file(path::AbstractString)`: refused, a function of the library of Julia: `String`
- `ProjecturedPlatform.StyleModule.FontStore()`: refused, a dictionary or a set: `Dict`
- `ProjecturedPlatform.StyleModule.find_truetype_font(store::FontStore, path::AbstractString)`: refused, a function of the library of Julia: `String`; a function of the library of Julia: `get!`
- `ProjecturedPlatform.StyleModule.load_truetype_font(store::FontStore, path::AbstractString)`: refused, a function of the library of Julia: `String`
- `ProjecturedPlatform.StyleModule._find_table(b, tag::String)`: accepted
- `ProjecturedPlatform.StyleModule._parse_ttf(b::Vector{UInt8})`: refused, a dictionary or a set: `Dict`
- `ProjecturedPlatform.StyleModule._parse_kern(b::Vector{UInt8})`: refused, a dictionary or a set: `Dict`; a function of the library of Julia: `>>`
- `ProjecturedPlatform.StyleModule.get_kerning(font::TrueTypeFont, left::UInt16, right::UInt16)`: accepted
- `ProjecturedPlatform.StyleModule.get_vertical_metrics(font::TrueTypeFont)`: accepted
- `ProjecturedPlatform.StyleModule._select_cmap(b, cmap_off)`: accepted
- `ProjecturedPlatform.StyleModule._cmap4(b, off, c::UInt32)`: accepted
- `ProjecturedPlatform.StyleModule.get_glyph_id(f::TrueTypeFont, c::UInt32)`: refused, a function of the library of Julia: `get!`
- `ProjecturedPlatform.StyleModule._advance_units(f::TrueTypeFont, gid::UInt16)`: accepted
- `ProjecturedPlatform.StyleModule.is_presentation_selector(character::UInt32)`: can run
- `ProjecturedPlatform.StyleModule._find_font_face_index(family::AbstractString, weight::Integer, italic::Bool)`: refused, `f(items...)`; a function of the library of Julia: `pairs`
- `ProjecturedPlatform.StyleModule._rank_font_weight(wanted::Int, candidate::Int)`: can run
- `ProjecturedPlatform.StyleModule._is_same_family(a::AbstractString, b::AbstractString)`: refused, a function of the library of Julia: `zip`
- `ProjecturedPlatform.StyleModule.compute_font_path(font::StyleFont)`: accepted
- `ProjecturedPlatform.StyleModule.FontFileMeasure()`: accepted
- `ProjecturedPlatform.StyleModule._get_file_metrics(store::FontStore, path::AbstractString, size::Real)`: accepted
- `ProjecturedPlatform.StyleModule._each_drawn_character(store::FontStore, text, font::StyleFont)`: refused, a function of the library of Julia: `String`; a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.StyleModule._compute_pen_positions(store::FontStore, text, font::StyleFont)`: refused, a dictionary or a set: `Dict`; a function of the library of Julia: `String`; a function of the library of Julia: `zeros`; a list from a rule; a type of the library of Julia: `Pair`
- `ProjecturedPlatform.StyleModule.measure_string(measure::FontFileMeasure, text, font::StyleFont)`: refused, a function of the library of Julia: `unique`; a list from a rule
- `ProjecturedPlatform.StyleModule.compute_caret_offsets(measure::FontFileMeasure, text, font::StyleFont)`: refused, a function of the library of Julia: `first`
- `ProjecturedPlatform.StyleModule.compute_text_extent(measure::TextMeasure, text, font::StyleFont)`: accepted
- `ProjecturedPlatform.StyleModule.compute_text_extent(box::StringBox)`: accepted
- `ProjecturedPlatform.StyleModule._round_up(value::Real)`: refused, a function of the library of Giulia with values that it does not take: `ceil with 2 values`; a function of the library of Julia: `round with keywords`
- `ProjecturedPlatform.StyleModule._natural_distance(metrics::FontMetrics)`: accepted, can perhaps run
- `ProjecturedPlatform.StyleModule.compute_line_distance(::SingleSpacing, metrics::FontMetrics)`: accepted, can perhaps run
- `ProjecturedPlatform.StyleModule.compute_baseline_offset(spacing::LineSpacing, metrics::FontMetrics)`: accepted, can perhaps run
- `ProjecturedPlatform.StyleModule.compute_line_metrics(boxes)`: accepted, can perhaps run
- `ProjecturedPlatform.StyleModule.compute_line_baseline(spacing::LineSpacing, metrics::FontMetrics)`: accepted
- `ProjecturedPlatform.StyleModule.FontStep(family::Symbol, size::Integer; weight::Integer = 400, italic::Bool = false)`: can run
- `ProjecturedPlatform.StyleModule.FontRole(role::Symbol; weight::Union{Nothing, Integer} = nothing, italic::Union{Nothing, Bool} = nothing)`: can run
- `ProjecturedPlatform.StyleModule.TextRole(color::ThemeColor; weight::Union{Nothing, Integer} = nothing, italic::Union{Nothing, Bool} = nothing, font_role::Union{Nothing, Symbol} = nothing, font::Union{Nothing, StyleFont} = nothing)`: refused, a function of the library of Julia: `something`
- `ProjecturedPlatform.StyleModule.TextRole(role::Symbol; keywords...)`: refused, `f(items...)`; a variable number of arguments
- `ProjecturedPlatform.StyleModule.make_style_field(::Type{K}, theme; name::Symbol)`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedPlatform.StyleModule._convert_theme_default(::Type{T}, value)`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedPlatform.StyleModule.scale_theme_value(length::ThemeLength, ::Nothing)`: accepted, can perhaps run
- `ProjecturedPlatform.StyleModule.scale_theme_value(value, theme, appearance::Union{Appearance, Nothing})`: accepted
- `ProjecturedPlatform.StyleModule.scale_theme_value(role::FontRole, theme, appearance::Union{Appearance, Nothing})`: accepted
- `ProjecturedPlatform.StyleModule.scale_theme_value(role::TextRole, theme, appearance::Union{Appearance, Nothing})`: accepted
- `ProjecturedPlatform.StyleModule.get_theme_value(T::Type{<:Theme}, name::Symbol)`: refused, an argument or a field with the type `Type{T}`
- `ProjecturedPlatform.StyleModule._get_color_role_value(::Nothing, name::Symbol)`: refused, a union, a computed type, or a type without the types in its braces, as a value; the type ColorTheme as a value is not in the language yet: step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md gives it
- `ProjecturedPlatform.StyleModule.get_color_mode(colors::AppearanceColors)`: accepted
- `ProjecturedPlatform.StyleModule.get_color_accent(colors::AppearanceColors)`: refused, `f(items...)`; a function of the library of Julia: `something`; a list from a rule
- `ProjecturedPlatform.StyleModule._get_appearance_colors(::Nothing)`: accepted
- `ProjecturedPlatform.StyleModule._get_appearance_palette(colors::AppearanceColors)`: refused, a function of the library of Julia: `something`
- `ProjecturedPlatform.StyleModule.resolve_theme_color(color::PaletteColor, appearance::Union{Appearance, Nothing})`: accepted
- `ProjecturedPlatform.StyleModule.resolve_theme_color(color::ColorRole, appearance::Union{Appearance, Nothing})`: refused, a union, a computed type, or a type without the types in its braces, as a value; the type ColorTheme as a value is not in the language yet: step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md gives it
- `ProjecturedPlatform.StyleModule.scale_theme_value(color::Union{PaletteColor, ColorRole}, appearance::Union{Appearance, Nothing})`: accepted
- `ProjecturedPlatform.StyleModule.scale_theme_value(colors::Document, appearance::Union{Appearance, Nothing})`: refused, a function of the library of Julia: `eltype`
- `ProjecturedPlatform.StyleModule._get_font_theme_value(::Nothing, name::Symbol)`: refused, a union, a computed type, or a type without the types in its braces, as a value; the type FontTheme as a value is not in the language yet: step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md gives it
- `ProjecturedPlatform.StyleModule.resolve_font_role(role::FontRole, appearance::Union{Appearance, Nothing})`: refused, a function of the library of Julia: `something`

### platform/graphics

- `ProjecturedPlatform.GraphicsModule._round_pixel(value)`: can run
- `ProjecturedPlatform.GraphicsModule._make_pixel_cell(value::Real)`: accepted, can perhaps run
- `ProjecturedPlatform.GraphicsModule._make_pixel_cell(value::Function)`: accepted, can perhaps run
- `ProjecturedPlatform.GraphicsModule._make_text_cell(text::AbstractString)`: refused, a function of the library of Julia: `String`
- `ProjecturedPlatform.GraphicsModule.GraphicsText(text::_LiveText, x::_LiveNumber, y::_LiveNumber; font::StyleFont, measure::TextMeasure, color::StyleColor = color_white)`: accepted
- `ProjecturedPlatform.GraphicsModule._norm_border(::Nothing)`: accepted
- `ProjecturedPlatform.GraphicsModule.GraphicsRect(x::_LiveNumber, y::_LiveNumber, w::_LiveNumber, h::_LiveNumber; color::StyleColor = color_white, radius = 0, radius_tl = radius, radius_tr = radius, radius_br = radius, radius_bl = radius, border_width = 0, border_color = nothing)`: accepted
- `ProjecturedPlatform.GraphicsModule._make_shape_cell(shape::Symbol)`: accepted, can perhaps run
- `ProjecturedPlatform.GraphicsModule.GraphicsPointerShape(x::_LiveNumber, y::_LiveNumber, w::_LiveNumber, h::_LiveNumber, shape::Union{Symbol, Cell, Function})`: accepted

### platform/layout

- `ProjecturedPlatform.LayoutModule.PlaceBlocks(read_value::Function, combine::Function)`: refused, a dictionary or a set: `Dict`
- `ProjecturedPlatform.LayoutModule.get_block_total(blocks::PlaceBlocks{T}, first::Int, size::Int)`: refused, a function of the library of Julia: `get!`
- `ProjecturedPlatform.LayoutModule.get_total_before(blocks::PlaceBlocks{T}, place::Int)`: refused, a function of the library of Julia: `get!`; a function of the library of Julia: `prevpow`; a function of the library of Julia: `zero`
- `ProjecturedPlatform.LayoutModule.find_place_at(blocks::PlaceBlocks{T}, offset, count::Int)`: refused, a function of the library of Julia: `prevpow`; a function of the library of Julia: `zero`
- `ProjecturedPlatform.LayoutModule.get_visible_height(ctx)`: accepted

### platform/text

- `ProjecturedPlatform.TextModule.TextRangeReferenceStep(start::Int, stop::Int)`: accepted, can perhaps run
- `ProjecturedKernel.ReferenceModule.get_range_direction(step::TextRangeReferenceStep)`: accepted, can perhaps run
- `ProjecturedPlatform.TextModule.TextString(content::AbstractString, font::StyleFont, font_color::StyleColor)`: accepted
- `ProjecturedPlatform.TextModule.TextString(content::AbstractString)`: accepted
- `ProjecturedPlatform.TextModule.TextString(content::AbstractString, style::StyleText)`: accepted
- `ProjecturedPlatform.TextModule.make_hinted_text(content_thunk; empty_thunk, placeholder::AbstractString, style::StyleText, pointer_shape::Union{Nothing, Symbol} = nothing)`: accepted
- `ProjecturedPlatform.TextModule.TextBlock(lines::Vector{<:TextDocument})`: accepted
- `ProjecturedPlatform.TextModule.TextLine(spans::Vector{<:TextDocument}; indentation::Integer = 0, gutter = nothing, fold = nothing, wraps::Bool = true)`: accepted
- `ProjecturedPlatform.TextModule.TextLine(spans::TextDocument...; indentation::Integer = 0, gutter = nothing, fold = nothing, wraps::Bool = true)`: refused, a function of the library of Giulia with values that it does not take: `collect with 2 values`; a variable number of arguments
- `ProjecturedPlatform.TextModule._is_line_edit(block::TextBlock, start::Int, stop::Int, replacement::AbstractString, line_index = get_flat_offsets(block))`: refused, a function of the library of Julia: `==`; a function of the library of Julia: `view`; a range as a value
- `ProjecturedPlatform.TextModule.make_text_block(content::AbstractString, style::StyleText)`: refused, a function of the library of Julia: `split`
- `ProjecturedPlatform.TextModule._make_text_block_line(text::AbstractString, style::StyleText)`: refused, a function of the library of Julia: `String`
- `ProjecturedPlatform.TextModule._text_flat_selection(text::TextBlock, selection)`: accepted
- `ProjecturedPlatform.TextModule._text_flat_selection(text::TextBlock, selection, line_index)`: accepted
- `ProjecturedPlatform.TextModule.make_flat_caret_reference(pos::Int)`: accepted, can perhaps run
- `ProjecturedPlatform.TextModule.make_flat_range_reference(start::Int, stop::Int; direction::Symbol = :forward)`: accepted, can perhaps run
- `ProjecturedPlatform.TextModule._find_text_selection_ends(text::TextBlock, selection, line_index = nothing)`: accepted
- `ProjecturedPlatform.TextModule._text_insert(text::TextBlock, str::AbstractString, selection = text.selection)`: accepted
- `ProjecturedPlatform.TextModule._text_replace_path(path::SpanPath, char_start::Int, char_stop::Int)`: accepted
- `ProjecturedPlatform.TextModule._elements_prefix(path::SpanPath, tail)`: refused, a function of the library of Julia: `reverse`
- `ProjecturedPlatform.TextModule.get_flat_length(span::TextString)`: accepted
- `ProjecturedPlatform.TextModule._find_flat_text_line(text::TextBlock, flat::Int, line_index)`: accepted
- `ProjecturedPlatform.TextModule.ReplaceTextRangeOperation(reference::Reference, replacement::AbstractString; changes_indentation::Bool = false)`: refused, a function of the library of Julia: `String`
- `ProjecturedPlatform.TextModule._flat_to_span(text::TextBlock, flat::Int, line_index = get_flat_offsets(text))`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.TextModule._find_flat_image_place(text::TextBlock, flat::Int, line_index = get_flat_offsets(text))`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.TextModule._find_flat_place(text::TextBlock, flat::Int, line_index = get_flat_offsets(text))`: refused, a function of the library of Julia: `something`; a type of the library of Julia: `Some`
- `ProjecturedPlatform.TextModule._flat_to_span_nearest(block::TextBlock, flat::Int, line_index = get_flat_offsets(block))`: refused, a function of the library of Julia: `enumerate`; a function of the library of Julia: `typemax`
- `ProjecturedPlatform.TextModule._read_lowered_gesture(block::TextBlock, evt, line_index = nothing)`: accepted
- `ProjecturedPlatform.TextModule._lower_unless_line_edit(block::TextBlock, op::ReplaceTextRangeOperation, line_index = get_flat_offsets(block))`: accepted
- `ProjecturedPlatform.TextModule._lower_text_range(block::TextBlock, op::ReplaceTextRangeOperation, line_index = get_flat_offsets(block))`: refused, a function of the library of Julia: `something`; a type of the library of Julia: `Some`
- `ProjecturedPlatform.TextModule._make_image_edit(text::TextBlock, s::Int, e::Int, replacement::AbstractString, line_index = get_flat_offsets(text))`: refused, an operation that Giulia does not have for a value with an open type; length needs a value of an exact type, replacement gives AbstractString; test it with `isa` first
- `ProjecturedPlatform.TextModule.is_text_element_write(op)`: can run
- `ProjecturedPlatform.TextModule.TextToGraphics(; start_x::Int = 0, start_y::Int = 0, measure::TextMeasure, line_spacing = SingleSpacing(), theme = nothing, blink_period = 1.0)`: accepted
- `ProjecturedPlatform.TextModule._get_plain_text_color(::Nothing)`: refused, a union, a computed type, or a type without the types in its braces, as a value; the type TextTheme as a value is not in the language yet: step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md gives it
- `ProjecturedPlatform.TextModule._get_line_spacing(p::_TextLayoutProjection, ctx)`: accepted
- `ProjecturedPlatform.TextModule._get_caret_x(measure::TextMeasure, text::AbstractString, font::StyleFont, position::Int)`: accepted
- `ProjecturedPlatform.TextModule._find_flat_line(places::_TextPlaces, flat::Int)`: accepted
- `ProjecturedPlatform.TextModule._compute_flat_lengths(group)`: accepted, can perhaps run
- `ProjecturedPlatform.TextModule._gesture_op(iomap::TextToGraphicsIoMap, evt)`: accepted
- `ProjecturedKernel.GestureBindingModule.read_gesture(p::TextToGraphics, iomap::TextToGraphicsIoMap, evt::KeyPress; answer = nothing)`: accepted
- `ProjecturedPlatform.TextModule._get_stored_path(value)`: can run
- `ProjecturedPlatform.TextModule._is_live_selection(value)`: can run
- `ProjecturedKernel.ProjectionModule.print_document(p::TextToGraphics, recursion, styled::TextBlock, ctx::PrinterContext)`: accepted
- `ProjecturedPlatform.TextModule._make_selection_marks(p, overlay::Cell, is_live::Cell, space, clock = nothing)`: refused, a dictionary or a set: `Dict`; a function of the library of Julia: `delete!`; a function of the library of Julia: `haskey`; a function of the library of Julia: `keys`
- `ProjecturedPlatform.TextModule._print_text_lines(p::_TextLayoutProjection, spacing::LineSpacing, styled::TextBlock, space)`: refused, a closure or a local function in a form that Giulia does not have: `more than one method`; a dictionary or a set: `Dict`; a dictionary or a set: `IdDict`; a dictionary or a set: `Set`; a function of the library of Julia: `delete!`; a function of the library of Julia: `enumerate`; a function of the library of Julia: `get!`; a function of the library of Julia: `haskey`; a function of the library of Julia: `keys`
- `ProjecturedPlatform.TextModule._make_span_shape_regions(text::TextBlock, coordinates)`: accepted
- `ProjecturedPlatform.TextModule._has_span_shape(text::TextBlock)`: accepted
- `ProjecturedPlatform.TextModule._line_groups(styled::TextBlock)`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.TextModule._find_group_line(styled::TextBlock, group)`: accepted
- `ProjecturedPlatform.TextModule._layout_group(p::_TextLayoutProjection, spacing::LineSpacing, group, y0::Int, cursor_pos, collect_spans::Bool, block_font::Cell)`: refused, a dictionary or a set: `Dict`; a dictionary or a set: `Set`; a function of the library of Giulia with values that it does not take: `collect with 2 values`; a function of the library of Julia: `String`; a function of the library of Julia: `enumerate`; a function of the library of Julia: `filter!`; a function of the library of Julia: `pushfirst!`; a list from a rule; a range as a value
- `ProjecturedPlatform.TextModule._GroupLayout(spacing::LineSpacing, y0::Int, start_x::Int)`: refused, a dictionary or a set: `Dict`
- `ProjecturedPlatform.TextModule._close_line!(g::_GroupLayout, p::_TextLayoutProjection, font, counts::Bool, collect_spans::Bool)`: refused, `f(items...)`
- `ProjecturedPlatform.TextModule._layout_overlay(p::_TextLayoutProjection, spacing::LineSpacing, styled::TextBlock, sel, block_font::Cell, places::_TextPlaces)`: accepted
- `ProjecturedPlatform.TextModule._compute_overlay_caret(p::_TextLayoutProjection, spacing::LineSpacing, styled::TextBlock, sel, block_font::Cell, places::_TextPlaces)`: accepted
- `ProjecturedPlatform.TextModule._compute_overlay_highlight(p::_TextLayoutProjection, sel, places::_TextPlaces)`: accepted
- `ProjecturedPlatform.TextModule._box_flat_length(span::TextString)`: accepted
- `ProjecturedPlatform.TextModule._indent_width(p::_TextLayoutProjection, group, block_font::Cell)`: refused, a function of the library of Julia: `first`
- `ProjecturedPlatform.TextModule._draws_glyph(sc::SegmentCoordinate)`: accepted
- `ProjecturedPlatform.TextModule._element_font(span::TextString)`: accepted
- `ProjecturedPlatform.TextModule._plget(layout, key)`: accepted, can perhaps run
- `ProjecturedPlatform.TextModule._fill_placement(span, key, x, y, w, h)`: accepted
- `ProjecturedPlatform.TextModule._persistent_graphic!(p::_TextLayoutProjection, cache, layout, pl)`: refused, a function of the library of Julia: `get!`
- `ProjecturedPlatform.TextModule._get_drawn_color(p::_TextLayoutProjection, span::TextString)`: accepted
- `ProjecturedPlatform.TextModule._make_persistent_text(p::_TextLayoutProjection, layout, pl0)`: accepted
- `ProjecturedPlatform.TextModule._make_line_group(line::TextLine)`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.TextModule._highlight_char_range(sel)`: refused, a function of the library of Julia: `>>`; a function of the library of Julia: `typemax`

### platform/syntax

- `ProjecturedPlatform.SyntaxModule.get_syntax_children(s::SyntaxSequence)`: accepted, can perhaps run
- `ProjecturedPlatform.SyntaxModule.get_syntax_children(w::SyntaxWrapper)`: refused, a list `[a, b]` of values with an open type; an array takes the type of its values, the value gives the open type Any; write `Any[]` and `push!`
- `ProjecturedPlatform.SyntaxModule.make_syntax_child_steps(::SyntaxSequence, i::Int)`: accepted
- `ProjecturedPlatform.SyntaxModule.make_syntax_child_steps(::SyntaxWrapper, ::Int)`: accepted
- `ProjecturedPlatform.SyntaxModule.peel_child_step(path)`: accepted
- `ProjecturedPlatform.SyntaxModule.get_separator(::SyntaxCompound)`: can run
- `ProjecturedPlatform.SyntaxModule.get_indentation(::SyntaxCompound)`: can run
- `ProjecturedPlatform.SyntaxModule.is_syntax_collapsed(::SyntaxCompound)`: can run
- `ProjecturedPlatform.SyntaxModule.is_syntax_collapsible(::SyntaxCompound)`: can run
- `ProjecturedPlatform.SyntaxModule.SyntaxDelimitation(content; opening_delimiter = nothing, closing_delimiter = nothing, kwargs...)`: refused, `f(items...)`; a variable number of arguments
- `ProjecturedPlatform.SyntaxModule.get_opening_delimiter(d::SyntaxDelimitation)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule.get_closing_delimiter(d::SyntaxDelimitation)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule._text(t::TextString)`: accepted
- `ProjecturedPlatform.SyntaxModule._text(t::TextBlock)`: accepted
- `ProjecturedPlatform.SyntaxModule._text(::Nothing)`: can run
- `ProjecturedPlatform.SyntaxModule._has_constant_break(t::TextString)`: accepted
- `ProjecturedPlatform.SyntaxModule._make_value_text(t::TextString)`: accepted
- `ProjecturedPlatform.SyntaxModule._make_value_text(value)`: can run
- `ProjecturedPlatform.SyntaxModule._children(c)`: can run
- `ProjecturedPlatform.SyntaxModule.SyntaxLeaf(value; open = nothing, close = nothing, kwargs...)`: refused, `f(items...)`; a variable number of arguments
- `ProjecturedPlatform.SyntaxModule.get_opening_delimiter(n::SyntaxNode)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule.get_closing_delimiter(n::SyntaxNode)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule.get_separator(n::SyntaxNode)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule.get_indentation(n::SyntaxNode)`: accepted
- `ProjecturedPlatform.SyntaxModule.is_syntax_collapsed(n::SyntaxNode)`: accepted
- `ProjecturedPlatform.SyntaxModule.is_syntax_collapsible(::SyntaxNode)`: accepted
- `ProjecturedPlatform.SyntaxModule.SyntaxNode(children; open = nothing, close = nothing, sep = nothing, kwargs...)`: refused, `f(items...)`; a variable number of arguments
- `ProjecturedPlatform.SyntaxModule._leaf_spans(leaf::SyntaxLeaf)`: accepted
- `ProjecturedPlatform.SyntaxModule._leaf_fields(leaf::SyntaxLeaf)`: accepted
- `ProjecturedPlatform.SyntaxModule._leaf_span_index(leaf::SyntaxLeaf, field::Symbol)`: refused, a function of the library of Julia: `==`
- `ProjecturedPlatform.SyntaxModule._leaf_elem_path(leaf::SyntaxLeaf, field::Symbol, char_idx::Int)`: accepted
- `ProjecturedPlatform.SyntaxModule._find_whole_leaf_field(path)`: accepted
- `ProjecturedKernel.ProjectionModule.map_reference_forward(::SyntaxLeafToText, iomap, reference)`: refused, `f(items...)`
- `ProjecturedPlatform.SyntaxModule._make_leaf_lines(leaf::SyntaxLeaf)`: refused, a function of the library of Julia: `append!`; a function of the library of Julia: `enumerate`
- `ProjecturedKernel.ProjectionModule.print_document(p::SyntaxLeafToText, recursion, leaf::SyntaxLeaf, ctx::PrinterContext)`: refused, `f(items...)`
- `ProjecturedPlatform.SyntaxModule._default_marker_eligible(node)`: refused, an operation that Giulia does not have for a value with an open type; length needs a value of an exact type, get_syntax_children(Any) gives Union{Nothing,CellVector}; test it with `isa` first
- `ProjecturedPlatform.SyntaxModule.SyntaxCompoundToText(; indent_size::Int = 2, expanded_marker::TextString = TextString(""), collapsed_marker::TextString = TextString(""), marker_eligible = _default_marker_eligible, theme = nothing, text_folds::Bool = false)`: accepted
- `ProjecturedPlatform.SyntaxModule._is_folded_by_syntax(p::SyntaxCompoundToText, node::SyntaxCompound)`: accepted
- `ProjecturedPlatform.SyntaxModule._shift_child_cursor(inner, child_elements, elements, range::UnitRange{Int})`: refused, a range as a value: `UnitRange`
- `ProjecturedPlatform.SyntaxModule._get_span_bounds(path)`: accepted, can perhaps run
- `ProjecturedPlatform.SyntaxModule._child_elem_range(iomap::SyntaxCompoundToTextIoMap, child_i::Int, tail)`: refused, a range as a value
- `ProjecturedKernel.ProjectionModule.map_reference_forward(p::SyntaxCompoundToText, iomap::SyntaxCompoundToTextIoMap, reference)`: refused, a function of the library of Giulia with values that it does not take: `sum with keywords`; a function of the library of Julia: `String`; a list from a rule
- `ProjecturedKernel.ProjectionModule.print_document(p::SyntaxCompoundToText, recursion, node::SyntaxCompound, ctx::PrinterContext)`: refused, `f(items...)`; a dictionary or a set: `IdDict`; a dictionary or a set: `Set`; a function of the library of Julia: `delete!`; a function of the library of Julia: `enumerate`; a function of the library of Julia: `get!`; a function of the library of Julia: `keys`; a list from a rule
- `ProjecturedPlatform.SyntaxModule._LineRecord(spans::Vector{TextDocument}, indentation::Int, is_chrome::Bool)`: can run
- `ProjecturedPlatform.SyntaxModule._make_first_line_record()`: can run
- `ProjecturedPlatform.SyntaxModule._span_len(::_LineBreak)`: can run
- `ProjecturedPlatform.SyntaxModule._span_len(indentation::_LineIndentation)`: accepted, can perhaps run
- `ProjecturedPlatform.SyntaxModule._is_empty_run(run)`: accepted
- `ProjecturedPlatform.SyntaxModule._compute_output_lines(block::TextBlock, chrome_lines = nothing)`: refused, a function of the library of Giulia with values that it does not take: `collect with 2 values`; a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.SyntaxModule._build_flat_entries(lines::Vector{_LineRecord})`: refused, a function of the library of Julia: `append!`; a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.SyntaxModule._compute_flat_entries(iomap)`: accepted
- `ProjecturedPlatform.SyntaxModule._compute_child_lines(iomap)`: accepted
- `ProjecturedPlatform.SyntaxModule._make_leaf_chrome_lines(output::TextBlock)`: accepted
- `ProjecturedPlatform.SyntaxModule._make_output_line_key(line::_LineRecord)`: accepted, can perhaps run
- `ProjecturedPlatform.SyntaxModule._make_output_line(deco, line::_LineRecord, counts::Dict{Any, Int})`: refused, `f(items...)`; a dictionary or a set: `Dict`
- `ProjecturedPlatform.SyntaxModule._find_span_entry(entries, i::Int, k::Int)`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.SyntaxModule.SpliceBuffer(deco; nid::UInt, deco_font::StyleFont, indent_size::Int)`: refused, a range as a value: `UnitRange`; a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule._push_entry_span!(buf::SpliceBuffer, span)`: accepted
- `ProjecturedPlatform.SyntaxModule._start_line!(buf::SpliceBuffer, indentation::Int, is_chrome::Bool)`: accepted
- `ProjecturedPlatform.SyntaxModule._push_span!(buf::SpliceBuffer, span, break_indentation::Int = 0, part::Symbol = :all)`: refused, a function of the library of Julia: `enumerate`; a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule._is_line_shown(part::Symbol, n::Int, count::Int)`: can run
- `ProjecturedPlatform.SyntaxModule._push_delimiter!(buf::SpliceBuffer, pair::Pair{Symbol, <:Any}, break_indentation::Int, part::Symbol)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule._push_separator!(buf::SpliceBuffer, pair::Pair{Symbol, <:Any}, break_indentation::Int)`: refused, a function of the library of Julia: `append!`; a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule._push_marker!(buf::SpliceBuffer, marker)`: refused, a function of the library of Julia: `first`
- `ProjecturedPlatform.SyntaxModule._splice_child!(buf::SpliceBuffer, cim, widen::Int)`: refused, a function of the library of Julia: `enumerate`; a range as a value
- `ProjecturedPlatform.SyntaxModule._splice_result(buf::SpliceBuffer)`: refused, a dictionary or a set: `Dict`
- `ProjecturedPlatform.SyntaxModule._splice_compound(doc::SyntaxCompound, p::SyntaxCompoundToText, deco, cims, fold)`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.SyntaxModule._deco_font(node::SyntaxCompound, fallback::StyleFont)`: accepted
- `ProjecturedPlatform.SyntaxModule._find_text_font(text::TextString)`: accepted
- `ProjecturedPlatform.SyntaxModule._find_text_font(text::TextBlock)`: accepted
- `ProjecturedPlatform.SyntaxModule._compose_node_selection(node::SyntaxCompound, p::SyntaxCompoundToText, iomap, cims, selection = node.selection)`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedKernel.ProjectionModule.read_intent(p::SyntaxCompoundToText, recursion, change::Intent, iomap::SyntaxCompoundToTextIoMap)`: accepted
- `ProjecturedKernel.ProjectionModule.map_operation_backward(p::SyntaxCompoundToText, iomap::SyntaxCompoundToTextIoMap, op::ReplaceStringRangeOperation)`: refused, a function of the library of Julia: `String`; a function of the library of Julia: `enumerate`; a function of the library of Julia: `first`; a function of the library of Julia: `last`
- `ProjecturedPlatform.SyntaxModule._ends_in_field_range(path)`: accepted
- `ProjecturedPlatform.SyntaxModule.SyntaxToText(; indent_size::Int = 2, expanded_marker::TextString = TextString(""), collapsed_marker::TextString = TextString(""), marker_eligible = _default_marker_eligible, theme = nothing, text_folds::Bool = false)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedPlatform.SyntaxModule._DecoCache()`: refused, a dictionary or a set: `Dict`; a dictionary or a set: `Set`
- `ProjecturedPlatform.SyntaxModule._deco_span(deco, key, make)`: refused, a function of the library of Julia: `get!`
- `ProjecturedPlatform.SyntaxModule._active_marker(p::SyntaxCompoundToText, node::SyntaxCompound)`: accepted
- `ProjecturedPlatform.SyntaxModule._span_len(s::TextString)`: accepted
- `ProjecturedPlatform.SyntaxModule._get_text_lines(text::TextBlock)`: refused, a function of the library of Giulia with values that it does not take: `collect with 2 values`
- `ProjecturedPlatform.SyntaxModule._get_text_lines(text)`: can run
- `ProjecturedPlatform.SyntaxModule._split_span_path(path)`: accepted
- `ProjecturedPlatform.SyntaxModule._parse_content_range(path)`: accepted
- `ProjecturedPlatform.SyntaxModule._parse_span_range(path)`: accepted
- `ProjecturedPlatform.SyntaxModule._flat_text_path(flat::Int)`: accepted, can perhaps run
- `ProjecturedPlatform.SyntaxModule._find_leaf_field_range(path)`: accepted
- `ProjecturedPlatform.SyntaxModule._shift_child_selection(inner, child_elements, elements, range::UnitRange{Int})`: refused, a range as a value: `UnitRange`
- `ProjecturedPlatform.SyntaxModule._text_side_flat(path)`: accepted
- `ProjecturedPlatform.SyntaxModule._flat_to_span_char(spans, flat_pos::Int)`: refused, a function of the library of Julia: `enumerate`
- `ProjecturedPlatform.SyntaxModule._text_elem_path_to_flat(spans, span_idx::Int, char_idx::Int)`: accepted, can perhaps run
- `ProjecturedPlatform.SyntaxModule.InsertionToSyntaxLeaf(commit; prefix::AbstractString = , suffix::AbstractString = , candidates = InsertionCandidates(), completion = make_name_completion(candidates), commit_at_key = nothing, cancel = nothing, popup::Bool = false, theme = nothing, label = nothing, value = nothing, hint = nothing, placeholder::Union{Nothing, AbstractString, Function} = nothing)`: refused, a function of the library of Julia: `String`; a function of the library of Julia: `something`
- `ProjecturedPlatform.SyntaxModule._with_insertion_place(p::InsertionToSyntaxLeaf, place)`: accepted
- `ProjecturedKernel.ProjectionModule.print_document(p::InsertionToSyntaxLeaf, recursion, ins, ctx::PrinterContext)`: refused, `f(items...)`; a function of the library of Julia: `something`
- `ProjecturedPlatform.SyntaxModule.DocumentInsertionToSyntaxLeaf(; theme = nothing)`: refused, a closure or a local function in a form that Giulia does not have: `a default value`
- `ProjecturedPlatform.SyntaxModule.InsertionNothingToSyntaxLeaf(; theme = nothing)`: accepted

### platform/task

- `ProjecturedPlatform.TaskModule._compute_session_output_folder()`: refused, a file, a process or the network: `getpid`; a file, a process or the network: `homedir`; a value of the library of Julia: `ENV`
- `ProjecturedPlatform.TaskModule._remove_session_output_folder!()`: accepted

### domain/json

- `ProjecturedJSON.JsonModule.JsonObject(pairs::Pair{<:AbstractString}...)`: refused, a function of the library of Julia: `String`; a type of the library of Julia: `Pair`; a type parameter in a form that Giulia does not have; a variable number of arguments
- `ProjecturedJSON.JsonModule.JsonInsertionToSyntaxLeaf(; theme = nothing)`: refused, a closure or a local function in a form that Giulia does not have: `a default value`
- `ProjecturedJSON.JsonModule.JsonToSyntax(; theme = nothing, syntax_theme = nothing)`: refused, a type of the library of Julia: `Pair`
- `ProjecturedJSON.JsonModule.json_escape(s::AbstractString)`: refused, a function of the library of Julia: `String`; a function of the library of Julia: `codepoint`; a function of the library of Julia: `string with keywords`

