# Tests the converter with the small program in `sample/`.
#
#     julia --startup-file=no tool/converter/test/run-tests.jl [<leia>]
#
# <leia> is the file `leia` in the root folder of a checkout of Leia. Without it,
# the tests start no server, and they do not compare the table with Leia. The sample then
# gets the small library in `library/`, and with it the whole library of the checkout.

import Base64
import InteractiveUtils
import SHA
using Base.ScopedValues: with
using Random: Xoshiro
using Test
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: get_head, get_signature_call, can_be_in_program, find_constructor_values, run_part, LeiaAnswer, LeiaVerdict, Reason, get_reason_text, is_accepted, find_runnable, find_differences, read_json, compute_slot, normalize_slot,
    find_message_kind, REASON_ROWS, MESSAGE_ROWS, split_types,
    compute_definition_hash, fill_type_names, collect_generator_methods!, read_replacements, run_leia_server, ask_command, compute_time_limit, write_replacements, NEED_MESSAGES, compute_method_slot, find_method_head, write_stand_in, add_ending,
    TestOrigin, TestRow, DayRecord, ReplacementUse, run_julia_test, find_julia_outcome, compare_test_outcomes, run_leia_tests, run_tests_with_new_code, run_executable_test, runs_new_code, is_same_outcome, count_day, make_definition_rows,
    write_day_record, read_day_record, write_day_report, find_test_faults, find_gone_tests, find_replacement_faults, make_added_definitions, fill_name_tables, restore_own_texts!,
    Definition, get_definition_name, read_library_files, find_library_gap, find_julia_type, find_type_inside, names_own_type, can_have_value, join_reasons, split_signature, LeiaLibrary,
    ADDED, find_leia_types, make_method_answers, compute_signature_type, ask_julia, find_method_question, find_program_types, keep_widest_types, add_shared_types!,
    convert_definition, make_keyword_form, write_other_form!, write_other_forms!, lose_table_values!, find_blocked, judge_definitions!, is_lasting_message, stop_unconverted_methods!, stop_users_of_lost_names!, stop_method!, restore_stopped_methods!, restore_accepted_methods!, find_waiting_callers, join_refused_names, write_stopping_method, write_partial_method, tests_missing_type, find_running_constants, misses_definition, find_lost_names, find_library_type, STOPPING_BODY, stop_idle_methods!, is_inside_module, Need, Conversion, write_type_value!, write_supertype!, make_program_names, TrialProgram, remove_hidden_methods, expand_macros, make_text_form, make_present_form, make_test_returns, has_name_inside, takes_types, describe_leia_version, read_leia_version, make_default_form, ProgramNames, has_waiting_method,
    send_text, start_trial, give_program, ask_for_program, list_branches, read_branch_text, TRIAL_BRANCH, LIBRARY_BRANCH, get_leia_outcome, find_used_gap, find_functions_with_gaps, get_name, Replacement, use_replacement, add_support_files!, SUPPORT_FOLDER, get_support_text, make_part_form, make_early_form, make_item_form, calls_own_function, find_circle_methods, read_operation_slots,
    find_element_type, find_rule_type, RuleType, list_generators, visit_generators!, find_run_methods, find_code_lines, find_last_line, read_method_list, write_method_list, write_list_report, collect_definition_names, write_stored_program, TYPE_ONLY, LISTED_TYPE, MADE_TYPE, find_test_part, ConvertedDefinition, ConvertedProgram, read_program_definitions, SECOND_RUN_LIMITS

isempty(ARGS) || println(describe_leia_version(read_leia_version(abspath(ARGS[1]))))
const SMALL_LIBRARY_WITHOUT_SUPPORT = read_library_files(joinpath(@__DIR__, "library"))
const SMALL_LIBRARY = add_support_files!(read_library_files(joinpath(@__DIR__, "library")), SUPPORT_FOLDER)

"Whether a library of Leia has each function that the sample program with connections calls."
has_connections(library) = all(name -> haskey(library.functions, name), ("getpeername", "acquire", "bytesavailable"))
const LIBRARY = isempty(ARGS) ? SMALL_LIBRARY : read_leia_library(ARGS[1])
const SAMPLE_RULES = include(joinpath(@__DIR__, "sample", "SampleRules.jl"))
const SAMPLE = convert_program(SAMPLE_RULES, LIBRARY)
const BOXES = convert_program(SAMPLE_RULES, LIBRARY, "boxes")
const FORMS = convert_program(SAMPLE_RULES, LIBRARY, "forms")
# The texts of the reports have counts, and a few tests list what stays refused. With the small library, a new function of Leia changes none of them.
const COUNTED_SAMPLE = LIBRARY === SMALL_LIBRARY ? SAMPLE : convert_program(SAMPLE_RULES, SMALL_LIBRARY)
const COUNTED_BOXES = LIBRARY === SMALL_LIBRARY ? BOXES : convert_program(SAMPLE_RULES, SMALL_LIBRARY, "boxes")
const COUNTED_FORMS = LIBRARY === SMALL_LIBRARY ? FORMS : convert_program(SAMPLE_RULES, SMALL_LIBRARY, "forms")

"The call in the text of the sample that gives the name of the type `type`. The library has some names of the sample too, so these names of the sample are longer."
write_name_call(type) = "get_name_in_julia(get_name_of($type))"

find_indices(name::Symbol, program = SAMPLE) = findall(converted -> converted.thing !== nothing && converted.thing[2] === name, program.definitions)
get_sample(name::Symbol, program = SAMPLE) = program.definitions[only(find_indices(name, program))]
"The definition of the sample with the older forms, which it gets when Leia refuses a block or an `if` as a value."
get_older_sample(name::Symbol, program = SAMPLE) =
    (converted = get_sample(name, program); convert_definition(program.names, converted.definition, union(converted.forms, [:older_forms])))
get_kinds(converted) = sort!([reason.kind for reason in keys(converted.reasons)])

const MISSING_METHODS = joinpath(@__DIR__, "sample", "MissingMethods.leia")
"The names of the tests in `MissingMethods.leia`."
list_missing_methods() = [Symbol(found[1]) for found in eachmatch(r"^function (test_\w+)\(\)"m, read(MISSING_METHODS, String))]

"The sample program from a copy of its files, after `change` got the text of one of them."
function convert_changed_sample(change, file::String)
    return mktempdir() do folder
        root = joinpath(folder, "sample")
        cp(SAMPLE_RULES.root, root)
        path = joinpath(root, file)
        old = read(path, String)
        text = change(old)
        text == old && error("the change has no effect on ", file)
        write(path, text)
        return convert_program(make_sample_rules(root), LIBRARY, "boxes")
    end
end

"A type with a value of a struct in its braces, whose `==` takes no type variable, as in a package for units."
module RatedParts
    struct Measure
        size::Int
    end
    Base.:(==)(a::Measure, b) = error("no other value is a measure")
    struct Rated{S, T} end
end

"A test function of Julia with a check that fails, for the outcomes of its test sets."
module FailingTest
    using Test
    function test_outcomes()
        @testset "outer" begin
            @test true
            @testset "good" begin
                @test 1 == 1
                @test 2 == 2
            end
            @testset "bad" begin
                @test 1 == 2
            end
            @testset "round $number" for number in 1:3
                @test number > 0
            end
        end
    end
    test_stopped() = (@testset "first" begin @test true end; error("a stop"))
end

"Lists from a rule in the bodies of two methods with a keyword, without and with a default value."
module KeywordBodies
    scale_all(sizes::Vector{Int}; factor::Int) = [factor * size for size in sizes]
    shift_all(sizes::Vector{Int}; offset::Int = 1) = [offset + size for size in sizes]
end

include("rule-forms.jl")

"Lists from a rule in closures that capture a value which can be `nothing`, so that each closure has two types."
module TwoTypeClosures
    find_first(sizes) = isempty(sizes) ? nothing : first(sizes)
    function pair_all(sizes::Vector{Int})
        found = find_first(sizes)
        list_marks() = [(found, string(size)) for size in sizes]
        return list_marks(), [[(place, found) for place in 1:size] for size in sizes]
    end
end

"The verdicts of a Leia that accepts each definition that the table accepts."
make_verdicts(program) = Dict(index => LeiaVerdict(:accepted, "") for (index, converted) in enumerate(program.definitions) if is_accepted(converted))

"The line of the sample of the jumps that starts with `start`."
find_jump_line(start) = findfirst(startswith(start), readlines(joinpath(@__DIR__, "sample", "JumpProgram.jl")))

"Whether `text` is the message about one `@eval` of the sample of the jumps. The program changes a list after this line reads it, so a second run makes another method."
is_expected_failure(text) = endswith(text, string("JumpProgram.jl:", find_jump_line("@eval is_first_letter"), ": @eval: the program does not have the method that a second run makes at line ", find_jump_line("@eval is_first_letter")))

@testset "the converter" begin
    @testset "the reasons of a definition" begin
        total = get_sample(:get_total)
        @test get_kinds(total) == [:library_function]
        @test Reason(:library_function, "mapfoldl") in keys(total.reasons)
        @test get_sample(:Holder).text == "mutable struct Holder{T}\n    value::T\nend" && isempty(get_kinds(get_sample(:Holder)))
        @test startswith(get_sample(:open_holder).text, "function open_holder(holder::Holder{T}) where {T}\n") && isempty(get_kinds(get_sample(:open_holder)))
        @test is_accepted(get_sample(:LateValue)) && all(index -> isempty(get_kinds(SAMPLE.definitions[index])), find_indices(:Drawer))
        # A method on a second name of a type is a method of this type, because each use of the name has the type.
        @test compute_slot(SAMPLE.definitions[last(find_indices(:Drawer))]) == "Drawer{Int,Any}(Int,Any,Any)" && occursin("const OpenDrawer = ", get_sample(:OpenDrawer).text)
        # A type has no text for the types in braces that have only the limits of its declaration.
        @test [first(split(SAMPLE.definitions[index].text, '\n')) for index in find_indices(:ShapePair)][2] == "function ShapePair{K}(shape::K) where {K<:Shape}"
        @test startswith(get_sample(:get_first_width).text, "function get_first_width(pair::ShapePair{Box})\n")
        @test get_kinds(get_sample(:TABLE, COUNTED_SAMPLE)) == [:computed_constant, :dictionary]
        # The word `global` says nothing more at the top level of a module, so the constant has no such word in Leia.
        @test get_sample(:LETTER).text == "const LETTER = 'q'"
        # A constant whose computation always gives the same value stays a constant, and the program computes it.
        @test get_sample(:SMALL_BOX).text == "const SMALL_BOX = Box(3)" && startswith(get_sample(:BELL).text, "const BELL::Char = ")
        @test get_sample(:WIDE_LABEL).text == "const WIDE_LABEL = Label((SMALL_BOX.width + 1), \"wide\")" && occursin("(box === SMALL_BOX)", get_sample(:is_small_box).text)
        @test Need((SAMPLE_RULES.packages[1], :SMALL_BOX), -1) in get_sample(:WIDE_LABEL).needs && compute_slot(get_sample(:SMALL_BOX)) == "SMALL_BOX"
        # `gensym` gives another name each time, and `Dict()` another dictionary.
        @test get_sample(:RUN_NAME).text == "const RUN_NAME::Symbol = Symbol(\"##RUN_NAME##SampleProgram\")"
        # An abstract type can have a method, as in Julia.
        @test SAMPLE.definitions[last(find_indices(:Shape))].text == "function Shape(width::Int)\n    return Box(width)\nend"
        @test startswith(get_sample(:count_parts).text, "function count_parts(numbers::Tuple{Vararg{Int}}, parts::Tuple)\n")
        # Leia has an index and its functions in a call, and none of them as a value. A closure calls them, when it can know the count of the values.
        @test get_kinds(get_sample(:take_writer)) == [:function_as_value]
        @test occursin("return ((object, index) -> object[index])\n", get_sample(:take_reader).text) && occursin("apply_to_all(((value) -> string(value)), items)", get_sample(:list_texts).text)
        @test occursin("now::Function = (() -> time())", get_sample(:read_clock).text) && isempty(get_kinds(get_sample(:read_clock)))
        @test get_older_sample(:pack_parts).text == "function pack_parts(numbers::Vector{Int})\n    return (numbers...,)\nend"
        # A call names the type of a tuple in its older form, when all methods have the same type at this place.
        @test occursin("any(((other) -> is_inside(box, (other::Tuple{Int,Int,Int,Int}))), area.boxes)", get_older_sample(:take_box!).text) && occursin("NamedBox((corners::Tuple{Int,Int,Int,Int}), name)", get_older_sample(:name_box).text)
        @test all(name -> ConverterModule.write_source_form(SAMPLE.names, get_sample(name)).state === :source, (:take_box!, :name_box)) && occursin("move_box(box, offset)", get_sample(:find_moved_box).text)
        @test occursin("return (count_sides(box) + count_sides(size))\n", get_sample(:count_both_sides).text)
        # Leia has `enumerate` and `zip` as the lists of a loop, so another function gets a list with their values. A call with a point is a support function, and a comparison with one value is a closure.
        @test occursin("for (item, other) in zip(items, others)\n", get_sample(:add_products).text) && occursin("for (index, place) in enumerate(eachindex(items))\n", get_sample(:add_products).text)
        @test occursin("for (part, part_2) in zip(items, others)\n", get_older_sample(:has_same_items).text) && occursin(" = Any[]\n    for name in names\n", get_older_sample(:run_steps).text)
        @test get_sample(:measure_texts, COUNTED_SAMPLE).text == "function measure_texts(texts::Vector{String})\n    return broadcast_to_type(Int, length, texts)\nend"
        @test get_sample(:list_name_texts, COUNTED_SAMPLE).text == "function list_name_texts(names)\n    return broadcast_to_type(String, ((part) -> String(part)), names)\nend"
        @test occursin("((item) -> (item != fixed))\n", get_sample(:drop_value, COUNTED_SAMPLE).text)
        @test count("Ref{Int}(1)", get_sample(:make_two_slots).text) == 2
        # Julia makes the list of a constant again to find the type of its values. A computation with more than one line stands in a closure.
        @test startswith(get_older_sample(:SQUARE_MOVE).text, "const SQUARE_MOVE::BoxMove = compute_value(BoxMove) do\n    temporary_1 = Int[]\n") && endswith(get_older_sample(:SQUARE_MOVE).text, "\nend")
        # `missing` is a mark that only `===` and the program take.
        @test occursin("get_part_or(parts, place, missing) !== missing", get_sample(:has_part).text) && get_kinds(get_sample(:is_equal_to_missing)) == [:other_form]
        # Leia decides about each `...` but the one on the left side.
        @test [get_kinds(get_sample(name)) for name in (:get_largest_part, :add_last, :get_rest)] == [Symbol[], Symbol[], [:splat_in_target]]
        @test occursin("return [items..., last]\n", get_sample(:add_last).text) && occursin("first, rest... = items\n", get_sample(:get_rest).text)
        @test get_sample(:repeat_text).text == "function repeat_text(text::String; options...)\n    return repeat_letter(text; options...)\nend"
        # The argument `::Type{D}` gives the value of `D`, and it gets a name only when the method uses this value.
        @test occursin("function check_shelf(shelf::Shelf{T}, type::Type{D}) where {T, D}\n    return ((T <: D) ? ", get_sample(:check_shelf).text) && occursin("holds_type(shelf.last_item, type)", get_sample(:check_shelf).text)
        @test startswith(get_sample(:describe_type).text, "function describe_type(type::Type{T}) where {T}\n    return (type, fieldcount(type), $(write_name_call("type")))\n")
        @test startswith(get_sample(:make_type_list).text, "function make_type_list(::Type{T}, item) where {T}\n") && occursin("(type, type2)", get_sample(:name_type).text)
        # A limit in Leia names no other variable of its type, so a list gets a wider type first, and then the type of its values.
        @test occursin("temporary_1 = Page{<:Tag}[]\n", get_older_sample(:list_pages).text) && occursin("return narrow_list(temporary_1)", get_older_sample(:list_pages).text)
        @test occursin(LIBRARY === SMALL_LIBRARY ? "for item in reverse(items)\n" : "for item in reverse_iterator(items)\n", get_sample(:join_backwards_in_loop).text)
        # The form that a macro writes, with the names in the type and the values behind it.
        # A macro has the answers of the place where the program loads it, and each method is there again after the reader.
        @test occursin("return \"none\"", get_sample(:get_early_sign).text) && occursin("return \"star\"", get_sample(:get_late_sign).text) && SampleProgram.get_sign_text(Val(:star)) == "star"
        # The pairs decide the types of a dictionary, and a rule over written names gives a keyword for each name.
        @test find_element_type(SAMPLE.names, last(only(list_generators(get_sample(:list_line_sizes).definition)))) == Pair{String, Int}
        # Leia does not know the argument of the closure, so an empty dictionary gets its types from the text.
        @test LIBRARY === SMALL_LIBRARY || occursin("return map(((leaflet) -> Dict{String,Int}(((line => length(line)) for line in leaflet.lines))), leaflets)\n", get_sample(:list_line_sizes).text)
        @test occursin("make_filled_dictionary(", get_older_sample(:list_filled_sizes).text) && occursin("make_open_dictionary(", get_older_sample(:list_row_sizes).text)
        @test occursin("left = ", get_sample(:write_wide_sides).text) && occursin("right = ", get_sample(:write_wide_sides).text) && occursin("remove_named_values(sides, (middle = 0,))", get_sample(:drop_middle).text)
        # A list of the methods of a function has the value of Julia, when the code names the function.
        @test occursin("for name in Any[:square, :star]\n", get_older_sample(:list_sign_names).text) && occursin("list_method_names(asked)", get_older_sample(:count_method_names).text)
        @test can_be_in_program(SAMPLE.names, SampleProgram.Box) && can_be_in_program(SAMPLE.names, :star) && can_be_in_program(SAMPLE.names, Int) && !can_be_in_program(SAMPLE.names, Test.TestLogger)
        # The method of the tests is no part of the program, and it stays too.
        @test SampleProgram.get_sign_text(Val(:square)) == "square"
        @test occursin("return (x = x, y = 1)\n", get_sample(:make_corner).text) && count("(;)", get_older_sample(:make_no_corner).text) == 2 && occursin("(;) : NamedTuple()", get_sample(:make_no_corner).text) && occursin("return (left = x,)\n", get_sample(:make_left_corner).text) && occursin("apply_to_all(Returns(false), items)", get_sample(:list_answers).text)
        # A keyword list in a closure or in a question stands in a tuple with names. A loop over it takes a value of the support type, and the small library has none.
        @test occursin("options...)\n    temporary_1 = (; options...)\n", get_sample(:draw_known).text) && occursin("haskey(temporary_1, :size)", get_sample(:draw_known).text)
        @test occursin("    temporary_1 = (; options...)\n    return (() -> draw_text(text; temporary_1...))\n", get_older_sample(:draw_later).text)
        @test occursin("return (; kind = \"title\", options...)\n", get_sample(:name_options).text)
        @test occursin("    temporary_1 = list_keywords((; options...))\n", get_sample(:list_options).text)
        @test compute_method_slot("function count_others(first, others::Int...)") == "count_others(Any,Vararg{Int})" && compute_method_slot("function list(items...)") == "list(Vararg{Any})"
        @test is_accepted(get_sample(:measure_scaled))
        @test get_sample(:measure_scaled).definition.line == 27         # the line of the method, and not of its docstring
        # A type as a value has another form in Julia 1.14, and it has the same reason there.
        @test [get_kinds(get_sample(name)) for name in (:make_shape, :make_any)] == [[], []] && is_accepted(get_sample(:is_type))
        @test get_sample(:make_any).text == "function make_any(type::Type{<:Shape}, width::Int)\n    return make_shape(type, width)\nend"
        @test [find_type_inside(type) for type in (Type{Int}, Type{Union{}}, Int, Vector{Type{Int}}, Union{Type{Int}, Nothing}, Union{})] == [Int, Union{}, nothing, nothing, nothing, nothing]
        @test find_type_inside(Type{<:SampleProgram.Shape}).ub === SampleProgram.Shape
        @test isempty(SAMPLE.failures) && isempty(BOXES.failures) && isempty(FORMS.failures)
    end

    @testset "the text of a definition" begin
        @test get_sample(:Box).text == "struct Box <: Shape\n    width::Int\nend"
        @test get_sample(:get_area).text == "function get_area(box::Box)\n    return (box.width * box.width)\nend"
        @test get_sample(:get_label_type).text == "function get_label_type()\n    return Label\nend"
        # A second name of a type becomes the first one, and `isnothing` and `a ? b : c` get the forms of Leia.
        @test get_older_sample(:describe, COUNTED_SAMPLE).text == """
            function describe(label::Union{Nothing,Label})
                if (label === nothing)
                    return "none"
                end
                if (label.size > LIMIT)
                    return "large"
                else
                    return "small"
                end
            end"""
        # An `if` gives no value in Leia, so each branch sets the variable.
        @test get_sample(:choose).text == """
            function choose(count::Int)
                result = (if (count > 1)
                    "many"
                else
                    "one"
                end)
                count = (count + 1)
                return result
            end"""
        @test get_sample(:SecondName).text == "const SecondName = Label"
        # The newest method is the only one in Leia, and `invoke` gets the types of all arguments.
        # A Leia without `invokelatest` gets the call itself, and so does the older form.
        @test get_sample(:call_newest, COUNTED_SAMPLE).text == "function call_newest(box::Box)\n    return (invokelatest(get_area, box) + get_area(box))\nend"
        @test get_older_sample(:call_newest, COUNTED_SAMPLE).text == "function call_newest(box::Box)\n    return (get_area(box) + get_area(box))\nend"
        @test occursin("invoke(measure, Tuple{Box}, box)", get_sample(:call_default).text)
    end

    @testset "the forms with values of open types" begin
        names = (:get_first, :get_size, :call_action, :call_get_area, :make_boxes, :add_box!)
        @test all(name -> is_accepted(get_sample(name)), names)
        @test get_sample(:call_action).text == "function call_action(action::Function, box::Box)\n    return (action(box)::Int)\nend"
        @test get_sample(:call_get_area).text == "function call_get_area(box::Box)\n    return call_action(get_area, box)\nend"
        @test get_sample(:make_boxes).text == "function make_boxes(width::Integer)\n    return Shape[Box(width)]\nend"
        # `push!` gives no value in Leia, so its list gets a name.
        @test get_sample(:add_box!).text == "function add_box!(box::Box)\n    temporary_1 = make_boxes(1)\n    push!(temporary_1, box)\n    return temporary_1\nend"
        # A type parameter that is always the type of an argument is `typeof` of it, but not one that also stands inside another type.
        @test occursin("fieldcount(typeof(a))", get_sample(:have_equal_fields).text) && occursin("where {T}\n    return T\nend", get_sample(:get_item_type).text)
        # A method of a function of the language has the name of the function in its slot, without the `Base.` of its text. The library of Leia has more such functions.
        methods = [converted for converted in COUNTED_SAMPLE.definitions if converted.thing !== nothing && converted.thing[1] === Base && !(converted.thing in COUNTED_SAMPLE.names.own_things) && !(converted.thing[2] in (:isempty, :getproperty, :convert, :eltype, :invperm))]
        @test all(is_accepted, methods)
        @test [compute_slot(converted) for converted in methods] == ["length(Texts)", "getindex(Texts,Int)", "==(Box,Box)",
            "setproperty!(Tally,Symbol,Any)", "propertynames(Tally)", "==(Wrapped,Wrapped)", "show(IO,Slot)", "print(IO,LampState)", "show(IO,LampState)", "getindex(Slot)",
            "length(Crowd)", "getindex(Crowd,Any)", "setindex!(Crowd,Any,Any)", "push!(Crowd,Any)", "pop!(Crowd)", "iterate(Crowd,Vararg{Any})", "length(Team)", "iterate(Team,Any)", "getindex(Team,Int)", "hash(PartBag,UInt64)", "getindex(NoteList,Int)", "getindex(CountedList,Int)", "setindex!(CountedList,Any,Int)", "isless(ReleaseMonth,ReleaseMonth)", "setindex!(Tray,Any,Any)", "wait(CountedWork)", "fetch(CountedWork)", "copy(CutBox)", "getindex(NumberTable,Int,Int)", "getindex(NumberTable,Int,Colon)",
            "getindex(NumberTable,Colon,Int)", "setindex!(NumberTable,Vector{Int},Colon,Int)", "show(IO,PrintedNote)", "show_in_format(IO,Val{Symbol(\"text/plain\")},PrintedNote)",
            "show_in_format(IO,Val{Symbol(\"text/html\")},PrintedNote)", "setindex!(NoteList,Any,Int)"]
        @test startswith(methods[3].text, "function Base.:(==)(a::Box, b::Box)\n")
    end

    @testset "no method of the converter replaces another one" begin
        # Julia says nothing about a second method with the same arguments in a module without a package, and then the last file wins.
        module_file = joinpath(@__DIR__, "..", "source", "ConverterModule.jl"); errors = IOBuffer()
        run(pipeline(`$(Base.julia_cmd()) --startup-file=no --warn-overwrite=yes $module_file`; stderr = errors))
        @test !occursin("overwritten", String(take!(errors)))
    end

    @testset "the questions whether a function of Julia has a method" begin
        # For each type of the program and of Leia, the written methods give the answer of Julia.
        names = COUNTED_FORMS.names
        definitions = [converted.definition for converted in SAMPLE.definitions]
        types = Any[find_program_types(names, definitions); find_leia_types(names)]
        for question in SAMPLE_RULES.method_questions
            answers = [definition for definition in make_method_answers(names, definitions) if definition.form.args[1].args[1].args[1].name === question.name]
            signatures = [compute_signature_type(answer) for answer in answers if answer.form.args[2].args[1].args[1]]
            @test length(signatures) == length(answers) - 1 && allunique(signatures)
            asked = Iterators.product(types, ntuple(_ -> [Int, String, Symbol, Any, Vector{Int}], count(isnothing, question.types) - 1)...)
            @test [parts for parts in asked if ask_julia(question, parts) != any(signature -> Tuple{parts...} <: signature, signatures)] == []
        end
        @test find_method_question(names, length, 1).name === :has_length && find_method_question(names, length, 2) === nothing && find_method_question(names, show, 2) === nothing
        # A type below another one needs no method, and the common values of two types get one.
        @test keep_widest_types([Tuple{Int}, Tuple{Integer}, Tuple{Int8}, Tuple{String}]) == [Tuple{Integer}, Tuple{String}]
        @test add_shared_types!(Any[Tuple{Int, Any}, Tuple{Any, Int}, Tuple{String, String}]) == [Tuple{Int, Any}, Tuple{Any, Int}, Tuple{String, String}, Tuple{Int, Int}]
    end

    @testset "the forms that Leia has in another way" begin
        # The tests of the part run in both languages, so they compare the results. Here are the texts of a few forms.
        refused = [converted.thing[2] for converted in COUNTED_FORMS.definitions if !is_accepted(converted)]
        # The small library has no dictionary, no set, no pair, no range, no `haskey`, no `reverse`, no `findfirst`, no `lastindex`, no `eachindex`, no `something`, no `occursin`, no regular expression, no `drop`, no `Fix2` and no task.
        @test refused == [:join_kinds, :choose_name, :gather_numbers, :run_work_line, :name_size, :describe_calls, :add_in_order, :list_sizes, :count_letters, :write_marks, :list_line_sizes, :index_open_pairs, :split_named_sizes, :join_named_values, :sum_item_places, :make_paper, :make_with_field, :write_one_side, :write_kinds, :write_short, :is_blank_part, :make_free_path, :join_part, :drop_up_to, :list_limits, :describe_limits, :list_axis_values, :has_plain_fields, :make_table, :join_backwards_in_loop, :find_in_part, :list_numbers, :has_only_numbers, :measure_team, :list_swaps, :list_message_parts, :get_sides, :take_box!, :find_moved_box, :sum_middle, :get_checked_item, :get_sample_folder, :take_three_bytes, :count_marked_texts, :add_moved_boxes!, :PlaceNotes, :make_typed_table, :set_part!, :add_to_each!, :copy_each!, :drop_value, :put_first!, :make_number_row, :list_type_rows, :make_named_steps, :list_name_sizes, :make_name_size, :join_rows, :add_type_rows!, :copy_type_rows, :change_name_sizes!, :read_failure, :list_rest_of, :split_key_words, :take_first_text!, :make_small_symbol, :explain_write, :drop_letters, :order_items, :pair_sizes, :count_lines_with, :draw_given, :measure_kinds, :collect_even_sides, :collect_numbers, :collect_kinds, :join_sides, :sum_counts, :count_by_name, :read_joined_number, :list_shape_pairs, :has_mark, :keep_known!, :sort_by_width!, :read_point_text, :find_last_word, :find_first_word, :list_pair_rows, :list_mixed_rows, :count_matches, :describe_query, :TitleRow, :SIZE_PATTERN, :read_page_size, :list_word_pair,
            :count_marks_in, :join_other_words, :find_free_number, :count_groups, :write_raw_word, :multiply_safely, :encode_bytes, :make_digest, :sign_text, :has_program, :keep_first_line!, :COUNT_PATTERN, :WIDE_COUNT_PATTERN, :is_wide_count, :print_shape_session, :has_same_objects, :has_types, :compare_numbers, :list_command_words, :count_file_lines, :list_first_numbers, :has_line_break, :list_tag_options, :list_other_items, :read_both_ends, :list_named_results, :find_passed_tests, :press_keys, :make_named_side, :count_after_change, :get_compared_value, :are_near, :have_small_sums, :find_own_size, :make_size_tables, :count_own_sizes, :pick_names, :list_log_lines, :list_code_names, :NamedTuple, :print_for_model, :print_for_small_place, :count_place_kinds, :list_steps, :find_lonely_mark, :MARK_PATTERN, :is_mark_text, :count_known_mark, :make_mark_words, :print_short, :list_all_parts, :count_place_rows, :test_forms_names, :test_forms_folds, :test_forms_the_start_of_an_application, :test_forms_pairs_types_and_functions_from_outside, :test_forms_a_method_that_gives_its_arguments_to_a_function_of_the_language, :test_forms_calls_that_no_method_takes, :test_forms_functions_for_lists_and_pairs, :test_forms_local_functions_and_closures, :test_forms_sets_joined_lists_pairs_and_digits, :test_forms_a_type_keywords_a_place_and_a_rule_as_one_value, :test_forms_two_open_texts_and_an_early_function, :test_forms_a_function_that_only_throws_open_names_a_missing_task_and_mixed_literals, :test_forms_the_key_of_a_value, :test_forms_words_in_the_text_of_an_exception, :test_forms_a_type_that_only_the_run_knows_with_names_for_its_values, :test_forms_a_check_of_an_exception, :test_forms_a_local_name_of_a_type_a_hidden_function_bytes_and_pairs, :test_forms_the_lines_of_the_log, :test_forms_copies_common_values_and_the_better_method, :test_forms_forms_that_stay_as_they_are]
        # Leia has the random numbers of Julia, but none of a type.
        @test occursin("share = rand()\n", get_sample(:pick_names).text) && occursin(", rand(names))\n", get_sample(:pick_names).text) && get_kinds(get_sample(:pick_names)) == (LIBRARY === SMALL_LIBRARY ? [:range] : Symbol[])
        form = :(make_random_mark() = rand(UInt32, 3))
        @test isempty(get_sample(:make_random_mark).reasons) && get_sample(:make_random_mark).text == "function make_random_mark()\n    return rand(UInt32)\nend"
        @test collect(keys(convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing)).reasons)) == [Reason(:library_function, "rand of a type with a count")]
        # A local function keeps its keywords, and `items...` becomes one tuple.
        marks = get_sample(:write_marks).text
        @test all(text -> occursin(text, marks), ("temporary_1 = (() -> (size + 1))\n    function repeat_mark(mark, times = 2; size = temporary_1(), ending = \"!\", start)\n", "add_two(size, count; by = 3), join_all(1, texts...; between = \" \"), join_all(2)", "write_all(1; left = \"-\", right = size)]\n"))
        # Two lists give a dictionary whose types only the run knows, and a rule over written names gives one keyword for each.
        @test occursin("filled_source = parts\n", get_older_sample(:list_open_sizes).text) && occursin("make_sourced_dictionary(filled_keys, filled_values, filled_source)", get_older_sample(:list_open_sizes).text) && occursin("write_sides(; left = temporary_1, right = temporary_2, middle = 4)", get_older_sample(:write_wide_sides).text)
        @test occursin("(parse_in_base(Int, text, 16), tryparse_in_base(UInt8, text, 16), count_characters(text, 2, 3), isidentifier(text))", get_sample(:read_shade).text) && occursin("return parse_in_open_base(type, digits, 16)\n", get_sample(:read_sized_shade).text)
        # A rule as an argument gives a list with the types of its values, and `first` ends its loop at the first value.
        @test occursin("return NamedSizes(narrow_list(temporary_1))", get_older_sample(:split_named_sizes).text)
        @test occursin("break", get_older_sample(:find_first_long).text) && occursin("throw(ArgumentError(", get_older_sample(:find_first_long).text)
        @test occursin("temporary_3 = join_two_lists(join_two_lists(temporary_1, [", get_older_sample(:join_named_values).text) && occursin("return join_two_lists(join_two_lists(temporary_3, temporary_2), [", get_older_sample(:join_named_values).text) && occursin("    kind::Union{Shape,Type}\n", get_older_sample(:ShapeChoice).text)
        # A type that a function gives makes a record, and the answers of Leia ask for a `collect` of the parts of an own list.
        @test occursin("return get_note_type(Note)(name, 1)\n", get_sample(:make_first_note).text)
        # Only the run knows the list of an argument without a type and of a variable. The type of a written list tells Leia enough.
        @test occursin("Any[get_list_parts(items)..., value, get_list_parts(items)...]", get_older_sample(:put_between).text) && occursin("Any[wanted, get_list_parts(team)...]", get_older_sample(:find_members).text)
        @test occursin("[items..., last]", get_sample(:add_last).text) && occursin("Any[get_list_parts(swaps)..., get_list_parts(more)...]", get_older_sample(:list_swaps).text) && occursin("Any[swaps..., more...]", get_sample(:list_swaps).text)
        form = :(join_items(items::Vector{Int}, value) = [items..., value]); definition = Definition(:method, SampleProgram, "", 1, form, form, nothing)
        @test occursin("[collect(items)..., value]", convert_definition(SAMPLE.names, definition, Set([:own_list_parts])).text)
        mixed = convert_definition(SAMPLE.names, get_sample(:list_message_parts).definition, Set([:mixed_list])).text
        @test LIBRARY === SMALL_LIBRARY || occursin("make_value_list(Any[(\"name\" => name), (\"count\" => count)])", mixed) && occursin(" [(\"kind\" => \"box\"), (\"form\" => \"flat\")]", mixed)
        @test find_message_kind("this array needs Nothing, String gives DataType") === :mixed_list && find_message_kind("this array needs String, strip(String) gives SubString{String}") === :text_part
        opened = convert_definition(SAMPLE.names, get_sample(:put_corner!).definition, Set([:open_tuple_place])).text
        @test occursin("    table[key] = open_value((a, b))\n    table[open_value((b, a))] = key\n    table[:named] = open_value((left = a, right = b))\n", opened)
        @test find_message_kind("the selection of setindex!(WeakKeyDict{#1,#2}, #2, #1) for a value of the type Tuple{Any,Any} is not in the language yet: a later part of step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md gives it") === :tuple_at_place
        @test find_message_kind("the selection of setindex!(WeakKeyDict{#1,#2}, #2, #1) for a value of the type @NamedTuple{theme::Theme,scaled::Any} is not in the language yet: a later part") === :tuple_at_place
        @test occursin("return count_team_values(get_list_parts(make_first_team())..., get_list_parts(others)...)\n", convert_definition(SAMPLE.names, get_sample(:count_all_values).definition, Set([:own_list_parts])).text)
        # A local function and a closure with `more...` start with a tuple of the keywords too, and the name of a value is no symbol with a colon.
        @test count("\n        temporary_", get_sample(:write_size_of_options).text) == 2 && occursin(" = (; more...)\n        return string(text, width, get(temporary_", get_sample(:write_size_of_options).text)
        @test occursin("return (true, Symbol(\"true\"), Symbol(\"false\"), :other)\n", get_sample(:list_answer_names).text)
        # The texts of the calls that take a type, keywords, a place and a rule as one value.
        @test occursin("    temporary_1 = list_keywords((; options...))\n    return write_option_list(temporary_1)\n", get_sample(:write_options).text) && occursin("LineNumberNode(", get_sample(:write_place).text)
        @test occursin("    return hasmethod(get_kind_text, Tuple{Val{kind}})\n", get_sample(:has_kind_text).text)
        @test occursin("    temporary_1 = Val(kind)\n    return hasmethod(get_kind_text, Tuple{typeof(temporary_1)})\n", convert_definition(SAMPLE.names, get_sample(:has_kind_text).definition, Set([:older_forms])).text)
        @test occursin("    return hasmethod(type, Tuple{}, names)\n", get_sample(:takes_keywords).text) && occursin("    return hasmethod(Stub, Tuple{}, (:place,))\n", get_sample(:can_place_stub).text)
        @test occursin("    return (which(make_empty, Tuple{Type{type}}).sig != GENERAL_EMPTY_SIGNATURE)\n", get_sample(:has_own_empty).text) && occursin("const GENERAL_EMPTY_SIGNATURE = Tuple{typeof(make_empty),Type{T}} where {T}", get_sample(:GENERAL_EMPTY_SIGNATURE).text)
        @test occursin("    return has_text_of_type(typeof(value))\n", get_sample(:has_type_text).text) && occursin("    return has_text_of_type(type)\n", get_sample(:has_text_for_type).text)
        @test occursin("push!(temporary_1, change(getfield(record, name)))", get_older_sample(:change_record).text) && occursin("return typeof(record)(text, size)\n", get_sample(:renew_record).text)
        for (name, message, text) in ((:draw_counted, "`...` behind a `;` needs a tuple with names, more gives Vector{Any}", "make_named_values(more)...)"),
            (:list_letter_places, "`eachindex` needs an array, text gives String", " for place in list_places(text)"))
            program = ConvertedProgram(SAMPLE.names, copy(SAMPLE.definitions), String[], nothing, SAMPLE.replacements)
            @test write_other_form!(program, only(find_indices(name)), message) && occursin(text, get_sample(name, program).text)
        end
        @test occursin("    write_open_value(buffer, Int32(ncodeunits(text)))\n", get_older_sample(:write_number_file).text) && occursin("add_counts(write_open_value(output, text), write(output, \"\\n\"))", get_older_sample(:print_marked_line).text)
        # Only the run knows the type of an argument without a type, so its names go through the support function. The keywords of the method are a tuple with names.
        @test occursin("Sheet(title; color = :red, make_named_values(names)...)", get_older_sample(:make_red_sheet).text) && occursin("Sheet(title; color = :blue, make_named_values(names)...)", get_older_sample(:make_blue_sheet).text) && occursin("write_sides(; middle = 0, make_named_values(table)...)", get_older_sample(:write_other_sides).text)
        @test occursin("draw_text(text; make_named_values(narrow_list(temporary_1))...)", get_older_sample(:draw_given).text)
        @test occursin("    temporary_1 = list_keywords((; options...))\n", get_sample(:draw_counted).text) && occursin("draw_text(text; options..., more...)", get_sample(:draw_counted).text)
        @test occursin("    temporary_1 = (; options...)\n    temporary_2 = list_keywords(temporary_1)\n", get_older_sample(:draw_counted).text) && occursin("draw_text(text; temporary_1..., more...)", get_older_sample(:draw_counted).text)
        @test count(place -> occursin("text = string(read_unknown_name(:T), read_unknown_name(:T))", SAMPLE.definitions[place].text), find_indices(:Parcel)) == 1
        # A type that only the run knows is a function, also with keywords. A type loses only its braces, and the folder of the file is a text.
        @test occursin("return type(title; width = 30, make_named_values(names)...)\n", get_older_sample(:make_wide_paper).text)
        @test occursin("make(title; width = width, lines = String[title])", get_sample(:make_with).text)
        @test occursin("return make(title; (Pair(field, value),)...)\n", get_sample(:make_with_field, COUNTED_SAMPLE).text)
        @test occursin("    return make(title; lines = String[title], make_named_values(names)...)\n", get_older_sample(:make_sheet_of_kind).text)
        @test all(text -> occursin(text, get_sample(:describe_types_above).text), ("    body = type\n", "if !is_no_union(body)", write_name_call("get_type_without_braces(body)"), "while (is_no_union(above) && "))
        # Each closure has a type of its own, so the list names the type of its pairs.
        @test LIBRARY === SMALL_LIBRARY || occursin("Pair{String,Function}[(\"near\" => ", get_sample(:list_named_results).text)
        # Each count of values of a local function has a function of its own, and two closures can have an inner function with one name.
        @test all(text -> occursin(text, get_sample(:press_keys).text), ("function press(text, key; times = 1)\n", "function press_2(key; options...)\n", "press_2(\"c\"; times = 2)", "press(\"a\", \"b\"; times = 3)"))
        @test count("function change_item(item)\n", get_sample(:change_two_ways).text) == 2 && occursin("length(set_item!(sizes, 1, \"new\"))", get_sample(:count_after_change).text)
        @test occursin("(get_type_without_braces(typeof(one)) === get_type_without_braces(typeof(other)))", get_sample(:have_one_family).text)
        @test occursin(string("basename(", repr(joinpath(@__DIR__, "sample")), ")"), get_sample(:get_sample_folder).text) && occursin("name in (:price, :seat)", get_sample(:has_ticket_field).text)
        @test occursin("StepTable(Tuple{String,Function}[(\"near\", ", get_older_sample(:STEP_TABLE).text) && occursin("ntuple(function (place::Int)", get_older_sample(:take_three_bytes).text)
        @test occursin("push!(answers, apply_to_all(Returns(found), [1]))", get_older_sample(:list_fixed_answers).text) && occursin("apply_to_all(Returns(nothing), [1])", get_older_sample(:list_fixed_answers).text)
        @test occursin("return round(number; sigdigits = 3)\n", get_sample(:round_to_places).text) && occursin("return round_to_significant_digits(number, 3)\n", get_older_sample(:round_to_places).text) && occursin("return tryparse_truth(text)\n", get_sample(:read_truth).text)
        # A variable that changes behind the closure has no fixed value, so the closure reads it at each call.
        form = :(give_later(count) = (found = count; give = (_...) -> found; found = 2; give)); definition = Definition(:method, SampleProgram, "", 1, form, form, nothing)
        @test occursin("give = ArgumentGatherer(((_) -> found))\n", convert_definition(SAMPLE.names, definition, Set([ConverterModule.OLDER_FORMS])).text)
        @test occursin("get_name_of(value)", convert_definition(SAMPLE.names, get_sample(:write_open_name).definition, Set([:open_name])).text) && occursin(write_name_call("value"), get_sample(:write_open_name).text)
        # The message names the variable with the type, so the call of the function `change` stays.
        @test occursin("getfield(holder, (note.text::Symbol))", convert_definition(SAMPLE.names, get_sample(:read_named_part).definition, Set([:exact_read_name])).text)
        @test occursin("    add_counts(add_counts(write(io, \"<\"), write_open_value(io, text)), write(io, \">\"))\n", get_older_sample(:write_marked).text)
        @test occursin("open_value(ends).start", convert_definition(SAMPLE.names, get_sample(:measure_ends).definition, Set([make_part_form("start")])).text)
        # A range is a value only in a library that has the type `UnitRange`.
        with_ranges = deepcopy(SMALL_LIBRARY); merge!(with_ranges.types, Dict("UnitRange" => 1, "Dict" => 2))
        texts = Dict(converted.thing[2] => converted.text for converted in convert_program(SAMPLE_RULES, with_ranges, "forms").definitions if converted.thing !== nothing)
        @test occursin("return length(Dict{Places,Int}())", texts[:count_place_kinds])
        @test occursin("all(isspace, view(letters, (first:last)))", texts[:is_blank_part]) && occursin("all(isspace, letters[(1:2)])", get_older_sample(:is_blank_part, COUNTED_SAMPLE).text)
        @test occursin("view(sizes, ((first + 1):last))", texts[:find_in_part]) && occursin("return ((1:count), (count:(-1):1))\n", texts[:list_numbers])
        @test occursin("for place in length(items):(-1):1\n", get_sample(:list_from_last).text)
        # The library says which functions of the language take methods of a program.
        with_places = deepcopy(SMALL_LIBRARY); push!(with_places.operations, "lastindex(AbstractVector)", "eachindex(AbstractVector)")
        found = [converted for converted in convert_program(SAMPLE_RULES, with_places, "forms").definitions if converted.thing !== nothing && converted.thing[2] in (:lastindex, :get_last_member, :has_only_numbers)]
        @test all(is_accepted, found) && startswith(found[1].text, "function Base.lastindex(crowd::Crowd)\n") && occursin(", eachindex(items))\n", found[3].text)
        @test get_sample(:is_same_family).text == """
            function is_same_family(first, second)
                return (get_type_without_braces(typeof(first)) === get_type_without_braces(typeof(second)))
            end"""
        @test occursin("    if has_length(items)\n", get_older_sample(:find_indexed_item).text) && occursin("    if has_index(items, place)\n", get_older_sample(:find_indexed_item).text)
        @test get_sample(:find_record_part).text == """
            function find_record_part(record, place)
                temporary_1 = "none"
                if hasmethod(get_record_part, Tuple{typeof(record), typeof(place), typeof(temporary_1)})
                    return get_record_part(record, place, "none")
                else
                    return "no parts"
                end
            end"""
        @test get_sample(:make_new_value).text == "function make_new_value(::Type{T}) where {T}\n    return T()\nend"
        @test occursin("return (collect(Any, items), collect(Any, items))", get_older_sample(:copy_open).text) && occursin("return count_others(temporary_1...)", get_older_sample(:count_halves).text)
        # A jump out of a `try` that gives a variable its value is a mark that the closure gives back.
        @test occursin("return LoopBreak()\n", get_older_sample(:add_readings).text) && occursin("                    continue\n", get_older_sample(:add_readings).text)
        @test occursin("        if temporary_2 isa LoopBreak\n            break\n        end\n        if temporary_2 isa LoopContinue\n            continue\n        end\n        number = temporary_2\n", get_older_sample(:add_readings).text)
        # A `break` of a loop over two lists ends both loops, a module stands in each place of its local name, and `===` as a value is a closure.
        @test occursin("            temporary_1 = true\n            break\n        end\n        if temporary_1\n            break\n        end\n    end\n", get_sample(:find_addends).text)
        @test occursin("(get_side(box) + step)", get_sample(:list_shelf_sides).text) && occursin("if true\n        if !false\n            push!(sides, LIMIT)", get_sample(:list_shelf_sides).text)
        @test occursin("all(map(===, items, others))", get_sample(:has_same_objects).text) && occursin("all(map(isa, items, collect(types)))", get_sample(:has_types).text) && occursin("issubset(others, numbers)", get_sample(:compare_numbers).text)
        # A local name of a type is the type, and a variable of a loop does not take the name of a function that the method calls outside of the loop.
        @test occursin("isa PlainTag", get_sample(:is_tag_of_value).text) && !occursin("Tag =", get_sample(:is_tag_of_value).text)
        @test occursin("get_side_2 = (step + 1)", get_sample(:sum_side_steps).text) && occursin("+ get_side(box)", get_sample(:sum_side_steps).text)
        @test occursin("return list_bytes(value)", get_sample(:list_value_bytes).text) && (LIBRARY === SMALL_LIBRARY || occursin("push!(options, (:count => count))", get_sample(:list_tag_options).text))
        # Leia needs a value of a shared variable before the closure that gives it one. An argument with this name of another function is no use of the variable.
        @test occursin("    x = nothing\n    y = nothing\n    function read_mark(place)\n", get_sample(:list_mark_places).text)
        # A local function outside of the `catch` block gets the trace from its calls in the block.
        traced = get_sample(:describe_fault).text
        @test occursin(r"function describe\(exception, (trace\w*)\)\n", traced) && occursin(r"\(trace\w* === nothing\)", traced) && occursin("describe(exception, catch_backtrace())", traced)
        # A variable with a list or a tuple keeps the text of Julia, also in a method with a type parameter.
        @test occursin("candidates = ", get_sample(:list_parts_of).text) && !occursin("open_value", get_sample(:list_parts_of).text)
        # A name without a value gives the error of Julia when the run reads it.
        @test occursin("return (read_unknown_name(:lost_size) + size)\n", get_older_sample(:read_lost_name).text) && occursin("return read_unknown_name(:find_lost_size)\n", get_older_sample(:call_lost_name).text)
        # The macro around it reads a macro without a definition. A list that a macro puts into the code is made again from its values.
        @test get_sample(:get_own_mark).text == "function get_own_mark()\n    return \"NEAR\"\nend" && occursin("CodeStep[CodeStep(:near, nothing), CodeStep(:far, 2), CodeStep(:wide, 3)]", get_sample(:count_code_steps).text)
        @test find_constructor_values(SampleProgram.CodeStep(:near, 2)) == Any[:near, 2] && find_constructor_values(SampleProgram.Box) === nothing
        # A test that only calls another test function gives `true` too.
        both = Expr(:block, :(test_part("row")), :(test_part("column")))
        make_set(body) = Expr(:call, ConverterModule.LibraryMacro(Symbol("@testset")), "parts", body)
        for (body, count) in ((:(test_part("row")), 1), (:(test_part()), 0), (:(show_part("row")), 0), (both, 1), (make_set(both), 1), (Expr(:block, :(test_part("row")), :(show_part("row"))), 0))
            form = Expr(:function, :(test_row()), body); definition = Definition(:method, SampleProgram, "", 1, form, form, nothing)
            @test length(ConverterModule.split_tests(SAMPLE_RULES, [definition])[2]) == count
        end
        # A check that a macro refuses code stays when the macro takes the code, when it throws another exception, and when the macro belongs to a library.
        mark(check) = ConverterModule.mark_refused_checks(SAMPLE_RULES, SampleProgram, Expr(:function, :(test_marks()), Expr(:block, check.args...)))
        for check in (:(@test_throws LoadError @eval @level "high"), :(@test_throws "needs a number" @macroexpand @level "high"), :(@test_throws r"^a level" macroexpand(@__MODULE__, :(@level "high"))),
                quote wrong = :(@level "high"); @test_throws ErrorException macroexpand(@__MODULE__, wrong) end)
            form = mark(Expr(:block, check))
            @test ConverterModule.has_refused_check(form) && !ConverterModule.has_throw_check(form) && ConverterModule.count_name(form, :wrong) == 0
        end
        for check in (:(@test_throws LoadError @eval @level 1), :(@test_throws "needs a name" @macroexpand @level "high"), :(@test_throws LoadError macroexpand(@__MODULE__, :(@level "high"))),
                :(@test_throws LoadError @eval @assert), :(@test_throws LoadError @eval @level $(Expr(:$, :value))), :(@test_throws ErrorException get_first_level()),
                quote wrong = :(@level "high"); wrong = :(@level 1); @test_throws ErrorException macroexpand(@__MODULE__, wrong) end)
            @test !ConverterModule.has_refused_check(mark(Expr(:block, check)))
        end
        # A variable with the code stays when something else reads it.
        kept = mark(quote wrong = :(@level "high"); @test_throws ErrorException macroexpand(@__MODULE__, wrong); @test wrong isa Expr end)
        @test ConverterModule.has_refused_check(kept) && ConverterModule.count_name(kept, :wrong) == 2
        @test !occursin("level", replace(get_sample(:test_forms_a_macro_that_refuses_wrong_code, FORMS).text, "get_first_level" => ""))
        left_out = FORMS.names.left_out_checks
        @test [(left.titles[end], left.check.macro_name, left.check.expected) for left in left_out] == [("a macro that refuses wrong code", Symbol("@level"), "LoadError"),
            ("a macro that refuses wrong code", Symbol("@level"), "needs a number"), ("a macro that refuses wrong code", Symbol("@level"), "needs a number"), ("with a list", Symbol("@level"), "ErrorException")]
        @test occursin("the converter leaves out these checks: 4.", sprint(ConverterModule.write_left_out_checks, left_out)) && isempty(sprint(ConverterModule.write_left_out_checks, empty(left_out)))
        for body in (:(Tag = SampleProgram.PlainTag; Tag = SampleProgram.Box; Tag(1)), :(Tag = SampleProgram.PlainTag; map(Tag -> Tag, [])), :(Tag = 1; Tag))
            form = Expr(:function, :(show_tag()), body)
            @test ConverterModule.open_local_modules(SAMPLE.names, SampleProgram, form) === form
        end
        # A call with a module in front keeps its function when a variable, an argument or the variable of a loop has the same name.
        for start in (:(shelf = SampleProgram), nothing), (arguments, body) in ((:box => :(get_side = 2; USE)), ((:box, :get_side) => :USE), (:box => :(for get_side in 1:3; push!(sides, USE); end)))
            use = start === nothing ? :(SampleProgram.get_side(box) * get_side) : :(shelf.get_side(box) * get_side)
            place(x) = x === :USE ? use : x isa Expr ? Expr(x.head, map(place, x.args)...) : x
            form = Expr(:function, Expr(:call, :measure_sides, (arguments isa Symbol ? (arguments,) : arguments)...), Expr(:block, (start === nothing ? () : (start,))..., :(sides = Any[]), place(body)))
            @test occursin("get_side(box) * get_side_2", convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing)).text)
        end
        for body in (:(shelf = SampleProgram; print(shelf)), :(shelf = SampleProgram; shelf = Base; shelf.get_side(1)), :(shelf = SampleProgram; map(shelf -> shelf.width, [])), :(shelf = SampleProgram))
            form = Expr(:function, :(show_shelf()), body)
            @test ConverterModule.open_local_modules(SAMPLE.names, SampleProgram, form) === form
        end
        @test occursin("invoke(name_scaled, Tuple{Shape}, box; factor = factor)", SAMPLE.definitions[last(find_indices(:name_scaled))].text)
        @test get_sample(:has_mark).text == "function has_mark(value)\n    return ismissing(something(value, missing))\nend"
        @test get_sample(:CLEAR_LINE).text == raw"""const CLEAR_LINE = "\x1b[2K\"""" && startswith(get_sample(:TEXT_END).text, "const TEXT_END::String = ")
        @test occursin(raw"""(CLEAR_LINE, "\x7f\u0085a", "\x1b1$(name)\x07", string("a", Char(0), "b", Char(0)), TEXT_END)""", get_sample(:list_signs).text)
        @test startswith(get_sample(:count_corners).text, "function count_corners(::Box, unused::Int = 0, unused2 = \"none\")\n")
        @test get_sample(:is_other_kind).text == "function is_other_kind(kind::Symbol)\n    return !(kind in (:box, :label))\nend"
        @test occursin(r"fixed = known\n    (\w+) = \(\((\w+)\) -> \(\2 in fixed\)\)\n    return filter!\(\1, items\)", get_older_sample(:keep_known!).text) && occursin(r"sort!\(boxes; by = \(.*\)\)\n", get_older_sample(:sort_by_width!).text)
        # Only the place that the message names gets a `String`.
        @test find_message_kind("tryparse needs String, strip(Union{String,SubString{String}}) where {String} gives SubString{String}") === :text_part
        @test find_message_kind("the result of trim(String) is String, part gives SubString{String}") === :text_part && find_message_kind("text is String, strip(String) gives SubString{String}") === :text_part
        @test find_message_kind("there is no measure(SubString{String}); measure exists as measure(String)") !== :text_part && find_message_kind("the result of trim(String) is String, part gives Any") === :open_result
        point = get_sample(:read_point_text).definition
        @test occursin("tryparse(Int, parts[1])", get_sample(:read_point_text).text)
        @test occursin("number = tryparse(Int, String(parts[1]))\n    names = String[parts[2]]\n", convert_definition(SAMPLE.names, point, Set([make_text_form("the value", "tryparse")])).text)
        written = convert_definition(SAMPLE.names, point, Set([make_text_form("the value", place) for place in ("this array", "the element", "a field", "Symbol")])).text
        @test occursin("names = String[String(parts[2])]\n    push!(names, String(parts[1]))\n    names[1] = String(parts[1])\n", written) && occursin("push!(names, part)", written)
        @test occursin("Symbol(string(parts[2])), Label(1, String(parts[2])), isempty(parts[2]))", written)
        @test occursin("push!(names, String(part))", convert_definition(SAMPLE.names, point, Set([make_text_form("part", "this array")])).text)
        @test occursin("String(last(split(text, ' ')))", convert_definition(SAMPLE.names, get_sample(:find_last_word).definition, Set([make_text_form("last", "word")])).text)
        @test occursin("return String(parts[1])\n", convert_definition(SAMPLE.names, get_sample(:find_first_word).definition, Set([make_text_form("the value", "the result")])).text)
        # The program uses the value of `find_marker`, whose only method throws, and no value of `stop_first`.
        @test startswith(get_sample(:find_marker).text, "function find_marker(kind, item)::Any\n") && occursin("marker = find_marker(kind, item)\n", get_sample(:use_marker).text)
        # `getfield` and `isdefined` of a newer Leia take a name of an open type, so only a message for the method with this text gives the name a type there.
        @test convert_definition(SAMPLE.names, get_sample(:count_set_fields).definition, Set([:exact_field_name])).text == get_sample(:count_set_fields).text
        program = ConvertedProgram(SAMPLE.names, copy(SAMPLE.definitions), String[], nothing, SAMPLE.replacements)
        @test write_other_form!(program, only(find_indices(:count_set_fields)), "the name of a field needs a value of an exact type, name gives Any; test it with `isa` first") && occursin("isdefined(value, (name::Symbol))", get_sample(:count_set_fields, program).text)
        @test occursin("for x in 1:limit\n        for y in 1:2\n            if (x > y)\n", get_sample(:list_grid_places, COUNTED_SAMPLE).text)
        # Julia has a `fetch` for each value, and a `wait` only for a task.
        @test find_message_kind("wait needs a value of an exact type, the value gives Union{Nothing,Task}; test it with `isa` first") === :present_value
        @test find_message_kind("wait needs a value of an exact type, task gives Any; test it with `isa` first") === :open_wait
        waiting = convert_definition(SAMPLE.names, get_sample(:finish_any_work).definition, Set([:open_wait, :older_forms])).text
        @test find_message_kind("sleep needs a number of seconds, seconds gives Any") === :open_wait &&
            occursin("sleep_for_seconds(seconds)", convert_definition(SAMPLE.names, get_sample(:rest_for).definition, Set([:open_wait])).text)
        @test occursin("    if (temporary_1 isa CountedWork)\n        temporary_2 = wait((temporary_1::CountedWork))\n    else\n        temporary_2 = wait_for_open_value(temporary_1)\n    end\n", waiting)
        @test find_message_kind("notify needs a value of an exact type, ready gives Any; test it with `isa` first") === :open_wait
        @test find_message_kind("fetch needs a value of an exact type, work gives Any; a closure can change it at each call, so copy it into another variable, and test this one with `isa` first") === :open_wait
        fetching = convert_definition(SAMPLE.names, get_sample(:fetch_any_work).definition, Set([:open_wait, :older_forms])).text
        @test occursin("fetch((temporary_1::CountedWork))\n    else\n        temporary_2 = fetch_value(temporary_1)\n", fetching)
        # Leia takes the parts of no range in a tuple, and only the run can refuse a call for which a check expects an exception.
        @test find_message_kind("`...` needs a tuple, a pair, an array, a text, a character or a number, :(Int, Int) gives UnitRange{Int}") === :own_list_parts
        @test startswith(convert_definition(SAMPLE.names, get_sample(:list_first_numbers).definition, Set([:own_list_parts, :older_forms])).text, "function list_first_numbers(count)\n    return (collect(")
        checks = get_sample(:test_forms_a_check_of_an_exception, FORMS)
        @test all(text -> occursin(text, checks.text), ("push!(open_value(row), open_value(3))\n", "open_value(row)[1] = 3\n", "count_row(open_value([4, 5]); start = open_value(1))\n", "add_named(; second = 2)\n",
            "= DimensionMismatch(\"the sides differ\")\n", " isa DimensionMismatch) && isequal("))
        checks = convert_definition(FORMS.names, checks.definition, Set([:counted_call])).text
        @test occursin("add_named(; open_value((second = 2,))...)\n", checks) && occursin("add_named(; open_value((;))...)\n", checks)
        # The message of Leia names the keyword, and a call that gives it keeps its text.
        @test find_message_kind("add_named() needs the keyword first") === :open_splat
        # Behind a `;`, Leia takes the parts of a tuple with names, and `()` has no names.
        @test occursin(r"else\n +(\w+) = \(;\)\n +end\n.*; start = 2, \1\.\.\.\)"s, get_older_sample(:count_row_marks).text)
        @test get_sample(:EDGE_NAMES).text == "const EDGE_NAMES = (\"left\", \"right\")" && is_accepted(get_sample(:EDGE_NAMES))
        additions = convert_definition(SAMPLE.names, get_sample(:try_additions).definition, Set([:counted_call, make_keyword_form("first")])).text
        @test occursin("add_named(; first = 1, second = second)", additions) && occursin("add_named(; open_value((second = second,))...)", additions)
        # A call of a function in a variable keeps its keywords.
        @test occursin("(join(\"a\", \"b\"; mark = \"-\") == \"a-b\") && (join(\"a\", \"b\") == \"a b\")", get_sample(:test_forms_a_function_in_a_variable_and_an_open_work, FORMS).text)
        @test occursin("return fetch_value(work.task)", convert_definition(SAMPLE.names, get_sample(:fetch_work).definition, Set([make_present_form("Task", "fetch")])).text)
        @test occursin("wait((work.task::Task))", convert_definition(SAMPLE.names, get_sample(:finish_work).definition, Set([make_present_form("Task", "wait")])).text)
        # A question about a type takes a value of an open type only with a test.
        @test find_message_kind("`fieldnames` needs a type, T gives Any; test it with `isa Type` first") === :open_type_value
        asked(name, question) = convert_definition(SAMPLE.names, get_sample(name).definition, Set([make_present_form("Type", question)])).text
        # A loop directly over the names of a value that can be a tuple gets a variable for the names.
        @test occursin("\n    for name in fieldnames(typeof(value))\n", get_sample(:count_given_parts).text)
        @test occursin(r"\n    (temporary_\d+) = fieldnames\(typeof\(value\)\)\n    for name in \1\n", get_older_sample(:count_given_parts).text)
        @test occursin("fieldnames((T::Type))", asked(:list_content_fields, "fieldnames")) && occursin("fieldtype((T::Type), name)", asked(:get_field_kind, "fieldtype")) && occursin("hasfield((T::Type), name)", asked(:has_content_field, "hasfield"))
        @test occursin("return (Union{Nothing,String}[\"cut it\", nothing, \"sort\"], Any[1, \"a\"], Union{Nothing,Symbol}[:a, nothing])", get_sample(:list_mixed_literals).text)
        @test occursin("Tuple{Symbol,String,Any}[(:run, \"D\", nothing), (:stop, \"D\", 1.5)], Tuple{Tuple{Symbol,Vararg{Symbol}},Float64}[((:a, :b, :c), 1.5), ((:d,), 2.5)]", get_sample(:list_mixed_rows).text)
        @test occursin("NamedTuple[(name = :run, rows = Tuple{String,Any}[(\"D\", nothing), (\"E\", \"x\")]), (name = :stop, rows = [(\"D\", 1.5)])]", get_sample(:list_literal_rows).text)
        # A list of places is an index as each other one. The library and the support files have the methods for it.
        @test occursin("return names[places]\n", get_sample(:take_names).text) && occursin("    changed[places] = map(change, names[places])\n", get_sample(:change_names).text)
        @test occursin("function Base.setindex!(items::Vector{T}, values::V, places::P)", get_support_text(SMALL_LIBRARY))
        @test occursin("return round_to_digits(number, digits)\n", get_older_sample(:round_number).text) && occursin("return round(number; digits = digits)\n", get_sample(:round_number).text)
        # In the older form, `join` gets a part of a list, because it only reads the values. `@elapsed` asks for the time before and after the code.
        @test occursin("return join(view(names, ", get_sample(:join_part).text) && occursin("return join(names[", get_older_sample(:join_part).text)
        timed = get_older_sample(:test_forms_the_time_of_some_code, FORMS).text
        @test occursin(r"\n    (temporary_\d+) = time_ns\(\)\n    name = .*\n    seconds = \(Float64\(\(time_ns\(\) - \1\)\) / 1.0e9\)\n", timed)
        @test occursin("this check failed: @elapsed(SampleProgram.find_long_name(", timed)
        # A check asks for words in the text of an exception. A regular expression in this place stays refused.
        checks = get_sample(:test_forms_words_in_the_text_of_an_exception, FORMS).text
        @test occursin(r"catch temporary_\d+\n *temporary_\d+ = occursin\(\"no marker for\", sprint\(showerror, temporary_\d+\)\)\n", checks)
        # A test that ends early passes, and a `return` of a closure stays.
        @test make_test_returns(:(f(1))) == :(f(1)) && make_test_returns(Expr(:block, Expr(:return, nothing), :(x -> return))) == Expr(:block, Expr(:return, true), :(x -> return))
        get_small(name) = get_sample(name, COUNTED_SAMPLE)
        # The small library has no regular expression, so a union of an argument loses this type. The refusal stays when the body asks for the type, and
        # when another method has the shorter signature.
        written = [converted for converted in COUNTED_SAMPLE.definitions if converted.thing == (SampleProgram, :count_matches)]
        @test count(converted -> startswith(converted.text, "function count_matches(items::Vector{String}, query::AbstractString)"), written) == 1
        # So does the field of a struct.
        @test occursin(r"^mutable struct WorkState\n    process::Union\{(Nothing,Box|Box,Nothing)\}\n    count::Int\nend$", get_small(:WorkState).text) && isempty(get_kinds(get_small(:WorkState)))
        # A field with only such a type, an abstract type without a type below it that has a value, and a constructor inside of a struct.
        @test get_small(:WordRule).text == "struct WordRule\n    pattern::Never\n    is_open::Bool\nend"
        @test startswith(get_small(:StartedRun).text, "mutable struct StartedRun\n    command::Never\n    state::Int\n    function StartedRun(command::Never)") && isempty(get_kinds(get_small(:StartedRun)))
        @test occursin(r"\n    run::Union\{(Nothing,StartedRun|StartedRun,Nothing)\}\n    rules::Vector\{WordRule\}\n    words::Vector\{String\}\n", get_small(:WorkRecord).text)
        @test occursin("String[word]", get_small(:make_work_record).text)
        # The library of Leia decides which types are missing, so the field has the type as soon as the library has it.
        library = add_support_files!(read_library_files(joinpath(@__DIR__, "library")), SUPPORT_FOLDER)
        library.types["Process"] = 0; push!(library.names, "Process")
        with_process = convert_definition(convert_program(SAMPLE_RULES, library, "forms").names, get_small(:WorkState).definition)
        @test occursin(r"\n    process::Union\{(Process|Nothing|Box|,)+\}\n", with_process.text) && occursin("Process", split(with_process.text, "count")[1][20:end]) && isempty(with_process.reasons)
        @test !any(converted -> any(reason -> reason.kind === :regular_expression, keys(converted.reasons)), written)
        # Values whose types only the run knows, and a joined list that does not start with a list.
        @test occursin("return list_values(PlainTag(value), tag)\n", get_older_sample(:list_mixed_tags).text)
        @test occursin("return list_values(left, right)\n", get_older_sample(:list_views).text) && occursin("return collect_joined_items(Any[0, count, places])\n", get_older_sample(:join_edges).text)
        # A test for such a type is false, and the code that makes a value of the type stays refused.
        @test get_kinds(get_small(:make_expression)) == [:regular_expression]
        @test occursin("return false\n", get_small(:is_expression).text) && isempty(get_kinds(get_small(:is_expression)))
        @test get_small(:name_outcome).text == "function name_outcome(outcome)\n    return string(outcome)\nend" && isempty(get_kinds(get_small(:name_outcome)))
        @test !occursin(r"Regex|Cmd|exec|pattern|false", get_small(:measure_query).text) && occursin("text = String(query)\n    if isempty(text)\n", get_small(:measure_query).text) && isempty(get_kinds(get_small(:measure_query)))
        @test [Reason(:regular_expression, "Regex") in keys(converted.reasons) for converted in COUNTED_SAMPLE.definitions if converted.thing == (SampleProgram, :describe_query)] == [false, true]
        @test isempty(get_kinds(get_small(:measure_title)))
        @test [Reason(:regular_expression, "Regex") in keys(converted.reasons) for converted in COUNTED_SAMPLE.definitions if converted.thing == (SampleProgram, :TitleRow) && converted.definition.kind === :method] == [false, true]
        # With the type in the library, a pattern is a call of the type with its text and its letters, and a constant with a pattern stays a constant.
        with_patterns = deepcopy(SMALL_LIBRARY); merge!(with_patterns.types, Dict("Regex" => 0, "SubstitutionString" => 1, "RegexMatch" => 1)); push!(with_patterns.names, "Regex", "SubstitutionString", "RegexMatch", "match", "drop", "ENV", "stdout")
        ConverterModule.add_library_method!(get!(ConverterModule.LibraryFunction, with_patterns.functions, "match"), "(pattern::Regex, text::AbstractString)")
        whole = convert_program(SAMPLE_RULES, with_patterns)
        patterns = Dict(converted.thing[2] => converted.text for converted in whole.definitions if converted.thing !== nothing)
        write_pattern_form(name, message) = (program = ConvertedProgram(whole.names, copy(whole.definitions), String[], nothing, whole.replacements); index = only(find_indices(name, whole)); write_other_form!(program, index, message) ? program.definitions[index].text : "")
        @test patterns[:SIZE_PATTERN] == "const SIZE_PATTERN = Regex(\"^(\\\\d+)x(\\\\d+)([a-z]*)\\\$\", \"i\")"
        @test occursin("(SIZE_PATTERN, text)", patterns[:read_page_size]) && occursin("return SubstitutionString(\"\\\\2 \\\\1\")\n", patterns[:make_turned_words])
        @test occursin("('\\x80', \"a\\xffb\")", get_sample(:list_loose_bytes).text) && isempty(get_kinds(get_sample(:list_loose_bytes)))
        @test occursin("return Regex(query)\n", patterns[:make_expression]) && occursin("    pattern::Regex\n", patterns[:WordRule])
        @test occursin(" in drop(words, 1)", patterns[:join_other_words]) && occursin("ENV[\"HOME\"]", patterns[:is_known_process]) && occursin("print_shape_session(stdout)", patterns[:print_shape_session])
        # A test that can reach the environment or another program says so. The converter does not look into the library.
        push!(with_patterns.names, "which"); ConverterModule.add_library_method!(get!(ConverterModule.LibraryFunction, with_patterns.functions, "which"), "(name::AbstractString)")
        looking = convert_program(SAMPLE_RULES, with_patterns, "forms")
        get_test_text(name) = only(converted.text for converted in looking.definitions if converted.thing !== nothing && converted.thing[2] === name)
        @test occursin("    declares(outside_effect)\n", get_test_text(:test_forms_the_programs_of_the_computer)) && !occursin("declares(outside_effect)", get_test_text(:test_forms_folds))
        @test occursin(ConverterModule.OUTSIDE_CALLS, "    errormonitor(task)") && occursin(ConverterModule.OUTSIDE_CALLS, "Timer(stop, 0.2)") && occursin(ConverterModule.OUTSIDE_CALLS, "return run_code(code, names, values)") && !occursin(ConverterModule.OUTSIDE_CALLS, "timer = nothing")
        # The declaration is the first line of the test, also when a variable gets its first value early.
        asking = only(converted.definition for converted in looking.definitions if converted.thing !== nothing && converted.thing[2] === :test_forms_the_programs_of_the_computer)
        early = convert_definition(looking.names, asking, Set([make_early_form("path")])).text
        @test occursin(r"^function [^\n]*\n    declares\(outside_effect\)\n    path = open_value\(nothing\)\n", early)
        # A group that a pattern found is a part of the text or `nothing`. Julia has no `parse` of `nothing` and no `String` of it.
        gives = "gives Union{Nothing,SubString{String}}"
        for name in ("parse", "tryparse")
            message = string(name, " needs a value of an exact type, getindex(RegexMatch, Int) where {String} ", gives, "; test it with `isa` first")
            @test find_message_kind(message) === :text_part && occursin(string(name, "(Int, String(found["), write_pattern_form(:read_page_size, message))
        end
        message = string("this array needs String, getindex(RegexMatch, Int) where {String} ", gives)
        @test find_message_kind(message) === :text_part && occursin("String[String(found[1]), String(found[2])]\n", write_pattern_form(:list_word_pair, message))
        @test find_message_kind(string("length needs a value of an exact type, name ", gives, "; test it with `isa` first")) === :present_value
        # Nothing can change the value of a constant in Leia.
        @test startswith(get_sample(:SIDE_NAMES).text, "const SIDE_NAMES::Vector{SideName} = SideName[") && occursin("SIDE_NAMES[place].name", get_sample(:get_side_name).text)
        @test is_accepted(get_sample(:copy_side_name!))
        @test all(name -> Reason(:changed_constant, "SIDE_NAMES") in keys(get_sample(name).reasons), (:add_side_name!, :drop_side_names!, :change_side_name!))
        # Leia asks for an exact type of these two values, and Julia tests both of them in the same way.
        @test convert_definition(SAMPLE.names, get_sample(:NUMBER_COUPLE).definition, Set([:exact_value])).text == "const NUMBER_COUPLE::Couple{Int,String} = (Couple(1, \"one\")::Couple{Int,String})"
        @test occursin("; box::Box = (find_shared_box(:shared)::Box))\n", convert_definition(SAMPLE.names, get_sample(:measure_default).definition, Set([make_default_form("box")])).text)
        program = convert_program(SAMPLE_RULES, SMALL_LIBRARY, "forms")
        find_place(name) = only(findall(converted -> converted.thing !== nothing && converted.thing[2] === name, program.definitions))
        couple, measured = find_place(:NUMBER_COUPLE), find_place(:measure_default)
        @test write_other_form!(program, couple, "the type of the constant NUMBER_COUPLE is Couple{Int,String}, Couple(Int, String) gives Couple{Any,Any}") && program.definitions[couple].forms == Set([:exact_value])
        @test !write_other_form!(program, couple, "there is no function or struct Couple") && !write_other_form!(program, find_place(:CLEAR_LINE), "the type of the constant CLEAR_LINE is String, the value gives Any")
        @test write_other_form!(program, measured, "the keyword box needs Box, find_shared_box(Symbol) gives Any") && occursin("(find_shared_box(:shared)::Box)", program.definitions[measured].text)
        couples = find_place(:name_couples)
        @test write_other_form!(program, couples, "the result of name_couples() is String, string(Int, Int) gives SubString{String}") && occursin("return String(string(", program.definitions[couples].text)
        @test find_message_kind("the keyword box needs Box, find_shared_box() gives Any") === :default_value && find_message_kind("the argument box needs Box, find_shared_box() gives Any") === :default_value
        # No code can call a method whose function got a hidden name from a macro.
        @test isempty(find_indices(:get_build_time)) && length(find_indices(:get_corner_name)) == 1 && !any(converted -> converted.thing === nothing && occursin("get_corner_count", string(converted.definition.form)), SAMPLE.definitions)
        hidden = Symbol("#7#add_one")
        @test length(remove_hidden_methods(Expr(:block, :($hidden(x) = x + 1), :(add(x) = x))).args) == 1
        @test length(remove_hidden_methods(Expr(:block, :($hidden(x) = x + 1), :(add(x) = $hidden(x)))).args) == 2
        # A macro that throws gets a mark, and each other macro of the same function expands.
        expanded = string(expand_macros(SAMPLE_RULES, SampleProgram, :(make_both(x) = (@make_named(width, x), @make_named(1, 2, 3)))))
        @test occursin("(:width,)", expanded) && !occursin("(:x,)", expanded) && count("UnexpandedMacro", expanded) == 1 && !occursin("@make_named(width", expanded)
        library = add_support_files!(read_library_files(joinpath(@__DIR__, "library")), SUPPORT_FOLDER)
        union!(library.operations, read_operation_slots("function Base.:(∘)(outer::O, inner::I)::ComposedFunction{O,I} where {O, I}"))
        @test "∘(Any,Any)" in library.operations
        # A list of pairs goes to `Dict` as it is when the library has a method for a tuple.
        library.types["Dict"] = 2; push!(library.names, "Dict")
        form = :(make_typed_table(pairs::Pair...) = Dict(pairs...))
        write_table() = convert_definition(convert_program(SAMPLE_RULES, library, "forms").names, Definition(:method, SampleProgram, "", 1, form, form, nothing)).text
        @test occursin("return Dict(pairs...)\n", write_table())
        ConverterModule.add_library_method!(get!(ConverterModule.LibraryFunction, library.functions, "Dict"), "(entries::T) where {T<:Tuple}")
        @test occursin("return Dict(pairs)\n", write_table())
        # A tuple whose names only the run knows keeps them in its type. The names of a written tuple go to its parts.
        write_form(form) = convert_definition(convert_program(SAMPLE_RULES, library, "forms").names, Definition(:method, SampleProgram, "", 1, form, form, nothing)).text
        @test occursin("return NamedTuple{names}(sizes)\n", write_form(:(make_named_sizes(names, sizes) = NamedTuple{names}(sizes))))
        @test occursin("return NamedTuple{(name,)}((size,))\n", write_form(:(make_named_size(name::Symbol, size) = NamedTuple{(name,)}((size,)))))
        @test occursin("return NamedTuple{names}(Tuple(((size + 1) for size in sizes)))\n", write_form(:(make_larger_sizes(names, sizes) = NamedTuple{names}(Tuple(size + 1 for size in sizes)))))
        # The two orders of a sort are constants of the library of Leia when it has them, and a reason when it does not.
        form = :(choose_order(is_reversed::Bool) = is_reversed ? Base.Order.Reverse : Base.Order.Forward)
        find_missing_values() = Set(reason.detail for reason in keys(convert_definition(convert_program(SAMPLE_RULES, library, "forms").names, Definition(:method, SampleProgram, "", 1, form, form, nothing)).reasons) if reason.kind === :library_value)
        @test find_missing_values() == Set(["Forward", "Reverse"])
        push!(library.names, "Forward", "Reverse")
        @test isempty(find_missing_values()) && occursin("Reverse", write_form(form)) && occursin("Forward", write_form(form))
        # Leia has two types of texts, so a method for both of them takes each `AbstractString`.
        pairs = ConverterModule.read_argument_types("(items::Vector{Pair{A,Any}}, others::Vector{Pair{A,B}})::Vector{Pair{A,Any}} where {A, B}")
        @test pairs == [["Vector{Pair{A,Any}}"], ["Vector{Pair{A,B}}"]] && !takes_types([["AbstractVector"], ["AbstractVector"]], pairs) && takes_types(pairs, pairs) && takes_types([["Any"], ["Any"]], pairs)
        @test takes_types([["String", "SubString{String}"]], [["AbstractString"]]) && !takes_types([["String"]], [["AbstractString"]])
        joined = only(converted for converted in convert_program(SAMPLE_RULES, library).definitions if converted.thing == (SampleProgram, :join_rules))
        @test is_accepted(joined) && occursin("return (outer ∘ inner)", joined.text)
        # The documentation of a function is a value that Leia does not have. A definition with a documentation stays a definition.
        @test occursin("LibraryMacro", string(expand_macros(SAMPLE_RULES, SampleProgram, :(string(@doc make_corner)))))
        @test expand_macros(SAMPLE_RULES, SampleProgram, :(@doc "The width." get_width(box) = box.width)).head === :(=)
        # The macro for a date format gives the value that the constructor makes, as in Julia.
        dates = ConverterModule.Dates; date_macro = Expr(:macrocall, GlobalRef(dates, Symbol("@dateformat_str")), LineNumberNode(1), "yyyy-mm-dd\\THH")
        @test expand_macros(SAMPLE_RULES, SampleProgram, date_macro) == Expr(:call, GlobalRef(dates, :DateFormat), "yyyy-mm-dd\\THH")
        # Leia takes only a `Bool` behind `||`, and then the converter writes both results.
        printed = get_sample(:show_size)
        @test occursin("return ((size === nothing) || print_size(io, size))", printed.text)
        @test occursin("    if !(size === nothing)\n        return print_size(io, size)\n    else\n        return true\n", convert_definition(FORMS.names, printed.definition, Set([:open_call])).text)
        # A value before the lines of another one gets a variable, so the order stays.
        @test get_older_sample(:keep_variable).text == """
            function keep_variable(x::Int)
                temporary_1 = x
                x = 5
                z = (temporary_1 + (x * 10))
                return (x, z)
            end"""
        # A `let` has variables of its own, and so has a closure.
        @test get_older_sample(:shadow_let).text == """
            function shadow_let(x::Int)
                x_2 = (x + 1)
                z_2 = x_2
                y = (x_2 + z_2)
                y = (y * 2)
                z = x
                return (x, y, z)
            end"""
        # The block in the head of a `let` has variables of its own too, and it changes a variable of the method.
        @test startswith(get_older_sample(:compute_shares).text, """
            function compute_shares(sizes::Vector{Int}, place::Int)
                total = 0
                first_size = sizes[1]
                last_size = sizes[end]
                total = (first_size + last_size)
                part = (last_size - first_size)
                share = (part * place)
                first_size_2 = sizes[2]
            """)
        @test occursin("value_2 = \"a\"", get_sample(:keep_apart).text) && !occursin("value_2", get_sample(:share_value).text)
        # A variable that gets its first value in a `try` has none after it in Leia.
        @test get_older_sample(:find_divisor).text == """
            function find_divisor(x::Int, y::Int)
                temporary_1 = function ()
                    try
                        return div(x, y)
                    catch
                        return (-1)
                    end
                end
                value = temporary_1()
                return (value + 1)
            end"""
        @test get_sample(:nest).text == """
            function nest(value::Tuple{Tuple{Int,Int},Int})
                (a, b), c = value
                return ((a + (10 * b)) + (100 * c))
            end"""
        @test get_older_sample(:nest).text == """
            function nest(value::Tuple{Tuple{Int,Int},Int})
                temporary_1, c = value
                a, b = temporary_1
                return ((a + (10 * b)) + (100 * c))
            end"""
        @test occursin("return (0, pair..., items..., value...)\n", get_sample(:join_items).text) && occursin("return (items...,)\n", get_sample(:copy_items).text)
        # A number in the text names its field in Leia too. For a place that a closure gets, a support function gives the field.
        @test all(part -> occursin(part, get_sample(:get_first_field).text), ("isdefined(value, 1)", "getfield(value, 1)"))
        @test convert_definition(SAMPLE.names, get_sample(:get_first_field).definition, Set([:exact_field_name, :exact_read_name])).text == get_sample(:get_first_field).text
        @test occursin("(place::Int) -> (get_field_at(a, place) == get_field_at(b, place))", get_sample(:have_equal_fields, COUNTED_SAMPLE).text)
        @test occursin("return find_field_index(typeof(value), name)\n", get_sample(:find_field_place).text)
        # A `return` inside a `try` that gives a value leaves the method, and not only the closure.
        @test occursin("return ReturnedValue(other)\n", get_older_sample(:read_count).text) && occursin("isa ReturnedValue\n        return temporary_2.value\n    end\n    count = temporary_2\n", get_older_sample(:read_count).text)
        @test occursin("return ReturnedValue(nothing)\n", get_older_sample(:find_reading).text) && isempty(get_older_sample(:find_reading).reasons)
        # Julia computes the value of a type function, when the code names each type.
        @test occursin("return Texts\n", get_sample(:get_changed_type).text) && occursin("return Box\n", get_sample(:get_kept_type).text)
        @test occursin("return get_stored_type(typeof(value))\n", get_sample(:get_run_type).text)
        # A method that gives a type for a type makes no value of it.
        label_type = SAMPLE.definitions[only(index for index in find_indices(:get_stored_type) if occursin("Label", SAMPLE.definitions[index].text))]
        @test any(need -> need.count == LISTED_TYPE && need.thing[2] === :Texts, label_type.needs) && !any(need -> need.count == -1 && need.thing[2] === :Texts, label_type.needs)
        @test occursin("for place in 1:fieldcount(typeof(value))\n        sum = hash(getfield(value, place), sum)\n", get_sample(:hash_fields, COUNTED_SAMPLE).text)
        @test occursin("    right = ChainEnd()\n    place = length(list)\n    while (place > 0)\n        left = list[place]\n        right = ChainLink(left, right)\n        place = (place - 1)\n    end\n", get_sample(:make_chain, COUNTED_SAMPLE).text)
        @test occursin("        text = string(text, item)\n", get_sample(:join_backwards, COUNTED_SAMPLE).text)
        @test occursin("    result = 10\n    for item in items\n        if (item.size > 1)\n            result = (result + item.size)\n        end\n    end\n", get_older_sample(:add_sizes).text)
        @test occursin("    for item in items\n        result = max(result, item.size)\n    end\n", get_sample(:get_most, COUNTED_SAMPLE).text) && occursin("        result = max(result, item)\n", get_sample(:get_most_of, COUNTED_SAMPLE).text)
        @test occursin("        text = string(text, \"/\", other)\n", get_sample(:join_texts, COUNTED_SAMPLE).text)
        @test get_sample(:add_mark).text == "function add_mark(text::String)\n    return (get_mark() * text)\nend"
        @test occursin("return repr(items; context = IOContext(IOBuffer(), (:limit => true)))\n", get_sample(:show_short, COUNTED_SAMPLE).text)
        # A text many times, and the name of a field that is a value with an open type.
        @test occursin("return string(repeat(\"  \", depth), text)\n", get_older_sample(:indent_text).text) && occursin("repeat('=', length(text))", get_older_sample(:underline_text).text)
        @test occursin("return ((\"  \" ^ depth) * text)\n", get_sample(:indent_text).text) && occursin("('=' ^ length(text))", get_sample(:underline_text).text)
        @test occursin("return raise_or_repeat(get_mark(), count)\n", convert_definition(SAMPLE.names, get_sample(:repeat_mark).definition, Set([:open_product])).text)
        @test occursin("return getproperty(value, (name::Symbol))\n", convert_definition(SAMPLE.names, get_sample(:read_field).definition, Set([:exact_field_name])).text)
        @test occursin("setproperty!(value, (name::Symbol), part)\n", convert_definition(SAMPLE.names, get_sample(:write_field!).definition, Set([:exact_field_name])).text)
        @test occursin("fieldtype(T, (name::Symbol))", convert_definition(SAMPLE.names, get_sample(:describe_fields).definition, Set([:exact_field_name])).text)
        @test find_message_kind("the name of a field needs a value of an exact type, name gives Any; test it with `isa` first") === :open_field_name
        # The count of a new array with an open type, and a constructor with a list whose count only the run knows.
        write_with_form(name, form) = convert_definition(SAMPLE.names, get_sample(name).definition, Set([form, :older_forms])).text
        @test occursin("result = Vector{Any}(undef, length(items))\n", get_sample(:list_open_items).text) && occursin("result = Vector{Any}(undef, Int[length(items)][1])\n", write_with_form(:list_open_items, :exact_count))
        @test occursin("return Tint(temporary_1..., cover)\n", get_older_sample(:make_tint).text)
        @test occursin("    list = temporary_2\n    if (length(list) == 2)\n        temporary_1 = Tint(list[1], list[2], cover)\n    else\n        if (length(list) == 3)\n            temporary_1 = Tint(list[1], list[2], list[3], cover)\n        else\n            error(\"no method of Tint takes this count of values\")\n", write_with_form(:make_tint, :counted_call))
        @test occursin("    list = [get_list_parts(parts)...]\n", write_with_form(:join_tint, :counted_call)) && occursin("Tint(0.5, list[1], list[2], list[3])\n", write_with_form(:join_tint, :counted_call))
        @test find_message_kind("the count of a new array needs a value of an exact type, length(Any) gives Any; test it with `isa` first") === :open_count
        @test find_message_kind("Tint{Cell{Float64}}() needs the keyword red") === :open_splat
        # A list of two structs, an empty reference and a dictionary of open tuples.
        @test occursin("return collect_shared((Note(name, size), Envelope(size)))\n", get_older_sample(:list_two_records).text) && occursin("return [Note(name, size), Note(name, (size + 1))]\n", get_older_sample(:list_two_notes).text)
        @test occursin("found = Ref{Any}(nothing)\n", get_sample(:find_last_text).text) && (LIBRARY === SMALL_LIBRARY || occursin("entries = Dict{Any,NamedTuple}()\n", get_sample(:count_by_name).text))
        # A text with an open type, a local function that a closure in front of it reads, and a call of a type that only the run knows.
        @test all(type -> find_message_kind("`^` needs a value of an exact type, right gives $type; test it with `isa` first") === :text_operation, ("AbstractString", "Any"))
        @test occursin("\n    place = open_value(nothing)\n", get_sample(:find_place_twice).text) && occursin("\n    place = temporary_1\n", get_sample(:find_place_twice).text)
        early = write_with_form(:measure_early, make_early_form("get_size"))
        @test occursin("\n    get_size = open_value(nothing)\n", early) && occursin("\n    get_size = temporary_3\n", early)
        @test occursin("\n    function get_size(text)::Any\n", get_sample(:measure_early).text) && find_message_kind("a path reads get_size before it has a value") === :closure_before_value
        @test occursin("return kind(side)\n", get_sample(:build_shape).text)
        @test occursin("(count + add_counts(add_counts(write(io, \"<\"), write(io, string(letter))), write(io, \">\")))", get_older_sample(:write_letters).text) && occursin("(count + write_open_value(io, letter))", get_older_sample(:write_letters).text)
        @test all(type -> find_message_kind("there is no write(IOBuffer, $type); write exists as write(String, String)") === :character_output, ("Char", "Int32", "Vector{Float32}", "ImmutableList{UInt8}", "CodeUnits{UInt8,String}"))
        # The type `T` of the result of `Crate{T}()` comes from the call.
        crates = [convert_definition(SAMPLE.names, SAMPLE.definitions[index].definition, Set([:result_type])).text for index in find_indices(:Crate) if SAMPLE.definitions[index].definition.kind === :method]
        @test startswith(crates[1], "function Crate{T}()::Crate{<:Any,Int} where {T}\n") && startswith(crates[2], "function Crate()::Crate{Any,Int}\n")
        # A constructor whose code ends with `Holder{T}(…)` has this type, and another one has the type without its braces.
        write_holder(form) = convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing), Set([:result_type])).text
        @test startswith(write_holder(:(function Holder(value::T, count::Int) where {T}; return Holder{T}(value); end)), "function Holder(value::T, count::Int)::Holder{T} where {T}\n")
        @test !occursin("::Holder{T}", first(split(write_holder(:(function Holder(value::T, count::Int) where {T}; count > 1 && return Holder{Any}(value); return Holder{T}(value); end)), "\n")))
        early = only(find_indices(:measure_early)); before = SAMPLE.definitions[early]
        @test write_other_form!(SAMPLE, early, "a path reads get_size before it has a value") && SAMPLE.definitions[early].forms == Set([:early_name, make_early_form("get_size")])
        SAMPLE.definitions[early] = before
        @test occursin("    left = (size, name)\n    temporary_1 = is_value_before(other, left)\n", write_with_form(:is_rank_after, :tuple_order)) && occursin("is_value_before(other, left)\n", write_with_form(:is_rank_after, :open_call))
        @test find_message_kind("`>` needs two numbers, it gets Tuple{Int,String} and Tuple{Int,String}") === :tuple_order && find_message_kind("`<` needs two numbers, it gets String and String") === :tuple_order
        @test find_message_kind("`<` needs two numbers, it gets Int and String") !== :tuple_order && occursin("is_value_before(other, left)", convert_definition(SAMPLE.names, get_sample(:is_after).definition, Set([:tuple_order])).text)
        write_order(forms...) = [convert_definition(SAMPLE.names, SAMPLE.definitions[index].definition, Set{Symbol}(forms)).text for index in find_indices(:isless)]
        @test any(text -> occursin("return isless((a.year, a.month), (b.year, b.month))\n", text), write_order())
        @test any(text -> occursin("return (cmp((a.year, a.month), (b.year, b.month)) < 0)\n", text), write_order(:older_forms))
        # A variable with values of two types keeps the text of Julia, because Leia gives it the wider type. So a message about it asks for no other form.
        program = convert_program(SAMPLE_RULES, SMALL_LIBRARY, "forms")
        for (name, message) in (:build_chain => "chain is ChainEnd, ChainLink(Int, ChainEnd) gives ChainLink", :count_chosen => "chosen is Vector{Any}, Int[1] gives Vector{Int}",
                :describe_growth => "temporary_1 is Vector{Int}, the value gives Bool; write temporary_1::Any = …", :count_by_branch => "part is Int, (length(text) / 2) gives Float64",
                :count_steps_to => "at is Vector, find_next_number(Vector, Any) gives Union{Nothing,Vector{Int}}")
            place = only(findall(converted -> converted.thing !== nothing && converted.thing[2] === name, program.definitions))
            for definition in (program.definitions[place], get_older_sample(name, program))
                program.definitions[place] = definition
                @test find_message_kind(message) === :type_of_variable && !write_other_form!(program, place, message) && !occursin("open_value", definition.text)
            end
        end
        @test occursin("    count = 0\n    chain = ChainEnd()\n", get_sample(:build_chain, program).text) && occursin("count, at = (0, [numbers[1]])\n", get_sample(:count_steps_to, program).text)
        # The value of an `&&` is a list or `false`.
        @test occursin("    if (length(items) < 2)\n        push!(items, item)\n        temporary_1 = items\n    else\n        temporary_1 = false\n    end\n", get_older_sample(:describe_growth, program).text)
        # A text behind the first list of a `zip` gives its letters.
        place = only(findall(converted -> converted.thing !== nothing && converted.thing[2] === :has_same_letters, program.definitions))
        @test write_other_form!(program, place, "`zip` needs a value of an exact type, other gives AbstractString; test it with `isa` first") &&
            occursin("in zip(text, collect(other))\n", program.definitions[place].text)
        # One answer names two forms for one method, and the method gets both in this round, also when the first message asks for no other form.
        program = convert_program(SAMPLE_RULES, SMALL_LIBRARY, "forms")
        place = only(findall(converted -> converted.thing !== nothing && converted.thing[2] === :has_same_letters, program.definitions))
        messages = Dict(place => ["there is no function or struct count", "`zip` needs a value of an exact type, other gives AbstractString; test it with `isa` first",
            "has_same_letters(AbstractString, AbstractString) calls itself and has no written result type"])
        @test write_other_forms!(program, [place], Set(place), messages) == Set(place)
        @test occursin("in zip(text, collect(other))\n", program.definitions[place].text) && occursin(")::Bool\n", program.definitions[place].text)
        # Leia decides about a union as a value.
        form = :(measure() = Union{Nothing, Label})
        wide = convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing))
        @test wide.text == "function measure()\n    return Union{Nothing,Label}\nend" && isempty(wide.reasons)
        @test occursin("(((a, b)::Tuple{Int,Int}, c) -> ((a * b) + c))", get_sample(:take_apart).text)
        @test occursin(r"function weigh_pair\(factor::Int, (\w+)::Tuple\{Int,Int\} = \(factor, 2\)\).*\n    a, b = \1\n", get_sample(:weigh_pair).text)
        @test occursin("corner::@NamedTuple{x::Int,y::Int}", get_sample(:get_corner).text)
        # A call that always throws stands behind `return`. In the older form, a line behind it stops too.
        @test occursin("        return stop_first(\"small\")\n", get_sample(:stop_or_give).text) && occursin("stop_first(\"small\")\n        error(", get_older_sample(:stop_or_give).text)
        @test compute_slot(only(converted for converted in SAMPLE.definitions if startswith(converted.text, "function (box::Box)("))) == "(::Box)(Int)"
        # An enumeration is a struct with its number, and each value is a constant. Julia counts the numbers.
        @test get_sample(:LampState).text == "struct LampState\n    number::UInt8\nend"
        @test [get_sample(name).text for name in (:lamp_on, :lamp_broken)] == [string("const ", name, " = LampState(UInt8(", number, "))") for (name, number) in ("lamp_on" => 4, "lamp_broken" => 5)]
        @test all(name -> is_accepted(get_sample(name)), (:lamp_off, :lamp_on, :lamp_broken))
        @test occursin("if (lamp.state === lamp_broken)\n        return lamp_broken\n", get_sample(:press_switch!).text) && ConverterModule.write_source_form(SAMPLE.names, get_sample(:press_switch!)).state === :source
        @test [converted.text for converted in SAMPLE.definitions if occursin("value::LampState)", converted.text)] ==
            [string("function Base.", name, "(io::IO, value::LampState)\n    if (value.number == UInt8(0))\n        print(io, \"lamp_off\")\n    elseif (value.number == UInt8(4))\n        print(io, \"lamp_on\")\n",
                "    elseif (value.number == UInt8(5))\n        print(io, \"lamp_broken\")\n    end\n    return nothing\nend") for name in ("print", "show")] ∪
            ["function Base.Int(value::LampState)\n    return Int(value.number)\nend"]
        # A keyword with the name of a function of the language keeps it in the method and in each call.
        @test all(name -> ConverterModule.write_source_form(SAMPLE.names, get_sample(name)).state === :source, (:repeat_letter, :repeat_twice))
        # A keyword of a local function keeps its name, also when the method calls a function with this name.
        @test occursin("take(; sort = 1)", get_sample(:add_in_order).text) && occursin("take(; sort = 2)", get_sample(:add_in_order).text)
        # The empty union is below each type, and it is none of them.
        for (type, text) in ((AbstractVector, "AbstractVector"), (AbstractVector{Int}, "AbstractVector{Int}"), (AbstractVector{<:Integer}, "AbstractVector{<:Integer}"), (Vector{Any}, "Vector{Any}"))
            conversion = Conversion(SAMPLE.names, SampleProgram)
            @test write_type_value!(conversion, type) == text && write_supertype!(conversion, type) == text && isempty(conversion.reasons)
        end
        @test (conversion = Conversion(SAMPLE.names, SampleProgram); write_type_value!(conversion, AbstractMatrix{Int}) == "AbstractMatrix{Int}" && isempty(conversion.reasons))
        @test (conversion = Conversion(COUNTED_SAMPLE.names, SampleProgram); write_type_value!(conversion, Matrix{Int}); keys(conversion.reasons) == Set([Reason(:library_type, "Array with 2 dimensions")]))
        @test (conversion = Conversion(SAMPLE.names, SampleProgram); write_type_value!(conversion, Union{}) == "Union{}" && isempty(conversion.reasons))
        @test get_sample(:get_empty_type).text == "function get_empty_type()\n    return Union{}\nend" && any(index -> startswith(SAMPLE.definitions[index].text, "function make_seed(::Type{Union{}})"), find_indices(:make_seed))
        # An atomic field and a write of it stay. A read is a plain one in the converted text, and the text of the source keeps its mark. A change of a field takes no call.
        @test get_sample(:Turn).text == "mutable struct Turn\n    @atomic name::String\n    @atomic count::Int\nend"
        @test get_sample(:give_turn!).text == """
            function give_turn!(turn::Turn, name::String)
                before = turn.name
                @atomic turn.name = name
                return string(before, turn.name)
            end"""
        @test occursin("    before = @atomic turn.name\n    @atomic turn.name = name\n    return string(before, (@atomic turn.name))\n", ConverterModule.write_source_form(SAMPLE.names, get_sample(:give_turn!)).text)
        @test collect(keys(get_sample(:add_turn!).reasons)) == [Reason(:task, "@atomic")]
        # Leia has the `convert` of Julia, also with methods of the program.
        @test occursin("holder.value = convert(T, value)\n", get_sample(:change_value!).text) && occursin("return convert(Float64, number)\n", get_sample(:get_real).text)
        @test occursin("return convert(Vector{Shape}, shapes)\n", get_sample(:get_shapes).text)
        @test occursin("return convert(Label, text)\n", get_sample(:make_label).text) && startswith(get_sample(:convert).text, "function Base.convert(::Type{Label}, text::String)")
        @test occursin("return convert(typeof(", get_sample(:convert_part).text) && occursin(r"return get\(Dict\(\[.*\"S\".*\"M\".*\"L\"\)\]\), size, \"\?\"\)\n", get_sample(:name_size, COUNTED_SAMPLE).text)
        # A docstring in the code of a macro leaves the function, and a method of the type of a function is one of the function.
        @test get_sample(:double_square).definition.macro_name === Symbol("@define_power")
        # A constant with a hidden name has the number of the loaded module, and a name of its own in Leia.
        limits = [only(need.thing[2] for need in get_sample(name).needs if occursin("limit", string(need.thing[2]))) for name in (:get_lower_limit, :get_upper_limit)]
        @test [getglobal(SampleProgram, name) for name in limits] == [3, 8] && allunique(get_name(SAMPLE.names, (SampleProgram, name)) for name in limits)
        @test isempty(get_sample(:get_lower_limit).reasons)
        @test count(converted -> converted.definition.kind === :method, SAMPLE.definitions[find_indices(:apply_power)]) == 1
        @test occursin("return \"$(pkgversion(Test))\"", get_sample(:get_package_version).text) && !is_accepted(get_sample(:get_lost_version))
        @test length(find_indices(:count_versions)) == 1 && get_sample(:count_versions).definition.macro_name === nothing
        power = SAMPLE.definitions[find_indices(:has_power)[2]]
        @test startswith(power.text, "function has_power(::typeof(double_square))\n") && isempty(power.reasons) && Need((SAMPLE_RULES.packages[1], :double_square), -1) in power.needs
        @test [split(SAMPLE.definitions[index].text, "\n")[1] for index in find_indices(:plan_count)] == ["function plan_count(::typeof(double_square), number::Int; more = 0)",
            "function plan_count(::typeof(count_versions), number::Int, others::Int...)", "function plan_count(::typeof(count_versions), ::Nothing; keywords...)"]
        plans = get_sample(:list_plans)
        @test all(part -> occursin(part, plans.text), ("plan_count(double_square, number; more = 1)", "plan_count(count_versions, number, 5, 6)", "plan_count(count_versions, nothing)"))
        @test isempty(plans.reasons) && Need((SampleProgram, :count_versions), -1) in plans.needs
        @test isempty(find_lost_names(SAMPLE.names, SAMPLE.definitions))
        @test only(find_lost_names(SAMPLE.names, filter(converted -> converted.thing === nothing || converted.thing[2] !== :lamp_on, SAMPLE.definitions))) ==
            "no definition gives the name Main.SampleProgram.lamp_on, which SampleForms.jl:$(get_sample(:press_switch!).definition.line) needs"
        # The second forms, which an answer of Leia asks for.
        convert_again(name, form) = convert_definition(SAMPLE.names, get_sample(name).definition, Set([form])).text
        @test startswith(convert_again(:count_even, :result_type), "function count_even(n::Int)::String\n")
        @test startswith(convert_again(:find_shape, :result_type), string("function ", ConverterModule.get_name(SAMPLE.names, (SampleProgram, :find_shape)), "(size::Int)::Union{Nothing,Box,Label}\n"))
        @test startswith(convert_again(:apply, :result_type), "function apply(action::Function, value)::Any\n")
        # No code can name the type of a closure.
        @test startswith(convert_again(:choose_kind, :result_type), "function choose_kind(name::Symbol)::Any\n")
        @test startswith(convert_again(:make_shrinker, :result_type), "function make_shrinker(size::Int)::Function\n")
        # A constructor that gives values of more than one type gets the struct as its result.
        @test occursin("function Tile(key, shape)::Tile\n", convert_again(:Tile, :result_type))
        # The name `OpenDrawer` is `Drawer{Int, Any}`, so Julia gets the question for this type. The struct `Drawer` has no method with three arguments.
        form = :(function OpenDrawer(key::Int, first_item, last_item); return OpenDrawer(key); end)
        @test occursin(")::Drawer{Int,Any}\n", convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing), Set([:result_type])).text)
        form = :(Base.hash(box::Box, start::UInt) = error("no text"))
        @test startswith(convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing), Set([:result_type])).text, "function Base.hash(box::Box, start::UInt)::UInt64\n")
        @test occursin("a = value[1]\n    b = value[2]\n", convert_again(:take_open, :by_index))
        @test occursin("for temporary_1 in values\n        a = temporary_1[1]\n        b = temporary_1[2]\n", convert_again(:sum_pairs, :by_index))
        program = convert_program(SAMPLE_RULES, LIBRARY, "forms")
        index = only(find_indices(:count_odd, program))
        message = "count_odd(Int) calls itself through count_even(Int), and none of them has a written result type"
        @test !write_other_form!(program, index, message, Set([Set([:result_type])]))          # an earlier message of the same answer tried this form
        @test write_other_form!(program, index, message) && program.definitions[index].forms == Set([:result_type])
        @test !write_other_form!(program, index, message)                  # Leia refuses the second form too
        # The type that Julia finds for a result can be too exact for Leia, and then the result is open.
        @test find_message_kind("a part with the type @NamedTuple{size::Vector} in the type of a tuple with names is not in the language yet; write `Any`") === :named_tuple_part
        message = "the result of count_odd(Int) is String, count_even(Int) gives Any"
        @test write_other_form!(program, index, message) && occursin("function count_odd(n::Int)::Any\n", program.definitions[index].text) && !write_other_form!(program, index, message)
        @test !write_other_form!(program, only(find_indices(:count_even, program)), "another message")
        # Julia knows the type of a rule with two loops whose variables are open, so an empty list keeps this type.
        @test occursin("temporary_1 = Tuple{Any,Any}[]\n", get_older_sample(:count_known_places).text) && occursin("known = narrow_list(temporary_1)\n", get_older_sample(:count_known_places).text)
        # A round with a large program writes a line, and a small one writes none.
        @test occursin(r"^\d\d:\d\d:\d\d round 2: 31009 definitions asked, 177 refused, 40 s\n$", sprint(ConverterModule.write_round_line, 2, 31009, 177, 39.6)) && sprint(ConverterModule.write_round_line, 1, 20, 0, 0.1) == ""
        # Leia names one method of a circle, and each method of the function that calls the function gets the form.
        indices = find_indices(:find_number, program); refused = Set(indices[2])
        errors = Dict(indices[2] => ["find_number(Vector{Any}) calls itself and has no written result type"])
        @test write_other_forms!(program, collect(eachindex(program.definitions)), refused, errors) == Set(indices[2:3])
        @test [program.definitions[index].forms for index in indices] == [Set(), Set([:result_type]), Set([:result_type])]
        # A method that comes back to its function through one helper, two helpers or a struct gets the form too. A method whose helper does not come back gets none.
        depths = find_indices(:measure_depth, program); all_indices = collect(eachindex(program.definitions))
        @test find_circle_methods(program, all_indices, [program.definitions[depths[1]].thing]) == depths[2:4]
        depth_errors = Dict(depths[2] => ["measure_depth(Vector{Any}) calls itself through add_level(Any), and none of them has a written result type"])
        @test write_other_forms!(program, all_indices, Set(depths[2]), depth_errors) == Set(depths[2:4])
        @test [:result_type in program.definitions[index].forms for index in depths] == [false, true, true, true, false]
        # A function on the way gets no form when no message names it.
        @test all(name -> isempty(program.definitions[only(find_indices(name, program))].forms), (:add_level, :add_two_levels, :find_text_depth))
        # With no other form left, the method leaves the form of its source.
        @test write_other_forms!(program, indices, refused, errors) == refused && :converted_text in program.definitions[indices[2]].forms
        while !isempty(write_other_forms!(program, indices, refused, errors)); end
        # The same is true for the methods that the program gives a function of the library, when one calls itself or two call each other.
        for circle in ("and has no written result type", "through ==(Wrapped, Any), and none of them has a written result type")
            program = convert_program(SAMPLE_RULES, LIBRARY, "forms")
            indices = find_indices(:(==), program); calling = filter(index -> calls_own_function(program.definitions[index]), indices)
            errors = Dict(calling[1] => [string("==(Wrapped, Wrapped) calls itself ", circle)])
            @test length(calling) > 1 && write_other_forms!(program, collect(eachindex(program.definitions)), Set(calling[1]), errors) == Set(calling)
            @test all(index -> occursin(")::Bool\n", program.definitions[index].text), calling)
        end
        # A macro can write the function of such a call with its module.
        convert_crowd(form) = convert_definition(program.names, Definition(:method, SampleProgram, "", 1, form, form, nothing))
        @test calls_own_function(convert_crowd(:(Base.length(crowd::Crowd) = Base.length(Base.getproperty(crowd, :members)))))
        @test !calls_own_function(convert_crowd(:(Base.length(crowd::Crowd) = Base.lastindex(Base.getproperty(crowd, :members)))))
        # The question is answered for each function and each struct at the same time, also when a method belongs to a value that is called and has no function.
        @test find_circle_methods(program, all_indices, Set(definition.thing for definition in program.definitions)) isa Vector{Int}
        # A call names a keyword, so the keyword has the name of the source in each form, also when the language has a function with this name.
        form = :(copy_crowd(crowd; copy::Bool = false) = copy ? crowd.members : crowd)
        @test all(forms -> occursin("(crowd; copy::Bool = false)\n", convert_definition(program.names, Definition(:method, SampleProgram, "", 1, form, form, nothing), forms).text), (Set{Symbol}(), Set([:older_forms]), Set([:other_names])))
        # A definition with an error waits for the next answer when it needs the changed method through a method without an error. The others go away.
        # The definitions of these programs have no other form left, so each refusal counts at once.
        function convert_last_forms()
            program = convert_program(SAMPLE_RULES, LIBRARY, "forms")
            foreach(definition -> union!(definition.forms, (:loop_lists, :older_forms, :converted_text, :plain_text)), program.definitions)
            place = only(find_indices(:count_even, program))
            program.definitions[place] = convert_definition(program.names, program.definitions[place].definition, program.definitions[place].forms)
            return program
        end
        mktempdir() do folder
            program = convert_last_forms()
            errors = [("find_number(Vector{Any})", "find_number(Vector{Any}) calls itself and has no written result type"), ("double_number(Vector{Any})", "`*` needs two numbers"),
                      ("count_even(Int)", "`*` needs two numbers"), ("iterate(Flatten)", "iterate(Flatten) calls itself through find_number(Vector{Any}), and none of them has a written result type")]
            entries = join((string("{\"slot\": \"", slot, "\", \"line\": 1, \"message\": \"", message, "\"}") for (slot, message) in errors), ", ")
            write(joinpath(folder, "answer-1"), "{\"program\": 1, \"errors\": [$entries]}"); write(joinpath(folder, "answer-2"), "{\"program\": 2, \"errors\": []}")
            command = joinpath(folder, "leia")
            write(command, """
                #!/bin/sh
                cd "$folder"
                [ "\$1" = show ] && { printf '# program 0, groups: library.leia\\n\\n# group library.leia\\n'; exit; }
                [ "\$1" = set ] || { echo "\$*" >> branches; echo '{"program": 0}'; exit; }
                cat > text; echo "\$*" >> requests; cat answer-\$(wc -l < requests)
                """)
            chmod(command, 0o755)
            sent = [find_indices(:Envelope, program); find_indices(:find_number, program); find_indices(:get_number, program); find_indices(:double_number, program); find_indices(:count_even, program)]
            answer = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[])
            kept, _ = judge_definitions!(answer, program, sent, sent, TrialProgram(command, "main", 0); keeps_refused = false)
            @test kept == sort!(setdiff(sent, find_indices(:count_even, program)))
            # Only the last answer says which errors have no definition of the program. The error of the library in the first answer went away.
            @test isempty(answer.lost)
            lost = ["iterate(Flatten): an old error"]
            @test isempty(ConverterModule.find_errors!(Returns(false), lost, program, sent, [], [Dict("slot" => "iterate(Zip)", "message" => "a new error")])) && lost == ["iterate(Zip): a new error"]
            # Each request has the next form of the whole branch, with the text of the start branch behind it.
            @test readlines(joinpath(folder, "requests")) == ["set converter-trial --from $number --whole --numbers-of converter --all" for number in (0, 1)]
            @test startswith(read(joinpath(folder, "text"), String), "# group ") && endswith(read(joinpath(folder, "text"), String), "\n\n# group library.leia\n")
            # With `stops`, a refused method gets a body that only stops. A method with an error that needs it waits, and keeps its own body when its error goes away.
            program = convert_last_forms(); rm(joinpath(folder, "requests"))
            wrong, caller = only(find_indices(:get_number, program)), only(find_indices(:double_number, program)); old_text = program.definitions[caller].text
            entries = join((string("{\"slot\": \"", compute_slot(program.definitions[index]), "\", \"line\": 1, \"message\": \"`*` needs two numbers\"}") for index in (caller, wrong)), ", ")
            write(joinpath(folder, "answer-1"), "{\"program\": 1, \"errors\": [$entries]}")
            answer = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[]); own = program.definitions[wrong]
            kept, _ = judge_definitions!(answer, program, sent, sent, TrialProgram(command, "main", 0); keeps_refused = false, stops = true)
            @test kept == sort(sent) && program.definitions[caller].text == old_text && answer.stopping_methods == Dict(wrong => LeiaVerdict(:refused, "`*` needs two numbers"))
            @test endswith(program.definitions[wrong].text, "::Int\n    stop_at_missing_form(\"the program has no text for SampleProgram.get_number(values::Vector{Any})\")\nend")
            # After the last question, the refused method gets its own body one more time. A method that the converter itself refuses keeps the other body.
            table = only(find_indices(:count_even, program)); answer.stopping_methods[table] = LeiaVerdict(:refused, "no text")
            refused = ConvertedDefinition(program.definitions[table].definition, nothing, 1:1, "", Dict(Reason(:code_as_value, "") => 1), Set{Need}(), Set{Symbol}())
            stopping = write_stopping_method(program, table); answer.own_definitions[table] = refused; program.definitions[table] = stopping
            @test restore_stopped_methods!(answer, program) == [wrong] && program.definitions[wrong] === own && !(:stopping_body in own.forms)
            @test program.definitions[table] === stopping && collect(keys(answer.stopping_methods)) == [table] && collect(keys(answer.own_definitions)) == [table]
            # Only the caller waits, and it does not wait for itself. So at least one method of each round does not wait.
            @test find_waiting_callers(program, sent, Set([caller, wrong])) == Set([caller]) && isempty(find_waiting_callers(program, sent, Set([caller])))
            # A method that Leia accepts alone comes back, and then the next pass gives a method back that needs it. The method that the converter refuses is not in a request.
            foreach(index -> stop_method!(answer, program, index, LeiaVerdict(:refused, "`*` needs two numbers")), (caller, wrong)); rm(joinpath(folder, "requests"))
            refusal(index) = "{\"program\": 3, \"errors\": [{\"slot\": \"$(compute_slot(program.definitions[index]))\", \"message\": \"`*` needs two numbers\"}]}"
            first_one, second_one = minmax(caller, wrong); accepted = "{\"program\": 4, \"errors\": []}"
            foreach(((number, text),) -> write(joinpath(folder, "answer-$number"), text), enumerate([refusal(first_one), accepted, accepted]))
            trial = TrialProgram(command, "main", 2); foreach(name -> rm(joinpath(folder, name); force = true), ("requests", "branches"))
            @test restore_accepted_methods!(answer, program, trial) == [first_one, second_one] && program.definitions[wrong] === own && program.definitions[caller].text == old_text
            @test collect(keys(answer.stopping_methods)) == [table] && trial.number == 0 && readlines(joinpath(folder, "requests")) == ["set converter-method-$number --from 0 --all" for number in 1:3]
            # Each text goes into a new branch. The next one starts from it only after an answer without an error, and at the end the trial branch takes the last one.
            @test readlines(joinpath(folder, "branches")) == ["branch converter-method-1 converter-trial", "delete-branch converter-method-1", "branch converter-method-2 converter-trial",
                "branch converter-method-3 converter-method-2", "delete-branch converter-method-2", "delete-branch converter-trial", "branch converter-trial converter-method-3", "delete-branch converter-method-3"]
            # A method that Leia refuses alone too keeps the body that only stops, and the trial branch does not change.
            stop_method!(answer, program, wrong, LeiaVerdict(:refused, "`*` needs two numbers")); write(joinpath(folder, "answer-4"), refusal(wrong)); rm(joinpath(folder, "branches"))
            @test isempty(restore_accepted_methods!(answer, program, trial)) && :stopping_body in program.definitions[wrong].forms && haskey(answer.stopping_methods, wrong)
            @test readlines(joinpath(folder, "branches")) == ["branch converter-method-4 converter-trial", "delete-branch converter-method-4"]
            # The error of a round that changes nothing names the methods.
            @test join_refused_names(program, Dict(wrong => "`*` needs two numbers")) == "SampleProgram.get_number(values::Vector{Any}): `*` needs two numbers"
            # A caller whose message names a form or a name that Leia does not have does not wait for the method that it calls. The name of a
            # definition can come back, so a message about it waits.
            for message in ("a type as a value is not in the language yet: step 4", "there is no variable or constant LIMIT", "there is no function or struct deserialize", "there is no variable or constant find_number")
                other = convert_last_forms(); rm(joinpath(folder, "requests"))
                texts = (caller => message, wrong => "`*` needs two numbers")
                entries = join((string("{\"slot\": \"", compute_slot(other.definitions[index]), "\", \"line\": 1, \"message\": \"", text, "\"}") for (index, text) in texts), ", ")
                write(joinpath(folder, "answer-1"), "{\"program\": 1, \"errors\": [$entries]}"); both = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[])
                judge_definitions!(both, other, sent, sent, TrialProgram(command, "main", 0); keeps_refused = false, stops = true)
                @test both.stopping_methods == Dict(wrong => LeiaVerdict(:refused, "`*` needs two numbers"), (caller => LeiaVerdict(startswith(message, "there") ? :unknown : :refused, message) for _ in 1:!endswith(message, "find_number"))...)
            end
            # A name that the text itself gives is not missing.
            text = "function measure(values)\n    get_width(value)::Any = value\n    function get_height(value)\n        return deserialize(value)\n    end\n    width::Any = 1\n    COUNTS[1] = 2\nend"
            @test [is_lasting_message("there is no variable or constant $name", text, Set(["LIMIT"])) for name in ("get_width", "get_height", "width", "LIMIT", "get", "deserialize", "COUNTS")] == [false, false, false, false, true, true, true]
            @test !is_lasting_message("`*` needs two numbers", text, Set{String}())
        end
        # A method with a gap that the rules name stops before Leia gets the program, although the converter has a text for it. Leia never gives it its own text again.
        make_rules(gaps) = ProgramRules((field === :known_gaps ? gaps : getfield(SAMPLE_RULES, field) for field in fieldnames(ProgramRules))...)
        name = "SampleProgram.get_number(values::Vector{Any})"
        program = convert_program(make_rules(["706" => [name]]), LIBRARY); answer = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[])
        place = only(find_indices(:get_number, program)); own = program.definitions[place]
        @test collect(keys(own.reasons)) == [Reason(:known_gap, "706")] && own.text == SAMPLE.definitions[only(find_indices(:get_number, SAMPLE))].text
        stop_unconverted_methods!(answer, program)
        @test endswith(program.definitions[place].text, "\n    stop_at_missing_form(\"the program has no text for $name\")\nend") && answer.own_definitions[place] === own
        @test answer.stopping_methods[place] == LeiaVerdict(:refused, "a form that Leia does not have yet, as the rules say: `706`") && isempty(restore_stopped_methods!(answer, program))
        @test_throws "the program does not have them: SampleProgram.get_letter(x)" convert_program(make_rules(["706" => [name, "SampleProgram.get_letter(x)"]]), LIBRARY)
        # A constant can not stop, so its value gets the exact type. A constant whose text has no such type is an error.
        program = convert_program(make_rules(["an open type" => ["SampleProgram.NUMBER_COUPLE"]]), LIBRARY); couple = program.definitions[only(find_indices(:NUMBER_COUPLE, program))]
        @test is_accepted(couple) && startswith(couple.text, "const NUMBER_COUPLE::Couple{Int,String} = (Couple(1, \"one\")::Couple{Int,String}")
        @test_throws "no exact type changes its text" convert_program(make_rules(["an open type" => ["SampleProgram.LIMIT"]]), LIBRARY)
        # A constant without a text and without a value that a text can give: each method that reads it stops before Leia gets the program, and never gets its own text again.
        program = convert_program(SAMPLE_RULES, LIBRARY); answer = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[])
        place = only(find_indices(:LIMIT, program)); old = program.definitions[place]
        program.definitions[place] = ConvertedDefinition(old.definition, old.thing, old.counts, old.text, Dict(Reason(:computed_constant, "") => 1), old.needs, old.forms)
        reads_limit(converted) = is_accepted(converted) && any(need -> need.thing == old.thing, converted.needs)
        readers = findall(converted -> reads_limit(converted) && !haskey(program.names.tests, converted.thing), program.definitions)
        stop_unconverted_methods!(answer, program)
        @test length(readers) > 1 && count(reads_limit, program.definitions) >= length(readers)
        stop_users_of_lost_names!(answer, program)
        @test old.thing in program.names.lost_things && !any(reads_limit, program.definitions) && isempty(restore_stopped_methods!(answer, program))
        @test all(index -> is_accepted(program.definitions[index]) && occursin("stop_at_missing_form(", program.definitions[index].text), readers)
        @test all(index -> occursin("a name that no definition of the program gives: `LIMIT`", answer.stopping_methods[index].message), readers)
        # A method that the converter refuses gets the same body. A test keeps its own one, and so does a method whose head has no form.
        program = convert_program(SAMPLE_RULES, LIBRARY); answer = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[])
        refused = findall(converted -> !is_accepted(converted), program.definitions)
        stop_unconverted_methods!(answer, program)
        @test !isempty(answer.stopping_methods) && issubset(keys(answer.stopping_methods), refused) && all(index -> is_accepted(program.definitions[index]) && occursin(r"    stop_at_missing_form\(\"(the program has no text for |no method of )", program.definitions[index].text), keys(answer.stopping_methods))
        @test all(index -> program.definitions[index].definition.kind !== :method || !isempty(program.definitions[index].reasons), setdiff(refused, keys(answer.stopping_methods)))
        # A function without a method has one that stops, so a caller has a method to call.
        @test only(converted.text for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === :measure_from_outside) == "function measure_from_outside(value::Never, values...)::Any\n    stop_at_missing_form(\"no method of measure_from_outside is in the program\")\nend"
        # Such a body of a method that gives a type has the result type `Any`, because Leia has no call of a value with the type `Type`.
        # Each default value of such a method stops too, because no run uses it and Leia can refuse it. When Leia refuses the text of the stop, the method has no other one. The first verdict stays.
        size_method = only(find_indices(:get_mark_size, program)); own_text = program.definitions[size_method]; first_verdict = LeiaVerdict(:refused, "a wrong body")
        @test stop_method!(answer, program, size_method, first_verdict) && startswith(program.definitions[size_method].text, "function get_mark_size(name; size = stop_call(\"the program has no text for ")
        @test endswith(split(program.definitions[size_method].text, '\n')[1], "temporary_1...)::Any") && !write_other_form!(program, size_method, "the keyword size needs Int, length(name) gives Any")
        @test answer.stopping_methods[size_method] === first_verdict && !stop_method!(answer, program, size_method, LeiaVerdict(:refused, "a wrong name"))
        program.definitions[size_method] = own_text; delete!(answer.stopping_methods, size_method); delete!(answer.own_definitions, size_method)
        # A keyword has no type in it, a type parameter that only a keyword used goes away, and a result type with `Type` in it is `Any`. A default value that the converter refuses stops too, so such a
        # method has a text and its callers do not stop.
        for (form, head) in (:(get_family(value, owner = SampleProgram) = owner) => "value, owner = STOP)::Any",
                :(get_family(value::Vector{T}, count::Int = 3; kind::Type{O} = Int, size::S) where {T, O, S <: Integer} = value) => "value::Vector{T}, count::Int = STOP; kind = STOP, size)::Any where {T}",
                :(get_family(value)::Union{Type{<:Integer}, Nothing} = nothing) => "value)::Any")
            push!(program.definitions, convert_definition(program.names, Definition(:method, SampleProgram, "", 1, form, form, nothing))); place = lastindex(program.definitions)
            @test stop_method!(answer, program, place, first_verdict) && replace(split(program.definitions[place].text, '\n')[1], r"^function \w+\(" => "", r"stop_call\(\"(\\.|[^\"])*\"\)" => "STOP") == head
            pop!(program.definitions); delete!(answer.stopping_methods, place); delete!(answer.own_definitions, place)
        end
        # The library of Leia can have a function with the name `get_family`. The function of the program then has a longer name.
        for name in (:get_family, :get_run_type)
            @test startswith(write_stopping_method(program, only(find_indices(name, program))).text, "function $(get_name(program.names, (SampleProgram, name)))(value)::Any\n    stop_at_missing_form(")
        end
        # A report about such a program has each method and each function with its own text and its own reasons.
        merge!(answer.verdicts, answer.stopping_methods)
        restore_own_texts!(answer, program)
        @test all(index -> program.definitions[index].text == SAMPLE.definitions[index].text && program.definitions[index].reasons == SAMPLE.definitions[index].reasons, keys(answer.stopping_methods))
        @test all(converted -> converted.thing === nothing || converted.thing[2] !== :measure_from_outside || !occursin("error(", converted.text), program.definitions)
        @test isempty(find_differences(program, answer))
        # A caller of a method of the program is blocked by it, also when the function belongs to the library and the call asks for it.
        own_isempty, caller = only(filter(index -> COUNTED_SAMPLE.definitions[index].thing == (Base, :isempty), eachindex(COUNTED_SAMPLE.definitions))), only(find_indices(:is_continuation, COUNTED_SAMPLE))
        @test isempty(find_blocked(COUNTED_SAMPLE, [caller], [own_isempty])) && find_blocked(COUNTED_SAMPLE, [caller], [own_isempty]; with_library = true) == Set(caller)
    end

    @testset "a block, an `if` and an assignment stay a value" begin
        contains_text(name, texts...) = (text = get_sample(name).text; isempty(filter(part -> !occursin(part, text), collect(texts))) || text)
        @test contains_text(:keep_variable, "    z = (x + ((x = 5; x) * 10))\n") === true
        @test contains_text(:shadow_let, "    y = (let x = (x + 1), z = x\n        y = (x + z)\n        (y * 2)\n    end)\n") === true
        @test contains_text(:find_divisor, "    value = (try\n        div(x, y)\n    catch\n        (-1)\n    end)\n") === true
        # A jump out of such a `try` stays a jump.
        @test contains_text(:add_readings, "        number = (try\n            if (text == \"stop\")\n                break\n", "    catch\n            continue\n        end)\n") === true
        @test contains_text(:count_row_marks, "add_row_marks(; start = 2, (is_short ? (count = 1,) : (;))...)") === true
        @test contains_text(:list_mixed_tags, "return [PlainTag(value), tag]\n") === true
        @test contains_text(:keep_place_order, "    counter.items[((note!(letters, \"f\", 2)::Int))] += (note!(letters, \"g\", 7)::Int)\n") === true
        # The small library has no `foldr`, so there this method gets the loop of the older forms.
        @test contains_text(:make_chain, LIBRARY === SMALL_LIBRARY ? "    while (place > 0)\n" : "return foldr(ChainLink, items; init = ChainEnd())\n") === true
        @test (:older_forms in get_sample(:make_chain).forms) == (LIBRARY === SMALL_LIBRARY)
        # When Leia refuses the text, the definition gets the older forms first, and then it leaves the form of its source.
        program = ConvertedProgram(SAMPLE.names, copy(SAMPLE.definitions), String[], nothing, SAMPLE.replacements)
        index = only(find_indices(:find_divisor)); forms = Set{Symbol}[]
        while ConverterModule.leave_new_form!(program, index, "a message of Leia"); push!(forms, copy(program.definitions[index].forms)); end
        @test forms == [Set([:older_forms]), Set([:older_forms, :converted_text]), Set([:older_forms, :converted_text, :plain_text])][1:length(forms)] && length(forms) >= 2
        @test program.definitions[index].text == get_older_sample(:find_divisor).text
        # The report counts the first message about the form that the definition left.
        @test any(((place, message),) -> endswith(place[1], "SampleForms.jl") && message == "a message of Leia", program.names.refused_forms)
        empty!(program.names.refused_forms)
    end

    @testset "the forms that Leia has stay" begin
        has_source(name) = ConverterModule.write_source_form(SAMPLE.names, get_sample(name)).state === :source
        has_older(name, text) = occursin(text, get_older_sample(name).text) || get_older_sample(name).text
        # The small library lacks what these methods call, so they get another form with it. Some of them stay but for a name, such as the one of a method that the library has too.
        @test LIBRARY === SMALL_LIBRARY || filter(!has_source, [:drop_value, :make_with_field, :make_chain, :join_backwards, :get_most, :get_most_of, :print_for_small_place, :list_filled_sizes, :list_row_sizes, :describe,
            :count_by_name, :name_size, :join_others, :split_key_words]) == []
        @test LIBRARY === SMALL_LIBRARY || occursin("return all(((place) -> (getfield(a, place) == getfield(b, place))), (1:fieldcount(typeof(a))))\n", get_sample(:have_equal_fields).text) &&
            occursin("return foldl(((sum, place) -> hash(getfield(value, place), sum)), (1:fieldcount(typeof(value))); init = seed)\n", get_sample(:hash_fields).text) &&
            occursin("return reduce(((text, other) -> string(text, \"/\", other)), texts; init = \"\")\n", get_sample(:join_texts).text)
        @test occursin("\n    return []\n", get_sample(:make_empty_list).text)
        @test filter(!has_source, [:pair_marks, :name_first_places, :find_same_mark, :list_mark_counts, :add_corners, :measure_corner, :indent_mark, :name_mark, :check_mark, :list_field_names, :find_wide_field,
            :is_whole_range, :add_unsigned, :round_share, :find_place, :list_line_lengths, :is_place_in_text, :set_mark_count!, :raise_items!, :write_mark_line, :make_small_letters, :list_all_parts,
            :count_marks_together, :give_one_always, :count_all_marks, :find_mark_place, :count_grid_marks, :sum_shares, :find_last_count, :read_mark]) == []
        # Two names on the left side of an assignment between brackets need brackets of their own.
        @test occursin("    if ((left, top) = split_corner(corner); ((left > 0) && (top > 0)))\n", get_sample(:measure_corner).text)
        # A Leia that refuses one of these texts gets the older form.
        @test has_older(:pair_marks, "    for (part, part_2) in zip(names, counts)\n        push!(temporary_1, (part, part_2))\n") === true
        @test has_older(:find_same_mark, "    for temporary_1 in enumerate(marks)\n        place, temporary_2 = temporary_1\n        name, count = temporary_2\n") === true
        @test has_older(:add_corners, "    temporary_1, temporary_2 = (first_corner, last_corner)\n    left, top = temporary_1\n") === true
        @test has_older(:indent_mark, "string(repeat(\" \", count), ") === true && has_older(:name_mark, "Symbol(string(name, \"_\", count))") === true
        @test has_older(:check_mark, "error(string(\"the count \", count, ") === true && has_older(:make_empty_list, "return Any[]\n") === true
        @test has_older(:add_unsigned, "function add_unsigned(count, step::UInt64)\n    return (UInt64(count) + step)\n") === true && has_older(:round_share, "round_to_digits(share, digits)") === true
        @test has_older(:list_line_lengths, "    for line in list_lines(text)\n") === true && has_older(:print_short, "context = IOContext(IOBuffer(), (:limit => true))") === true
        @test has_older(:set_mark_count!, "    counts[name] = count\n    return count\n") === true
        @test has_older(:write_mark_line, "add_counts(") === true && has_older(:make_small_letters, "String(copy(") === true
        @test has_older(:give_one_always, "map(Returns(1), names, counts)") === true && has_older(:count_all_marks, "function count_given(items)\n") === true
        @test has_older(:find_mark_place, " in enumerate(SIDE_NAMES)\n") === true && has_older(:count_grid_marks, "(grid::AbstractArray{<:Any,2})") === true
    end

    @testset "a list from a rule, a rule and a name for a type stay" begin
        has_text(name, text) = occursin(text, get_sample(name).text) || get_sample(name).text
        has_source(name) = ConverterModule.write_source_form(SAMPLE.names, get_sample(name)).state === :source
        get_source_text(name) = ConverterModule.write_source_form(SAMPLE.names, get_sample(name)).text
        @test has_text(:list_boxes, "    large = [box.width for box in boxes if (box.width > 1)]\n    names = String[string(\"n\", place) for place in ") === true
        @test has_text(:check_shelves, "return Any[check_shelf(shelf, type) for shelf in shelves for type in types]\n") === true && occursin("for type in types\n", get_older_sample(:check_shelves).text)
        # A rule stays an argument, also with a condition, with two loops and in front of `...`.
        @test has_text(:add_rule, "return sum(((box.width * 2) for box in boxes))\n") === true && has_source(:add_rule)
        @test has_text(:find_smallest_step, "return minimum(((other - item) for (item, other) in zip(items, others)))\n") === true && has_source(:find_smallest_step)
        @test has_text(:find_first_long, "return first((text for text in texts if (") === true && has_text(:count_halves, "return count_others(((size / 2) for size in sizes)...)\n") === true
        @test has_text(:find_other_letter, "return only((letter for text in texts for letter in text if (letter != 'a')))\n") === true && has_source(:find_other_letter)
        # A refused definition gets a loop for each list first. Such a list has the type that Julia finds.
        program = ConvertedProgram(SAMPLE.names, copy(SAMPLE.definitions), String[], nothing, SAMPLE.replacements)
        index = only(find_indices(:check_shelves))
        @test ConverterModule.leave_new_form!(program, index, "a message of Leia") && program.definitions[index].forms == Set([:loop_lists]) && occursin("    for shelf in shelves\n", program.definitions[index].text)
        empty!(program.names.refused_forms)
        # The program has the constant, and each type names it. A slot of Leia names the constant too.
        @test get_sample(:OpenDrawer).text == "const OpenDrawer = Drawer{Int,Any}" && has_source(:OpenDrawer) && has_source(:Places)
        @test has_text(:make_crate, "return SecondName(size, \"crate\")\n") === true && has_text(:find_crate_type, "return (is_label ? SecondName : Box)\n") === true
        @test occursin("return Label(size, \"crate\")\n", get_older_sample(:make_crate).text) && all(has_source, (:is_label_or_box, :find_crate_type, :make_crate, :describe_crate))
        @test has_text(:sum_crates, "function sum_crates(crates::Vector{SecondName})\n") === true && has_text(:make_crates, "return SecondName[SecondName(size, \"crate\") for size in sizes]\n") === true
        # A text with the constant has the type, so no abstract type stands for it.
        others = filter(index -> SAMPLE.definitions[index].thing != (SampleProgram, :SecondName), eachindex(SAMPLE.definitions))
        @test !((SampleProgram, :SecondName) in ConverterModule.find_missing_types(SAMPLE, collect(eachindex(SAMPLE.definitions))))
        @test (SampleProgram, :SecondName) in ConverterModule.find_missing_types(SAMPLE, others)
        # A loop with an unused variable, a tuple with short names, `Tuple(rule)` and a choice in a choice stay.
        @test has_text(:describe_crate, "    for _ in 1:count\n") === true && has_text(:describe_crate, "Tuple(((size + 1) for size in (total, count)))") === true
        @test has_text(:describe_crate, "((total > 9) ? \"large\" : ((total > 3) ? \"middle\" : \"small\")))\n") === true
        # A function or a second name of Julia stays when the library has it.
        mktempdir() do folder
            write(joinpath(folder, "numbers"), "")
            write(joinpath(folder, "names.leia"), "const UInt₁ = UInt64\n\nfunction isnothing₂(value)\n    return value === nothing\nend\n\nfunction error₃(parts...)\n    error(string(parts...))\nend\n\n" *
                "function Symbol₄(parts...)\n    return Symbol(string(parts...))\nend\n\nfunction in₅(items)\n    return (item) -> item in items\nend\n\nfunction Base.vcat(first, second)\n    return first\nend\n\nfunction Base.typed_vcat(::Type{T}, first, second) where {T}\n    return first\nend\n\n" *
                "function Base._get_dotted_item(items, shape, place::Int)\n    return items[place]\nend\n\nfunction Base._assign_dotted!(items, value)\n    return items\nend\n")
            old, new = ProgramNames(SAMPLE_RULES, SMALL_LIBRARY), ProgramNames(SAMPLE_RULES, read_library_files(folder))
            for (form, short, long) in [(:(has_name(name) = isnothing(name)), "isnothing(name)", "(name === nothing)"), (:(find_open(names) = filter(isnothing, names)), "filter(isnothing, names)", "(value) -> (value === nothing)"),
                    (:(stop_open(name) = error("no name ", name)), "error(\"no name \", name)", "error(string(\"no name \", name))"), (:(make_name(place) = Symbol("name", place)), "Symbol(\"name\", place)", "Symbol(string(\"name\", place))"),
                    (:(join_marks(marks, mark) = [marks; mark]), "return [marks; mark]\n", "collect_joined_items(Any[marks, mark])"), (:(join_sizes(sizes, size) = Int[sizes; size + 1]), "return Int[sizes; (size + 1)]\n", "append_part!("),
                    (:(keep_known(marks, known) = filter(in(known), marks)), "filter(in(known), marks)", "(item in fixed)"),
                    # A call with a dot and a change with a dot stay. The closure for one element stands before the lists when the converter writes no plain call for it.
                    (:(read_numbers(words) = tryparse.(Float64, words)), "return tryparse.(Float64, words)\n", "broadcast_values("),
                    (:(move_sides(left, right) = max.(0, left .- right)), "return max.(0, (left .- right))\n", "return broadcast_values(max, 0, broadcast_values("),
                    (:(measure_all(texts) = length.(texts)), "return length.(texts)\n", "return broadcast_to_type(Int, length, texts)\n"),
                    (:(turn_all(flags, sizes) = (.!flags, .-sizes)), "return ((.!(flags)), (.-(sizes)))\n", "broadcast_values("),
                    (:(find_known(names, known) = in.(names, Ref(known))), "return in.(names, ", "broadcast_values("),
                    (:(double_all(rule, items) = rule.((item -> 2item).(items))), "return rule.(((item) -> (2 * item)).(items))\n", "broadcast_values(rule, "),
                    (:(are_near(items, others, limit) = isapprox.(items, others; atol = limit())), "return isapprox.(items, others; atol = limit())\n", "atol = keyword"),
                    (:(add_to_all!(sizes) = (sizes .+= 1; sizes)), "    sizes .+= 1\n    return sizes\n", "write_point_values!(sizes, "),
                    (:(clear_places!(sizes, places) = (sizes[places] .= 0; sizes)), "    sizes[places] .= 0\n", "write_point_values!(sizes, places, 0)"),
                    (:(give_mark(mark::UInt) = UInt[mark]), "(mark::UInt)\n    return UInt[mark]", "(mark::UInt64)\n    return UInt64[mark]")]
                definition = Definition(:method, SampleProgram, "", 1, form, form, nothing)
                @test occursin(short, convert_definition(new, definition).text) && occursin(long, convert_definition(old, definition, Set([ConverterModule.OLDER_FORMS])).text)
            end
            # A method that a program adds to a function that the language calls itself has the name of the methods of the library, and a call has the plain name.
            form = :(Base.vcat(first::Box, second::Box) = vcat(first.width, second.width))
            @test occursin(r"^function Base\.vcat\(first::Box, second::Box\).*\n    return vcat\(first\.width, second\.width\)\nend"m, convert_definition(new, Definition(:method, SampleProgram, "", 1, form, form, nothing)).text)
        end
        # A name of C for a type stays, and the slot has the type that it means.
        @test has_text(:count_bytes, "function count_bytes(sizes::Vector{Cint}, limit::Csize_t)::Cint\n") === true && compute_slot(get_sample(:count_bytes)) == "count_bytes(Vector{Int32},UInt64)"
        @test has_source(:is_no_address) && compute_slot(get_sample(:is_no_address)) == "is_no_address(Ptr{Nothing},Vector{Ptr{Nothing}})"
        @test occursin("(address::Ptr{Nothing}, others::Vector{Ptr{Nothing}})", get_older_sample(:is_no_address).text)
        # A variable can have the name of a function of the language, and that of the variable of a loop. A name that a call needs gets another variable.
        @test all(has_source, (:measure_boxes, :describe_share)) && occursin("for box_2 in boxes\n        total = (total + box_2.width)\n    end\n    box = Box((total + length_2))\n    copy_2 =", get_older_sample(:measure_boxes).text)
        @test has_text(:sum_lengths, "    for length_2 in items\n") === true && has_text(:sum_lengths, "return (total + length(items))\n") === true
        # Behind a last condition with an error stands the value of the condition.
        @test endswith(get_source_text(:check_width), "\nfunction check_width(box)\n    box.width > 0 || error(\"no width\")\n    return true\nend")
        @test has_source(:check_name!) && has_source(:list_places_of) && occursin("list_tuple_places(items)", get_older_sample(:list_places_of).text)
        # A change of a place as the last statement gives its value.
        @test endswith(get_source_text(:raise_count!), "\nfunction raise_count!(counter, step)\n    return counter.count += step\nend") && get_source_text(:keep_items!) == "keep_items!(counter, items) = counter.items = items"
        @test get_source_text(:mark_place!) == "function mark_place!(marks, place::Int, name)\n    return marks[place] = isempty(name) ? \"none\" : name\nend"
        # A method without a value at its end stays as it is when no code uses its value.
        @test all(has_source, (:add_marks!, :clean_marks!, :tidy_marks!, :fill_marks!, :close_marks!, :print_marks))
        @test all(name -> endswith(get_sample(name).text, "    end\n    return nothing\nend"), (:repeat_mark!, :end_marks!))
        @test endswith(get_older_sample(:clean_marks!).text, "    else\n        return nothing\n    end\nend") && occursin("return nothing\n    end\n    for mark", get_older_sample(:add_marks!).text)
        program = ConvertedProgram(ProgramNames(SAMPLE_RULES, SMALL_LIBRARY), copy(SAMPLE.definitions), String[], nothing, SAMPLE.replacements)
        merge!(program.names.names, SAMPLE.names.names)
        messages = Dict(1 => ["add_marks!(Any, Any) gives no value; a method that can fit has no `return` with a value"], 2 => ["another message"])
        @test ConverterModule.add_missing_values!(program, [1, 2], messages) == [1] && isempty(ConverterModule.add_missing_values!(program, [1, 2], messages))
        @test endswith(get_sample(:add_marks!, program).text, "    return nothing\nend")
        # The parts of a list with an open type stay behind their dots.
        @test has_source(:join_marks) && occursin("Any[get_list_parts(marks)..., last]", get_older_sample(:join_marks).text)
        # A chain of comparisons stays, also with a call in the middle.
        @test all(has_source, (:is_first_between, :make_first_test, :has_kind_text)) && occursin("temporary_2 = first(entry)\n    return ((temporary_1 <= temporary_2) && (temporary_2 <= high))", get_older_sample(:is_first_between).text)
        # A rule in brackets stays a rule as the value of a variable.
        @test has_source(:walk_lengths) && occursin("    lengths = narrow_list(temporary_1)\n", get_older_sample(:walk_lengths).text)
        # Ranges, tuples and views stand as arguments, and `%` and `÷` keep their signs.
        with_ranges = deepcopy(SMALL_LIBRARY); with_ranges.types["UnitRange"] = 1
        merge!(with_ranges.types, Dict("IdDict" => 2, "Pair" => 2)); with_ranges.functions["IdDict"] = ConverterModule.LibraryFunction(Set([1]), Set(), [[["Pair"]]])
        convert_new(name) = convert_definition(ProgramNames(SAMPLE_RULES, with_ranges), get_sample(name).definition).text
        @test occursin("    sizes = make_identity_dictionary([(near => 1), (far => 2)])\n", convert_new(:find_own_size))
        # A matrix in brackets stays when the library can make one.
        @test get_kinds(get_sample(:make_size_tables, COUNTED_FORMS)) == [:matrix]
        push!(with_ranges.language_names, "_join_rows")
        @test occursin("return ([\"near\" near; \"far\" far], [near (far + 1)], Float64[near (-far); ((near > 2) ? near : far) 0])\n", convert_new(:make_size_tables))
        # A call with a dot gets the older form when Leia refuses it. The report then has the line and the message, because each such place is a gap of Leia.
        push!(with_ranges.language_names, "_get_dotted_item")
        dotted = typeof(COUNTED_SAMPLE)(ProgramNames(SAMPLE_RULES, with_ranges), [convert_definition(ProgramNames(SAMPLE_RULES, with_ranges), get_sample(:measure_texts).definition)], String[], nothing, [])
        @test occursin("return length.(texts)\n", only(dotted.definitions).text) && sprint(ConverterModule.write_older_dotted_calls, dotted) == ""
        @test ConverterModule.leave_new_form!(dotted, 1, "a message of Leia") && occursin("| `SampleProgram.measure_texts(texts::Vector{String})` | `return broadcast_to_type(Int, length, texts)` | a message of Leia |\n", sprint(ConverterModule.write_older_dotted_calls, dotted))
        push!(with_ranges.functions["IdDict"].arguments, [["Pair"], ["Pair"], ["Pair..."]])
        @test occursin("    sizes = IdDict((near => 1), (far => 2))\n", convert_new(:find_own_size))
        @test occursin("(map(((step) -> (step * 2)), (1:count)), any(((step) -> (step > count)), (first, last)), maximum(view((first:last), (1:2))))", convert_new(:list_steps))
        @test occursin("any(((step) -> (step > count)), Any[first, last])", get_older_sample(:list_steps).text)
        @test occursin("return ((count % 26), (count ÷ 26), string(count; base = 16, pad = 4), vcat(count, [1, 2]))", convert_new(:split_steps)) && has_source(:split_steps)
        @test occursin("return (haskey(IdDict{Any,Nothing}((mark => nothing)), mark) && isempty(NamedTuple()))", convert_new(:find_lonely_mark))
        # A name for a type stays inside of braces, but not in a list with `undef`.
        @test has_source(:LabelOrBox) && has_source(:find_ticket_kind)
        @test all(index -> ConverterModule.write_source_form(SAMPLE.names, SAMPLE.definitions[index]).state === :source, find_indices(:is_crate_type))
        @test occursin("Vector{Vector{Int}}(undef, count)", get_sample(:make_place_lists).text)
        # Keywords stay in a closure, and behind a use of the keywords as one value.
        @test has_source(:draw_later) && occursin("haskey(temporary_1, :size) ? draw_text(text; options...) : draw_text(text; size = 1, options...)", get_sample(:draw_known).text)
        # The parts of a union have the order of the source, and `NTuple` stays. The slot has the type as Leia writes it.
        @test has_text(:is_type, "value::Union{Type,Int}") === true && compute_slot(get_sample(:is_type)) == "is_type(Union{Int,Type})"
        @test has_text(:is_inside, "inner::NTuple{4,Int}, outer::NTuple{4,Int}") === true && compute_slot(get_sample(:is_inside)) == "is_inside(Tuple{Int,Int,Int,Int},Tuple{Int,Int,Int,Int})"
        @test occursin("return NTuple{4,Int}(items)", get_sample(:make_corners).text)
        @test get_sample(:list_language_words).text == "function list_language_words()\n    return (:in, :isa, :where, :inner)\nend"
    end

    @testset "the library of Leia" begin
        @test describe_leia_version("1633555c4", "1633555c47ab") == "Leia 1633555c4, the fixed commit"
        @test startswith(describe_leia_version(readchomp(IOBuffer("1633555c4\n"))), "Leia 1633555c4, ")
        @test describe_leia_version("db4a1665d", "1633555c47ab") == "Leia db4a1665d, which is not the fixed commit 1633555c4"
        @test setdiff(SMALL_LIBRARY.names, SMALL_LIBRARY.support_names) == Set(["LARGEST_INT", "contains", "count_processors", "expanduser", "isvalid", "strerror", "isempty", "is_continuation", "count", "max", "ReentrantLock", "LockedCondition", "islocked", "lock", "unlock", "istaskdone", "identity", "any", "foreach", "minimum", "maximum", "sum", "min", "join", "IdSet", "Channel", "put!", "take!", "get", "Ref", "sprint", "eltype", "cmp", "Generator", "missing", "ismissing", "Enumerate", "Zip", "eachline", "view", "invokelatest",
            "BACKLOG_DEFAULT", "IPAddr", "IPv4", "IPv6", "InetAddr", "LibuvServer", "TCPServer", "TCPSocket", "accept", "connect", "getpeername", "listenany", "localhost", "nagle", "read_address"])
        @test SMALL_LIBRARY.functions["max"].counts == Set([2, 3, 4, 5])
        @test split_signature("a::Vector{Tuple{A,B}}, b = f(1, 2); c = 3, d::Int)::Int") == (["a::Vector{Tuple{A,B}}", "b = f(1, 2)"], ["c = 3", "d::Int"])
        # A list such as `options...` takes each keyword, as in `invokelatest(f, values...; options...)`. A method of a function of the language has its keywords in a table of its own.
        @test ConverterModule.add_library_method!(ConverterModule.LibraryFunction(), "(f, values...; options...)").keywords == Set(["..."]) && SMALL_LIBRARY.operation_keywords == Dict("notify" => Set(["all", "error"]))
        @test ConverterModule.takes_all_keywords(Set(["..."]), Any[:f, Expr(:parameters, Expr(:kw, :limit, 1))]) && !ConverterModule.takes_all_keywords(Set(["all"]), Any[:f, Expr(:parameters, Expr(:kw, :limit, 1))])
        # `repr` is a value of the program when the library has the keyword `context` for it. Else a closure calls it.
        write_repr(library) = (conversion = Conversion(ProgramNames(SAMPLE_RULES, library), SampleProgram); ConverterModule.write_value!(conversion, :repr))
        with_repr = deepcopy(SMALL_LIBRARY); with_repr.operation_keywords["repr"] = Set(["context"])
        @test write_repr(with_repr) == "repr" && occursin(r"^\(\((\w+)\) -> repr\(\1\)\)$", write_repr(SMALL_LIBRARY))
        # The program calls a function of the library, and gives it a method of its own.
        @test is_accepted(get_sample(:get_width)) && occursin("max(ncodeunits(text), LIMIT)", get_sample(:get_width).text)
        own_method = only(index for index in find_indices(:isempty))
        @test compute_slot(SAMPLE.definitions[own_method]) == "isempty(Texts)" && is_accepted(SAMPLE.definitions[own_method])
        # Leia gives no function the name of a type of Julia.
        @test compute_slot(get_sample(:IteratorSize, FORMS)) == "IteratorSize_SampleProgram(Int)"
        # A thing of the program with the name of a helper of the library gets another name.
        @test compute_slot(get_sample(:is_continuation)) == "is_continuation_SampleProgram(Label)"
        # The table finds a count of values that no method takes, and Leia finds the types.
        @test collect(keys(get_sample(:get_largest).reasons)) == [Reason(:library_method, "max with 6 values")]
        @test is_accepted(get_sample(:get_mixed))
        # A limit can name another type parameter. Then a method of the library takes what a support function takes.
        @test ConverterModule.read_argument_types("(items::A, item::X)::Vector{T} where {T, X<:T, A<:AbstractVector{T}}") == [["AbstractVector"], ["Any"]]
        # A method with a list of arguments takes each count of values from its own arguments on.
        found = ConverterModule.add_library_method!(ConverterModule.LibraryFunction(), "(text::S, one::Pair, more::Pair...; count::Int = 1)::String where {S}")
        @test minimum(found.counts) == 2 && 9 in found.counts && found.keywords == Set(["count"])
        # A reserved name of a keyword gets an ending in the program, and a function of the library keeps the name that Julia gives.
        @test ConverterModule.make_keyword_name(:function, Set{String}()) == "function_2" && ConverterModule.make_keyword_name(:function, Set(["function"])) == "function"
        @test ConverterModule.make_keyword_name(:length, Set{String}()) == "length"
        @test find_library_gap(SAMPLE, "there is no max(Int, Float64); max exists as max(Int, Int)") == "max(Int, Float64)"
        @test find_library_gap(SAMPLE, "there is no max(Texts, Texts); max exists as max(Int, Int)") == "max(Texts, Texts)"
        @test find_library_gap(SAMPLE, "there is no isempty(Texts); isempty exists as isempty(String)") === nothing      # the method of the program is missing
        @test find_library_gap(SAMPLE, "there is no parse_integer(Texts); parse_integer exists as parse_integer(AbstractString)") == "parse_integer(Texts)"      # a support function, which Julia does not have
        @test find_library_gap(SAMPLE, "there is no isempty(Vector{Texts}); isempty exists as isempty(String)") == "isempty(Vector{Texts})"
        @test find_library_gap(SAMPLE, "there is no isempty(Union{Nothing,Texts}); isempty exists as isempty(String)") === nothing
        # A call with a list of any length before its last value can reach each method of the program.
        @test find_library_gap(SAMPLE, "there is no isempty(Vararg{Any}, Int); isempty exists as isempty(String)") === nothing
        @test find_julia_type(SAMPLE.names, "Tuple{Int,Vararg{Box},Int}") == Tuple{Int, Vararg{Any}}
        # The message about a function of the language has the word `method`.
        @test find_library_gap(SAMPLE, "there is no method in(Symbol, Tuple{Symbol,Symbol}); `item in items` needs a method of the program, such as `function Base.in(item, items::Vector{T}) where {T}`, which the library has") == "in(Symbol, Tuple{Symbol,Symbol})"
        @test find_library_gap(SAMPLE, "there is no method isless(Box, Box) for the order of two values; write `Base.isless`") == "isless(Box, Box)"
        @test find_library_gap(SAMPLE, "there is no method ==(Box, Box), and Julia needs one") === nothing                                 # the method of the program is missing
        @test !misses_definition(SAMPLE, "there is no method in(Char, String); `item in items` needs a method of the program") && find_library_gap(SAMPLE, "there is no method f(Int); g") === nothing
        misses_index(type) = misses_definition(SAMPLE, "an index needs a value of an exact type, texts gives $type; test it with `isa` first")
        @test misses_index("Texts") && misses_index("Holder{Int}") && !misses_index("Any") && !misses_index("Vector{Texts}")
        @test find_julia_type(SAMPLE.names, "Vector{Union{Int,Box}}") == Vector{Union{Int, SampleProgram.Box}} && find_julia_type(SAMPLE.names, "Unknown") === Any
        @test [find_julia_type(SAMPLE.names, text) for text in ("Tuple", "Tuple{}", "Tuple{Int,Vararg{Box}}")] == [Tuple, Tuple{}, Tuple{Int, Vararg{SampleProgram.Box}}]
        @test find_library_gap(SAMPLE, "there is no get_area(Int); get_area exists as get_area(Box)") === nothing
        # A read of a property of the program needs the own `getproperty`, so it waits when Leia does not have this method.
        @test get_sample(:Gauge).text == "struct Gauge\n    level::Vector{Int}\nend" && get_sample(:Box).text == "struct Box <: Shape\n    width::Int\nend"
        @test all(name -> Need((Base, :getproperty), 2) in get_sample(name).needs, (:get_gauge_level, :get_any_level)) && !(Need((Base, :getproperty), 2) in get_sample(:measure_box).needs)
        @test misses_definition(SAMPLE, "Tally has no field double") && !misses_definition(SAMPLE, "Box has no field double")
        @test misses_definition(SAMPLE, "`()` has no part, so this loop never runs")
        # A struct of the library is a type of Julia with the same name.
        @test SMALL_LIBRARY.types["ReentrantLock"] == 0 && find_library_type(SAMPLE.names, ReentrantLock) == "ReentrantLock" && find_library_type(SAMPLE.names, IOBuffer) === nothing
        # `Pair` is a type of `Core` in Julia, and the library has abstract types too.
        mktempdir() do folder
            write(joinpath(folder, "numbers"), ""); write(joinpath(folder, "pair.leia"), "struct Pair₁{A, B}\nend\n\nabstract type AbstractDict₂{K, V} end\n")
            write(joinpath(folder, "dictionary.leia"), "struct Dict₃{K, V}\nend\n\nfunction Dict₃{K, V}() where {K, V}\n    return new{K, V}()\nend\n")
            definitions = [get_sample(name).definition for name in (:list_sizes, :count_letters)]
            names = make_program_names(SAMPLE_RULES, read_library_files(folder), definitions, Dict{Tuple{Module, Symbol}, TestOrigin}())
            @test [find_library_type(names, type) for type in (Pair, Pair{Symbol, Int}, AbstractDict, AbstractSet)] == ["Pair", "Pair", "AbstractDict", nothing]
            # A dictionary from a rule is a loop. Without its types in braces, Julia knows them.
            collect_generator_methods!(names, definitions)
            sizes, letters = [convert_definition(names, definition, Set([:older_forms])) for definition in definitions]
            @test isempty(sizes.reasons) && occursin("    dictionary = Dict{String,Any}()\n    for text in texts\n        if (text != \"\")\n            key = string(\"size of \", text)\n            value = length(text)\n            dictionary[key] = value\n", sizes.text)
            @test isempty(letters.reasons) && occursin("    dictionary = Dict{String,Int}()\n", letters.text)
        end
        # A function of the support files gets the calls of a function with its name that `Base` has and does not export, or that a package of `LIBRARY_PACKAGES` has.
        # So each one here does the same as that of Julia, and another one needs another name.
        is_inner_name(name) = (symbol = Symbol(name); !Base.isexported(Base, symbol) &&
            any(owner -> isdefined(owner, symbol) && getglobal(owner, symbol) isa Function, (Base, ConverterModule.LIBRARY_PACKAGES...)))
        support_names = setdiff(keys(SMALL_LIBRARY.functions), keys(read_library_files(joinpath(@__DIR__, "library")).functions))
        @test sort!(filter(is_inner_name, collect(support_names))) == ["_tablesz", "depwarn", "escape_raw_string", "isbitsunion", "isexpr", "isidentifier", "isoperator", "operator_precedence", "pipe_reader", "pipe_writer", "shell_split", "show_default"]
        # A function that `Base` has and does not export, such as `Base.process_signaled`, is the function of the library with this name, also as a value.
        # Without it, as in the small library, the reason has the name.
        form = :(start_later(process) = Base.process_signaled(process)); definition = Definition(:method, SampleProgram, "", 1, form, form, nothing)
        form = :(start_later(processes) = filter(Base.process_signaled, processes)); as_value = Definition(:method, SampleProgram, "", 1, form, form, nothing)
        mktempdir() do folder
            write(joinpath(folder, "numbers"), ""); write(joinpath(folder, "process.leia"), "function process_signaled₁(process::Process)::Bool\n    return process.termsignal > Int32(0)\nend\n")
            names = ProgramNames(SAMPLE_RULES, read_library_files(folder)); call, value = convert_definition(names, definition), convert_definition(names, as_value)
            @test isempty(call.reasons) && occursin("return process_signaled(process)\n", call.text) && Need((Base, :process_signaled), 1) in call.needs
            @test occursin("filter(process_signaled, processes)", value.text) && Need((Base, :process_signaled), -1) in value.needs
        end
        missing_name = convert_definition(COUNTED_SAMPLE.names, definition)
        @test get_kinds(missing_name) == [:library_function] && any(reason -> occursin("process_signaled", get_reason_text(reason)), keys(missing_name.reasons))
        @test find_library_gap(SAMPLE, "there is no ReentrantLock(Int); ReentrantLock exists as ReentrantLock()") == "ReentrantLock(Int)"
        # `@async` is a task with a closure, and `@lock` gives the lock back in a `finally`.
        @test occursin("push!(tasks, schedule(Task(function ()\n", get_sample(:add_in_tasks).text) && isempty(get_kinds(get_sample(:add_in_tasks)))
        @test occursin("finally\n", get_sample(:read_with_lock).text) && isempty(get_kinds(get_sample(:read_with_lock)))
        @test get_sample(:start_later).text == "function start_later(task::Task)\n    schedule(task)\n    wait(task)\n    return istaskdone(task)\nend"
        # Without the library, the same functions are missing, and the helper has no name there.
        without = convert_program(SAMPLE_RULES, LeiaLibrary())
        @test get_kinds(get_sample(:get_width, without)) == [:library_function, :library_function]
        @test get_kinds(only(converted for converted in without.definitions if converted.thing == (Base, :isempty))) == [:method_of_library]
        @test compute_slot(get_sample(:is_continuation, without)) == "is_continuation(Label)"
    end

    @testset "the support functions give the results of Julia" begin
        support = Module(:Support)
        Core.eval(support, :(get_type_without_braces(type) = type <: Vector ? Vector : Base.typename(type).wrapper))      # Leia has this question, and Julia does not
        Core.eval(support, :(stop_at_missing_form(text) = error(text)))       # in Leia, no `catch` of a test takes this stop
        Core.eval(support, :(const LIBM = "libm.so.6"))
        Core.eval(support, :(sizeof(number::Integer) = Base.sizeof(number)))      # the library of Leia has this method, and the support functions have one for a text
        Core.eval(support, :(using Base: uniontypes, ValueIterator, OneTo, Process, ProcessChain, AbstractPipe, link_pipe!))
        Core.eval(support, :(import Base: pipe_reader, pipe_writer, isopen, close))
        Core.eval(support, :(using Base.CoreLogging: AbstractLogger, LogLevel, Debug, Info, Warn, Error, with_logger))
        Core.eval(support, :(using Base.ScopedValues: ScopedValue, with))
        # A loop over a result without a written type has an open type in Leia, which costs time. So only these functions have none: their result has the type of an argument or of an item, or a type that only Leia has, or nobody uses it.
        heads = [Meta.parse(string(line, "\nend")).args[1] for line in eachline(IOBuffer(get_support_text(SMALL_LIBRARY))) if startswith(line, "function ")]
        strip_where(head) = head isa Expr && head.head === :where ? strip_where(head.args[1]) : head
        @test Set(string(head.args[1]) for head in map(strip_where, heads) if head.head === :call) ==
            Set(["get", "get_list_parts", "list_tuple_places", "sum", "maximum", "raise_or_repeat", "remove_line_numbers!", "convert_to_address", "returns::Returns", "gatherer::ArgumentGatherer", "WeakKeyDict{K, V}", "BufferStream", "LineNumberNode", "drop_lost_keys!", "make_named_values", "handle_message", "backtrace", "with_task_store", "Base.getindex", "Base.setindex!"])
        # A method of a function of Julia gets a name of its own here, so that this test changes no function of Julia.
        others, methods = split(get_support_text(SMALL_LIBRARY), "# group converter/LibraryMethods.leia"); methods, rest = split(methods, "# group"; limit = 2)
        Core.eval(support, Meta.parseall(replace(string(others, "# group", rest), "function Base.in(" => "function is_in_tuple(", "function Base.:(==)(" => "function has_same_items(", "function Base.hash(" => "function make_hash(", "function Base.getindex(" => "function get_entry(", "function Base.setindex!(" => "function set_entry!(", "function Base.iterate(channel::Channel" => "function step_through(channel::Channel")))
        @test !any(method -> parentmodule(method) === support, [Base.methods(getindex); Base.methods(setindex!); Base.methods(eachindex); Base.methods(in); Base.methods(:); Base.methods(iterate, Tuple{Channel})])
        Core.eval(support, Meta.parseall(replace(methods, r"^function (?:Base\.)?"m => "function own_")))
        call(name, arguments...; options...) = Base.invokelatest(getglobal(support, name), arguments...; options...)
        same(name, arguments...) = isequal(call(name, map(argument -> applicable(copy, argument) ? copy(argument) : argument, arguments)...), getglobal(Base, name)(arguments...))
        fails(name, arguments...) = try call(name, arguments...); false catch; true end
        @test all(((items, count),) -> (list = call(:own_first, items, count); expected = first(items, count); isequal(list, expected) && typeof(list) === typeof(expected) && list !== items), (([1, 2, 3], 2), ([1, 2, 3], 5), (Any["a", 1], 1), ([1], 0), (Type[], 3), (Type[Int, Any], 2))) && fails(:own_first, [1], -1)
        table = Dict{String,Any}("a" => 1, "b" => "x")
        @test all(other -> isequal(call(:own_merge, table, other), merge(table, other)) && typeof(call(:own_merge, table, other)) === typeof(merge(table, other)), (Dict("a" => 2), Dict("c" => [1]), Dict{String,Any}("b" => nothing), Dict{String,Int}())) && length(table) == 2
        @test all(((items, count),) -> isequal(call(:own_last, items, count), last(items, count)), (([1, 2, 3], 2), ([1, 2, 3], 5), (Int[], 1), (["a", "b"], 0))) && fails(:own_last, [1], -1)
        @test all(((a, b),) -> call(:own_max, a, b) === max(a, b) && call(:own_min, a, b) === min(a, b), ((1.0f0, 2.5f0), (NaN32, 1.0f0), (-0.0f0, 0.0f0), (3.0f0, -Inf32)))
        for values in ((1, "a"), (1, 2), (1, 2.5), ("a", nothing), (:a, :b, nothing), (1, 2, 3), (1, "a", 2, "b"), ("a", "b", "c", "d"))
            @test (list = call(:list_values, values...); expected = [values...]; list == expected && typeof(list) === typeof(expected))
        end
        @test call(:hypot, 3, 4) === 5.0 && call(:hypot, 3, 4.5) === hypot(3, 4.5) && call(:hypot, 2.5, 4) === hypot(2.5, 4)
        # A loop over a channel gives the values, and ends with `nothing` or with the exception that closed the channel.
        for end_channel in (close, channel -> close(channel, ArgumentError("no more")), channel -> close(channel, InvalidStateException("no more", :full)))
            function list_steps(step)
                channel = Channel{Any}(3); foreach(value -> put!(channel, value), (1, "a")); end_channel(channel)
                return Any[step(channel), step(channel, nothing), try step(channel, nothing) catch exception; sprint(showerror, exception) end]
            end
            @test list_steps((channel...) -> call(:step_through, channel...)) == list_steps(iterate)
        end
        # One task writes into a stream, and another one reads. The bytes that wait stay after the close.
        for make_stream in (() -> call(:BufferStream), Base.BufferStream)
            stream = make_stream(); lines = @async collect(eachline(stream))
            write(stream, "one", '\n'); yield(); write(stream, "two\n", UInt8[0x33])
            @test isopen(stream) && (close(stream); !isopen(stream)) && fetch(lines) == ["one", "two", "3"] && eof(stream)
            late = make_stream(); write(late, "left"); close(late)
            @test read(late, String) == "left"
        end
        # The support type `Expr` is another type than that of Julia here, so its values come from the support functions.
        code = call(:Expr, :call, :+, 1, 2)
        @test call(:isexpr, code, :call) && call(:isexpr, code, (:if, :call), 3) && !call(:isexpr, code, :call, 2) && !call(:isexpr, code, (:if, :ref)) && !call(:isexpr, 1, :call)
        @test call(:has_same_items, code, call(:Expr, :call, :+, 1, 2)) && !call(:has_same_items, code, call(:Expr, :call, :+, 1, 3)) && !call(:has_same_items, code, call(:Expr, :ref, :+, 1, 2))
        @test call(:has_same_items, call(:QuoteNode, :a), call(:QuoteNode, :a)) && call(:make_hash, code, UInt(1)) == call(:make_hash, call(:Expr, :call, :+, 1, 2), UInt(1)) != call(:make_hash, code, UInt(2))
        # The number of a package has the texts and the errors of Julia.
        for text in ("ade2ca70-3891-5945-98fb-dc099432e06a", "ADE2CA70-3891-5945-98FB-DC099432E06A", "ade2", "", "ade2ca70x3891-5945-98fb-dc099432e06a", "ade2ca70-3891-5945-98fb-dc099432e06g")
            describe(action) = try string(action()) catch exception; sprint(showerror, exception) end
            @test describe(() -> call(:UUID, text)) == describe(() -> Base.UUID(text))
        end
        # A character without a meaning counts as nothing, and a wrong count of digits stops, as in Julia. A hash has the blocks of each length.
        random = Xoshiro(1)
        for count in 0:300
            describe(action) = try action() catch exception; exception isa ArgumentError ? exception.msg : rethrow() end
            text = join(rand(random, ['A', 'Q', 'z', '9', '+', '/', '=', '=', ' ', '!', 'é'], count % 12)); bytes = rand(random, UInt8, count); key = rand(random, UInt8, count % 90)
            @test describe(() -> call(:base64decode, text)) == describe(() -> Base64.base64decode(text)) && call(:base64decode, Base64.base64encode(bytes)) == bytes
            @test call(:sha256, bytes) == SHA.sha256(bytes) && call(:sha256, text) == SHA.sha256(text) && call(:hmac_sha256, key, bytes) == SHA.hmac_sha256(key, bytes) && call(:hmac_sha256, key, text) == SHA.hmac_sha256(key, text)
        end
        # Each task has a store of its own, and a use without one stops.
        read_stores() = (call(:set_task_value!, :user, "ann"); inner = call(:with_task_store, () -> call(:get_task_store)[:user]); (inner, fetch(@async fails(:get_task_store)), fetch(@async call(:with_task_store, () -> length(call(:get_task_store))))))
        @test call(:with_task_store, read_stores) == ("ann", true, 0) && fails(:get_task_store)
        @test call(:get_root_name, Symbol("HTTP.Servers")) === call(:get_root_name, :HTTP) === :HTTP
        versions = [(1, 10, 3), (1, 9, 9), (0, 12, 0), (1, 10, 4), (1, 10, 3), (2, 0, 0)]
        make_version(numbers) = call(:VersionNumber, numbers...)
        @test all(((one, other),) -> Base.invokelatest(isless, make_version(one), make_version(other)) == isless(VersionNumber(one...), VersionNumber(other...)), Iterators.product(versions, versions))
        @test all(numbers -> Base.invokelatest(string, make_version(numbers)) == string(VersionNumber(numbers...)) && Base.invokelatest(repr, make_version(numbers)) == repr(VersionNumber(numbers...)), versions)
        @test make_version((1,)).minor === UInt32(0) && fails(:VersionNumber, 1, -1)
        # The bytes of the system are other ones each time, and the places of the version and the kind have their digits.
        tickets = [string(call(:uuid4)) for _ in 1:20]
        @test allunique(tickets) && all(ticket -> Base.UUID(ticket).value >> 76 & 0x0f == 4 && Base.UUID(ticket).value >> 62 & 0x03 == 2, tickets)
        @test all(count -> length(call(:read_random_bytes, count)) == count, (0, 1, 256, 600)) && call(:read_random_bytes, 32) != call(:read_random_bytes, 32)
        block = call(:make_quoted_code, :block, Any[call(:LineNumberNode, 3, :here), call(:make_quoted_code, :call, Any[:+, 1, 2]), call(:make_quoted_code, :macrocall, Any[:one, call(:LineNumberNode, 4, nothing)])])
        @test call(:has_same_items, block.args[2], code) && call(:remove_line_numbers!, block) === block && length(block.args) == 2 && length(block.args[2].args) == 2
        @test call(:remove_line_numbers!, :a) === :a && call(:escape_code, code).head === :escape && only(call(:escape_code, code).args) === code
        operators = Symbol.([split("+ - * / // ^ == < in isa => = += : :: . .. && || -> ! |> <| << ? √ ≤ ∈ → .+ .== ... ' where div x"); "+ -"; ""])
        @test all(name -> call(:operator_precedence, name) == Base.operator_precedence(name) && call(:isoperator, name) == Base.isoperator(name), operators)
        @test call(:only, "é") === 'é' && fails(:only, "") && fails(:only, "ab") && same(:unique, (:a, :b, :a))
        for items in ([1, 2, 3], Any[1, 2.5, 3], Any[2.0f0, 1], Int[], Any[true, true])
            isempty(items) && items isa Vector{Any} || @test same(:sum, items)
            @test same(:collect, items) && call(:collect, items) !== items
            @test all(test -> call(:count, test, items) == count(test, items) && call(:all, test, items) == all(test, items), (value -> value > 1, value -> value isa Int))
            @test length(items) == 1 ? same(:only, items) : fails(:only, items)
        end
        @test same(:only, ["a"]) && fails(:sum, Any[])
        @test all(((items, count),) -> typeof(call(:similar, items, count)) === typeof(similar(items, count)) && length(call(:similar, items, count)) == count, (([1, 2], 3), (Any[1], 0), (["a"], 1)))
        @test all(((items, type),) -> typeof(call(:similar, items, type)) === typeof(similar(items, type)) && length(call(:similar, items, type)) == length(items), (([1, 2], String), (["a"], Nothing), (1:3, Any)))
        @test typeof(call(:similar, ["a"])) === Vector{String} && length(call(:similar, ["a", "b"])) == 2
        # The questions of a package that writes its own hash table.
        @test all(count -> same(:_tablesz, count), Any[0:70; 1 << 40; (1 << 40) + 1; Int32(100); 0x11])
        @test all(type -> same(:isbitsunion, type), (Union{Int, Nothing}, Union{Float64, Int8, Bool}, Union{Int, String}, Union{Nothing, Vector{Int}}, Int, String, Any, Union{}))
        @test all(items -> call(:isempty, items) === isempty(items), ((), (1, 2), (;), (; size = 1)))
        @test call(:own_last, SampleProgram.Crowd(["a", "b"])) == last(SampleProgram.Crowd(["a", "b"])) == "b" && call(:own_last, 1:3) === 3 && fails(:own_last, SampleProgram.Crowd(String[]))
        @test call(:own_only, SampleProgram.Team([7])) === 7 && fails(:own_only, SampleProgram.Team([7, 8])) && fails(:own_only, SampleProgram.Team(Int[]))
        @test Base.invokelatest(call(:Returns, 3)) === 3 && Base.invokelatest(call(:Returns, "a"), 1, 2) == "a"
        for (type, items) in ((Any, [1, 2]), (Real, [1, 2]), (Int, Any[1, 2]), (Any, (1, "a")), (String, ()), (Int, Int[]))
            list, expected = call(:collect, type, items), collect(type, items)
            @test isequal(list, expected) && typeof(list) == typeof(expected) && list !== items
        end
        @test fails(:collect, Int, Any["a"])
        pairs_of(type, items) = (list = call(:collect, type, items); expected = collect(type, items); list == expected && typeof(list) === typeof(expected) && all(((one, other),) -> typeof(one) === typeof(other), zip(list, expected)))
        @test pairs_of(Pair{Type, Any}, (Int => 1, Vector => "a")) && pairs_of(Pair{Any, Real}, [1 => 2.5, "a" => 1]) && pairs_of(Pair{Type, Any}, ())
        # Julia keeps the `Int` of `Pair{Int}` for the last tuple.
        for items in ((1, 2), (1, "a"), (1, 2.0), (1, nothing), (nothing, "a", 1), (nothing,), ([1], ["a"]), (Ref(1), nothing, Ref("a")), (:a,), (1 => 2, 1 => "a"))
            list, expected = call(:collect, items), collect(items)
            @test list == expected && (typeof(list) === typeof(expected) || items isa Tuple{Pair, Pair} && list isa Vector{Pair})
        end
        @test isempty(call(:collect, ()))
        @test all(test -> call(:findlast, test, [1, 3, 2, 3, 1]) === findlast(test, [1, 3, 2, 3, 1]), (==(3), ==(1), >(4), <(4))) && call(:findlast, ==(1), Int[]) === nothing
        @test all(pair -> same(:minmax, pair...), ((1, 2), (2, 1), (3, 3), (1.5, 0.5), (0.0, -0.0), (-0.0, 0.0), (NaN, 1.0), (1.0, NaN)))
        @test call(:first, 1 => "a") === 1 && call(:last, 1 => "a") == "a"
        @test all(value -> call(:list_bytes, value) == Vector{UInt8}(value), ("", "aé€", SubString("xaé", 2), [1, 2], Any[3], codeunits("é"))) && fails(:list_bytes, [300])
        @test all(((first, second),) -> isequal(call(:own_setdiff, first, second), setdiff(first, second)) && isequal(call(:own_intersect, collect(first), second), intersect(collect(first), second)), (([1, 2, 2, 3, 1], [3]), (1:5, (2, 3)), (["a", "b"], Set(["b"])), (Int[], [1])))
        @test all(((first, second),) -> isequal(call(:own_intersect, first, second), intersect(first, second)), (("abca", "cad"), ("ab", ['b']), ([1, 2, 3], (x + 1 for x in 1:2))))
        @test all(items -> (set = call(:own_Set, items); expected = Set(items); set == expected && typeof(set) === typeof(expected)), ((:a, :b, :a), 2:4, (1,)))
        @test call(:own_values, (a = 1, b = "x")) == (1, "x") && call(:own_values, (;)) == ()
        @test all(((a, b, options),) -> call(:own_isapprox, a, b; options...) === isapprox(a, b; options...), (([1.0, 2.0], [1.0, 2.0 + 1e-9], (;)), ([1.0, 2.0], [1.0, 2.1], (;)), ([1.0], [1.05], (; atol = 0.1)), (Float64[], Float64[], (;)), ([NaN], [NaN], (;))))
        mktempdir() do folder
            path = joinpath(folder, "a.txt")
            write(path, "one\ntwo\n")
            @test call(:own_readline, path) == readline(path) == "one" && call(:own_readline, path; keep = true) == "one\n"
            @test call(:own_chmod, path, 0x0180) == path && filemode(path) & 0o777 == 0o600
        end
        @test call(:take_places, (1, "a", :b), [1, 3]) === (1, :b) && call(:take_places, [5, 6, 7], [3, 1]) == [7, 5] && fails(:take_places, (1, 2), [3])
        @test call(:find_present, Any[nothing, 1, nothing]) === 1 && call(:find_present, Any[Some(nothing), 2]) === nothing && fails(:find_present, Any[nothing]) && fails(:find_present, Any[])
        @test call(:own_getindex, :a => 2, 1) === :a && call(:own_getindex, :a => 2, 2) === 2 && fails(:own_getindex, :a => 2, 3)
        @test all(values -> call(:change_parts, string, values) === map(string, values), ((1, :a), (), (a = 1, b = :c), (;)))
        @test call(:own_getindex, ["a", "b", "c"], [true, false, true]) == ["a", "c"] && call(:own_getindex, Int[], Bool[]) == Int[] && fails(:own_getindex, [1, 2], [true])
        joined = (Any[split("a b"), split("c")[1]], Any[split("a b"), "c"], Any["a", ["b"], split("c")], Any[["a"], "b"])
        for parts in joined
            list, expected = call(:collect_joined_items, parts), vcat(parts...)
            @test list == expected && typeof(list) === typeof(expected)
        end
        @test fails(:collect_joined_items, Any["a", 1])
        @test call(:own_findall, >(1), SampleProgram.Team([1, 2, 3])) == [2, 3] && call(:broadcast_values, x -> 2x, SampleProgram.Team([1, 2])) == [2, 4]
        @test call(:broadcast_values, +, SampleProgram.Team([1, 2]), 1) == [2, 3] && call(:broadcast_values, +, SampleProgram.Team([1, 2]), [3, 4]) == [4, 6]
        for items in ([1, 2], 1:3, (1, "a"), (), "abc"), place in -1:5
            @test isequal(call(:get, items, place, :none), get(items, place, :none))
        end
        @test call(:get, "aéb", 4, :none) == 'b' && fails(:get, "aéb", 3, :none)      # no character starts at the third byte
        for (items, place) in (([1, 3], 2), (Int[], 1), (Any["a"], 2), (Any["a", 1], 1), ([1, 2], 4), ([1, 2], 0))
            is_there = 1 <= place <= length(items) + 1
            @test is_there ? isequal(call(:insert!, copy(items), place, 7), insert!(copy(items), place, 7)) : fails(:insert!, copy(items), place, 7)
            @test 1 <= place <= length(items) ? isequal(call(:deleteat!, copy(items), place), deleteat!(copy(items), place)) : fails(:deleteat!, copy(items), place)
        end
        for items in ([3, 1, 2, 1], Int[], ["b", "a", "bc"], [2.5, -1.0]), options in ((;), (rev = true,), (by = item -> -length(string(item)),), (lt = (a, b) -> isless(b, a),)), name in (:sort, :sortperm)
            before = copy(items)
            sorted = Base.invokelatest(getglobal(support, name), items; options...)
            @test isequal(sorted, getglobal(Base, name)(items; options...)) && isequal(items, before)
        end
        @test [call(:raise_or_repeat, left, right) for (left, right) in ((2, 3), (2, 1.5), ("ab", 2), ("a", 0), ('b', 3))] == Any[2 ^ 3, 2 ^ 1.5, "ab" ^ 2, "a" ^ 0, 'b' ^ 3]
        for letter in ('a', 'é', '€', '😀')
            own, other = IOBuffer(), IOBuffer()
            @test call(:write_open_value, own, letter) === write(other, letter) && call(:write_open_value, own, "aé") === write(other, "aé") && take!(own) == take!(other)
        end
        for value in (Int32(-2), Int32(70000), Float32[1.5, -2], Float32[], codeunits("aé"), @view(UInt8[1, 2, 3][2:3]))
            own, other = IOBuffer(), IOBuffer()
            @test call(:write_open_value, own, value) === write(other, value) && take!(own) == take!(other)
        end
        for (left, right) in ((1, 2), (2.5, 1), ((1, 2), (1, 3)), ((1, 2), (1, 2)), ((2,), (1, 5)), ((1,), (1, 5)), ((1, 5), (1,)), ((), (1,)), ((1, (2, 3)), (1, (2, 4))), ((0, 1, 200), (0, 0, 300)), ("a", "b"), ("ab", "abc"), ("", "a"), ("é", "z"), ("a", "a"), ((1, "b"), (1, "a")))
            @test call(:is_value_before, left, right) === (left < right) && call(:is_value_before, right, left) === (right < left)
        end
        @test [call(:make_number_list, first, last) for (first, last) in ((1, 4), (3, 3), (4, 1), (-2, 1))] == [collect(1:4), [3], Int[], collect(-2:1)]
        @test [call(:make_number_list, first, last) for (first, last) in ((0.5, 3), (1.0, 4.0), (0.1, 5), (2.0, 1))] == [collect(0.5:3), collect(1.0:4.0), collect(0.1:5), Float64[]]
        near, far = [1], [1]
        @test call(:make_identity_dictionary, [near => 1, far => 2]) == IdDict(near => 1, far => 2) && call(:max, 1, 2.5, 2) === 2.5 && call(:min, 1, 2.5, 2) === 1.0
        @test all(value -> call(:abs, value) === abs(value), Any[3, -3, 0, -2.5, 2.5, -0.0, Inf, Int32(4), Int32(-4)])
        join_parts(type, parts...) = (list = type[]; foreach(part -> call(:append_part!, list, part), parts); list)
        @test isequal(join_parts(Int, [1, 2], 3, Int[]), Int[[1, 2]; 3; Int[]]) && isequal(join_parts(Any, Any[1, "a"], "bc", nothing), Any[Any[1, "a"]; "bc"; nothing])
        @test isequal(join_parts(Pair{Type, Any}, [Int => 1], String => "a", Pair{Type, Any}[]), Pair{Type, Any}[Int => 1, String => "a"]) && fails(:append_part!, Int[], "a")
        for (first, rest) in (([1, 2], [3]), ([1], 2), (Int[], 1), (Any[1], ["a"]), (Any[], nothing), (Real[1], 2.5), (["a"], "b"))
            joined, expected = call(:vcat, first, rest), vcat(first, rest)
            @test isequal(joined, expected) && typeof(joined) == typeof(expected) && joined !== first
        end
        @test fails(:vcat, [1], 2.0) && fails(:vcat, [1], ["a"]) && fails(:vcat, Int[], Any[])
        # The list has the type that Julia gives to a list from a rule, also for values of two types.
        for values in (Any[1, 2], Any["a"], Any[nothing, nothing], Any[], Real[], Any[1, "a"], Any[1, 2.5], Any[1, nothing],
                       Any[(1, "a"), (2, "b")], Any[(name = "a", size = 1), (name = "b", size = 2)])
            narrow, expected = call(:narrow_list, values), [value for value in values]
            @test isequal(narrow, expected) && (isempty(values) ? narrow === values : typeof(narrow) == typeof(expected))
        end
        for text in ("", "a", "a\\", "\\\"", "a\\\\\"b\\", "\"\"", "a\\b\\\\", SubString("xañ\\\"", 2)), mark in ('"', 'a', '`')
            @test call(:escape_raw_string, text, mark) == Base.escape_raw_string(text, mark) && sprint(io -> call(:escape_raw_string, io, text, mark)) == Base.escape_raw_string(text, mark)
        end
        @test call(:depwarn, "an old name", :get_old_width) === nothing === Base.depwarn("an old name", :get_old_width)
        @test all(value -> call(:one, value) === one(value) && call(:one, typeof(value)) === one(typeof(value)), (3, 2.5, true, 0x02, Int32(7), 1.5f0))
        for value in (3, "a", :b, (1, "a"), nothing, Int, 2.5, 1 => 2, SampleProgram.Box(4))
            @test sprint(io -> call(:show_in_format, io, Val(Symbol("text/plain")), value)) == sprint(show, MIME("text/plain"), value)
        end
        @test all(value -> try call(:show_in_format, IOBuffer(), Val(Symbol("text/plain")), value) catch exception; exception isa ArgumentError end, ([1], Dict(1 => 2), Set([1]), sin, 'c', Task(() -> 1), Channel{Int}(1), ReentrantLock()))
        # A lone `:` as a place changes each item of a list.
        list, whole = [4, 5, 6], (:)
        @test call(:own_setindex!, list, [7, 8, 9], whole) === list == [7, 8, 9] && call(:own_setindex!, list, list, whole) == [7, 8, 9]
        @test fails(:own_setindex!, list, [1], whole)
        @test call(:escape_raw_string, "\"") == Base.escape_raw_string("\"") && sprint(io -> call(:escape_raw_string, io, "\"")) == "\\\""
        circle = Ref{Any}()
        circle[] = circle
        for value in (1 => "a", [1, 2] => Any[1, :b], 1:3, circle, Ref{Any}((1, nothing)), missing)
            @test sprint(io -> call(:show_default, io, value)) == sprint(Base.show_default, value)
        end
        # Texts with characters of one byte and of more, and with a line end.
        for text in ("", "a", "añb", "ab\n", "ab\r\n", "\n", "ñ\n", "a\n\n", "\r", SubString("xañb", 2))
            @test same(:codeunits, text) && same(:sizeof, text) && same(:chomp, text) && all(place -> same(:isvalid, text, place), -1:7)
            @test all(first -> all(last -> fails(:count_characters, text, first, last) ? (try length(text, first, last); false catch; true end) : call(:count_characters, text, first, last) == length(text, first, last), -1:6), 0:6)
        end
        # Characters of one byte to four bytes, cut ones, and each first byte with some others.
        letters = [first(String([first_byte, other_bytes...])) for first_byte in 0x00:0xff for other_bytes in ([], [0x80], [0xa0], [0x80, 0x80], [0x9f, 0xbf], [0xa0, 0x80], [0x8f, 0x80, 0x80], [0x90, 0xbf, 0xbf], [0x80, 0x80, 0x80], [0xbf, 0x80, 0x80])]
        @test all(letter -> call(:isvalid, letter) === isvalid(letter), letters) && count(isvalid, letters) > 500 && all(text -> call(:isvalid, text) === isvalid(text), ("", "añb", "a\xff", SubString("a\xffb", 3)))
        @test call(:eachsplit, "a b  c", ' ') == collect(eachsplit("a b  c", ' ')) && call(:is_in_tuple, 'ñ', "añb") && !call(:is_in_tuple, 'c', "ab")
        @test all(name -> same(:isidentifier, name), ("", "a", "a1", "1a", "_", "add!", "!a", "a.b", "true", "false", "end", "ñu", "a b", :b, Symbol("a-b"))) && fails(:isidentifier, "a√")
        for text in ("", "  ", "ls -l", " a  b ", "a 'b c' d", "a \"b \\\" c\"", "a\\ b", "a '' b", "\"\"", "a'b'\"c\"", "a \\\n  b", "\"a\\nb\"", "a \$b", "ñ 'é è'", "a\tb\nc", "a\\ ", "a 'b", "a \"b", "a\\")
            @test fails(:shell_split, text) ? (try Base.shell_split(text); false catch; true end) : same(:shell_split, text)
        end
        for text in ("ff", "FF", "0", "g", "", "-1f", "1ff", " 7 ", "7fffffffffffffff", "8000000000000000", "ffffffffffffffff", "10000000000000000", "18446744073709551616", "ffff", "10000", "-", "+"), base in (16, 10, 2), type in (Int, UInt8, UInt16, UInt64)
            @test call(:tryparse_in_base, type, text, base) === tryparse(type, text; base) === call(:tryparse_in_open_base, type, text, base)
        end
        @test call(:parse_in_base, Int, "ff", 16) == 255 && fails(:parse_in_base, Int, "g", 16)
        @test call(:parse_in_open_base, UInt32, "ff", 16) === 0x000000ff && fails(:parse_in_open_base, UInt8, "g", 16) && fails(:parse_in_open_base, String, "1", 16)
        # Numbers of two types, and lists of values that only the run knows.
        for number in (-1.5, 0.0, 0.25, 7.5, -0.0), others in ((0, 1), (0, 1.0), (0.0, 1))
            @test call(:own_clamp, number, others...) === clamp(number, others...) && call(:iszero, number) == iszero(number) && call(:rad2deg, number) === rad2deg(number)
        end
        @test call(:own_clamp, 3, 0.0, 1.5) === clamp(3, 0.0, 1.5) && call(:own_append!, Any[1], [2], (3, "a")) == Any[1, 2, 3, "a"] && call(:own_first, values(Dict(1 => "a"))) == "a" && fails(:own_first, values(Dict()))
        @test call(:own_map, +, [1, 2], [3, 4, 5]) == [4, 6] && call(:own_map, string, [1], ["a"], [:b]) == ["1ab"] && call(:list_tuple_places, (1, "a")) == eachindex((1, "a")) && call(:list_tuple_places, [4, 5]) == eachindex([4, 5])
        @test call(:join_lists, ([1, 2], (3,), "a")) == collect(Iterators.flatten(([1, 2], (3,), "a"))) && all(count -> call(:take_values, [1, 2, 3], count) == collect(Iterators.take([1, 2, 3], count)), 0:4)
        # The place of a value converts it, so a struct has no other constructor. A list of lists has one `vcat`.
        @test LIBRARY === SMALL_LIBRARY || endswith(get_sample(:MarkTable).text, "    marks::Vector{Pair{Symbol,Any}}\nend")
        @test occursin("join_all_lists(Any[lists...])", get_sample(:join_mark_lists).text)
        @test occursin("push_values!(marks, Any[:group, others...])", get_sample(:add_mark_group!).text)
        @test (items = Any[1]; call(:push_values!, items, Any[2, "a"]) === items && items == Any[1, 2, "a"])
        # A library function as a value, a list whose type is an argument, and a text of a list.
        @test startswith(get_sample(:measure_stamps).text, "function measure_stamps(count::Int; now::Function = (() -> time()))\n") && occursin("filter(isidentifier, texts)", get_sample(:find_names).text)
        @test startswith(get_sample(:collect_values_of).text, "function collect_values_of(items, T::Type{T_value}) where {T_value}\n    found = T_value[]\n")
        # The same two variables stand at each place. Their numbers say nothing.
        @test occursin(r"(temporary_\d+) = first\n\s+(temporary_\d+) = String\[\]\n\s+for other in others\n\s+push!\(\2, string\(between, other\)\)\n\s+end\n\s+return join\(Any\[\1, \2\.\.\.\]\)\n",
            convert_definition(SAMPLE.names, get_sample(:write_marks).definition, Set([:counted_call, :older_forms])).text)
        # A tuple with names has no other one as a part with a known type. The message about another value opens it too.
        @test occursin("(title = \"box\", sides = open_value((left = size, right = 2)))", get_sample(:describe_sides).text)
        message = "a part with the type @NamedTuple{left::Int} in the type of a tuple with names is not in the language yet; write `Any`"
        write_form(name, message) = (program = ConvertedProgram(SAMPLE.names, copy(SAMPLE.definitions), String[], nothing, SAMPLE.replacements); index = only(find_indices(name)); write_other_form!(program, index, message) ? program.definitions[index].text : "")
        @test occursin("(start = open_value(count), stop = open_value((2 * count)))", write_form(:find_ends, message))
        # A tuple in the code of a list, a character for a symbol, and the result of an own `hash`.
        @test occursin("return Tuple{String,Shape}[((name, shape)::Tuple{String,Shape})]\n", write_form(:list_named_shapes, "this array needs Tuple{String,Shape}, the value gives Tuple{String,Box}"))
        # A list that also takes `nothing`, an element that gets a tuple, the parts of a tuple with names, and a list in a tuple.
        for message in ("this array needs Union{Nothing,Tuple{Int,Int}}, the value gives Tuple{Any,Any}", "the element is Union{Nothing,Tuple{Int,Int}}, the value gives Tuple{Any,Any}")
            sizes = write_form(:list_wide_sizes, message)
            @test occursin("push!(sizes, ((width, height)::Tuple{Int,Int}))\n", sizes) && occursin("sizes[1] = ((height, width)::Tuple{Int,Int})\n", sizes) && occursin("push!(sizes, nothing)\n", sizes)
        end
        steps = write_form(:list_named_steps, "this array needs @NamedTuple{item,steps::Vector{Any},parent::Int}, the value gives @NamedTuple{item::String,steps::Vector{Any},parent::Any}")
        @test occursin("push!(rows, (item = open_value(item), steps = (Any[parent]::Vector{Any}), parent = (parent::Int)))\n", steps)
        @test find_julia_type(SAMPLE.names, "@NamedTuple{item,steps::Vector{Any},parent::Int}") == @NamedTuple{item::Any, steps::Vector{Any}, parent::Int}
        rest = convert_definition(SAMPLE.names, get_sample(:list_rest_of).definition, Set([:converted_parts, make_item_form("Tuple{Any,Vector{Any}}", "the value")])).text
        @test LIBRARY === SMALL_LIBRARY || occursin("push!(found, ((item, convert(Vector{Any}, steps[(2:end)]))::Tuple{Any,Vector{Any}}))\n", rest)
        @test find_message_kind("the value gives Tuple{Shape,Vector{Int}}, which is never a Tuple{Any,Vector{Any}}") === :converted_value
        @test ConverterModule.read_text_form(match(ConverterModule.TEXT_PART_MESSAGE, "parse needs String, letter gives Char")) === make_text_form("letter", "the character of parse")
        @test find_message_kind("Symbol needs String, lowercase(Char) gives Char") === :text_part && occursin("return Symbol(string(lowercase(letter)))\n", convert_definition(SAMPLE.names, get_sample(:make_small_symbol).definition, Set([make_text_form("lowercase", "Symbol")])).text)
        @test find_message_kind("Symbol needs String, name gives Symbol") === :text_part && occursin("return (Symbol(string(name)), Symbol(string(size)), Symbol(title))\n", convert_definition(SAMPLE.names, get_sample(:join_symbols).definition, Set([make_text_form("name", "Symbol"), make_text_form("size", "Symbol")])).text)
        @test all(type -> find_message_kind("Symbol needs String, name gives $type") === :text_part, ("Int", "Union{Nothing,Symbol}", "Union{Nothing,SubString{String}}")) && find_message_kind("Symbol needs String, letters gives Vector{UInt8}") !== :text_part
        own_hash = only(converted for converted in SAMPLE.definitions if startswith(converted.text, "function Base.hash(bag::PartBag"))
        message = "a method of `Base.hash` gives a UInt64, hash_open gives Any"
        @test find_message_kind(string(message, "; write `::UInt64` behind its arguments")) === :known_result
        @test find_message_kind(message) === :known_result && occursin("return (hash_open(bag.parts, start)::UInt64)\n", convert_definition(SAMPLE.names, own_hash.definition, Set([ConverterModule.make_result_form("UInt64")])).text)
        @test occursin("builder(text, 1)", get_older_sample(:make_twice).text) && !occursin(" isa Type", get_sample(:make_twice).text)
        @test occursin("return builder()[", get_older_sample(:drop_letters).text)
        @test occursin("return Any[get_list_parts(shelf.notes)..., shelf.make(text, size)]\n", get_older_sample(:add_note).text)
        @test get_sample(:make_new_record).text == "function make_new_record(type::Type)\n    return type()\nend"
        @test occursin("    return T()\n", get_older_sample(:make_file_record).text)
        @test occursin("    return T(text, size)\n", get_sample(:make_sized_record).text) && occursin("    return T(value)\n", get_sample(:make_number).text)
        # A list from a rule takes each value when Leia knows a wider type for an item than Julia.
        moved = get_sample(:add_moved_boxes!)
        @test occursin(" = Tuple{Int,Int,Int,Int}[]\n", get_older_sample(:add_moved_boxes!).text) && occursin(" = Any[]\n", convert_definition(SAMPLE.names, moved.definition, Set([ConverterModule.OPEN_RULE_LIST])).text)
        # A type with a part that only the run knows, and a type in a variable before the braces.
        @test occursin("return RowKeep{eltype(items)}(others, length(others))\n", get_sample(:keep_items).text) && occursin("return ShapeKeep{type}(shape)\n", get_sample(:keep_shape).text) && occursin("return kind{type}(value)\n", get_sample(:make_filled).text)
        @test occursin("return ItemKind{typeof(item)}\n", get_sample(:find_item_kind).text) && occursin("return make_list_of_type(eltype(items), Any[a, b])\n", get_sample(:list_same_type).text)
        # Each library has some names of the sample too. The type and the functions with such a name have an ending, and a program that prints the name gets the name of Julia.
        added = only(converted.text for converted in SAMPLE.definitions if converted.thing !== nothing && converted.thing[1] === ConverterModule.OpenTypeModule)
        has_row(name) = occursin(string("    if (name === :", name, "_SampleProgram)\n        return :", name, "\n    end\n"), added)
        @test startswith(added, "function get_name_in_julia(name::Symbol)\n") && all(has_row, LIBRARY === SMALL_LIBRARY ? ("is_continuation", "join_lists", "join_texts") : ("Event", "add_numbers")) && endswith(added, "    return name\nend")
        in_method(code) = Conversion(SAMPLE.names, SampleProgram; code)
        # Forms of other packages: a value in the braces of a type, a method that makes a tuple, and a function without a method in a block.
        @test !ConverterModule.has_open_braces(RatedParts.Rated{RatedParts.Measure(1)}) && ConverterModule.has_open_braces(RatedParts.Rated{<:Any, Int})
        open_part = Pair{Dict{K}, V} where {K, V}              # the first part has an open part and a variable of the whole type
        @test ConverterModule.leave_out_declared_limits(open_part) === open_part
        write_method(form) = convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing))
        @test occursin("return Tuple(slot.letters)", write_method(:(Base.Tuple(slot::Slot) = Tuple(slot.letters))).text)
        @test get_kinds(write_method(:(get_side(size::Slot) = (function find_mark end; size)))) == [:other_form]
        # A variable gets another name when the code calls the function with this name.
        @test occursin("(items, reverse_2::Bool)\n    if reverse_2\n        return reverse(items)\n", get_older_sample(:order_items).text)
        # Leia converts no part of a list with `...`, so the whole list gets the type.
        @test LIBRARY === SMALL_LIBRARY || occursin("return convert(Vector{Pair{Type,Any}}, Any[(String => \"a\"), rows...])\n", get_sample(:copy_type_rows).text)
        # The number `pi` of the library of Julia.
        @test count("3.141592653589793", get_sample(:measure_circle).text) == 2
        # A type in the place of a function, and a text of the library as a value.
        @test occursin("sum(((item) -> Float64(item)), weights)", get_older_sample(:sum_as_numbers).text) && occursin("get((() -> Blank()), options, :seed)", get_older_sample(:get_seed).text)
        @test occursin("sum(Float64, weights)", get_sample(:sum_as_numbers).text) && occursin("get(Blank, options, :seed)", get_sample(:get_seed).text)
        # Leia refuses an exact call that no method takes. Such a call selects its method in the run, so it throws the `MethodError` of Julia. Julia knows it before the first
        # text when it has no method for the count of the values, for a literal or for a value of a type. An answer of Leia says it for a function whose methods the program lacks.
        @test occursin("return call_in_run(add_marks, (first, second, 3))\n", get_sample(:add_three_marks).text) && occursin("return call_in_run(add_marks, (count, \"a\"); scale = 2)\n", get_sample(:add_text_mark).text)
        @test occursin("return call_in_run(find_outside_mark, (count,))\n", get_sample(:count_outside_mark).text) && occursin("call_in_run(find_outside_mark, (count,); is_wide = is_wide)", get_sample(:count_marks_with).text)
        @test any(index -> occursin("return call_in_run(ShelfLabel, (texts, size))\n", SAMPLE.definitions[index].text), find_indices(:ShelfLabel)) && occursin("return add_marks(count, 1)\n", get_sample(:add_known_mark).text)
        # A type with an open part is no value in Leia, so such a call has a reason before Leia gets the program.
        @test get_kinds(write_method(:(add_known_mark(texts) = ShelfLabel{<:Integer}(texts)))) == [:type_as_value] && isempty(get_kinds(write_method(:(add_known_mark(texts) = ShelfLabel{Int}(texts)))))
        message = "there is no add_marks(Int, Int); add_marks exists as add_marks(Never, Vararg{Any})"
        @test find_message_kind(message) === :empty_function && !misses_definition(SAMPLE, message) && occursin("return call_in_run(add_marks, (count, 1))\n", write_form(:add_known_mark, message))
        message = "add_marks(Never, Vararg{Any}) has no keyword scale"
        @test find_message_kind(message) === :empty_function && !misses_definition(SAMPLE, message)
        rows = filter(line -> startswith(line, "| `call_in_run("), split(sprint(ConverterModule.write_missing_calls, SAMPLE), '\n'))
        has_row(text, cause) = any(row -> startswith(row, string("| `call_in_run(", text, "` | ")) && endswith(row, string(" | ", cause, " |")), rows)
        @test has_row("find_outside_mark, (count,))", "Julia has no method of it") && has_row("add_marks, (count, \"a\"); scale = 2)", "Julia has no method of it for these types of values")
        @test has_row("add_marks, (first, second, 3))", "Julia has no method of it for this count of values: 3") && has_row("ShelfLabel, (texts, size))", "Julia has no method of it for this count of values: 2") && !any(contains("(count, 1)"), rows) && !any(contains("print_session"), rows)
        get_exception(run) = try run(); nothing catch exception; exception end
        thrown, expected = get_exception(() -> call(:call_in_run, SampleProgram.add_marks, (1, "a"); scale = 2)), get_exception(() -> SampleProgram.add_marks(1, "a"; scale = 2))
        @test thrown isa MethodError && expected isa MethodError && thrown.f === expected.f && isequal(thrown.args, expected.args)
        message = "field result is Union{Nothing,Tuple{Float64,Vector{Int}}}, temporary_1 gives Tuple{Float64,Any}"
        @test find_message_kind(message) === :tuple_in_field && occursin("(1.5, values)::Tuple{Float64,Vector{Int}}", write_form(:keep_reading!, message))
        message = "this array needs String, name gives SubString{String}"
        @test find_message_kind(message) === :text_part && (LIBRARY === SMALL_LIBRARY || occursin("return String[String(name) for name in split(text, \"+\") if !isempty(name)]\n", write_form(:split_key_words, message)))
        message = "write `String(copy(bytes))`, because `String(bytes)` empties the array in Julia"
        @test find_message_kind(message) === :emptied_list && occursin("take_text!(bytes)\n", write_form(:take_all_text!, message)) && (LIBRARY === SMALL_LIBRARY || occursin("take_text!(bytes[(1:count)])\n", write_form(:take_first_text!, message)))
        @test get_sample(:list_known_signs).text == "function list_known_signs()\n    return Any[:square, :star]\nend"
        @test occursin("get(EnvDict(), name, \"none\")", get_sample(:change_variable, COUNTED_SAMPLE).text) && occursin("limit::Type = Union{})", get_sample(:is_below).text)
        places = convert_definition(SAMPLE.names, get_sample(:sum_item_places).definition, Set([:tuple_places])).text
        @test occursin("for place in list_tuple_places(items)\n", places) && occursin("collect(list_tuple_places(items))", places)
        @test get_sample(:SHOWN_MARKS).text == "const SHOWN_MARKS = MarkFilter(; accepts = ((name, value) -> ((name !== :hidden) && (value !== nothing))))"
        for lists in (([1], [2]), (Pair{Symbol, Any}[:a => 1], [:b => 2]), ([:b => 2], Pair{Symbol, Any}[:a => 1]), (Pair{Symbol, Any}[:a => 1], Pair{Symbol, Any}[]), (Any[1], ["a"]))
            joined, expected = call(:join_two_lists, map(copy, lists)...), vcat(lists...)
            @test joined == expected && typeof(joined) === typeof(expected) && all(((one, other),) -> typeof(one) === typeof(other), zip(joined, expected))
        end
        @test call(:narrow_filled_list, Any[1, 2]) isa Vector{Int} && fails(:narrow_filled_list, Any[])
        # A dictionary from a rule has the types that Julia gives it.
        for pairs in (Any[:a => 1, :b => 2], Any[:a => 1, :b => "b"], Any[:a => nothing, "b" => 2], Any[1 => :a, 1 => 2.5])
            built, expected = call(:make_open_dictionary, Any[first(pair) for pair in pairs], Any[last(pair) for pair in pairs]), Dict(key => value for (key, value) in pairs)
            @test isequal(built, expected) && typeof(built) == typeof(expected)
        end
        @test call(:make_sourced_dictionary, Any[], Any[], Any[]) isa Dict{Any, Any} && fails(:make_sourced_dictionary, Any[], Any[], Int[]) && call(:make_sourced_dictionary, Any[:a], Any[1], Any[2]) isa Dict{Symbol, Int}
        @test call(:make_open_dictionary, Any[], Any[]) isa Dict{Any, Any} && fails(:make_filled_dictionary, Any[], Any[]) && call(:make_filled_dictionary, Any[:a], Any[1]) isa Dict{Symbol, Int}
        @test call(:remove_named_values, (a = 1, b = "b", c = 3), (b = 0, d = 1)) === (a = 1, c = 3) && call(:remove_named_values, (a = 1,), (a = 2,)) === (;)
        for values in (Any[1, 2], Any[1, 2.5], Any["a", "b"], Any[1, "a"], Any[1, nothing])
            list, expected = call(:make_value_list, values), [values...]
            @test isequal(list, expected) && typeof(list) == typeof(expected)
        end
        for items in ([1, 3, 2, 3], [2.5, NaN, 1.0], (1, 5), Any[1, 2.5], [-0.0, 0.0])
            @test isequal(call(:maximum, items), maximum(items)) && isequal(call(:maximum, -, items), maximum(-, items))
        end
        for items in ([1, 3, 2, 3], ["b", "a", "b"], [NaN, 1.0, NaN], Any[1, 1.0, "a"], [0.0, -0.0])
            @test same(:unique, items) && (items isa Vector{Any} || call(:argmax, items) === argmax(items))
        end
        for items in ([1, 3, 3, 7], Int[], [2], ["a", "c"]), item in (items isa Vector{Int} ? (0:8) : ("", "a", "b", "d"))
            @test call(:searchsortedlast, items, item) === searchsortedlast(items, item)
        end
        @test all(find -> call(find, isodd, Set([2])) === nothing, (:own_findfirst, :own_findlast)) && call(:own_findfirst, isodd, Set([3])) === 1
        for text in ("", "aé b", SubString("xaé", 2), "日本")
            @test call(:list_places, text) == collect(eachindex(text))
        end
        @test call(:list_places, [4, 5]) === eachindex([4, 5]) && call(:list_shared_places, [1, 2], Any["a", "b"]) === eachindex([1, 2], Any["a", "b"]) && fails(:list_shared_places, [1], [1, 2])
        # The names of a call keep their first places, and the last value of a name wins.
        for list in (Dict(:a => 1), Any[:a => 1, :b => "b", :a => 3], (:a => 1, :b => nothing), (a = 1, b = 2), Pair{Symbol, Any}[])
            @test call(:make_named_values, list) === (; list...) && call(:list_named_values, (; list...)) == Dict{Symbol, Any}(pairs((; list...)))
        end
        @test fails(:make_named_values, Any["a" => 1]) && fails(:read_unknown_name, :T) && fails(:take_made_value, nothing) && call(:take_made_value, 3) === 3 && call(:get_value_of_val, Val(:dark)) === :dark
        @test all(type -> call(:is_no_union, type) == (Base.unwrap_unionall(type) isa DataType), (Int, Vector, Vector{Int}, Union{Int, String}, Union{}, Any))
        # A dictionary and a tuple with names give the key. A dictionary has no last value, also in Julia.
        for table in (Dict(1 => 2, 5 => 3), Dict(:a => 2), Dict{Symbol, Any}(:a => 1), Dict{Int, Int}(), (a = 1, b = 2, c = 3), (a = 2,))
            @test call(:own_findfirst, isodd, table) === findfirst(isodd, table)
            table isa Dict ? (@test fails(:own_findlast, isodd, table); @test_throws Exception findlast(isodd, table)) : @test call(:own_findlast, isodd, table) === findlast(isodd, table)
        end
        @test all(text -> call(:own_findfirst, !=(' '), text) === findfirst(!=(' '), text), ("  a", " é b", "éa", "   ", "")) && call(:own_findfirst, ==('b'), "aéb") === 4
        @test call(:own_startswith, SubString("abc", 2), "b") && !call(:own_startswith, "abc", SubString("b")) && call(:own_only, values(Dict(1 => "a"))) == "a" && fails(:own_only, values(Dict(1 => 2, 2 => 3)))
        @test call(:own_map, item -> 2 * item, 1:3) == [2, 4, 6] && typeof(call(:own_map, string, Any[1, "a"])) == Vector{String}
        numbers = [400 .* sin.(1:200); -720.0:45.0:720.0; 0.5; -0.0; 1e300; 1e-300]
        for x in numbers
            @test isequal(call(:sincosd, x), sincosd(x)) && call(:deg2rad, x) === deg2rad(x) && call(:isinteger, x) == isinteger(x) && all(y -> call(:hypot, x, y) === hypot(x, y), numbers)
        end
        append!(numbers, [1 ./ (-50.5:50.5); 0.0; 1.0; 2.0^-1060; -2.0^-1074; Inf; -Inf; NaN; 2.0^70])
        for x in numbers
            @test isequal(call(:exp, x), exp(x)) && isequal(call(:exp, -700 * x), exp(-700 * x)) && isequal(call(:exp, x / 7), exp(x / 7))
            @test isequal(call(:atan, x), atan(x)) && isequal(call(:cbrt, x), cbrt(x)) && all(y -> isequal(call(:atan, y, x), atan(y, x)), numbers)
        end
        for x in numbers, digits in (-3, 0, 1, 6, 17)
            isfinite(x) && @test isequal(call(:round_to_digits, x, digits), round(x; digits)) && isequal(call(:round_to_significant_digits, x, digits), round(x; sigdigits = digits))
        end
        for text in ("true", "false", " true ", "true x", "1", "0", "2", " 1", "1 ", "", " ", "t", "TRUE", "0x1", "300", SubString("xfalse", 2))
            @test call(:tryparse_truth, text) === tryparse(Bool, text)
        end
        @test call(:getpid) == getpid() && call(:homedir) == ENV["HOME"] && call(:own_map, (a, b, c) -> a + b * c, (1, 2, 3), (4, 5.0), (6, 7, 8)) === (25, 37.0)
        environment = Base.invokelatest(getglobal(support, :EnvDict))
        @test all(name -> isequal(call(:own_get, environment, name, nothing), get(ENV, name, nothing)) && call(:own_haskey, environment, name) == haskey(ENV, name), ("HOME", "PATH", SubString("no variable", 3)))
        call(:set_entry!, environment, 1.5, "CONVERTER_TEST_VARIABLE")
        @test call(:get_entry, environment, "CONVERTER_TEST_VARIABLE") == ENV["CONVERTER_TEST_VARIABLE"] == "1.5"
        call(:own_delete!, environment, "CONVERTER_TEST_VARIABLE")
        @test !haskey(ENV, "CONVERTER_TEST_VARIABLE") && try call(:get_entry, environment, "CONVERTER_TEST_VARIABLE"); false catch fault; fault isa KeyError end
        @test all(bits -> call(:count_ones, bits) == count_ones(bits) && call(:trailing_zeros, bits) == trailing_zeros(bits), UInt64[0, 1, 0x00ff0000, UInt64(1) << 63, typemax(UInt64)])
        ranks = [(1, 2), (1, 3), (0, 9), (1,), ()]
        @test all(call(:is_value_before, one, other) == (one < other) for one in ranks for other in ranks)
        for values in ((7, 8), [7, 8], 5, (6,))
            @test (list = [1, 2, 3]; call(:write_point_values!, list, 2:3, values); list == (expected = [1, 2, 3]; expected[2:3] .= values; expected))
        end
        @test call(:get_pool_threads, :default) == [1] && call(:get_pool_threads, :interactive) == Int[] && fails(:get_pool_threads, :other)
        text(run) = (try run(); "no error" catch exception; sprint(showerror, exception) end)
        for places in ([1, 3], [0], [-1, 1])
            @test text(() -> call(:set_entry!, [7, 8], places, places)) == text(() -> setindex!([7, 8], places, places)) != "no error"
        end
        @test occursin("tried to assign 2 elements to 1 destinations", text(() -> call(:set_entry!, [7, 8], [1, 2], [1])))
        for (places, values) in (([3, 1], Any[8, 9]), ([1, 1], [4, 5]), (Int[], Int[]), (2:3, [8, 9]))
            @test call(:set_entry!, [3, 5, 7], values, places) == setindex!([3, 5, 7], values, places)
        end
        @test (list = [1, 2, 3]; call(:set_entry!, list, list, [3, 1, 2]) === list && list == [2, 3, 1])
        @test call(:get_list_parts, 1:3) == [1, 2, 3] && call(:get_list_parts, (1, "a")) === (1, "a") && call(:get_list_parts, "ab") == "ab" && call(:get_list_parts, Dict(1 => 2)) == Any[1 => 2] && call(:get_list_parts, 1 => 2) === (1 => 2) && call(:own_filter, isodd, (1, 2, 3)) === (1, 3)
        @test call(:make_list_of_type, Int, Any[1, 2])::Vector{Int} == [1, 2] && call(:make_list_of_type, Any, Any[])::Vector{Any} == []
        @test call(:falses, 3) == falses(3) && call(:falses, 0) == Bool[]
        @test call(:own_first, Set([3])) === 3 && fails(:own_first, Set([])) && call(:own_get, () -> 5, (a = 1,), :a) === 1 && call(:own_get, () -> 5, (a = 1,), :b) === 5
        @test fails(:write_point_values!, [1, 2, 3], 2:3, (1, 2, 3)) && fails(:write_point_values!, [1, 2, 3], 1:1, (1, 2)) && call(:unique!, [2, 1, 2]) == [2, 1]
        @test all(name -> fails(name, Int[]), (:maximum, :argmax)) && fails(:get_rest_values, ()) && fails(:replace_value, (1, 2), 5, 3)
        @test call(:get_rest_values, (1, "a", 2.5)) === Base.tail((1, "a", 2.5)) && call(:replace_value, (1, 2, 3), 5, 2) === Base.setindex((1, 2, 3), 5, 2)
        # Julia 1.14 takes the two separators of lines and paragraphs too, and Leia does the same in each version.
        @test all(code -> call(:isspace, Char(code)) === (isspace(Char(code)) || code in (0x2028, 0x2029)), Iterators.flatten((0:0xd7ff, 0xe000:0x1ffff)))
        texts = ("", " ", "a", " a b ", "\t a\n", "é ű", "\u2003é\ua0", "a  b\tc ")
        @test all(text -> call(:strip, text) == strip(text) && call(:own_split, text) == split(text), texts) && call(:strip, SubString(" a ", 1, 2)) == "a" && call(:own_split, SubString("a b c", 1, 3)) == ["a", "b"]
        @test all(code -> call(:iscntrl, Char(code)) === iscntrl(Char(code)), Iterators.flatten((0:0xd7ff, 0xe000:0x1ffff)))
        for (left, right) in (((1, 2), (3, 4)), ((1, 2), 5), (5, (1, 2)), ([1, 2], 3), ([1, 2], (3, 4)), ((1,), [1, 2, 3]), (1, 2), ((), 1), ((1.5, 2), (1, 1)), ((1, 2), Ref(3)))
            @test call(:broadcast_values, +, left, right) === broadcast(+, left, right) || isequal(call(:broadcast_values, +, left, right), broadcast(+, left, right)) && left isa Vector || right isa Vector
        end
        for values in (Int[], [1, :a], (1, :a), 5)
            @test call(:broadcast_to_type, String, string, values) == string.(values) && call(:broadcast_to_type, String, string, values) isa typeof(string.(values))
        end
        @test call(:broadcast_to_type, String, String, Any[]) == String[] && call(:broadcast_to_type, String, String, Any[]) isa Vector{String}
        @test call(:collect_shared, (1, (2, 3)))::Vector{Any} == [1, (2, 3)] && call(:narrow_list, Any["a", (b = 1,)])::Vector{Any} == ["a", (b = 1,)]
        @test call(:broadcast_values, string, (1, :a)) === broadcast(string, (1, :a)) && fails(:broadcast_values, +, (1, 2), (1, 2, 3)) && fails(:broadcast_values, string, Dict(1 => 2))
        @test call(:get_field_at, 1:3, 2) === 3 && fails(:get_field_at, 1:3, 3) && call(:get_field_at, (1, 2), 1) === 1
        for (type, name) in ((Complex{Int}, :im), (Complex{Int}, :re), (Complex{Int}, :other), (typeof((a = 1, b = 2)), :b))
            @test call(:find_field_index, type, name) === Base.fieldindex(type, name, false)
        end
        for items in ((), (1,), (:light, :dark), (1, 2.5, "a", nothing), ((1, 2), 3)), item in (1, 1.0, :dark, "a", nothing, (1, 2))
            @test call(:is_in_tuple, item, items) === (item in items)
        end
        @test call(:is_in_tuple, 3, Set([3])) && !call(:is_in_tuple, 4, values(Dict(:a => 3)))
        # The sum of a value that is no list has the number types of Julia.
        for items in (Set([1, 2, 3]), Set([2]), values(Dict(:a => 1.5, :b => 2))), measure in (identity, item -> item > 1, item -> UInt8(floor(item)), item -> Int32(floor(item)), item -> item / 2)
            @test call(:own_sum, measure, items) === sum(measure, items) && Base.invokelatest(getglobal(support, :own_sum), measure, items; init = 5) === sum(measure, items; init = 5)
        end
        @test fails(:own_sum, identity, Set([])) && Base.invokelatest(getglobal(support, :own_sum), identity, Set([]); init = 0) === 0
        @test call(:open_value, 3) === 3 && call(:parse_integer, "12") === 12 && call(:parse_integer, SubString("a12", 2)) === 12 && fails(:parse_integer, 12)
        @test call(:parse_float, "144.5") === 144.5 && call(:parse_float, SubString("a96", 2)) === 96.0 && fails(:parse_float, "a") && fails(:parse_float, 1.5)
        for text in ("12", "-3", "1.5", "a", "", SubString("a12", 2))
            @test call(:tryparse_integer, text) === tryparse(Int, text) && call(:tryparse_float, text) === tryparse(Float64, text)
        end
        for (value, count) in ((1.5, 3), ("a", 2), (nothing, 0), (0x01, 1))
            @test isequal(call(:fill, value, count), fill(value, count)) && typeof(call(:fill, value, count)) == Vector{typeof(value)}
        end
        @test fails(:fill, 1, -1) && all(number -> call(:isfinite, number) === isfinite(number), (0.0, -1.5, floatmax(), -floatmax(), Inf, -Inf, NaN))
        for number in (2.0, 2.5, -2.5, -0.0, 2147483646.5, -2147483648.0)
            @test call(:own_floor, Int32, number) === floor(Int32, number) && call(:own_ceil, Int32, number) === ceil(Int32, number)
        end
        @test all(number -> fails(:own_floor, Int32, number) && fails(:own_ceil, Int32, number), (2147483648.0, -2147483649.0, NaN, Inf)) && all(type -> call(:own_typemax, type) === typemax(type), (UInt32, UInt64))
        for items in ([1, 2, 3], Any[1, 2.5, 3], Int[], ["a"])
            kept = call(:own_filter, item -> item isa Int && item > 1, items)
            @test isequal(kept, filter(item -> item isa Int && item > 1, items)) && typeof(kept) == typeof(items) && kept !== items
        end
        # A set and a dictionary of a program.
        @test call(:own_isempty, Set{Int}()) && !call(:own_isempty, Set([1])) && call(:has_same_items, Set([1, 2]), Set(Any[2, 1])) && !call(:has_same_items, Set([1, 2]), Set([1])) && !call(:has_same_items, Set([1]), Set([2]))
        @test call(:has_same_items, Dict(:a => 1, :b => 2), Dict{Any,Any}(:b => 2.0, :a => 1)) && !any(other -> call(:has_same_items, Dict(:a => 1), other), (Dict(:a => 2), Dict(:b => 1), Dict{Symbol,Int}()))
        @test (joined = call(:own_union, Set([1]), [2, 1]); joined == union(Set([1]), [2, 1]) && joined isa Set{Int})
        @test (kept = call(:own_filter, entry -> last(entry) > 1, Dict("a" => 1, "b" => 2)); kept == Dict("b" => 2) && kept isa Dict{String, Int})
        # A function of the library takes the place of a support function with its name.
        mktempdir() do folder
            write(joinpath(folder, "numbers"), "")
            write(joinpath(folder, "list.leia"), "function sum₁(items::Vector{Int})::Int\n    return 0\nend\n")
            library = add_support_files!(read_library_files(folder), SUPPORT_FOLDER)
            @test !("sum" in library.support_names) && "count" in library.support_names && !occursin("function sum(items::Vector{Int})", get_support_text(library))
            @test occursin("function sum(items::Vector{Any})", get_support_text(library))       # a list with other values has its own method
            # The types of a method decide.
            write(joinpath(folder, "list.leia"), "function floor₁(::Type{Int}, number::Float64)::Int\n    return 0\nend\n\nfunction filter₂(test::P, items::Vector{E})::Vector{E} where {P, E}\n    return items\nend\n")
            library = add_support_files!(read_library_files(folder), SUPPORT_FOLDER); text = get_support_text(library)
            @test occursin("function floor(::Type{Int32}, ", text) && !occursin("function filter(test::F, items::Vector{T})", text)
            @test !("floor" in library.support_names) && "typemax" in library.support_names
            # A method for other types stays.
            write(joinpath(folder, "list.leia"), "function collect₁(items::Vector{T})::Vector{T} where {T}\n    return items\nend\n")
            library = add_support_files!(read_library_files(folder), SUPPORT_FOLDER)
            @test !occursin("function collect(items::Vector", get_support_text(library)) && occursin("function collect(::Type{T}, items::I)", get_support_text(library))
            @test library.functions["collect"].counts == Set([1, 2])
            # A method for each value does not replace one with types: the filter of a tuple gives a tuple.
            write(joinpath(folder, "list.leia"), "function count₁(test::F, items::I)::Int where {F, I}\n    return 0\nend\n\nfunction filter₂(test::F, items::I)::Any where {F, I}\n    return items\nend\n")
            text = get_support_text(add_support_files!(read_library_files(folder), SUPPORT_FOLDER))
            @test occursin("function filter(test::F, items::Tuple)::Tuple", text) && !occursin("function count(test::F, items::I)", text)
            # A helper of the library with the name of a support function can have another meaning, so the converter does not take it.
            write(joinpath(folder, "list.leia"), "function find_base_digit₁(letter::Char, base::Int)::Int\n    return 0\nend\n")
            @test_throws "has a function find_base_digit of its own" add_support_files!(read_library_files(folder), SUPPORT_FOLDER)
            write(joinpath(folder, "list.leia"), "function strerror₁(number::N)::String where {N<:Union{Int,Int32}}\n    return \"\"\nend\n")
            @test !occursin("function strerror(", get_support_text(add_support_files!(read_library_files(folder), SUPPORT_FOLDER)))
            write(joinpath(folder, "thread.leia"), "mutable struct Atomic{T}\n    value::T\nend\n\nfunction atomic_xchg!₁(atomic::Atomic{T}, value)::T where {T}\n    return atomic.value\nend\n")
            @test !occursin("function atomic_xchg!(", get_support_text(add_support_files!(read_library_files(folder), SUPPORT_FOLDER)))      # a function of `Threads`
            # A type of another branch with the text of a support type is this type, and one with other fields is not.
            write(joinpath(folder, "list.leia"), "struct AssertionError₁ <: Exception        # `@assert` throws it\n    msg₂::String\nend\n\nstruct DimensionMismatch₃ <: Exception\n    sizes₄::Any\nend\n")
            library = add_support_files!(read_library_files(folder; plain = SUPPORT_FOLDER), SUPPORT_FOLDER)
            @test haskey(library.types, "AssertionError") && !occursin("struct AssertionError", get_support_text(library))
            @test ConverterModule.find_same_types(folder, SMALL_LIBRARY_WITHOUT_SUPPORT) == Set(["AssertionError", "Atomic"])
            # A library with `==(value)` gets a comparison with a literal as it is, and the small library has no such method.
            write(joinpath(folder, "list.leia"), "function Base.:(==)(x::T) where {T}\n    return Fix2(==, x)\nend\n")
            @test has_waiting_method(read_library_files(folder), "==") && !has_waiting_method(SMALL_LIBRARY, "==")
            # Julia writes `Base.Fix2` as `Fix{2}`, and Leia has a struct for each place.
            write(joinpath(folder, "list.leia"), "struct Fix2₁{F, T} <: Function\n    f::F\n    x::T\nend\n")
            c = Conversion(ProgramNames(SAMPLE_RULES, read_library_files(folder)), Main)
            @test [write_type_value!(c, type) for type in (Base.Fix2, Base.Fix2{Function, Int}, Union{Nothing, Base.Fix2})] == ["Fix2", "Fix2{Function,Int}", "Union{Nothing,Fix2}"] && isempty(c.reasons)
            write_type_value!(c, Base.Fix1); @test !isempty(c.reasons)
            # For a function of the language, the types of the method also count.
            has_support(head) = (write(joinpath(folder, "list.leia"), head, "\n    return false\nend\n"); occursin("function Base.in(item, items::Tuple)", get_support_text(add_support_files!(read_library_files(folder), SUPPORT_FOLDER))))
            @test has_support("function Base.in(item::X, items::Vector{T})::Bool where {X, T}") && !has_support("function Base.in(item::X, items::Tuple)::Bool where {X}")
            @test !has_support("function Base.in(item::X, items::I)::Bool where {X, I<:Union{NamedTuple,Tuple}}")
            @test read_operation_slots("function Base.in(item::X, items::Vector{T})::Bool where {X, T <: Real}") == ["in(Any,Vector{Any})"]
            @test read_operation_slots("function Base.getindex(items::A, places::R)::Vector{T} where {T, A<:AbstractVector{T}, R}") == ["getindex(AbstractVector,Any)"]
            @test read_operation_slots("function Base.write(stream::T, letter::Char)::Int where {T<:Union{InputStream,StandardOutput}}") == ["write(InputStream,Char)", "write(StandardOutput,Char)"]
        end
    end

    @testset "lists from a rule" begin
        get_text(name) = get_older_sample(name).text
        @test count(==('\n'), find_method_head(get_text(:count_steps))) == 6 && endswith(compute_slot(get_sample(:count_steps)), "(Vector{Int},Vector)")
        @test occursin("temporary_1 = Box[]\n    for size in 1:count\n", get_text(:list_boxes)) && occursin("for place in list_tuple_places(large)\n", get_text(:list_boxes))
        @test occursin("return (narrow_list(temporary_1) isa", replace(get_text(:list_open), r"kept = (.*)\n.*return \(kept" => s"return (\1")) || occursin("kept = narrow_list(temporary_1)", get_text(:list_open))
        @test occursin("any(((box) -> ", get_text(:stop_early)) && !occursin("[", get_text(:stop_early)[end-60:end])
        @test occursin("append_part!(temporary_1, first_items)\n    append_part!(temporary_1, item)\n", get_text(:join_lists))
        @test occursin("foreach(((item) -> item[]), slots)", replace(get_text(:read_slots), "(item ->" => "((item) ->"))
        @test occursin("throw(AssertionError(\"count == 1\"))", get_text(:check_count))
        @test occursin("temporary_1 = one\n    if (temporary_1 === nothing)\n        temporary_", get_older_sample(:choose_name).text) && count("something(", get_older_sample(:choose_name).text) == 3
        @test occursin("[get_area(box)][1]", get_text(:get_known_width))
        @test occursin("Any[one, other])", get_text(:has_name_part)) && occursin("[10, 20])", get_text(:visit_all))
        # A closure gives `first_value` its first value, and `numbers` is an argument of another one.
        @test occursin("\n    first_value = nothing\n    first_value, get_next = run_action(function ()\n", get_text(:make_first_value)) && !occursin("numbers = nothing", get_text(:make_first_value))
        @test occursin("letters = string('t', 'e')\n", get_text(:make_first_value))
        @test startswith(get_text(:pass_values), "function pass_values()\n    go = Channel(1)\n    numbers = Channel(2)\n    others = Channel(1)\n")
        # The type of the result depends on the type parameter of the argument, or it does not.
        @test get_text(:get_held) == "function get_held(holder::Holder{T})::T where {T}\n    return holder.value\nend"
        @test startswith(get_text(:count_holders), "function count_holders(first_holder::Holder, T::Int)\n")
        @test get_text(:RATIO) == "const RATIO = 2.5" && get_text(:LETTER) == "const LETTER = 'q'"
        @test occursin("parse_integer(text)", convert_definition(SAMPLE.names, get_sample(:read_number).definition, Set([:open_call])).text)
        form = :(read_ratio(text) = parse(Float64, text))
        @test occursin("return parse_float(text)", convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing), Set([:open_call])).text)
        @test occursin("tryparse_integer(text), tryparse_float(text)", convert_definition(SAMPLE.names, get_sample(:read_joined_number).definition, Set([:open_call])).text)
        @test Reason(:task, "@spawn") in keys(get_sample(:start_on_thread).reasons)
        # With one thread, the macro stays with its pool. A block has the `return` of a closure.
        rules = make_sample_rules(@__DIR__() * "/sample"; has_one_thread = true)
        program = convert_program(rules, LIBRARY)
        @test get_sample(:start_on_thread, program).text == "function start_on_thread(value::Int)\n    return (fetch((Threads.@spawn (value + 1)))::Int)\nend" && isempty(get_kinds(get_sample(:start_on_thread, program)))
        spawned(code) = (form = ConverterModule.mark_library_macros(rules, SampleProgram, :(start_on_thread(value) = $code)); convert_definition(program.names, Definition(:method, SampleProgram, "", 1, form, form, nothing)).text)
        @test spawned(:(Threads.@spawn :default sqrt(value))) == "function start_on_thread(value)\n    return (Threads.@spawn :default sqrt(value))\nend"
        @test occursin("    return (Threads.@spawn :interactive begin\n        push!(value, 1)\n        return length(value)\n    end)\n", spawned(:(Threads.@spawn :interactive begin push!(value, 1); length(value) end)))
        @test occursin("push!(tasks, (Threads.@spawn begin\n", spawned(:(begin @sync for item in value; Threads.@spawn println(item); end end))) && occursin("schedule(Task(", spawned(:(@async sqrt(value))))
        # The code of `@sync` keeps each task that it starts, also one that a task starts, and waits for them at its end.
        text = get_older_sample(:double_in_tasks).text
        @test isempty(get_kinds(get_sample(:double_in_tasks))) && isempty(get_kinds(get_sample(:count_ended_tasks)))
        @test count("push!(tasks", text) == 2 && occursin(r"\n    wait_for_tasks\(tasks\w*\)\n    return doubles\nend$", text)
        # A part of a union that is only a limit has the values of the limit.
        @test startswith(get_sample(:count_join_names).text, "function count_join_names(names::Union{") && !occursin("Any", get_sample(:count_join_names).text) && isempty(get_kinds(get_sample(:count_join_names)))
        @test occursin("name::Union{Nothing,AbstractString} = nothing; other::Union{", get_sample(:find_join_name).text) && isempty(get_kinds(get_sample(:find_join_name)))
        # A type with dimensions keeps their number, because a type of the program can stand below it.
        @test occursin("isa Union{AbstractArray{<:Any,0},Ref})", get_sample(:holds_one_value).text) && occursin("struct SingleValue{T} <: AbstractArray{T,0}\n", get_sample(:SingleValue).text)
        # Each of two blocks keeps only the tasks of its own text, one of them in a closure.
        text = get_sample(:list_block_ends).text
        @test isempty(get_kinds(get_sample(:list_block_ends))) && count("push!(tasks", text) == 2 && count("wait_for_tasks(", text) == 2
        @test !occursin("push!(", get_sample(:start_late).text[1:findfirst("yield_often", get_sample(:start_late).text)[1]])
        # The small library has no functions of the threads. So the rules of the program answer there, and a program without this rule gets a reason.
        small = LIBRARY === SMALL_LIBRARY ? program : convert_program(rules, SMALL_LIBRARY)
        @test occursin("in get_pool_threads(pool)\n        if (thread != 1)\n", get_older_sample(:find_other_threads, small).text)
        @test Reason(:task, "threadid") in keys(get_sample(:find_other_threads, COUNTED_SAMPLE).reasons)
        @test LIBRARY === SMALL_LIBRARY || all(found -> isempty(found.reasons) && occursin("[thread for thread in threadpooltids(pool) if (thread != threadid())]", found.text), (get_sample(:find_other_threads), get_sample(:find_other_threads, program)))
        @test occursin("atomic_add!(line.state, step)", get_sample(:change_state!).text)
        # The type of a list in the body of a method with a keyword is known in each version of Julia, also without a default value.
        for scale in (KeywordBodies.scale_all, KeywordBodies.shift_all)
            found = visit_generators!(Pair{Int, RuleType}[], Set{Any}(), Tuple{typeof(scale), Vector{Int}}, which(scale, (Vector{Int},)))
            @test map(last, found) == [RuleType(Int, true)]
        end
        # The search finds each rule in the order of the code, also when a closure has two types.
        found = visit_generators!(Pair{Int, RuleType}[], Set{Any}(), Tuple{typeof(TwoTypeClosures.pair_all), Vector{Int}}, only(methods(TwoTypeClosures.pair_all)))
        @test length(found) == 3 && last(found[1]).element <: Tuple{Any, String} && last(found[2]).element <: Vector && last(found[3]).element <: Tuple{Int, Any}
        # One rule at another place would give its type to another list. So the converter reads the rules in the order in which Julia computes them.
        @test [get_signature_call(form.args[1]).args[1] for form in RULE_FORMS if !has_same_order(form)] == []
    end

    @testset "the print in some tasks" begin
        # Each task has its own copy of the tables, so an equal result also proves that no text depends on the order of the definitions.
        describe(program) = [(converted.definition.file, converted.definition.line, converted.thing, converted.text, converted.counts, converted.reasons, converted.needs, converted.forms) for converted in program.definitions]
        for part in (nothing, "forms")
            single, split_print = (convert_program(SAMPLE_RULES, LIBRARY, part; task_count) for task_count in (1, 3))
            @test describe(single) == describe(split_print)
            @test all(table -> keys(getfield(single.names, table)) == keys(getfield(split_print.names, table)), (:names, :late_names, :first_values, :listed_things, :taken_calls))
            @test single.names.missing_calls == split_print.names.missing_calls
        end
        # A thing of the program without a definition has the name of its module, because another thing can have the same name.
        names = ConverterModule.copy_printed_names(SAMPLE.names); thing = (SampleProgram, :no_such_thing!)
        @test ConverterModule.get_name(names, thing) == "no_such_thing_SampleProgram!" && !haskey(names.names, thing) && ConverterModule.find_named_thing(names, "no_such_thing_SampleProgram!") == thing
    end

    @testset "a part of the program" begin
        names = [converted.thing[2] for converted in BOXES.definitions if converted.thing !== nothing]      # a method of a value has no name
        @test issubset([:Box, :Shape, :LIMIT, :get_area, :describe, :get_label_size, :Square], names)
        @test isdisjoint([:choose, :measure_any, :call_newest, :test_other, :Triangle], names)
        # The part has the method for a `Square`, and not the one for a `Triangle`, which has no value there.
        @test [compute_slot(BOXES.definitions[index]) for index in find_indices(:get_area, BOXES)] == ["get_area(Box)", "get_area(Square)"]
        @test_throws ErrorException convert_program(SAMPLE_RULES, LIBRARY, "no part")
        # A type of a list gives the part its definition, and no method that makes a value of it.
        added = [(SampleProgram, name) for name in (:Drawer, :put_item!, :Note, :Label, :get_stored_type)]
        whole = [BOXES.definitions; filter(converted -> converted.thing in added, SAMPLE.definitions)]
        start = only(find_indices(:test_boxes, BOXES))
        texts = Ref(String[])
        list_kinds(name::Symbol, needs::Pair...; forms = Symbol[]) = begin
            old = whole[start]
            all_needs = union(old.needs, [Need((SampleProgram, needed), count) for (needed, count) in needs])
            definitions = [whole[1:start-1]; ConvertedDefinition(old.definition, old.thing, old.counts, old.text, old.reasons, all_needs, union(old.forms, forms)); whole[start+1:end]]
            part = find_test_part(ConvertedProgram(BOXES.names, definitions, String[], nothing, BOXES.replacements), [:test_boxes])
            texts[] = [definitions[index].text for index in part if definitions[index].thing == (SampleProgram, name)]
            return Set(definitions[index].definition.kind for index in part if definitions[index].thing == (SampleProgram, name))
        end
        @test list_kinds(:Drawer, :Drawer => TYPE_ONLY) == Set([:struct]) && list_kinds(:Drawer, :Drawer => -1) == Set([:struct, :method])
        # No value can go to `put_item!`, but Leia refuses its call, and its name as a value, when the function has no method.
        for count in (2, -1)
            @test :method in list_kinds(:put_item!, :put_item! => count) && occursin("no code of the part makes a value for ", only(texts[]))
        end
        @test !(:method in list_kinds(:put_item!, :put_item! => TYPE_ONLY)) && occursin("no code of the part makes a value for ", BOXES.definitions[only(find_indices(:get_radius, BOXES))].text)
        @test :method in list_kinds(:put_item!, :put_item! => 2, :Drawer => -1) && !occursin("no code of the part", only(texts[]))
        # Only a type that is a value itself can go to a method for this type.
        has_label_method(count) = (list_kinds(:get_stored_type, :get_stored_type => -1, :Label => count); any(contains("Type{Label}"), texts[]))
        @test !has_label_method(TYPE_ONLY) && has_label_method(LISTED_TYPE)
        # A call of a type that only the run knows makes a value of each type that is a value and that is below the limit of this type.
        @test [:method in list_kinds(:Note, :Note => count, :Record => limit_count) for count in (TYPE_ONLY, LISTED_TYPE) for limit_count in (TYPE_ONLY, MADE_TYPE)] == [false, false, false, true]
        find_limits(form) = [need.thing[2] for need in convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing)).needs if need.count == MADE_TYPE]
        for form in (:(make_note(::Type{T}, size) where {T<:Record} = T(size)), :(make_note(type::Type{T}, size) where {T<:Record} = [type(size)]), :(make_note(type::Type{<:Record}, size) = type(size)))
            @test find_limits(form) == [:Record]
        end
        # A type that the method does not call, and one without a limit in the program, make no value.
        for form in (:(make_note(type::Type{<:Record}, size) = type), :(make_note(type::Type{T}, size) where {T} = type(size)), :(make_note(type::Type{<:Real}, size) = type(size)))
            @test isempty(find_limits(form))
        end
        # A part can name one test set with a function of its own. Then it has no other test of this function.
        set = :test_boxes_a_set_that_can_stand_alone
        set_part = find_test_part(ConvertedProgram(BOXES.names, copy(BOXES.definitions), String[], nothing, BOXES.replacements), [set])
        @test [BOXES.definitions[index].thing[2] for index in set_part if haskey(BOXES.names.tests, BOXES.definitions[index].thing)] == [set]
        # The part names a test that only Julia runs. The converter does not take it, and the report names it.
        @test occursin("so only Julia runs them, and no count here has them: `test_other()`.", sprint(write_report, BOXES, LeiaAnswer("0000000", make_verdicts(BOXES), String[])))
        wrong = ProgramRules("the sample program", SAMPLE_RULES.root, SAMPLE_RULES.packages, SAMPLE_RULES.entries, SAMPLE_RULES.area_of;
            parts = Dict("boxes" => ProgramPart([:test_boxes], Module[SampleTest], SAMPLE_RULES.parts["boxes"].entries; julia_tests = [:test_gone])))
        @test_throws "the program has no test with the name test_gone" convert_program(wrong, LIBRARY, "boxes")
        # A test package can have a module for each of its parts.
        outer = Module(:Outer); inner = Core.eval(outer, :(module Inner; test_inside() = nothing; end))
        @test has_name_inside(outer, :test_inside) && has_name_inside(inner, :test_inside) && !has_name_inside(outer, :test_gone)
        for type in (Type{SampleProgram.Box}, Type{<:SampleProgram.Box})
            @test names_own_type(SAMPLE.names, Tuple{type}) && !names_own_type(SAMPLE.names, Tuple{Type{Int}})
            @test !can_have_value(SAMPLE.names, Tuple{type}, Set{ConverterModule.Thing}()) && can_have_value(SAMPLE.names, Tuple{type}, Set([(SampleProgram, :Box)]))
        end
    end

    @testset "a package with code of the program" begin
        # The rules of a program can ask whether a package has code in a folder, and not only text about it or a computed path.
        mktempdir() do folder
            write_entry(name, line) = write(mkpath(joinpath(folder, "package", name)) * "/Main.jl", "module $name\n# include(\"../../source/Box.jl\")\n$line\nend\n")
            write_entry("Code", "include(\"../../source/Box.jl\")"); write_entry("Measure", "include(\"../../measure/Box.jl\")"); write_entry("Alias", "using Test")
            has_code(name) = includes_file_of(joinpath(folder, "package", name, "Main.jl"), joinpath(folder, "source"))
            @test map(has_code, ("Code", "Measure", "Alias")) == (true, false, false)
        end
    end

    @testset "a list with values of many types" begin
        rules = include(joinpath(@__DIR__, "sample", "ListRules.jl"))
        whole, one, two, listed = Base.invokelatest(() -> [convert_program(rules, LIBRARY, part) for part in (nothing, "one type", "two types", "whole lists")])
        find_method(program, name) = only(converted for converted in program.definitions if converted.thing == (rules.packages[1], name))
        find_list_user(program) = find_method(program, :find_endings)
        get_names(program) = Set(converted.thing[2] for converted in program.definitions if converted.thing !== nothing)
        both = "in Format[PlainFormat(), TableFormat()]"
        @test occursin(both, find_list_user(whole).text) && all(values(whole.names.listed_things))
        # The list alone gives no type a value. So the part has nothing of the second type, and its list has no value of this type.
        @test occursin("in Format[PlainFormat()]", find_list_user(one).text) && isdisjoint(get_names(one), [:TableFormat, :get_table_ending])
        @test occursin(both, find_list_user(two).text) && issubset([:TableFormat, :get_table_ending], get_names(two))
        # A table of names in a replacement has the same rule, and a part can ask for whole lists.
        write_table(names, types) = string("in Pair{Symbol,Any}[", join((string("Pair{Symbol,Any}(:", name, ", ", type, ")") for (name, type) in zip(names, types)), ", "), "]\n")
        plain_rows = write_table(("PlainFormat", "PlainFile"), ("PlainFormat", "FormatFile{PlainFormat}"))
        all_rows = write_table(("PlainFormat", "TableFormat", "PlainFile", "TableFile"), ("PlainFormat", "TableFormat", "FormatFile{PlainFormat}", "FormatFile{TableFormat}"))
        # The part has values of `FormatFile`, and the row of the second file needs also the second format.
        @test occursin(plain_rows, find_method(one, :find_format_type).text) && all(is_accepted, one.definitions)
        @test all(program -> occursin(all_rows, find_method(program, :find_format_type).text), (whole, listed))
        @test occursin(both, find_list_user(listed).text) && :get_table_ending in get_names(listed)
        # A later conversion of the same definition gives the list of the part again.
        changed = Base.invokelatest(convert_definition, one.names, find_list_user(one).definition, Set([:result_type]))
        @test startswith(changed.text, "function find_endings()::Vector{String}\n") && occursin("in Format[PlainFormat()]", changed.text)
    end

    @testset "the methods for a union in a type argument" begin
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "UnionRules.jl")), LIBRARY)
        find_texts(name) = [converted.text for converted in program.definitions if converted.definition.kind === :method && converted.thing !== nothing && converted.thing[2] === name]
        find_heads(name) = [first(split(text, '\n')) for text in find_texts(name)]
        added = "function read_as(::Type{Union{Nothing,Name}}, value)\n    return ((value === nothing) ? nothing : read_as(Name, value))\n"
        @test count(text -> startswith(text, added), find_texts(:read_as)) == 1
        # One method for each union of the package that has `Nothing`, and none for the union of two numbers.
        @test count(head -> startswith(head, "function read_as(::Type{Union{Nothing,"), find_heads(:read_as)) == 4 && !any(contains("Union{Int,Float64}"), find_heads(:read_as))
        @test count(contains("the program in Leia has no method for this union"), find_texts(:read_as)) == 1
        # A union with a method of its own gets no other one, because Julia takes its own method.
        @test count(==("function read_as(::Type{KEY}, value)"), find_heads(:read_as)) == 1 && !any(contains("Union{Int,String}"), find_heads(:read_as))
        # The limit of the variable leaves out `Union{Missing,String}`, and a variable in two arguments changes nothing.
        @test count(contains("{Union{Missing,Int}}"), find_heads(:name_part)) == 1 && !any(contains("{Union{Missing,String}}"), find_heads(:name_part))
        @test length(find_texts(:fill_missing)) == 1
        # A method that calls its type parameter stays one method, and only the struct with a method of its own has another one.
        @test [count(==("function read_as(::Type{$name}, value::AbstractDict)"), find_heads(:read_as)) for name in ("Greeting", "Farewell", "Silence")] == [0, 0, 1]
        @test any(contains(r" T\(Dict\{(String,)?Any\}\(value\)\)"), find_texts(:read_as)) && count(startswith("function read_as(type::Type{T}, value::AbstractDict) where {T<:Message}"), find_heads(:read_as)) == 1
        @test !any(startswith("function read_as(::Type{Message}"), find_heads(:read_as))
    end

    @testset "a package outside of the program gives its names up" begin
        mktempdir() do folder
            near, far = joinpath(folder, "program", "NearPlaces.jl"), joinpath(folder, "library", "src", "FarPlaces.jl")
            foreach(file -> mkpath(dirname(file)), (near, far))
            write(near, "module NearPlaces\nstruct Place\n    size::Int\nend\nmodule Inner\nstruct Spot\n    size::Int\nend\nend\nstruct Spot\n    size::Int\nend\nend\n")
            write(far, "module FarPlaces\nstruct Place\n    name::String\nend\nstruct Town\n    name::String\nend\nend\n")
            modules = Module[Base.include(Main, near), Base.include(Main, far)]
            rules = ProgramRules("two packages", joinpath(folder, "program", ""), modules, [near, far], path -> path)
            names = Base.invokelatest(convert_program, rules, LIBRARY).names.names
            @test names[(modules[1], :Place)] == "Place" && names[(modules[2], :Place)] == "Place_FarPlaces" && names[(modules[2], :Town)] == "Town"
            # Two types of the program with one name both get an ending.
            @test names[(modules[1], :Spot)] == "Spot_NearPlaces" && names[(Base.invokelatest(getglobal, modules[1], :Inner), :Spot)] == "Spot_Inner"
        end
    end

    @testset "a macro knows only the methods of the packages that its package loads" begin
        mktempdir() do folder
            identifiers = ["WordBase" => "0b6a3f1e-7c11-4a56-9f0e-3c1d5a7b9e01", "WordMore" => "0b6a3f1e-7c11-4a56-9f0e-3c1d5a7b9e02", "WordCheck" => "0b6a3f1e-7c11-4a56-9f0e-3c1d5a7b9e03"]
            "Write a package that loads `WordBase`, and give its first file."
            function write_package((name, identifier), code)
                entry = joinpath(folder, name, "src", "$name.jl")
                mkpath(dirname(entry))
                loads = name == "WordBase" ? "" : "[deps]\nWordBase = \"$(last(first(identifiers)))\"\n"
                write(joinpath(folder, name, "Project.toml"), "name = \"$name\"\nuuid = \"$identifier\"\nversion = \"0.1.0\"\n$loads")
                write(entry, "__precompile__(false)\nmodule $name\n$code\nend\n")
                return entry
            end
            call = "import WordBase\nget_word() = WordBase.@field_word size"
            entries = map(write_package, identifiers, ["get_field_word(::Val) = \"plain\"\nmacro field_word(name)\n    return get_field_word(Val(name))\nend",
                "$call\nWordBase.get_field_word(::Val{:size}) = \"wide\"\nget_late_word() = WordBase.@field_word size", call])
            push!(LOAD_PATH, folder)
            modules = try
                Module[Base.require(Base.PkgId(Base.UUID(identifier), name)) for (name, identifier) in identifiers]
            finally
                pop!(LOAD_PATH)
            end
            asked = Base.invokelatest(getglobal, first(modules), :get_field_word)
            rules = ProgramRules("three packages", joinpath(folder, ""), modules, entries, path -> path; macro_questions = Function[asked])
            program = Base.invokelatest(convert_program, rules, LIBRARY)
            find_text(owner, name) = only(converted.text for converted in program.definitions if converted.thing == (owner, name))
            @test isempty(program.failures) && occursin("return \"plain\"", find_text(modules[2], :get_word)) && occursin("return \"wide\"", find_text(modules[2], :get_late_word))
            # Julia compiles this package without `WordMore`, and the reader has read `WordMore` already.
            @test occursin("return \"plain\"", find_text(modules[3], :get_word))
            # After the read, the function has each method again.
            @test Base.invokelatest(asked, Val(:size)) == "wide" && Base.invokelatest(asked, Val(:name)) == "plain"
            @test ConverterModule.find_loaded_packages(modules[3], modules) == modules[[1, 3]] && ConverterModule.find_loaded_packages(Main, modules) == modules
        end
    end

    @testset "functions of Julia that are functions of the program" begin
        find_texts(name, program = SAMPLE) = [program.definitions[index].text for index in find_indices(name, program)]
        @test issubset([(Base, :parent), (Base, :parentindices)], SAMPLE.names.own_things) && ((Base, :ndims) in SAMPLE.names.own_things) == !haskey(LIBRARY.functions, "ndims") && get_name(SAMPLE.names, (Base, :parent)) == "parent"
        @test only(find_texts(:parent)) == "function parent(cut::CutBox)\n    return cut.whole\nend" && startswith(only(find_texts(:parentindices)), "function parentindices(cut::CutBox; from::Int = 0)")
        @test occursin("box = parent(box)", get_sample(:describe_cut).text) && Need((Base, :parent), 1) in get_sample(:describe_cut).needs
        @test all(name -> isempty(get_kinds(get_sample(name))), (:parent, :parentindices, :describe_cut, :list_whole_boxes, :name_missing_whole))
        # A keyword of a method of the program is no keyword of the language.
        @test occursin("return copy(cut; places = ", get_sample(:move_cut).text) && isempty(get_kinds(get_sample(:move_cut))) && is_accepted(only(converted for converted in SAMPLE.definitions if converted.thing == (Base, :copy)))
        @test get_sample(:add_numbers).text == string("function ", get_name(SAMPLE.names, (SampleProgram, :add_numbers))) * "(a::Int, b::Int)\n    total = (a + b)\n    return total\nend"
        @test get_sample(:has_known_names).text == "function has_known_names()\n    return true\nend"
        @test get_sample(:get_version_mark).text == "function get_version_mark(mark::Int)\n    return mark\nend"
        @test occursin("total = (total + values[1])\n    total = (total + values[2])\n", get_sample(:sum_first_two).text) && get_sample(:count_line_ending).text == "function count_line_ending()\n    return $(Sys.iswindows() ? 2 : 1)\nend"
        @test occursin("    depwarn(\"", get_sample(:get_old_width).text) && isempty(get_kinds(get_sample(:get_old_width)))
        # Julia has an earlier method of `invperm` for a list. A function of the language is no own one, and a name of the library neither. The small library has no `invperm`.
        @test get_kinds(get_sample(:invperm, COUNTED_SAMPLE)) == [:method_of_library]
        @test isdisjoint([(Base, name) for name in (:invperm, :length, :isempty, :wait, :hash)], SAMPLE.names.own_things)
        @test occursin("| `parent` | `parent` | 1 |\n| `parentindices` | `parentindices` | 1 |\n", sprint(write_report, SAMPLE, LeiaAnswer("0000000", make_verdicts(SAMPLE), String[])))
        # As soon as the library has the function, the methods go to it. A thing of the library that is not known as the same function gives a reason.
        definition = get_sample(:parent).definition
        for (text, name, kinds) in (("function Base.parent(items::Vector{Any})::Any\n    return items\nend\n", "Base.parent", Symbol[]), ("struct parent₁\nend\n", "Base.parent", [:method_of_library]))
            mktempdir() do folder
                write(joinpath(folder, "numbers"), ""); write(joinpath(folder, "list.leia"), "function identity₂(value)\n    return value\nend\n\n" * text)
                names = make_program_names(SAMPLE_RULES, read_library_files(folder), [definition], Dict{Tuple{Module, Symbol}, TestOrigin}())
                converted = convert_definition(names, definition)
                @test isempty(names.own_things) && startswith(converted.text, string("function ", name, "(")) && get_kinds(converted) == kinds
            end
        end
    end

    @testset "forms of the packages for tables" begin
        new_names = (:NumberTable, :get_first_row, :get_last_column, :replace_first_column!, :name_rows, :sum_rows, :select_smaller, :select_with_steps, :takes_missing, :get_unit, :get_next_number, :print_for_person, :print_for_page, :list_endings)
        @test all(name -> isempty(get_kinds(get_sample(name))), new_names)
        @test occursin("table[1, :]", get_sample(:get_first_row).text) && occursin("table[:, 1] = values", get_sample(:replace_first_column!).text)
        @test startswith(get_sample(:name_rows).text, "function name_rows(rows::Union{Int,Vector{Int},Colon} = :)")
        # Each value of an `ifelse` and the left side of `>:` run first, in the order of Julia. The name of a type needs no variable.
        @test occursin("temporary_1 = is_first\n    push!(steps, 2)\n    temporary_2 = length(steps)\n    push!(steps, 3)\n", get_older_sample(:select_with_steps).text)
        questions = [SAMPLE.definitions[index].text for index in find_indices(:has_whole_numbers)]
        @test any(contains("return (Int <: type)"), questions) && any(contains("temporary_1 = types[pop!(places)]\n    return (types[pop!(places)] <: temporary_1)"), questions)
        @test occursin("return (Missing <: T)", get_sample(:takes_missing).text)
        # A `show` with a format is a support function, also as the value of `sprint`.
        shown = [SAMPLE.definitions[index].text for index in find_indices(:show)]
        @test count(startswith("function show_in_format(io::IO, "), shown) == 2 && any(startswith("function show_in_format(io::IO, ::Val{Symbol(\"text/plain\")}, note::PrintedNote)\n"), shown)
        # A method of a print stays as it is. When Leia asks for its result type, it gets the type `Nothing` and a value.
        printed = only(filter(index -> occursin("note(", SAMPLE.definitions[index].text), find_indices(:show)))
        @test ConverterModule.write_source_form(SAMPLE.names, SAMPLE.definitions[printed]).state === :source
        @test convert_definition(SAMPLE.names, SAMPLE.definitions[printed].definition, Set([:result_type])).text ==
            "function Base.show(io::IO, note::PrintedNote)::Nothing\n    print(io, \"note(\", note.text, \")\")\n    return nothing\nend"
        @test occursin("sprint(((output) -> show_in_format(output, Val{Symbol(\"text/plain\")}(), value)))", get_sample(:print_for_person).text)
        @test occursin("show_in_format(output, Val(Symbol(\"text/html\")), note)", get_sample(:print_for_page).text)
        @test occursin("show_in_format(output, Val{Symbol(\"text/plain\")}(), value)); context = (:limit => true, :displaysize => (20, 100)))", get_sample(:print_for_model).text)
    end

    @testset "calls that need another form" begin
        new_names = (:add_each, :join_each, :write_with_hint, :apply_held, :take_held_value, :open_tin, :make_no_places, :copy_places, :count_new_places)
        @test filter(((name, kinds),) -> !isempty(kinds), [name => get_kinds(get_sample(name)) for name in new_names]) == []
        # The small library has no `sprint` with a context.
        @test LIBRARY === SMALL_LIBRARY || isempty(get_kinds(get_sample(:print_for_small_place)))
        @test occursin("return (+)(first, others...)\n", get_older_sample(:add_each).text) && occursin("return string(\"row: \", others...)\n", get_older_sample(:join_each).text)
        # Leia refuses the call when only the run knows the count of the list.
        message = "the call of `+` with a list whose count only the run knows is not in the language yet"
        @test find_message_kind(message) === :splat
        counted = convert_definition(SAMPLE.names, get_sample(:add_each).definition, Set([:counted_call, :older_forms])).text
        @test occursin(r"(\w+) = first\n    for (\w+) in others\n        \1 = \(\1 \+ \2\)\n    end\n", counted)
        @test occursin("buffer = IOBuffer()\n", get_sample(:write_with_hint).text)
        @test occursin("context = (Pair(:limit, true), Pair(:compact, true))", get_sample(:print_for_small_place, COUNTED_SAMPLE).text)
        @test occursin("return Int[]\n", get_sample(:make_no_places).text) && occursin("return collect(Int, places)\n", get_sample(:copy_places).text)
        @test occursin("length(Vector{Int}(undef, count))", get_sample(:count_new_places).text)
        @test occursin("            rethrow()\n", get_sample(:open_tin).text) && occursin("        throw(ErrorException(string(\"no tin with \", name)))\n", get_sample(:open_tin).text)
        # A size hint with an effect stays, and so does another keyword. Leia refuses the call then.
        write_buffer(code) = convert_definition(SAMPLE.names, Definition(:method, SampleProgram, "", 1, code, code, nothing)).text
        @test occursin("IOBuffer()", write_buffer(:(write_with_hint(n::Int) = IOBuffer(; sizehint = max(n, 16)))))
        @test occursin(r"IOBuffer\(;? ?sizehint = pop!\(list\)\)", write_buffer(:(write_with_hint(list) = IOBuffer(; sizehint = pop!(list)))))
        @test occursin(r"IOBuffer\(;? ?append = true\)", write_buffer(:(write_with_hint() = IOBuffer(; append = true))))
        # Leia names the variable that has a `Ref`.
        ask(name, value, type) = (program = ConvertedProgram(SAMPLE.names, copy(SAMPLE.definitions), String[], nothing, SAMPLE.replacements); index = only(find_indices(name, program));
            write_other_form!(program, index, "only a tuple, a pair or an array gives its parts, $value gives $type"); program.definitions[index].text)
        @test occursin("(temporary_1::Ref{Any}, value::Int)\n    action = temporary_1[]\n", ask(:apply_held, "temporary_1", "Ref{Any}"))
        @test occursin("    value = place[]\n", ask(:take_held_value, "place", "<:Ref{Any}"))
        @test find_message_kind("only a tuple, a pair or an array gives its parts, value gives Any; test it with `isa` first") === :open_parts
    end

    @testset "a module with a table of its names" begin
        rules = include(joinpath(@__DIR__, "sample", "ModuleRules.jl"))
        with_table, without = Base.invokelatest(() -> [convert_program(chosen, LIBRARY, "modules") for chosen in (rules, make_module_rules())])
        find_method(program, name) = only(converted for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === name)
        @test find_method(with_table, :find_shape_module).text == "function find_shape_module()\n    return Module(:Shapes, Symbol(\"Main.ModuleProgram.Shapes\"))\nend"
        # The rules do not name this module, so a question for its names stops.
        @test occursin("return Module(:Colors, Symbol(\"Main.ModuleProgram.Colors\"))\n", find_method(with_table, :find_color_module).text)
        table = find_method(with_table, :read_table_of_ModuleProgram_Shapes)
        # A row has the name, its marks, the place of a function that has only its name in the table, and the module that the name comes from.
        table_names = find_method(with_table, :NAMES_OF_ModuleProgram_Shapes)
        has_row(name, marks, home = "") = occursin(string("\\x1e", name, "\\x1f", marks, "\\x1f", home, "\\x1f"), table_names.text)
        has_value(name, text) = occursin(string("    if (name === ", name, ")\n        return ", text, "\n    end\n"), table.text)
        # The program reads the text of the names one time, as the value of a constant.
        @test is_accepted(table_names) && startswith(table_names.text, "const NAMES_OF_ModuleProgram_Shapes = make_module_names(") && endswith(table_names.text, ", Symbol(\"Main.ModuleProgram.Shapes\"))")
        @test occursin("    if (part === :names)\n        return NAMES_OF_ModuleProgram_Shapes\n    end\n", table.text)
        @test is_accepted(table) && has_row("SIDE_COUNT", "e") && has_row("hide_box", "") && has_row("LEVEL", "") && has_row("@draw", "f") && has_row("eval", "f", "Core") && has_row("BoxOrWidth", "")
        @test has_value(":SIDE_COUNT", "4") && has_value(":hide_box", "hide_box") && has_value(":Box", "Box") && !occursin("name === :LEVEL", table.text) && endswith(table.text, "\n    return LostValue(name)\nend")
        # A type with an open part is no value in Leia, so its place in the table says that the value is lost.
        @test has_row("PairWithNumber", "") && has_value(":PairWithNumber", "LostValue(:PairWithNumber)")
        @test find_method(with_table, :SizedPile).text == "const SizedPile = Pile{<:Any,<:Integer}" && has_value(":SizedPile", "LostValue(:SizedPile)") && has_value(":Pile", "Pile")
        # The head says the type of the result: a constant in the table can need the table, and Leia finds no type in such a circle.
        @test startswith(table.text, "function read_table_of_ModuleProgram_Shapes(part::Symbol, name::Symbol)::Any\n")
        @test has_value(":Shapes", "Module(:Shapes, Symbol(\"Main.ModuleProgram.Shapes\"))")
        # A value that the program does not get is lost in the table, and the other values stay. Another message changes nothing.
        place = only(findall(converted -> converted === table, with_table.definitions))
        find_line(text) = findfirst(==(text), split(table.text, '\n'))
        @test !lose_table_values!(with_table, place, [1, find_line("    if (part === :names)")]) && lose_table_values!(with_table, place, [find_line("        return Box"), find_line("        return hide_box")])
        lost_table = with_table.definitions[place].text
        @test all(name -> occursin(string("    if (name === :", name, ")\n        return LostValue(:", name, ")\n    end\n"), lost_table), ("Box", "hide_box")) && occursin("return 4\n", lost_table)
        @test !lose_table_values!(with_table, place, [find_line("        return Box")]) && count("LostValue(:", lost_table) == count("LostValue(:", table.text) + 2
        with_table.definitions[place] = table
        # An error with a slot counts its line from the start of the definition, and an error of the reader from the start of the whole text.
        lines = Dict{Int, Vector{Int}}(); entries = [Dict("slot" => "read_table_of_ModuleProgram_Shapes(Symbol, Symbol)", "line" => 6, "message" => "one"), Dict("line" => 28, "message" => "two")]
        ConverterModule.find_errors!(Returns(false), String[], with_table, [place], [(21, place)], entries; lines)
        @test lines == Dict(place => [6, 8])
        # The docstring of the name itself has no signature, and the one of a module stands behind the module around it.
        own_docstrings, other_docstrings = Base.invokelatest(() -> ConverterModule.write_docstring_rows(ModuleProgram.Shapes))
        @test occursin("\x1emeasure_box\x1f\x1d\x1fMeasure a box.\n\x1dTuple{Main.ModuleProgram.Shapes.Box, Int64}\x1fMeasure a box and add an edge.", own_docstrings)
        @test occursin("\x1eMain.ModuleProgram.Shapes\x1fMain.ModuleProgram\x1d\x1fThe shapes of a drawing.", other_docstrings) && !occursin("The shapes of a drawing.", table.text)
        # The program asks for no docstring, so it has no table of them.
        @test !any(converted -> converted.thing !== nothing && startswith(string(converted.thing[2]), "read_docstrings_of_"), with_table.definitions)
        @test occursin("(has_named_value(find_module_table, mod, name) ? get_named_value(find_module_table, mod, name) : ", find_method(with_table, :find_value).text) && occursin("exports_name(find_module_table, mod, name)", find_method(with_table, :find_owner).text)
        @test occursin("return get_named_value(find_table_near_ModuleProgram_Shapes, Module(:Shapes, Symbol(\"Main.ModuleProgram.Shapes\")), name)", find_method(with_table, :get_shape_value).text)
        @test find_method(with_table, :get_home).text == "function get_home()\n    return Module(:Shapes, Symbol(\"Main.ModuleProgram.Shapes\"))\nend"
        # Two modules have a function with this name, and `nameof` gives the name of Julia for it.
        @test has_value(":get_label", "get_label_Shapes") && find_method(with_table, :find_value_name).text ==
            "function find_value_name(mod::Module, name::Symbol)\n    return get_name_in_julia(get_name_of(get_named_value(find_module_table, mod, name)))\nend"
        @test find_method(with_table, :get_name_in_julia).text == "function get_name_in_julia(name::Symbol)\n    if (name === :get_label_Colors)\n        return :get_label\n    end\n" *
            "    if (name === :get_label_Shapes)\n        return :get_label\n    end\n    return name\nend"
        # Without a table, the program has no module as a value, and no test of a type can find one.
        @test all(name -> get_kinds(find_method(without, name)) == [:module_as_value], (:find_shape_module, :find_color_module, :get_home))
        @test occursin("(value isa Module)", find_method(with_table, :is_module).text) && !occursin("Module", find_method(without, :is_module).text)
        # A function whose method can not have a text is a value of the table, so it gets a method that takes no value.
        letters = only(findall(converted -> converted.thing !== nothing && converted.thing[2] === :count_letters, with_table.definitions)); own_letters = with_table.definitions[letters]
        answer = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[]); stop_unconverted_methods!(answer, with_table)
        @test has_value(":count_letters", "count_letters") && !is_accepted(own_letters) && is_accepted(with_table.definitions[letters])
        @test startswith(with_table.definitions[letters].text, "function count_letters(value::Never, values...)::Any\n") && occursin("TypeVar", answer.stopping_methods[letters].message)
        # A method stops only at the statement without a text, when nobody reads the value of this statement. The error has the name of the method and the reason.
        find_place(name) = only(findall(converted -> converted.thing !== nothing && converted.thing[2] === name && converted.definition.kind === :method, with_table.definitions))
        answering = find_place(:compute_answer); own_answer, first_verdict = answer.own_definitions[answering], answer.stopping_methods[answering]
        @test !is_accepted(own_answer) && answer.partial_methods == Set([answering]) && occursin("    if !(answer isa Expr)\n        return answer\n    end\n", with_table.definitions[answering].text)
        last_call = "invokelatest" in LIBRARY.names ? "invokelatest(run_answer, " : "run_answer("
        @test occursin("\n        stop_at_missing_form(\"the program has no text for a statement of ModuleProgram.compute_answer (`eval`: `eval`)\")\n    end\n    return $last_call", with_table.definitions[answering].text)
        # The whole body stops when its first statement has no text, and when the method needs the value of the statement.
        function write_partial_text(form)
            push!(with_table.definitions, convert_definition(with_table.names, Definition(:method, ModuleProgram, "", 1, form, form, nothing)))
            @test !is_accepted(last(with_table.definitions))
            partial = write_partial_method(with_table, lastindex(with_table.definitions)); pop!(with_table.definitions)
            return partial === nothing ? "" : partial.text
        end
        @test write_partial_text(:(function run_answer(code, name::Symbol); Core.eval(ModuleProgram, code); return name; end)) == ""
        @test write_partial_text(:(function run_answer(code, name::Symbol); value = Core.eval(ModuleProgram, code); return value; end)) == ""
        # A `catch` of an executable would take the stop, so the whole body stops then too. A `finally` does not take it, and neither does the `catch` before the statement.
        @test write_partial_text(:(function run_answer(code, names::Vector{Symbol}); push!(names, :one); try; Core.eval(ModuleProgram, code); catch; return nothing; end; return names; end)) == ""
        @test count("stop_at_missing_form", write_partial_text(:(function run_answer(code, names::Vector{Symbol}); push!(names, :one); try; Core.eval(ModuleProgram, code); finally; push!(names, :two); end; return names; end))) == 1
        @test count("stop_at_missing_form", write_partial_text(:(function run_answer(code, names::Vector{Symbol}); try; push!(names, :one); catch; Core.eval(ModuleProgram, code); end; Core.eval(ModuleProgram, code); return names; end))) == 2
        # The lines and the variables of a statement without a text go away with it. No run goes on behind the stop, and Leia takes no statement there.
        @test write_partial_text(:(function run_answer(code, names::Vector{Symbol}); push!(names, :one); push!(names, Core.eval(ModuleProgram, [name for name in code])); push!(names, :two); return names; end)) ==
            "function run_answer(code, names::Vector{Symbol})\n    push!(names, :one)\n    stop_at_missing_form(\"the program has no text for a statement of ModuleProgram.run_answer (`eval`: `eval`)\")\nend"
        # The next statements stay when a path goes around the stop, and they go away when each path of an `if` or a `try` stops.
        write_body(body) = write_partial_text(Expr(:function, :(run_answer(code, names::Vector{Symbol})), Expr(:block, :(push!(names, :one)), body, :(push!(names, :two)), :(return names))))
        stop_call = :(Core.eval(ModuleProgram, code))
        @test all(body -> endswith(write_body(body), "\n    push!(names, :two)\n    return names\nend"), [:(isempty(names) || $stop_call), :(if isempty(names); $stop_call; end)])
        @test all(body -> !occursin(":two", write_body(body)) && occursin("stop_at_missing_form", write_body(body)),
            [stop_call, :(if isempty(names); $stop_call; else; push!(names, :last); $stop_call; end), :(try; $stop_call; finally; push!(names, :last); end)])
        push!(answer.kept, answering)
        @test occursin("\n| Method that only stops | Reason |\n|---|---|\n| `ModuleProgram.Shapes.count_letters(variable::TypeVar)` | `a type parameter in a form that Leia does not have: 'TypeVar'` |\n", sprint(write_stored_program, with_table, answer))
        @test occursin("- Refused methods that work here until a run reaches a statement without a text: 1: `ModuleProgram.compute_answer(answer, steps::Vector{Symbol})`.\n", sprint(write_stored_program, with_table, answer))
        # When Leia refuses the text of such a method, the whole body stops, and the first verdict stays.
        @test stop_method!(answer, with_table, answering, LeiaVerdict(:refused, "a wrong call")) && isempty(answer.partial_methods) && with_table.definitions[answering].forms ⊇ [:stopping_body]
        @test answer.own_definitions[answering] === own_answer && answer.stopping_methods[answering] === first_verdict
        @test Base.invokelatest(() -> ModuleProgram.compute_answer(:(1 + 2), Symbol[])) == 3
        restore_own_texts!(answer, with_table); @test with_table.definitions[letters] === own_letters
        @test Base.invokelatest(() -> (ModuleTest.test_modules(); true))
    end

    @testset "the module of a type" begin
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "HomeRules.jl")), LIBRARY, "homes")
        get_text(name) = only(converted.text for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === name)
        @test get_text(:find_home) == "function find_home(type::Type)\n    return get_module_in_julia(get_home_line(type))\nend"
        @test occursin("(get_module_in_julia(get_root_line(get_module_in_julia(get_home_line(typeof(value))))) === Module(:Main))", get_text(:is_own_value))
        @test occursin("get_full_name(get_module_in_julia(get_home_line(type)))", get_text(:get_module_path)) && occursin("length(get_full_name(mod))", get_text(:count_outer_modules))
        @test occursin("key = get_type_name(typeof(value))", get_text(:count_by_struct))
        @test occursin("(make_package_number(find_package_number, get_module_in_julia(get_home_line(typeof(value)))) == id)", get_text(:is_from_package))
        @test occursin("get_type_name(supertype(type))", get_text(:group_by_type_above)) && occursin("get(groups, get_type_name(plain), ())", get_text(:find_types_below))
        # The converter knows these answers.
        shapes = "    return Module(:Shapes, Symbol(\"Main.HomeProgram.Shapes\"))\n"
        @test occursin(shapes, get_text(:get_box_home)) && occursin(shapes, get_text(:get_circle_home))
        # The lines have the names of Leia, where the two types `Box` have different names, and no value of a type.
        table = get_text(:get_module_in_julia)
        has_home(line, path) = occursin(string("\\x1e", line, "\\x1f", path, "\\x1e"), table)
        @test has_home("module Main.HomeProgram.Shapes.Round", "Main.HomeProgram.Shapes") && has_home("Circle", "Main.HomeProgram.Shapes.Round") && has_home("Int64", "Core") && has_home("Array", "Core")
        @test has_home("root Main", "Main") && startswith(table, "@noinline function get_module_in_julia(line::String)\n    return find_home_module(\"\\x1e") && endswith(table, "\", line)\nend")
        # A search in the text needs the rows in the order of their lines.
        home_lines = [first(split(row, "\\x1f")) for row in split(table, "\\x1e")[2:end]]
        @test issorted(home_lines) && allunique(home_lines)
        # A program that asks no type for its module has no such function.
        @test !any(converted -> converted.thing !== nothing && converted.thing[2] === :get_module_in_julia, SAMPLE.definitions)
        @test Base.invokelatest(() -> (HomeTest.test_homes(); true))
    end

    @testset "arrays with two dimensions" begin
        rules = include(joinpath(@__DIR__, "sample", "GridRules.jl")); with_matrices = deepcopy(SMALL_LIBRARY)
        find_text(name, library) = [converted.text for converted in Base.invokelatest(convert_program, rules, library).definitions if converted.thing !== nothing && converted.thing[2] === name]
        # Without the group for matrices in the library, such a type has a reason.
        @test !any(contains("Matrix{"), find_text(:Board, with_matrices))
        push!(with_matrices.language_names, "_join_rows")
        boards = find_text(:Board, with_matrices)
        @test startswith(boards[1], "struct Board\n    squares::Matrix{Square}\n") && any(contains("squares = Matrix{Square}(undef, 0, 0)"), boards)
        @test any(contains("[Square(nothing) for _ in 1:rows, _ in 1:columns]"), boards)
        @test only(find_text(:make_table, with_matrices)) == "function make_table(rows::Int, columns::Int)\n    return Int[((row * 10) + column) for row in 1:rows, column in 1:columns]\nend"
        @test occursin("for left in 1:count, right in 1:count if (left != right)]", only(find_text(:list_sums, with_matrices)))
    end

    @testset "a method that makes its code for each type" begin
        rules = include(joinpath(@__DIR__, "sample", "GeneratedRules.jl")); package = only(rules.packages)
        program = Base.invokelatest(convert_program, rules, SMALL_LIBRARY)
        find_methods(name, program = program) = [converted for converted in program.definitions if converted.thing == (package, name) && converted.definition.kind === :method]
        find_added(name) = [converted for converted in find_methods(name) if converted.definition.macro_name === ConverterModule.ADDED]
        # Each type of the rules gets a method. `Place` has one of its own for the names, and Julia takes this one.
        @test only(find_added(:get_field_names)).text == "function get_field_names(::Type{Options})\n    return (\"depth\", \"has_lines\")\nend"
        # A hint for the compiler goes away, and a macro of the program gets its code.
        @test [first(split(converted.text, '\n')) for converted in find_added(:find_field)] == [string("function find_field(::Type{", type, "}, name::String)") for type in ("Options", "Place")]
        @test all(is_accepted, find_added(:find_field)) && occursin("    if (name == get_field_names(Options)[2])\n        return 2\n    end\n    return 0\nend", find_added(:find_field)[1].text)
        # A type that the code has as a value gets its name.
        @test occursin("        if !(value isa Bool)\n            return false\n        end\n        list.values[2] = value\n", find_added(:set_field!)[1].text)
        # The method for the other types stops with its name. The part behind an `else` is right for them.
        others(name) = only(converted for converted in find_methods(name) if converted.definition.macro_name === nothing && occursin("where", converted.text))
        @test all(name -> occursin(string("so there is no code for it in GeneratedProgram.", name, "\")\nend"), others(name).text) && is_accepted(others(name)), (:get_field_names, :find_field, :set_field!))
        @test occursin("return length(fieldnames(typeof(value)))", others(:count_fields).text) && occursin("return 2", find_added(:count_fields)[1].text)
        # A method with a union of exact types names its types itself. The code reads the type of the argument there, and its value in the made code.
        rounds = [converted.text for converted in find_added(:count_rounds)]
        @test [first(split(text, '\n')) for text in rounds] == ["function count_rounds(context::LongContext)", "function count_rounds(context::ShortContext)"]
        @test [count("context.state = (context.state + 1)\n", text) for text in rounds] == [16, 4] && all(is_accepted, find_added(:count_rounds))
        # Without a type of the rules, or when the code reads the types of two arguments, the method keeps its reason.
        @test !is_accepted(only(find_methods(:is_same_type)))
        without = Base.invokelatest(convert_program, ProgramRules(rules.name, rules.root, rules.packages, rules.entries, rules.area_of), SMALL_LIBRARY)
        @test get_reason_text.(collect(keys(only(converted for converted in find_methods(:find_field, without)).reasons))) == ["a method that makes its code for each type: `@generated`"]
    end

    @testset "the constants of a package that a start makes" begin
        file = joinpath(@__DIR__, "sample", "LoadProgram.jl")
        package = include(file); lines = IOBuffer()
        found = Base.invokelatest(make_package_constants, package, file; report = lines)
        # A list, a table, a lock, a number that `__init__` writes, and a list that it fills from the environment.
        @test map(last, found) == [:NAMES, :SIZES, :SIZE_LOCK, :LIMIT, :OTHER_NAMES] && all(==(package), map(first, found))
        @test split(String(take!(lines)), '\n'; keepempty = false) == [string("the start can not make the constant ", join(fullname(package), '.'), '.', reason) for reason in
            ("FILLED_NAMES: its code gives another content than the load, or a part of another constant", "NAME_LISTS: its code gives another content than the load, or a part of another constant",
             "OPEN_SIZES: its code leaves the content of its memory open", "OPEN_COUNT: its code leaves the content of its memory open",
             "PLACES: `__init__` changes it with a variable of its own", "STEP: `__init__` changes it with a variable of its own")]
        rules = ProgramRules("the constants of a load", @__DIR__, Module[package], [file], path -> ""; start_constants = found)
        program = Base.invokelatest(convert_program, rules, SMALL_LIBRARY)
        get_text(name) = only(converted.text for converted in program.definitions if converted.thing == (package, name) && converted.definition.kind === :constant)
        # The value of the start has the number of `__init__`, because no program of Leia runs this function. A list that is left out is refused, so it can not be empty in silence.
        @test occursin("    value_of_load[] = max(EDGE_COUNT, 16)\n    return value_of_load\nend", get_text(:LIMIT)) && occursin("Dict", get_text(:SIZES))
        @test occursin(r"    if haskey\(.*, \"LOAD_PROGRAM_NAMES\"\)\n", get_text(:OTHER_NAMES)) && occursin("push!(value_of_load, name)", get_text(:OTHER_NAMES))
        @test !is_accepted(only(converted for converted in program.definitions if converted.thing == (package, :FILLED_NAMES)))
    end

    @testset "a program that asks for all its modules" begin
        # A `using` line in a quoted code has names with one part.
        asks = ConverterModule.asks_for_all_modules
        @test !asks(:(Core.eval(scratch, :(using .Shapes: Box, Round as Circle)))) && asks(:(for mod in Base.Docs.modules end)) && asks(:(Docs.modules)) && asks(:(Base.loaded_modules)) && !asks(:(shape.modules))
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "NamesRules.jl")), LIBRARY, "names")
        get_text(name) = only(converted.text for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === name)
        # The small library of these tests lacks functions such as `sort!`, so only the run in Leia below has each text. The tables need none of them.
        tables = filter(converted -> converted.thing !== nothing && converted.thing[1] === ConverterModule.OpenTypeModule && startswith(string(converted.thing[2]), r"read_|find_"), program.definitions)
        @test program.failures == [] && length(tables) > 6 && all(is_accepted, tables) && !any(converted -> :module_as_value in get_kinds(converted), program.definitions)
        @test occursin("for (id, mod) in get_loaded_modules()\n", get_text(:find_package)) && occursin("Module[mod_2 for mod_2 in list_loaded_modules() if ", get_text(:collect_modules))
        @test occursin("is_deprecated_name(find_module_table, mod_2, name) || !has_named_value(find_module_table, mod_2, name)", get_text(:collect_modules)) && occursin("find_name_owner(find_module_table, mod_2, name) === mod_2", get_text(:collect_structs))
        @test occursin("table = get_docstrings(find_docstring_table, documenting; autoinit = false)\n", get_text(:read_docstrings)) && occursin("for documenting in list_documented_modules()\n", get_text(:read_docstrings))
        @test occursin("return make_binding(find_module_table, get_module_in_julia(get_home_line(body)), get_inner_name(body))\n", get_text(:get_type_binding))
        # The rules name no module, so a table has the value of a type and of a plain constant, and only the name of a function.
        table, table_names = get_text(:read_table_of_NamesProgram_Shapes), get_text(:NAMES_OF_NamesProgram_Shapes)
        @test occursin("\\x1emeasure_round\\x1ffu\\x1fMain.NamesProgram.Shapes.Round\\x1fmeasure_circle\\x1f", table_names) && occursin("\\x1emeasure_box\\x1fef\\x1f\\x1f\\x1f", table_names)
        @test occursin("name === :Box)\n        return Box\n", table) && occursin("name === :EDGE_COUNT)\n        return 4\n", table) && !occursin(r"name === :(measure_box|SIDE_NAMES|eval)\)", table)
        @test occursin("\\x1eCircle\\x1fe\\x1f\\x1f\\x1fMain.NamesProgram.Shapes.Round\\x1e", table_names) && occursin("\\x1fwidth\\x1fThe width in points.", get_text(:read_docstrings_of_NamesProgram_Shapes))
        @test occursin("PkgId(\"NamesProgram\")", get_text(:get_loaded_modules)) && endswith(get_text(:find_module_table), "\n    return read_no_table\nend")
        @test occursin("haskey(get_loaded_modules(), package)", get_text(:find_exported_names)) && occursin("exports_name(find_module_table, get_loaded_modules()[package], name)", get_text(:find_exported_names))
        # A module that the program only uses is a value in the table of `Round`, so it has its own line.
        homes = get_text(:get_module_in_julia)
        @test all(line -> occursin(string("\\x1e", line, "\\x1fLogging\\x1e"), homes), ("home Logging", "module Logging", "root Logging"))
        @test occursin("\\x1ehome Base.Iterators\\x1fBase.Iterators\\x1e", homes) && occursin("\\x1emodule Base.Iterators\\x1fBase\\x1e", homes)
        # The program has no package that a call can load, so the call gives one that is there, and its table has the types of it only.
        @test occursin("return get_named_value(find_module_table, get_required_package(package), name)\n", get_text(:load_type)) && occursin("the program does not have the package ", get_text(:get_required_package))
        # The function finds the table of a path by its place in the constant with the paths.
        paths = split(only(match(r"make_path_places\(\"(.*)\"\)$", get_text(:MODULE_TABLE_PLACES)).captures), "\\x1f")
        @test occursin(string("(place === ", findfirst(==("Dates"), paths), ")\n        return read_table_of_Dates\n"), get_text(:find_module_table)) && occursin("(name === :Date)", get_text(:read_table_of_Dates)) && !occursin("(name === :day)", get_text(:read_table_of_Dates))
        # A program that asks for no module has no table.
        @test !any(converted -> converted.thing !== nothing && startswith(string(converted.thing[2]), "read_table_of_"), SAMPLE.definitions)
        @test Base.invokelatest(() -> (NamesTest.test_names(); true))
    end

    @testset "a change of a program that runs reaches the names of a module" begin
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "ChangeRules.jl")), LIBRARY, "changes")
        @test program.failures == []
        # The sample writes the new names as the converter writes them: the text of today with a row for one more function.
        names_text = only(converted.text for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === :NAMES_OF_ChangeProgram_Shapes)
        new_text = replace(names_text, "\\x1emeasure_box" => "\\x1emeasure_area\\x1fe\\x1f\\x1f\\x1f\\x1emeasure_box")
        @test new_text != names_text && occursin(replace(new_text, '\\' => "\\\\"), read(joinpath(@__DIR__, "sample", "ChangeReplacements.leia"), String))
        @test Base.invokelatest(() -> (ChangeTest.test_changes_of_a_module(); true))
    end

    @testset "jumps, and definitions that depend on Julia" begin
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "JumpRules.jl")), LIBRARY)
        find_methods(name) = [converted for converted in program.definitions if converted.definition.kind === :method && converted.thing !== nothing && converted.thing[2] === name]
        jumping = (:read_digits, :name_sign, :check_size, :count_down, :name_letter, :find_even)
        @test is_expected_failure(only(program.failures)) && all(name -> isempty(get_kinds(only(find_methods(name)))), (jumping..., :get_age, :make_bytes))
        # A jump and its label stay as they are, also behind a `return`.
        reading = only(find_methods(:read_digits)).text
        @test count("stop_reading(", reading) == 1 && count("@goto invalid\n", reading) == 6 && occursin("    @label invalid\n", reading)
        @test occursin("    @label again\n    count = (count - 1)\n    if (count > 3)\n        @goto again\n    end\n    return count\nend", only(find_methods(:count_down)).text)
        @test occursin("    return 0\n    @label found\n", only(find_methods(:find_even)).text) && occursin("    else\n        @label other\n        return \"letter\"\n", only(find_methods(:name_letter)).text)
        # In the older form, each jump to a last call that throws is this call. The last statements stay behind the text only where a path without a jump reaches them.
        write_older(name) = convert_definition(program.names, only(find_methods(name)).definition, Set([ConverterModule.OLDER_FORMS]))
        older = write_older(:read_digits)
        @test isempty(get_kinds(older)) && count("stop_reading(problem, place)", older.text) == 6 && !occursin("goto", older.text)
        @test count("stop_reading(", write_older(:name_sign).text) == 1 && count("stop_reading(", write_older(:check_size).text) == 2
        # A label in front of other statements, and a name with two meanings, have no older form.
        @test all(name -> unique(get_kinds(write_older(name))) == [:other_form], (:count_down, :name_letter, :find_even))
        # A label that no jump names stays too, and the older form leaves it out.
        @test occursin("    @label positive\n", only(find_methods(:get_sign)).text) && isempty(get_kinds(write_older(:get_sign))) && !occursin("positive", write_older(:get_sign).text)
        # The program has the definitions of the Julia that runs the converter. A question about the program itself keeps its reason.
        @test occursin("\"new\"", only(find_methods(:get_age)).text) && isempty(find_methods(:get_early_age)) && isempty(find_methods(:get_name))
        # A variable, a method behind `@eval` with a value of the load, a call that changes a list, and a question about a constant of the program.
        @test [converted.definition.line for converted in program.definitions if :top_level_code in get_kinds(converted)] ==
              map(find_jump_line, ["vowels = ", "@eval is_first_letter", "pushfirst!(LETTERS", "if HAS_NAMES"])
    end

    @testset "forms that the parser of Julia has" begin
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "JumpRules.jl")), LIBRARY)
        find_all(name) = [converted for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === name]
        # A function with `new` in its text stands in the struct, behind a line that names it, and each call has its name.
        part = only(find_all(:TextPart))
        @test isempty(get_kinds(part)) && occursin("    global change_kind\n    function change_kind(part::TextPart, kind)\n        return new(UInt32(kind), getfield(part, :size))\n    end\n", part.text)
        @test occursin("    global double_size\n    function double_size(part::TextPart)\n        return new(", part.text) && count("function TextPart(", part.text) == 1
        # A part that only calls such a function gets the struct.
        @test program.names.names[(Main.JumpProgram, :change_kind)] == "change_kind" && ConverterModule.find_lost_names(program.names, program.definitions) == []
        whole_part = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "JumpRules.jl")), LIBRARY, "jumps")
        @test is_expected_failure(only(whole_part.failures)) && any(converted -> converted.thing !== nothing && converted.thing[2] === :TextPart, whole_part.definitions)
        # The variable lives outside of the loop, so its line stays.
        listing = only(find_all(:list_part_kinds))
        @test isempty(get_kinds(listing)) && startswith(listing.text, "function list_part_kinds(parts::Vector{TextPart})\n    local kinds\n    for part in parts\n        if @isdefined(kinds)\n")
        stopping = only(find_all(:stop_with_words))
        @test isempty(get_kinds(stopping)) && startswith(stopping.text, "function stop_with_words(words::Vararg{String,N}) where {N}\n")
        @test occursin("((value isa type) && (type <: Pair))", only(find_all(:is_pair_of_type)).text)
        # Julia fills the parts of the code behind `@eval` while it loads the program. A part that reads a list keeps the reason.
        @test isempty(get_kinds(only(find_all(:is_vowel)))) && occursin("(letter == 'a') || ((letter == 'e') || ", only(find_all(:is_vowel)).text)
        @test isempty(find_all(:is_first_letter)) && count(converted -> :evaluation in get_kinds(converted), program.definitions) == 1
        # The code of the table reads a variable that only the load has, so the program gets the value of the load.
        table = only(find_all(:VOWEL_PLACES))
        @test !(:computed_constant in get_kinds(table)) && startswith(table.text, "const VOWEL_PLACES") && occursin(r"'i'(\] =| =>) 3", table.text) && !occursin("vowels", table.text)
        # No code uses the value of the method, so it has the result type `Nothing`, and a call without a value can stand at its end.
        skip = only(find_indices(:skip_item, program))
        @test endswith(program.definitions[skip].text, "\n    skip_spaces(place, text)\nend") && occursin("\n        return\n", program.definitions[skip].text)
        @test write_other_form!(program, skip, "skip_item(Ref{Int}, String) calls itself and needs a written result type")
        @test occursin("text::String)::Nothing\n", program.definitions[skip].text) && occursin("\n        return nothing\n", program.definitions[skip].text) && endswith(program.definitions[skip].text, "\n    skip_spaces(place, text)\n    return nothing\nend")
        # The method that gets the closure comes back to the method that gives it. Only the first one gets a result type, also when two methods give a closure to it.
        taker, giver, counter = (only(find_indices(name, program)) for name in (:read_brackets, :read_item, :count_items))
        message = "read_item(String, Int) gives a closure of its own to read_brackets(Any, String, Int), which needs a written result type"
        messages = Dict(giver => [message], counter => [replace(message, "read_item(String, Int)" => "count_items(String)")])
        @test write_other_forms!(program, collect(eachindex(program.definitions)), Set([giver, counter]), messages) == Set([taker, giver, counter]) && isempty(program.definitions[counter].forms)
        @test startswith(program.definitions[taker].text, "function read_brackets(finish::F, text::String, place::Int)::Any where {F}\n") && isempty(program.definitions[giver].forms)
        # The program takes the function and the struct with their text from a source file of Julia. The report shows this file.
        @test isempty(get_kinds(only(find_all(:unblock)))) && startswith(only(find_all(:unblock)).text, "function unblock(ex)\n    while isexpr(ex, Symbol(\"hygienic-scope\"))\n")
        @test [converted.definition.kind for converted in find_all(:ParseError)] == [:struct, :method] && all(isempty ∘ get_kinds, find_all(:ParseError))
        @test ConverterModule.get_source_path(program.names.rules, only(find_all(:unblock)).definition.file) == joinpath("julia", "meta.jl")
        # A library with the function has it for the program too. A name that the file does not define is a failure.
        function take_definitions(names, known; file = "meta.jl")
            rules = ProgramRules("the sample", @__DIR__, Module[], String[], identity; taken_definitions = [file => names])
            library = deepcopy(SMALL_LIBRARY)
            foreach(name -> library.functions[name] = first(values(library.functions)), known)
            return ConverterModule.take_julia_definitions!(ConverterModule.DefinitionReader(rules), library)
        end
        @test length(take_definitions([:unblock], []).definitions) == 1 && isempty(take_definitions([:unblock], ["unblock"]).definitions)
        @test take_definitions([:unblock, :no_name], []).failures == ["julia/meta.jl: the file has no definition of no_name"]
        # A signature takes its one method, also when the library has the function.
        @test [definition.line for definition in take_definitions(["unblock(@nospecialize ex)"], ["unblock"]).definitions] == [definition.line for definition in take_definitions([:unblock], []).definitions]
        @test length(take_definitions([:something, "something(x::Nothing, y...)"], ["something"]; file = "some.jl").definitions) == 1
        @test take_definitions(["unblock(ex, place)"], []).failures == ["julia/meta.jl: the file has no definition of unblock(ex, place)"]
        # The questions about a collection belong to the library of Leia, so their methods have no `Base.` there. `svec` is a function of `Core`.
        library = deepcopy(SMALL_LIBRARY)
        foreach(name -> library.functions[name] = first(values(library.functions)), ("svec", "unsafe_wrap"))
        foreach(name -> (library.types[name] = 0; push!(library.names, name)), ("IteratorSize", "IteratorEltype"))
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "JumpRules.jl")), library)
        find_methods(owner, name) = [converted.text for converted in program.definitions if converted.definition.kind === :method && converted.thing == (owner, name)]
        @test startswith(only(find_methods(Base, :IteratorSize)), "function IteratorSize(::Type{<:LetterReader})\n") && startswith(only(find_methods(Base, :IteratorEltype)), "function IteratorEltype(")
        share = only(find_methods(Main.JumpProgram, :share_code))
        @test occursin("String(unsafe_wrap(Array, address, count", share) && occursin("return svec(code, length(code))\n", share) && occursin("value isa Array", only(find_methods(Main.JumpProgram, :is_array)))
    end

    @testset "definitions that the program makes with `@eval`" begin
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "EvaluatedRules.jl")), LIBRARY)
        find_methods(name) = [converted for converted in program.definitions if converted.definition.kind === :method && converted.thing !== nothing && converted.thing[2] === name]
        @test [length(find_methods(name)) for name in (:get_width, :get_height, :describe, :join_sizes, :get_factor, :get_size, :isempty)] == [1, 1, 2, 4, 1, 1, 2]
        made = filter(converted -> converted.definition.macro_name === Symbol("@eval"), program.definitions)
        @test length(made) == 26 && all(isempty ∘ get_kinds, made)
        @test only(find_methods(:get_width)).text == "function get_width(box::Box)\n    return box.width\nend"
        @test contains.(getproperty.(find_methods(:join_sizes), :text), ["(::typeof(+), left::Int,", "(::typeof(+), left::Float64,", "(::typeof(max), left::Int,", "(::typeof(max), left::Float64,"]) |> all
        # Each definition has the line of its `@eval`.
        lines = readlines(only(unique(converted.definition.file for converted in made)))
        @test all(converted -> occursin("@eval", lines[converted.definition.line]), made)
        # The last loop adds its names to a list of the program, so its methods keep their reason. The second run is in another process.
        @test endswith(only(program.failures), "EvaluatedProgram.jl:59: @eval: it changes NAMES") && isempty(find_methods(:first_name)) && count(converted -> :evaluation in get_kinds(converted), program.definitions) == 1
        @test Base.invokelatest(() -> EvaluatedProgram.count_names()) == 2
    end

    @testset "loops with `@eval` that a second run does not prove" begin
        rules = include(joinpath(@__DIR__, "sample", "RefusedLoopRules.jl"))
        read_with(limits) = with(() -> Base.invokelatest(read_program_definitions, rules), SECOND_RUN_LIMITS => limits)
        reader = read_with((start_seconds = 900.0, loop_seconds = 10.0, memory = 6000))
        lines = readlines(rules.entries[1])
        "The reason for the loop with `text`."
        function find_failure(text)
            start = findlast(startswith(r"for |@eval |let "), lines[1:only(findall(line -> occursin(text, line), lines))])
            found = filter(contains("RefusedLoopProgram.jl:$start: "), reader.failures)
            return isempty(found) ? "" : last(split(only(found), "@eval: "))
        end
        reasons = [find_failure(text) => reason for (text, reason) in (
            "next_number())" => "it changes COUNT",
            "rand(UInt64)" => "the program does not have the method that a second run makes at line 18",
            "write(\"/dev/null\"" => "it opens a file",
            "NoFile.jl" => "it opens a file",
            "splitext.(readdir(" => "it asks the system for something, such as a file",
            "NoFolder" => "it asks the system for something, such as a file",
            "run(`true`)" => "it asks the system for something, such as a file",
            "time()" => "it asks for the time",
            "haskey(ENV" => "it asks for a variable of the environment",
            "CPU_THREADS" => "the program does not have the method that a second run makes at line 60",
            ":get_early, :get_late" => "the program does not have the method that a second run makes at line 63",
            "println(stderr" => "it prints a text",
            "Threads.@spawn" => "it starts a task",
            "exit()" => "it ends the process, or it needs more than 6000 MB of memory",
            "fill(0x01" => "it throws: OutOfMemoryError()",
            "a second load" => "it throws: a second load",
            "(:wait) != 0" => "it does not end in 10 s",
            "for box in BOXES" => "a second run does not make the method `length` of line 5",
            "(:get_first, :get_second)" => "")]
        @test [found for (found, reason) in reasons if found != reason] == [] && length(reader.failures) == length(reasons)
        # A program that writes a file at its load has no second run.
        @test occursin("LoadWriteProgram.jl:6: @eval: the second Julia can not load `LoadWriteProgram`: SystemError", last(reader.failures))
        get_made_names(reader) = [definition.form.args[1].args[1] for definition in reader.definitions if definition.macro_name === Symbol("@eval")]
        @test get_made_names(reader) == [:get_first, :get_second] && reader.second.process === nothing
        # Without a second process, the program would miss the definitions of all loops. So the conversion stops with the reason, and it does not wait.
        @test_throws "the second Julia does not start: it does not end in 0 s" read_with((start_seconds = 0.01, loop_seconds = 10.0, memory = 6000))
        seconds = @elapsed @test_throws r"the second Julia does not start: it ends the process.*\n.+"s read_with((start_seconds = 900.0, loop_seconds = 10.0, memory = 20))
        @test seconds < 60
        # The same when the process ends while no loop runs.
        second = ConverterModule.SecondJulia(rules.packages, rules.entries)
        @test ConverterModule.start_second_julia!(second) == ""
        kill(second.process, Base.SIGKILL)
        wait(second.process)
        @test_throws "the second Julia ended between two loops" Base.invokelatest(read_program_definitions, rules, second)
        @test second.process === nothing
        # A system without the lock has no second process, and each loop keeps its reason.
        other_system = ConverterModule.SecondJulia(rules.packages, rules.entries, "only Linux on x86-64 has the lock for a second run")
        @test length(Base.invokelatest(read_program_definitions, rules, other_system).failures) == length(reasons) + 1
        # The process can start before the read, and the first loop waits until it has the packages. The read ends it, also when no loop needs it.
        for other in (rules, SAMPLE_RULES)
            second = ConverterModule.SecondJulia(other.packages, other.entries)
            ConverterModule.launch_second_julia!(second)
            is_started = second.process !== nothing && !second.is_ready
            reader = Base.invokelatest(read_program_definitions, other, second)
            @test is_started && second.process === nothing && (other !== rules || get_made_names(reader) == [:get_first, :get_second])
        end
        # Two reads have one process, and the second read takes the answers of the first one, also those that refuse a loop. So no loop runs two times.
        second = ConverterModule.SecondJulia(rules.packages, rules.entries)
        describe(reader) = ([(definition.line, string(definition.form)) for definition in reader.definitions if definition.macro_name === Symbol("@eval")], reader.failures)
        first_read = describe(Base.invokelatest(read_program_definitions, rules, second; keeps_second = true))
        @test length(first(first_read)) == 2 && second.process !== nothing && length(second.answers) == length(reasons) + 1
        ConverterModule.stop_second_julia!(second)
        @test describe(Base.invokelatest(read_program_definitions, rules, second)) == first_read && second.process === nothing && length(second.answers) == length(reasons) + 1
        # Only a package with a loop in its folder starts the process before the read.
        mktempdir() do folder
            entry = joinpath(folder, "Loops.jl")
            write(entry, "include(\"Parts.jl\")")
            @test !ConverterModule.has_package_loop([Test], [entry])
            write(joinpath(folder, "Parts.jl"), "for name in (:one, :two)\n    @eval \$name() = 1\nend")
            @test ConverterModule.has_package_loop([Test], [entry]) && !ConverterModule.has_package_loop(rules.packages, [entry])
        end
    end

    @testset "a text from the loaded packages that stays for the next conversion" begin
        mktempdir() do folder
            package, depot, table = joinpath(folder, "KeptSample"), joinpath(folder, "depot"), joinpath(folder, "table.jl")
            mkpath(joinpath(package, "src"))
            write(joinpath(package, "Project.toml"), "name = \"KeptSample\"\nuuid = \"5f0c3b0e-51c5-4f5e-9d51-0d5a4f2f7c11\"\nversion = \"0.1.0\"\n")
            write_package(names) = write(joinpath(package, "src", "KeptSample.jl"), string("module KeptSample\nabstract type Shape end\n", join("struct $name <: Shape end\n" for name in names), "end\n"))
            "The text that a new process gives. It starts with `new` when the process made it."
            function read_text(own_code = "")
                code = """
                    using InteractiveUtils; import KeptSample
                    include($(repr(joinpath(@__DIR__, "..", "source", "KeptText.jl"))))
                    $own_code
                    const TYPES = subtypes(KeptSample.Shape)
                    print(get_kept_text(() -> string("new ", join(sort!(string.(nameof.(TYPES))), " ")), "shapes", [$(repr(table))], TYPES))"""
                return read(addenv(`$(Base.julia_cmd()) --startup-file=no --project=$package -e $code`, "JULIA_DEPOT_PATH" => join([depot; DEPOT_PATH], ":"), "JULIA_LOAD_PATH" => "@:@stdlib"), String)
            end
            # The test writes another word into the file, so the text says whether it comes from the file.
            find_file() = only(readdir(joinpath(depot, "converter", "text"); join = true))
            write(table, "# the first table")
            write_package(["Circle", "Square"])
            @test read_text() == "new Circle Square"
            write(find_file(), replace(read(find_file(), String), "new" => "kept"))
            @test read_text() == "kept Circle Square"
            # Another build of the package, and another content of the file that makes the text.
            write_package(["Circle", "Square", "Triangle"])
            @test read_text() == "new Circle Square Triangle"
            write(find_file(), replace(read(find_file(), String), "new" => "kept"))
            @test read_text() == "kept Circle Square Triangle"
            write(table, "# the second table")
            @test read_text() == "new Circle Square Triangle"
            # The build of the packages says nothing about a type of `Main`.
            write(find_file(), replace(read(find_file(), String), "new" => "kept"))
            @test read_text("struct Own <: KeptSample.Shape end") == "new Circle Own Square Triangle" && read_text() == "kept Circle Square Triangle"
            lines = ConverterModule.describe_build([table])
            @test first(lines) == "julia $VERSION $(Base.GIT_VERSION_INFO.commit)" && count(startswith("package "), lines) == length(Base.loaded_modules_array()) - 1
        end
    end

    @testset "the records that two processes compare" begin
        owner = only(include(joinpath(@__DIR__, "sample", "JumpRules.jl")).packages)
        recorder = ConverterModule.Recorder(Module[owner], true)
        read_again(value) = Base.invokelatest(() -> ConverterModule.read_record([owner], ConverterModule.make_record(recorder, value)))
        for value in (1, 'a', "a text", :name, nothing, 2.5, UInt8(3), Int, Vector{Int}, Dict{Symbol, Vector{T}} where {T}, Union{Int, String}, +, owner, Base.invokelatest(getglobal, owner, :get_age), (1, "b"), [1, 2], :(f(x; y = 1) + $(1.5)), QuoteNode(:a), GlobalRef(Base, :map), Val(:a))
            @test isequal(read_again(value), value) || string(read_again(value)) == string(value)
        end
        @test_throws ConverterModule.NoRecord ConverterModule.make_record(recorder, current_task())
    end

    @testset "days and moments of the package `Dates`" begin
        library = isempty(ARGS) ? add_support_files!(read_library_files(joinpath(@__DIR__, "date-library")), SUPPORT_FOLDER) : LIBRARY
        if haskey(library.types, "Date")
            program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "DateRules.jl")), library)
            find_texts(name) = [converted.text for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === name]
            @test program.failures == [] && all(isempty ∘ get_kinds, program.definitions) && !any(converted -> occursin("Dates.", converted.text), program.definitions)
            @test only(find_texts(:get_coordinate)[1:1]) == "function get_coordinate(time::Union{Date,DateTime})\n    return Float64(value(DateTime(time)))\nend"
            # The own functions `format` and `value` of the program are other ones than those of the package.
            @test all(startswith("function format_DateProgram("), find_texts(:format)) && all(startswith("function value_DateProgram("), find_texts(:value))
            @test occursin("string(entry.title, \" \", format(entry.time, \"d u HH:MM\"))", last(find_texts(:format)))
            # A variable with the name of a function gets another name.
            @test occursin("month_2 = month(day_2)\n    value_2 = value(Day(day(day_2)))", only(find_texts(:describe_day)))
            @test occursin("minimum(DateTime, times)", only(find_texts(:find_ends)))
        end
        # Without the group in the library of Leia, the names of the package stay reasons in the report.
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "DateRules.jl")), LeiaLibrary())
        @test any(converted -> any(reason -> reason == Reason(:library_type, "Dates.DateTime"), keys(converted.reasons)), program.definitions)
    end

    @testset "the changes of a folder from the package `FileWatching`" begin
        rules = include(joinpath(@__DIR__, "sample", "WatchRules.jl"))
        find_text(program, name) = only(converted.text for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === name)
        library = deepcopy(SMALL_LIBRARY); library.types["FolderMonitor"] = 0; push!(library.names, "FolderMonitor")
        program = Base.invokelatest(convert_program, rules, library)
        @test occursin("(watcher isa FolderMonitor)", find_text(program, :stop_watch!)) && startswith(find_text(program, :is_watching), "function is_watching(monitor::FolderMonitor)")
        # A test that can make a monitor gives all monitors one place, when the library has it.
        library.functions["mktempdir"] = ConverterModule.add_library_method!(ConverterModule.LibraryFunction(), "()::String"); push!(library.names, "mktempdir")
        find_part() = Base.invokelatest(convert_program, rules, library, "watches")
        @test startswith(find_text(find_part(), :test_shared_watch), "function test_shared_watch()\n    declares(outside_effect)\n    first_count, second_count = ")
        push!(library.names, "make_watch_place"); part = find_part()
        @test startswith(find_text(part, :test_shared_watch), "function test_shared_watch()\n    declares(outside_effect)\n    return with(WATCH_PLACE => make_watch_place()) do\n        first_count, second_count = ")
        @test !occursin("WATCH_PLACE", find_text(part, :compare_watch_counts))
        # Without the type in the library of Leia, no value can have it.
        program = Base.invokelatest(convert_program, rules, SMALL_LIBRARY)
        @test !occursin("FolderMonitor", find_text(program, :stop_watch!))
        @test any(converted -> any(reason -> reason == Reason(:library_type, "FileWatching.FolderMonitor"), keys(converted.reasons)), program.definitions)
    end

    @testset "variables with a written type, and names of the program in a replacement" begin
        program = Base.invokelatest(convert_program, include(joinpath(@__DIR__, "sample", "JumpRules.jl")), LIBRARY)
        find_methods(name) = [converted for converted in program.definitions if converted.definition.kind === :method && converted.thing !== nothing && converted.thing[2] === name]
        find_type(name) = only(converted for converted in program.definitions if converted.definition.kind !== :method && converted.thing !== nothing && converted.thing[2] === name)
        # A variable keeps its written type. In the older form, each assignment converts its value, also the one from a tuple. A method that uses the
        # value of such an assignment keeps its reason there.
        write_older(name) = convert_definition(program.names, only(find_methods(name)).definition, Set([ConverterModule.OLDER_FORMS]))
        reading, older = only(find_methods(:parse)), write_older(:parse)
        @test isempty(get_kinds(reading)) && occursin("    place::Int = first\n", reading.text) && occursin("    letter, place = read_letter(text, place)\n", reading.text)
        @test isempty(get_kinds(older)) && count(r"place = \(?convert\(Int, .+\)::Int", older.text) == 3
        @test isempty(get_kinds(only(find_methods(:count_twice)))) && get_kinds(write_older(:count_twice)) == [:type_assertion]
        # `parse` is a function of the language, so the one of the program gets an ending, also in the text of a replacement.
        @test startswith(reading.text, "function parse_JumpProgram(") && occursin("= parse_JumpProgram(text, 1)", only(find_methods(:count_letters)).text)
        # A primitive type and a method that makes code have a name, so a replacement can take them.
        @test length(program.replacements) == 4 && all(use -> use.state === :used, program.replacements)
        @test startswith(find_type(:Level).text, "struct Level\n") && isempty(get_kinds(only(find_methods(:get_type_name))))
        # The name `T` belongs to the type parameter, so the type of the program with this name gets an ending.
        @test occursin("kind::T_Kinds", find_type(:Item).text) && occursin("struct T_Kinds", find_type(:T).text)
    end

    @testset "connections" begin
        # An older library of Leia has no connections, and then the small library stands in.
        rules = include(joinpath(@__DIR__, "sample", "ConnectionRules.jl"))
        library = has_connections(LIBRARY) ? LIBRARY : SMALL_LIBRARY
        program = Base.invokelatest(convert_program, rules, library, "connections")
        find_methods(name) = [converted for converted in program.definitions if converted.definition.kind === :method && converted.thing !== nothing && converted.thing[2] === name]
        find_type(name) = only(converted for converted in program.definitions if converted.definition.kind !== :method && converted.thing !== nothing && converted.thing[2] === name)
        @test program.failures == [] && all(name -> all(is_accepted, find_methods(name)), (:make_address, :take_connection, :send_small_texts!, :is_this_computer, :is_this_computer_v6))
        @test startswith(find_type(:Listener).text, "struct Listener{S<:LibuvServer}\n") && occursin("address::InetAddr\n", find_type(:Listener).text)
        # `parse` belongs to the language, so an address in a text has a function of the library.
        @test occursin("read_address(host)", first(find_methods(:make_address)).text) && occursin("IPv4(host) == IPv4(\"127.0.0.1\")", only(find_methods(:is_this_computer)).text)
        # Only the branch of `@static` that Julia takes goes into the program.
        sending = only(find_methods(:send_small_texts!)).text
        @test occursin("nagle(socket, false)", sending) && !occursin("old_julia", sending)
        # A test that opens a connection has an effect outside of the program. The small library has not each function of this test.
        @test library === SMALL_LIBRARY || filter(converted -> !is_accepted(converted), program.definitions) == [] && occursin("declares(outside_effect)", only(find_methods(:test_connections)).text) && !occursin("declares", only(find_methods(:test_addresses)).text)
        @test Base.invokelatest(() -> (ConnectionTest.test_addresses(); true))
    end

    @testset "the forms of packages" begin
        rules = include(joinpath(@__DIR__, "sample", "PackageRules.jl"))
        program = Base.invokelatest(convert_program, rules, LIBRARY)
        find_methods(name) = [converted for converted in program.definitions if converted.definition.kind === :method && converted.thing !== nothing && converted.thing[2] === name]
        find_type(name) = only(converted for converted in program.definitions if converted.definition.kind !== :method && converted.thing !== nothing && converted.thing[2] === name)
        # Two parts of a limit name a type variable of the braces, so the text has the limit without it. A method that repeats only the limits of the struct has a shorter text.
        @test startswith(find_type(:Pairing).text, "struct Pairing{K, V, L<:Union{Tuple,AbstractVector}, M<:Union{Tuple,AbstractVector}}\n")
        @test occursin("::Pairing{<:Any,<:Any,<:Tuple,<:Tuple}, name", last(find_methods(:take_value!)).text) && occursin("::Pairing{K,V,<:AbstractVector{K},", only(find_methods(:add_value!)).text)
        # The types of the values are known only in the run. Leia takes them in the braces, so the call stays.
        @test occursin("    return Pairing{eltype(typeof(names)),eltype(typeof(values))}(names, values)\n", find_methods(:Pairing)[2].text)
        # Leia has one type for `Threads.Condition`, which is a type with a parameter in Julia. Its `notify` has the keywords of Julia.
        @test startswith(find_type(:PermitPool).text, "mutable struct PermitPool\n    lock::LockedCondition\n") && is_accepted(find_type(:PermitPool))
        @test occursin("notify(pool.lock; all = false)", only(find_methods(:give_permit!)).text) && is_accepted(only(find_methods(:give_permit!)))
        # The macro asks for the name of the method around it, and each method has its own answer.
        dividing = only(find_methods(:divide_evenly)).text
        @test occursin("make_problem(\"`parts > 0`\", :divide_evenly)", dividing) && !occursin("#self#", dividing)
        @test occursin("return \"new\"", only(find_methods(:has_monitor)).text)
        # `parse` and `string` belong to the language. A method of a type of the program has another name, and its calls use this name.
        @test occursin("tryparse_value(Edition, text)", only(find_methods(:parse_value)).text) && any(converted -> occursin("print(io, make_string(edition))", converted.text), find_methods(:print))
        @test only(find_methods(:get_edition_text)).text == "function get_edition_text(value)\n    return string(value)\nend"
        # A tuple with any count of parts is the same type with and without a name for the count.
        @test compute_slot(only(find_methods(:add_bytes))) == "add_bytes(ByteList)" && is_accepted(only(find_methods(:add_bytes)))
        @test only(converted.text for converted in program.definitions if converted.thing !== nothing && converted.thing[2] === :ByteList) == "const ByteList = Union{AbstractVector{UInt8},Tuple{Vararg{UInt8}}}"
        @test occursin("type = promote_type(type, keytype(other))", only(find_methods(:find_key_type)).text) && (!haskey(LIBRARY.functions, "keytype") || is_accepted(only(find_methods(:find_key_type))))
        # Leia refuses a line that no path reaches, so the text has none.
        @test endswith(only(find_methods(:find_word)).text, "\n    end\nend") && !occursin("Unreachable", only(find_methods(:find_word)).text)
        # A call of `read` with a type belongs to the language, also when a reader of the program has a method with a number.
        @test occursin("read_value(reader, count)", only(find_methods(:read_words)).text) && occursin("read(io, Int32)", only(find_methods(:read_mark)).text)
        # Leia has only the `rethrow` of the exception that the `catch` around it took.
        @test occursin("rethrow()", only(find_methods(:read_number)).text) && occursin("throw(DomainError(text, \"no number\"))", only(find_methods(:read_number_or_stop)).text)
        # A macro of the program around a task and around a line of the log.
        @test all(name -> occursin("(Threads.@spawn :interactive ", only(find_methods(name)).text), (:count_in_group, :count_in_own_group))
        @test occursin(r"push!\(tasks\w*, \(Threads\.@spawn :interactive begin\n", only(find_methods(:double_in_own_group)).text) && is_accepted(only(find_methods(:double_in_own_group)))
        checking = only(find_methods(:check_size)).text
        @test !haskey(LIBRARY.functions, "log_message") || count("log_message(", checking) == 2 && allunique(found[1] for found in eachmatch(r":(PackageProgram_\d+_\d+), \"PackageProgram.jl\"", checking))
        # A logger gets the whole name of a module inside another one.
        @test !haskey(LIBRARY.functions, "log_message") || occursin("Symbol(\"PackageProgram.Workers\"), ", only(find_methods(:report_end)).text) && occursin(", :PackageProgram, ", checking) && occursin("get_root_name(mod)", only(find_methods(:describe_origin)).text)
        # The rules answer the question for the methods of a function that only the run knows.
        @test occursin("return (takes_user(tool.action, words, user) ? tool.action(words, user) : tool.action(words))\n", only(find_methods(:run_tool)).text) && all(use -> use.state === :used, program.replacements)
        # A version is a value in the code, `v"1.1"`, with its three numbers.
        @test occursin("VersionNumber(1, 1, 0)", only(find_methods(:keeps_connection)).text)
        # The library takes no constructor for its type, so the one of the program has a name of its own.
        @test only(find_methods(:make_version)).text == "function make_version(version::ProtocolVersion)\n    return VersionNumber(version.major, version.minor)\nend"
        @test occursin("isless(make_version(one), other)", only(converted for converted in find_methods(:isless) if occursin("ProtocolVersion", converted.text)).text)
        # A macro joins its tests with `|(tests...)`, also when it has only one test. Leia has the operator with one value, so this call stays.
        @test occursin("if !|((problem isa ArgumentError))\n", only(find_methods(:read_or_ignore)).text) && !occursin(" | ", only(find_methods(:read_or_ignore)).text) && occursin("((problem isa BoundsError) | (problem isa ArgumentError))", only(find_methods(:take_or_ignore)).text)
        @test only(find_methods(:join_bits)).text == "function join_bits(number::Int)\n    return |(number)\nend"
        @test occursin("notify_open_value(event)", convert_definition(program.names, only(find_methods(:tell_and_wait)).definition, Set([:open_wait])).text)
        # The rules name the two functions that give their task a store.
        @test occursin("with_task_store(", only(find_methods(:answer_two_users)).text) && !occursin("with_task_store(", only(find_methods(:answer_word)).text) && occursin("set_task_value!(:count, ", only(find_methods(:answer_word)).text)
        # The bytes of these values come from the system, so a test of them has an effect outside of the program.
        part = Base.invokelatest(convert_program, rules, LIBRARY, "packages")
        find_test(name) = only(converted for converted in part.definitions if converted.definition.kind === :method && converted.thing !== nothing && converted.thing[2] === name)
        @test only(find_methods(:make_secret_ticket)).text == "function make_secret_ticket()\n    return string(uuid4())\nend" && occursin("read_random_bytes(count)", only(find_methods(:make_key)).text)
        # The small library has not each function of this test.
        @test !haskey(LIBRARY.functions, "log_message") || occursin("declares(outside_effect)", find_test(:test_tickets).text) && !occursin("declares", find_test(:test_versions).text)
        # A replacement adds a method of a function of Julia, with the names of the module behind it.
        @test last(program.replacements).thing == (Base, :write) && any(converted -> startswith(converted.text, "function Base.write(stream::CountedStream, text::String)"), program.definitions)
        @test occursin("return ((value isa Array) || (value isa Tuple))\n", only(find_methods(:is_list)).text)
        # A function in the body of a struct stands outside, and a plain name gets the name of the struct. No constructor has the name of the function.
        filled = find_type(:FilledDict).text
        @test occursin("        check_start_FilledDict(start, K)\n", filled) && count("function ", filled) == 1 && startswith(only(find_methods(:check_start_FilledDict)).text, "function check_start_FilledDict(start, K)\n")
        @test any(converted -> converted.text == "function Base.length(filled::FilledDict)\n    return length(filled.items)\nend", find_methods(:length))
        # A type of the language with a part that only the run knows, and a list with any count of dimensions.
        @test only(find_methods(:get_entry_type)).text == "function get_entry_type(items::AbstractDict)\n    return Tuple{Int,keytype(items)}\nend" && (!haskey(LIBRARY.functions, "keytype") || is_accepted(only(find_methods(:get_entry_type))))
        @test only(find_methods(:get_list_types)).text == "function get_list_types(value)\n    return (Vector{typeof(value)}, Tuple{Vararg{Vector{typeof(value)}}})\nend" && is_accepted(only(find_methods(:get_list_types)))
        @test endswith(only(find_methods(:make_empty_list)).text, "(value)\n    return Vector{typeof(value)}()\nend") && occursin("return Union{Nothing,typeof(value)}\n", only(find_methods(:get_open_type)).text)
        @test occursin("    list = Vector{typeof(value)}(undef, count)\n", only(find_methods(:repeat_value)).text) && is_accepted(only(find_methods(:repeat_value)))
        @test startswith(first(find_methods(:count_entries)).text, "function count_entries(entries::AbstractArray{Tuple{K,V}}) where {K, V}\n")
        # A call of a constructor with types in its braces names the types of its values, after a message of Leia.
        named = find_type(:NamedDict)
        @test ConverterModule.find_message_kind("a method of FilledDict{K,V,F} in a call that selects its method in the run is not in the language yet: a later part of step 4 of plan/pending/a-call-selects-its-method-when-the-program-runs.md") === :open_type_parameter
        @test occursin("FilledDict{K,V,F}(start, items))", named.text) && occursin("FilledDict{K,V,F}((start::F), (items::Dict{", convert_definition(program.names, named.definition, Set([:named_types])).text)
        @test occursin("return NamedDict{K,V,F}(start, ", convert_definition(program.names, named.definition, Set([:named_types])).text)
        K, V, F = TypeVar(:K), TypeVar(:V), TypeVar(:F)
        type = PackageProgram.FilledDict{K, V, F}
        find_types(given...; has_rest = false) = ConverterModule.find_braced_types(type, Any[given...], has_rest)
        @test find_types(Any, Any) == [F, Dict{K, V}] && find_types(F, Dict) == [nothing, Dict{K, V}] && find_types(Any; has_rest = true) == [F] && find_types(Any, Int) == [nothing, nothing] && find_types(Any) == [nothing]
        # Leia asks for the result type of the method that gets the closure of its caller.
        waiting = only(converted for converted in find_methods(:FilledDict) if occursin("limit = 10", converted.text))
        @test ConverterModule.compute_slot(waiting) == ConverterModule.normalize_slot(match(ConverterModule.CLOSURE_CIRCLE_MESSAGE, "group_words(String) gives a closure of its own to FilledDict{#1,#2}(Any, Vararg{Pair}), which needs a written result type")[1])
        @test startswith(convert_definition(program.names, waiting.definition, Set([:result_type])).text, "function FilledDict{K,V}(start::F, pairs::Pair...; limit = 10)::Any where {K, V, F}\n")
        # The method that takes an address belongs to a function of the program, and its callers have replacements.
        @test !haskey(LIBRARY.functions, "log_message") || [converted.thing => converted.reasons for converted in program.definitions if !is_accepted(converted)] == []
        @test Base.invokelatest(() -> (foreach(name -> getglobal(PackageTest, name)(), rules.parts["packages"].tests); true))
    end

    @testset "the tests of a program" begin
        # A set with a variable of the function stays in it, and each other set is a test of its own.
        tests = filter(converted -> haskey(BOXES.names.tests, converted.thing), BOXES.definitions)
        @test [converted.thing[2] for converted in tests] == [:test_boxes, :test_boxes_a_set_that_can_stand_alone,
            :test_boxes_a_set_with_a_form_that_Leia_does_not_have, :test_labels, :test_library]
        @test get_sample(:test_boxes_a_set_that_can_stand_alone, BOXES).text == """
            function test_boxes_a_set_that_can_stand_alone()
                small = Box(1)
                if !(get_area(small) == 1)
                    error("this check failed: get_area(small) == 1")
                end
                if !(get_area(Square(2)) == 4)
                    error("this check failed: get_area(Square(2)) == 4")
                end
                return true
            end"""
        @test occursin("this check failed: box.width == 3", get_sample(:test_boxes, BOXES).text)
        @test occursin("isa ErrorException)", get_sample(:test_labels, BOXES).text)
        @test all(is_accepted, tests)
    end

    @testset "the end of a name and the types of a list" begin
        @test add_ending("get_area", :SampleTest) == "get_area_SampleTest"
        @test add_ending("grow!", :SampleTest) == "grow_SampleTest!"
        @test split_types("Int, Union{A,Vector{B}}, C") == ["Int", "Union{A,Vector{B}}", "C"]
        @test split_types("") == []
    end

    @testset "a replacement" begin
        get_use(program, name = "SampleProgram.get_label_size(label::Label)") = only(filter(use -> use.replacement.definition == name, program.replacements))
        @test get_use(BOXES).state === :used
        @test get_sample(:get_label_size, BOXES).text == "function get_label_size(label::Label)\n    return ncodeunits(label.text)\nend"
        @test is_accepted(get_sample(:get_label_size, BOXES))
        # A comment changes no hash. A changed definition makes its replacement old, and the converter refuses the definition.
        same = convert_changed_sample(text -> replace(text, "A comment changes no hash." => "Another comment."), "SampleMethods.jl")
        @test get_use(same).state === :used
        changed = convert_changed_sample(text -> replace(text, "sizeof(label.text)" => "sizeof(label.text) + 1"), "SampleMethods.jl")
        @test get_use(changed).state === :old && get_use(changed).hash != get_use(BOXES).hash
        @test Reason(:old_replacement) in keys(get_sample(:get_label_size, changed).reasons)
        @test occursin("+ 1", get_sample(:get_label_size, changed).text)
        gone = convert_changed_sample(text -> replace(text, "get_label_size(label::Label)" => "get_label_size(label)"), "SampleMethods.jl")
        @test get_use(gone).state === :unknown
        # The call of a value has no name of its own.
        scale = get_use(SAMPLE, "SampleProgram.(scale::Scale)(text::String)")
        get_call(program) = only(converted for converted in program.definitions if startswith(converted.text, "function (scale::Scale)("))
        @test scale.state === :used && get_call(SAMPLE).text == "function (scale::Scale)(text::String)\n    return scale.factor * count_code_units(text)\nend" && is_accepted(get_call(SAMPLE))
        @test Need((SampleProgram, :Scale), -1) in get_call(SAMPLE).needs
        other_text = replace(scale.replacement.text, "text::String" => "text")
        other_use = ReplacementUse(Replacement(scale.replacement.definition, scale.hash, "a reason", other_text, "Wrong.leia", 1), :used, scale.hash, nothing)
        @test_throws "Wrong.leia:1: the text must define (::Scale)(String)" use_replacement(SAMPLE.names, get_call(SAMPLE), other_use)
        # An operator is a name too.
        is_equal(converted) = startswith(converted.text, "function Base.:(==)(a::Box, b::Box)")
        equal = only(filter(is_equal, SAMPLE.definitions)); text = "function Base.:(==)(a::Box, b::Box)\n    return true\nend"
        make_use(text) = ReplacementUse(Replacement("a definition", "a hash", "a reason", text, "Wrong.leia", 1), :used, "a hash", nothing)
        @test use_replacement(SAMPLE.names, equal, make_use(text)).text == text
        @test_throws "the text must define" use_replacement(SAMPLE.names, equal, make_use(replace(text, "==" => "<")))
        # Leia lists no types of a program, so the list comes from a function in Julia.
        # A replacement names a type of the program as Julia does. The type can have another name in Leia.
        own_name = SAMPLE.names.names[(SampleProgram, :Box)]
        SAMPLE.names.names[(SampleProgram, :Box)] = "Box_SampleProgram"
        text = ConverterModule.fill_program_names(SAMPLE.names, SampleProgram, "function f(box::Box, a)::Vector{Box}\n    return \"Box\" == 'B' || a === :Box || box.Box || Room # Box\nend")
        SAMPLE.names.names[(SampleProgram, :Box)] = own_name
        @test text == "function f(box::Box_SampleProgram, a)::Vector{Box_SampleProgram}\n    return \"Box\" == 'B' || a === :Box || box.Box || Room # Box\nend"
        # A name of the module `Base` becomes the name that Leia has for it. The language has the type `Base.Condition` with this name.
        @test ConverterModule.fill_program_names(SAMPLE.names, SampleProgram, "f(Base.Condition(), Base.RefValue(1), Base.parse(Int, a), Base.ReentrantLock())") == "f(Base.Condition(), Ref(1), parse(Int, a), ReentrantLock())"
        @test fill_type_names(SAMPLE.names, InteractiveUtils, "return TYPE_NAMES(subtypes, SampleProgram.Shape)") == "return Type[Box, Room, Square, Triangle]"
        # The list needs the types, and not the methods that make their values.
        listed = use_replacement(SAMPLE.names, equal, make_use("function Base.:(==)(a::Box, b::Box)\n    return length(TYPE_NAMES(tuple, SampleProgram.Label)) == 1\nend"))
        @test occursin("length(Type[Label]) == 1", listed.text) && Need((SampleProgram, :Label), LISTED_TYPE) in listed.needs && !(Need((SampleProgram, :Label), -1) in listed.needs) && Need((SampleProgram, :Box), -1) in listed.needs
        report = sprint(write_replacements, changed, LeiaAnswer("0000000", make_verdicts(changed), String[]))
        @test occursin("| `SampleProgram.get_label_size(label::Label)` | **old** | `$(get_use(changed).hash)` |", report)
        # Leia can refuse the text of a replacement too.
        verdicts = make_verdicts(BOXES)
        @test occursin("| used |", sprint(write_replacements, BOXES, LeiaAnswer("0000000", verdicts, String[])))
        verdicts[only(find_indices(:get_label_size, BOXES))] = LeiaVerdict(:refused, "a message")
        @test occursin("| **refused by Leia**: a message |", sprint(write_replacements, BOXES, LeiaAnswer("0000000", verdicts, String[])))
        mktempdir() do folder
            path = joinpath(folder, "Wrong.leia")
            for text in ("# replaces a.b\n# a reason\nconst b = 1\n", "# replaces a.b hash 1\nconst b = 1\n", "# replaces a.b hash 1\n# a reason\n", "const b = 1\n",
                         "# A comment.\nconst b = 1\n# replaces a.c hash 1\n# a reason\nconst c = 1\n")
                write(path, text)
                @test_throws ErrorException read_replacements([path])
            end
            # Each file with replacements of the converter has a reason and a definition for each of them.
            for owner in ("rule", "library"), file in filter(endswith(".leia"), readdir(joinpath(@__DIR__, "..", owner); join = true))
                @test read_replacements([file]) isa Vector
            end
            # An added constant has the module of the program, and a name that Julia does not have there.
            write(path, "# adds SampleProgram.LEVEL\n# a reason\nconst LEVEL = 1\n# adds Other.LEVEL\n# a reason\nconst LEVEL = 1\n")
            known, other = read_replacements([path])
            definitions = [converted.definition for converted in SAMPLE.definitions]
            @test_throws "the program has SampleProgram.LEVEL already" make_added_definitions(definitions, [known])
            @test isempty(make_added_definitions(definitions, [other]))
            # An added method needs a function without a method.
            write(path, "# adds SampleProgram.get_side(shape::Shape)\n# a reason\nfunction get_side(shape::Shape)\n    return 1\nend\n")
            @test_throws "the rules must define the function SampleProgram.get_side without a method" make_added_definitions(definitions, read_replacements([path]))
        end
        added = get_use(FORMS, "SampleProgram._OPEN_SECTIONS")
        @test added.state === :used && added.hash == ""
        @test startswith(get_sample(:_OPEN_SECTIONS, FORMS).text, "const _OPEN_SECTIONS = ScopedValue{") && is_accepted(get_sample(:_OPEN_SECTIONS, FORMS))
        @test occursin("| `SampleProgram._OPEN_SECTIONS` | added | - |", sprint(write_replacements, FORMS, LeiaAnswer("0000000", make_verdicts(FORMS), String[])))
    end

    @testset "the methods that the converter adds" begin
        # The program has `eltype` for the type, and the added method takes a value.
        item_types = [converted for converted in SAMPLE.definitions if converted.thing == (Base, :eltype)]
        @test [converted.text for converted in item_types if converted.definition.macro_name === ADDED] == ["function eltype(value::Team)\n    return eltype(typeof(value))\nend"] && length(item_types) == 2
        # A list type of the program without a `setindex!` gets one that throws. `Crowd` and `Tray` are no lists, and `CountedList` has a method of its own.
        writes = [converted for converted in FORMS.definitions if converted.thing == (Base, :setindex!) && converted.definition.macro_name === ADDED]
        @test [converted.text for converted in writes] == ["function Base.setindex!(list::NoteList, value, place::Int)\n    throw(CanonicalIndexError(\"setindex!\", typeof(list)))\nend"]
        added = get_sample(:count_code_units, FORMS)
        @test added.text == "function count_code_units(text::String)\n    return ncodeunits(text)\nend" && added.definition.macro_name === ConverterModule.ADDED
        added = filter(converted -> converted.definition.macro_name === ADDED, FORMS.definitions)
        @test occursin("methods that the converter added, and Julia does not have | $(length(added)) | $(count(is_accepted, added)) |", sprint(write_report, FORMS, LeiaAnswer("0000000", make_verdicts(FORMS), String[])))
    end

    @testset "a table of the names of a program" begin
        # The table has the names with a value that the program has. A set of Julia has none.
        table = "Pair{Symbol,Any}[Pair{Symbol,Any}(:Card, Card), Pair{Symbol,Any}(:CountTicket, Ticket{Int}), Pair{Symbol,Any}(:Paper, Paper), Pair{Symbol,Any}(:Parcel, Parcel), Pair{Symbol,Any}(:Sheet, Sheet), Pair{Symbol,Any}(:in, find_shade), Pair{Symbol,Any}(:limit, LIMIT), Pair{Symbol,Any}(:Letter, \"two papers have the name Letter\")]"
        @test fill_name_tables(FORMS.names, SampleProgram, "NAME_TABLE(list_paper_types)") == table && occursin(string("for row in ", table), get_sample(:find_paper_type, FORMS).text)
    end

    @testset "a session" begin
        started, other = first(SAMPLE.definitions[index] for index in find_indices(:print_shape_session)), last([COUNTED_SAMPLE.definitions[index] for index in find_indices(:print_shape_session, COUNTED_SAMPLE)])
        @test started.counts == 1:1 && is_accepted(started) && startswith(started.text, "function print_shape_session(io::IO)\n    print_session(io, \"SampleProgram\", 1, ")
        # The small library has no `stdout`, so only the method with the default value is refused there.
        @test other.counts == 0:0 && collect(keys(other.reasons)) == [Reason(:library_value, "stdout")]
        # An assignment gives its variable as the value of the line. A plain function stays in the method, and it reads the variables.
        @test occursin("\n    side = (side + 1)\n    print_session(io, \"SampleProgram\", 3, \"side = side + 1\", side)\n    function add_side(number::Int)\n", started.text)
        # The type of a session and the method of a function of the module are definitions of the program.
        @test get_sample(:Room).text == "struct Room <: Shape\n    side::Int\nend" && parentmodule(get_sample(:Room).definition.owner) === SampleProgram
        @test [compute_slot(SAMPLE.definitions[index]) for index in find_indices(:get_side)] == ["get_side(Box)", "get_side(Slot)", "get_side(Room)"]
        # The replacement takes five values, and the Julia function takes three.
        @test get_sample(:print_session).counts == 5:5 && is_accepted(get_sample(:print_session))
        # Leia refuses an index without a method before the run. The value with an open type moves it into the run.
        older = convert_definition(SAMPLE.names, started.definition, Set([:older_forms]))
        again = convert_definition(SAMPLE.names, started.definition, Set([:open_call, :older_forms]))
        @test occursin("            slot[] = 1\n", older.text) && occursin("            open_value(slot)[] = 1\n", again.text)
        @test occursin("get_side(Slot(String[]))", again.text)      # a list with its type is no index
        # A method that always throws gives the result of its last call, as each other method.
        @test any(converted -> occursin(r"^function get_side\(\w*::Slot\)\n    return stop_first\(\"a slot has no side\"\)\n", converted.text), SAMPLE.definitions)
        @test startswith(get_sample(:stop_first).text, "function stop_first(text::String)\n")
        # Only one of the methods of `get_side` always throws. Julia finds the method by the type of the argument.
        again = convert_definition(SAMPLE.names, started.definition, Set([:stopping_call, :older_forms]))
        @test occursin("            return get_side(Slot(String[]))\n", older.text)
        @test occursin("            get_side(Slot(String[]))\n            error(\"a call that never gives a value gave one\")\n", again.text) && count("error(\"a call that never", again.text) == 1
        # A variable with the name of the argument is another one in Julia, so the session stays as it is.
        @test occursin("print_session(side, SampleProgram, SHAPE_SESSION)", get_sample(:print_wrong_session).text) && !is_accepted(get_sample(:print_wrong_session))
        without = ProgramRules("the sample program", SAMPLE_RULES.root, SAMPLE_RULES.packages, SAMPLE_RULES.entries, SAMPLE_RULES.area_of)
        @test occursin("print_session(io, SampleProgram, SHAPE_SESSION)", get_sample(:print_shape_session, convert_program(without, LIBRARY)).text)
    end

    @testset "a macro of the program" begin
        made = get_sample(:read_size)
        @test made.definition.macro_name === Symbol("@define_reader")
        @test made.text == "function read_size(label::Label)\n    return label.size\nend"
        # Julia gives the variable of a macro a name with a number that differs from run to run.
        @test get_sample(:get_double).text == "function get_double(number::Int)\n    value = (number + number)\n    return value\nend"
        hash_code(code) = compute_definition_hash(Definition(:method, SampleProgram, "", 1, code, code, nothing))
        @test hash_code(:(f() = $(Symbol("#9#value")) + $(Symbol("##size#7")))) == hash_code(:(f() = $(Symbol("#12#value")) + $(Symbol("##size#8")))) != hash_code(:(f() = other + size))
    end

    @testset "the methods that can run" begin
        good = Set(findall(is_accepted, SAMPLE.definitions))
        upper = find_runnable(SAMPLE, good; needs_all = false)
        lower = find_runnable(SAMPLE, good; needs_all = true)
        can_run(name, set) = only(find_indices(name)) in set
        @test can_run(:measure_box, lower) && can_run(:measure_box, upper)
        @test !can_run(:measure_any, lower) && can_run(:measure_any, upper)     # one of two methods is accepted
        @test !can_run(:measure_total, lower) && !can_run(:measure_total, upper)
        @test issubset(lower, upper) && issubset(upper, good)
    end

    @testset "the answer of Leia" begin
        value = read_json("""{"program": 4, "errors": [{"slot": "f(Union{B, A})", "line": 2, "message": "a \\"b\\"\\n\\u00e9"}], "left": null, "ok": true}""")
        @test value["program"] == 4 && value["left"] === nothing && value["ok"] === true
        @test value["errors"][1]["message"] == "a \"b\"\né"
        # Leia writes `:if` in a message, and the text of the method has `Symbol("if")`.
        @test normalize_slot("f(Val{Symbol(\"if\")}, Expr)") == normalize_slot("f(Val{:if}, Expr)") == "f(Val{:if},Expr)" && normalize_slot("f(Val{Symbol(\"a b\")})") == "f(Val{Symbol(\"a b\")})"
        # A message has a symbol of an operator as Julia prints it, and the head of a method has its text.
        for name in ("::", ".", "->", "=", "+=", "text/plain")
            @test compute_method_slot("function convert_head(::Val{Symbol(\"$name\")}, x::Expr)") == normalize_slot("convert_head(Val{$(repr(Symbol(name)))}, Expr)")
        end
        @test compute_method_slot("function convert_head(::Val{Symbol(\"::\")}, x::Expr)") == "convert_head(Val{:(::)},Expr)"
        @test compute_method_slot("function ∘(first::Int, second)") == "∘(Int,Any)"
        @test normalize_slot("f(Union{B, Vector{Int}, A}, Int)") == "f(Union{A,B,Vector{Int}},Int)" && normalize_slot("Box") == "Box"
        @test normalize_slot("f(Type{Union{}}, Type{Union{Nothing, B, Missing}}, Union{A, Union{}, Missing}, Type{Union})") == "f(Type{Union{}},Type{Union{Missing,Nothing,B}},Union{Missing,A},Type{Union})"
        @test normalize_slot("(::Box)(Vector{Union{Tuple{Int, B}, A}}, @NamedTuple{a::Int, b})") == "(::Box)(Vector{Union{A,Tuple{Int,B}}},@NamedTuple{a::Int,b::Any})"
        @test compute_slot(get_sample(:describe)) == "describe(Union{Nothing,SecondName})"
        @test compute_slot(get_sample(:Box)) == "Box"
        # Leia writes the type parameters of a slot in one form: `Any` for `T`, `Holder` for `Holder{T}`, and a number for one with more than one place.
        @test compute_slot(get_sample(:open_holder)) == "open_holder(Holder)"
        @test startswith(find_method_head("function f(a = (function ()\n    ')'\nend)()) where {T}\n    b\nend"), r"[^b]*where \{T\}$")
        # Each slot is that of Leia for this line.
        for (line, slot) in ("a(slot::Slot{Int, <:Any})" => "a(Slot{Int})", "a(slot::Slot{K, Int}) where {K}" => "a(Slot{<:Any,Int})", "a(value::T) where {T<:Real}" => "a(Real)",
                "a(value::Union{Nothing, Box{T}}) where {T}" => "a(Union{Nothing,Box})", "a(value::Union{Nothing, T}) where {T}" => "a(Any)",
                "a(items::Vector{T}; more::Vector{T} = T[])::Int where {T}" => "a(Vector)", "a(pair::Tuple{T, T}) where {T}" => "a(Tuple{#1,#1})",
                "a(items::Vector{Vector{T}}) where {T}" => "a(Vector{Vector{#1}})", "a(a::Vector{A}, b::Union{B, Vector{A}}) where {A<:Item, B<:Real}" => "a(Vector{#1<:Item},Union{Real,Vector{#1}})",
                "a(a::Box{T}, b::Box{S}) where {T, S<:T}" => "a(Box{#1},Box{<:#1})", "a(a::Leaf{T}, b::T) where {T<:Union{Int, String}}" => "a(Leaf{#1<:Union{Int,String}},#1)",
                "Named{T}(size::Int) where {T}" => "Named{#1}(Int)", "(box::Box{T})(value::T) where {T}" => "(::Box{#1})(#1)", "Base.length(box::Box{T}) where {T}" => "length(Box)",
                "a(a::Tuple, b::Tuple{}, c::Vector{<:Tuple})" => "a(Tuple,Tuple{},Vector{<:Tuple})", "a(a::Tuple{Vararg{Any}}, b::Tuple{Int,Vararg{Any}})" => "a(Tuple,Tuple{Int,Vararg{Any}})",
                "a(a::Tuple{Vararg{T}}) where {T}" => "a(Tuple{Vararg{#1}})", "a(a::Tuple{T,Vararg{T}}) where {T<:Integer}" => "a(Tuple{#1<:Integer,Vararg{#1}})",
                "a(a::Tuple{Vararg{Tuple{Vararg{Int}}}})" => "a(Tuple{Vararg{Tuple{Vararg{Int}}}})", "Grid(items::AbstractArray{<:Any,2})" => "Grid(AbstractMatrix)",
                "a(a::AbstractArray{Int,2}, b::AbstractArray{Int,1}, c::AbstractArray{Int,0})" => "a(AbstractMatrix{Int},AbstractVector{Int},AbstractArray{Int,0})",
                "a(a::AbstractArray{T,2}, b::T) where {T<:Real}" => "a(AbstractMatrix{#1<:Real},#1)", "a(a::Vector{<:AbstractArray{<:Any,2}})" => "a(Vector{<:AbstractMatrix})")
            @test compute_method_slot("function " * line) == slot && normalize_slot(slot) == slot
        end
        @test find_message_kind("`for` needs a value of an exact type, item gives Any; test it with `isa` first") === :open_loop
        @test find_message_kind("`zip` needs a value of an exact type, others gives Any; test it with `isa` first") === :open_zip
        @test find_message_kind("the type Holder as a value is not in the language yet: step 4 of a plan gives it") === :type_as_value
        @test find_message_kind("a union is no value in the language; write each of its types") === :type_as_value
        @test find_message_kind("declared_type is a variable here") === :type_as_value
        @test find_message_kind("`string` needs a value of an exact type, item gives Any; test it with `isa` first") === :open_text
        @test find_message_kind("length needs a value of an exact type, item gives Any; test it with `isa` first") === :open_operation
        @test find_message_kind("`^` needs a number, it gets String") === :text_operation
        @test find_message_kind("`-` needs two numbers, it gets Char and Int") === :value_operation
        @test find_message_kind("chosen is Box, Label gives Label") === :type_of_variable
        @test find_message_kind("push! gives no value") === find_message_kind("make(Any) gives no value; a method that can fit has no `return` with a value") === :no_value
        @test find_message_kind("the result of find_shape(Int) is Box, Label gives Label") === :open_result
        @test find_message_kind("a text takes numbers, `Bool`, `Char`, `String`, `Symbol` and `nothing`, typeof gives DataType") === :text_value
        @test find_message_kind("only a tuple, a pair or an array gives its parts, value gives Any; test it with `isa` first") === :open_parts
        @test find_message_kind("a text needs a value of an exact type, value gives Any; test it with `isa` first") === :open_text
        @test find_message_kind("`Bool(x)` of a number is not in the language; write `x != 0`") === :value_operation
        @test find_message_kind("`IOBuffer(text)`: `IOBuffer` takes no value yet; write `IOBuffer()` and then `write(io, text)`") === :library_type
        @test find_message_kind("the selection of setindex!(Atomic{#1}, #1) for a value of the type Any is not in the language yet: a later part of step 4 of a plan gives it") === :open_type_parameter
        @test find_message_kind("the value gives Tuple{Shape,Vector{Int}}, which is never a Tuple{Any,Vector{Any}}") === :converted_value
        @test find_message_kind("`setindex!(get_shape(x), get_shape(…`: write `object[index]` for `getindex`, and `object[index] = value` for `setindex!`") === :other_form
        @test find_message_kind("another message") === nothing
        # An abstract type stands for a missing struct, and it has no fields. So the message says only that the struct is not there.
        says_missing(message) = occursin(NEED_MESSAGES, message)
        @test says_missing("there is no function or struct sizeof") && says_missing("a value of Label can be no struct with a field size")
        @test says_missing("refresh! is no function")
        @test find_message_kind("found gives Tuple{Int,Any}, which has no part 3") === :type_of_variable
        needs_type(text) = tests_missing_type(typeof(get_sample(:swap))(get_sample(:swap).definition, nothing, 1:1, text, Dict(), Set(), Set()), Set(["Cell", "Box"]))
        @test needs_type("(value isa Cell)") && !needs_type("error(\"this check failed: !(value isa Cell) \\\"\")")      # the message of a check has its code
        @test !needs_type("if (value isa @NamedTuple{a::Int,b::Tuple{Int,Int}})") && needs_type("if (value isa Tuple{Int,Box})")
        # A request without an answer ends with an error that has the request and the processes.
        mktempdir() do folder
            command = joinpath(folder, "leia"); write(command, "#!/bin/sh\nif [ \$1 = set ]; then cat > /dev/null; exec sleep 60; fi\necho '{\"program\": 7}'\n"); chmod(command, 0o700)
            @test ask_command(command, ["branch", "trial"]) == Dict("program" => 7) && compute_time_limit("") == 1200 && compute_time_limit("a"^3_000_000) == 1380
            fault = try ask_command(command, ["set", "trial"]; input = "a text", limit = 0.5); "" catch exception; sprint(showerror, exception) end
            @test startswith(fault, "`leia set trial` with 6 bytes of input gave no answer in 0.5 s. The processes at that time:\n") && occursin("sleep 60", fault)
            # A request that fills its memory ends with an empty answer, which is a fault of the server.
            write(command, "#!/bin/sh\n")
            write(string(folder, "-output.txt"), "the run used 8589934592 bytes of memory\n")
            @test ask_command(command, ["test", "trial", "--all"]) == Dict("error" => "a fault in the server: `leia test trial --all` ended without an answer. " *
                "The last output of the server:\nthe run used 8589934592 bytes of memory\n")
            # The exit code 100 says that no server runs.
            write(command, "#!/bin/sh\nexit 100\n")
            # With the variable `SERVER_OUTPUT`, the output stays after the store.
            withenv("SERVER_OUTPUT" => joinpath(folder, "kept")) do
                file = ConverterModule.get_output_file("/tmp/one/store-1")
                @test file == joinpath(folder, "kept", "tmp_one_store-1-output.txt") && isdir(dirname(file))
            end
            fault = try ask_command(command, ["test", "trial", "--all"]); "" catch exception; sprint(showerror, exception) end
            @test fault == "the server of Leia ended during `leia test trial --all`. Its last output:\nthe run used 8589934592 bytes of memory\n"
            rm(string(folder, "-output.txt"))
        end
        # The server can write more than a pipe holds, also after it is ready. A server that ends before gives `false`.
        mktempdir() do folder
            command, store = joinpath(folder, "leia"), joinpath(folder, "store")
            write(command, "#!/bin/sh\necho 'The server is ready.'\nhead -c 300000 /dev/zero | tr '\\0' x\necho ' a fault'\nexec sleep 60\n"); chmod(command, 0o700)
            has_all() = timedwait(() -> endswith(read(string(store, "-output.txt"), String), " a fault\n"), 20) === :ok
            asked = String[]
            @test run_leia_server(file -> (push!(asked, file); has_all() || error("the output is not complete")), command, store) && asked == [joinpath(store, "leia")]
            text = mktemp() do path, io
                @test_throws "no answer" redirect_stderr(() -> run_leia_server(_ -> (has_all(); error("no answer")), command, store), io)
                flush(io); read(path, String)
            end
            @test startswith(text, "The last output of the server of Leia:\nxxx") && endswith(text, "xxx a fault\n\n") && length(text) < 4000
            write(command, "#!/bin/sh\necho 'no store'\n")
            @test !run_leia_server(_ -> error("never"), command, store)
        end
        # A request with a fault of the server is asked again in halves, so one constant can not stop the others.
        mktempdir() do folder
            places = first([place for (place, converted) in enumerate(SAMPLE.definitions) if converted.thing !== nothing], 7)
            server(fault) = string("#!/bin/sh\ncase \$1 in\nbranch) echo '{\"program\": 1}' ;;\nset) cat > /dev/null; echo '{\"program\": 2}' ;;\ntest) case \"\$* \" in\n",
                "    *test_constant_value_", places[3], "' '*) echo '{\"error\": \"", fault, "\"}' ;;\n",
                "    *test_constant_value_", places[5], "' '*) echo '{\"problems\": [{\"test\": \"test_constant_value_", places[5], "()\"}], \"blocked\": []}' ;;\n",
                "    *) echo '{\"problems\": [], \"blocked\": []}' ;;\n    esac ;;\n*) echo '{}' ;;\nesac\n")
            command = joinpath(folder, "leia"); write(command, server("a fault in the server: the memory is full")); chmod(command, 0o700)
            faults = Dict{Int, String}()
            @test find_running_constants(SAMPLE, places, command, faults) == places[[1, 2, 4, 6, 7]] && faults == Dict(places[3] => "a fault in the server: the memory is full")
            @test find_running_constants(SAMPLE, Int[], command) == Int[]
            many = [places[1:2]; fill(places[4], 150)]
            @test find_running_constants(SAMPLE, many, command) == many
            write(command, server("there is no branch"))
            @test_throws "does not run the questions" find_running_constants(SAMPLE, places, command)
        end
        # A text can have the size of a file.
        long_text = string('"', "a word \\\" and ( more, " ^ 40_000, '"')
        @test needs_type(string("show(", long_text, "); (value isa Box)")) && !needs_type(string("show(", long_text, "); (value isa Int)"))
        @test find_method_head(string("function f(a = ", long_text, ")\n    return a\nend")) == string("function f(a = ", long_text, ")")
        @test ConverterModule.fill_program_names(SAMPLE.names, SampleProgram, string("show(", long_text, ")")) == string("show(", long_text, ")")
        @test !needs_type("function keep(value, declared_type)\n    if (value isa declared_type || value isa Int)") && needs_type("if (value isa declared_type || value isa Box)")
        # A local function with a method for each kind of value is one function, and one that calls itself has a result type.
        @test get_kinds(get_sample(:get_unclear_kind)) == [:closure_form]
        @test get_older_sample(:get_outer_kind).text == """
            function get_outer_kind(value)
                function kind(value_2, value_3)
                    if (value_2 isa Int)
                        return "a number first"
                    else
                        if ((value_2 isa Nothing) && (value_3 isa String))
                            text = (value_3::String)
                            return string("only ", text)
                        else
                            error(string(throw_method_error()))
                        end
                    end
                end
                temporary_3 = kind(value, 1.5)
                temporary_2 = function ()
                    try
                        return kind(nothing, 2.5)
                    catch exception
                        return (exception isa MethodError)
                    end
                end
                temporary_1 = temporary_2()
                return (temporary_3, temporary_1, kind(nothing, "a"))
            end"""
        @test occursin("(name, ending = start, count::Int = length(ending)) -> string(start, name, ending, count)", get_sample(:make_label_maker).text)
        @test occursin("collect_joined_items(Any[others, last])", get_older_sample(:join_others).text) && occursin("string(number; base = 16, pad = 4)", get_sample(:write_digits).text) && occursin("write_in_base(number, 16, 4)", get_older_sample(:write_digits).text)
        @test !says_missing("`==` needs a value of an exact type, label gives Label; test it with `isa` first")
        @test write_stand_in(SAMPLE.names, (SampleProgram, :Box)) == "abstract type Box <: Shape end"
        @test write_stand_in(SAMPLE.names, (SampleProgram, :Holder)) == "abstract type Holder{T} end"
        @test all(row -> haskey(REASON_ROWS, last(row)), MESSAGE_ROWS)
    end

    @testset "the report" begin
        verdicts = make_verdicts(COUNTED_SAMPLE)
        answer = LeiaAnswer("0000000", verdicts, String[])
        report = sprint(write_report, COUNTED_SAMPLE, answer)
        @test occursin("| methods that a person wrote | 992 | 832 | 83.9 % |", report)
        @test occursin("| Text | Definitions | Methods that a person wrote |\n", report) && occursin(r"\| as in the source, but with a new `return` \| [1-9]\d* \| [1-9]\d* \|", report)
        @test occursin("| another form of Julia | the converter | 1 | 1 | 1 |", report)
        @test occursin("| `mapfoldl` | 1 | 1 | 1 |", report)
        @test occursin("Differences without a cause: 0.", report)
        # A refusal without a row is a difference, and so is a refused method that Leia accepts.
        verdicts[only(find_indices(:measure_box, COUNTED_SAMPLE))] = LeiaVerdict(:refused, "another message")
        verdicts[only(find_indices(:get_module_name, COUNTED_SAMPLE))] = LeiaVerdict(:accepted, "")
        @test length(find_differences(COUNTED_SAMPLE, answer)) == 2
        # Leia accepts an example of a form that the converter does not write yet.
        verdicts[only(find_indices(:is_equal_to_missing, COUNTED_SAMPLE))] = LeiaVerdict(:accepted, "")
        @test length(find_differences(COUNTED_SAMPLE, answer)) == 2
        # Leia does not check each call of a method that it accepts, so the converter asks for the functions that are not there.
        size_index = only(index for index in find_indices(:get_label_size, COUNTED_SAMPLE) if COUNTED_SAMPLE.definitions[index].definition.kind === :method)
        original = COUNTED_SAMPLE.definitions[size_index]
        function is_different(reason, missing_functions; thing = original.thing)
            refused = typeof(original)(original.definition, thing, original.counts, original.text, Dict(reason => 1), original.needs, original.forms)
            program = typeof(COUNTED_SAMPLE)(COUNTED_SAMPLE.names, [refused], String[], nothing, [])
            return !isempty(find_differences(program, LeiaAnswer("0000000", Dict(1 => LeiaVerdict(:accepted, "")), String[], [], [], Set{String}(missing_functions))))
        end
        @test is_different(Reason(:library_function, "sizeof"), []) && !is_different(Reason(:library_function, "sizeof"), ["sizeof"])
        # The same holds for a function that belongs to a feature, but not for a method that the program adds to it, and not for another form of the feature.
        count_fields = Reason(:field_by_name, "nfields")
        @test is_different(count_fields, []) && !is_different(count_fields, ["nfields"])
        @test is_different(count_fields, ["nfields"]; thing = (Base, :nfields))
        @test is_different(Reason(:field_by_name, "getfield(value, name)"), ["nfields"])
    end

    # The run of a day compares these tests with Leia, and that says nothing about a test that fails in both languages.
    @testset "the tests of the sample program in Julia" begin
        foreach(test -> test(), (SampleTest.test_boxes, SampleTest.test_labels, SampleTest.test_library, SampleTest.test_forms))
    end

    @testset "the outcomes of the tests in Julia" begin
        record = run_julia_test((FailingTest, :test_outcomes))
        paths = Set([["outer"], ["outer", "good"], ["outer", "bad"]])
        # The function keeps its own check and the test sets of the loop. The others have tests of their own.
        @test find_julia_outcome(record, ["outer"], paths) == ("passed", 4, "")
        @test find_julia_outcome(record, [nothing], Set([[nothing]]))[1:2] == ("failed", 7)
        @test find_julia_outcome(record, ["outer", "good"], paths) == ("passed", 2, "")
        outcome, checks, fault = find_julia_outcome(record, ["outer", "bad"], paths)
        @test outcome == "failed" && checks == 1 && occursin("1 == 2", fault)
        @test find_julia_outcome(record, ["outer", "gone"], paths)[1] == "absent"
        # An error outside of a check stops the function, and the test sets before it keep their outcome.
        stopped = run_julia_test((FailingTest, :test_stopped))
        @test find_julia_outcome(stopped, ["first"], Set([["first"]]))[1] == "passed"
        @test find_julia_outcome(stopped, String[], Set([String[]]))[1] == "failed"
    end

    @testset "the tests in both languages" begin
        origins = BOXES.names.tests
        @test origins[(SampleTest, :test_boxes_a_set_that_can_stand_alone)].titles == ["boxes", "a set that can stand alone"]
        kept = findall(converted -> is_accepted(converted) && haskey(origins, converted.thing), BOXES.definitions)
        answer = LeiaAnswer("0000000", make_verdicts(BOXES), String[], kept, [], Set())
        rows = compare_test_outcomes(BOXES, answer, Dict("passed" => 3, "problems" => [Dict("test" => "test_labels()", "outcome" => "failed")],
            "blocked" => [Dict("test" => "test_boxes_a_set_with_a_form_that_Leia_does_not_have()")]))
        @test [(row.name, row.julia, row.leia, row.checks) for row in rows] == [("test_boxes()", "passed", "passed", 4),
            ("test_boxes_a_set_that_can_stand_alone()", "passed", "passed", 2), ("test_boxes_a_set_with_a_form_that_Leia_does_not_have()", "passed", "waits", 1),
            ("test_labels()", "passed", "failed", 4), ("test_library()", "passed", "passed", 4)]
        @test map(is_same_outcome, rows) == [true, true, false, false, true]
        @test only(find_test_faults(rows)) == "The test `test_labels()` gives `failed` in Leia and `passed` in Julia: " * rows[4].fault
        @test_throws ErrorException compare_test_outcomes(BOXES, answer, Dict("passed" => 2, "problems" => [], "blocked" => []))

        # After a fault of the server for all tests, the tests run in parts. A test with a fault alone keeps the text of it.
        mktempdir() do folder
            command = joinpath(folder, "leia")
            write(command, """
                #!/bin/sh
                case "\$*" in
                "test program --all" | *test_labels*test_library* | *test_boxes*test_labels*) echo '{"error": "a fault in the server: the memory is full"}' ;;
                *test_labels*) echo '{"error": "a fault in the server: the index 1 is outside"}' ;;
                *test_library*) echo '{"passed": 0, "problems": [{"test": "test_library()", "outcome": "failed"}], "blocked": []}' ;;
                "test program --again "*) echo "{\\"passed\\": \$((\$# - 4)), \\"problems\\": [], \\"blocked\\": []}" ;;
                *) echo "usage: leia test <branch> [--again [<test>...]] [--all]" ;;
                esac
                """)
            chmod(command, 0o700)
            parts = compare_test_outcomes(BOXES, answer, run_leia_tests(BOXES, answer, command))
            @test [row.name => row.leia for row in parts if row.leia != "passed"] == ["test_labels()" => "fault", "test_library()" => "failed"] && length(parts) == length(rows)
            @test occursin("a fault in the server: the index 1 is outside", parts[end-1].fault) && !is_same_outcome(parts[end-1]) && length(find_test_faults(parts)) == 2
            write(command, "#!/bin/sh\necho '{\"error\": \"there is no branch\"}'\n")
            @test_throws KeyError compare_test_outcomes(BOXES, answer, run_leia_tests(BOXES, answer, command))
        end

        # Only an executable can run new code. So each test that comes to it runs again there, in a process and a folder of its own.
        @test !runs_new_code(SAMPLE_RULES)
        mktempdir() do folder
            command, texts = joinpath(folder, "leia"), joinpath(folder, "texts")
            stop = "\\\"outcome\\\": \\\"stopped\\\", \\\"reason\\\": \\\"only an executable can run new code\\\""
            write(command, """
                #!/bin/sh
                case "\$1" in
                branch) echo '{"program": 7}' ;;
                set) cat >> $texts
                    if grep -q run_named_test $texts; then kind=added; else kind=changed; fi
                    echo "{\\"program\\": 8, \\"changes\\": [{\\"slot\\": \\"main.leia\\", \\"change\\": \\"added\\"}, {\\"slot\\": \\"run_code(Any)\\", \\"change\\": \\"\$kind\\"}]}" ;;
                test) echo "{\\"passed\\": 2, \\"blocked\\": [], \\"problems\\": [{\\"test\\": \\"test_boxes()\\", $stop}, {\\"test\\": \\"test_labels()\\", \\"used\\": [\\"Box\\"], $stop},
                    {\\"test\\": \\"test_library()\\", $stop}]}" ;;
                build) cp $folder/tests "\$4"; echo '{}' ;;
                *) echo '{}' ;;
                esac
                """)
            write(joinpath(folder, "tests"), """
                #!/bin/sh
                [ "\$LEIA_MISSING_FORM" = stop ] && [ "\$HOME" = "\$(pwd)" ] && [ -z "\$(ls | grep -v -e output -e errors)" ] || exit 9
                case "\$1" in
                "test_boxes()") echo "a line of the test"; echo true ;;
                "test_labels()") echo false ;;
                "test_library()") echo true; echo "tests: a missing form: the program has no text for \\`methods\\`" >&2; exit 1 ;;
                *) exec sleep 30 ;;
                esac
                """)
            foreach(file -> chmod(file, 0o700), (command, joinpath(folder, "tests")))
            run = run_tests_with_new_code(BOXES, answer, command)
            @test run.executable_tests == ["test_boxes()", "test_labels()", "test_library()"] && run.answer["passed"] == 3
            @test [(problem["test"], problem["outcome"], get(problem, "used", nothing)) for problem in run.answer["problems"]] == [("test_labels()", "failed", ["Box"]), ("test_library()", "stopped", nothing)]
            # A test that prints `true` and then comes to a missing form does not pass. It waits.
            @test [row.leia for row in compare_test_outcomes(BOXES, answer, run.answer)] == ["passed", "passed", "passed", "failed", "waits"]
            @test occursin("if name == \"test_labels()\"\n        passes = test_labels()\n", read(texts, String))
            late = run_executable_test(joinpath(folder, "tests"), "test_late()", 0.5)
            @test late["outcome"] == "stopped" && late["reason"] == "the test did not end in 0.5 s in an executable"
        end

        # A test that stops at a form that Leia does not have yet waits, and each other stop is a fault.
        compare_stop(reason) = only(row for row in compare_test_outcomes(BOXES, answer, Dict("passed" => 4, "blocked" => [],
            "problems" => [Dict("test" => "test_labels()", "outcome" => "stopped", "reason" => reason)])) if row.name == "test_labels()")
        waiting = compare_stop("the selection of Box{#1}(Function) for a value of the type Any is not in the language yet: part 3 of a plan gives it")
        @test waiting.leia == "waits" && occursin("the selection of Box", waiting.fault) && isempty(find_test_faults([waiting]))
        # In a part whose tests must run, a test that waits needs a person, and so does a test that is gone.
        @test startswith(only(find_test_faults([waiting], Set(["boxes"]))), "The test `test_labels()` of the part `boxes` must run in Leia, and it waits: ")
        @test isempty(find_test_faults([waiting], Set(["forms"]))) && length(find_test_faults(rows, Set(["boxes"]))) == 2
        @test only(find_gone_tests(rows[2:end], rows, Set(["boxes"]))) == "The test `test_boxes()` of the part `boxes` is gone, and the run before had it"
        @test isempty(find_gone_tests(rows, rows[2:end], Set(["boxes"]))) && isempty(find_gone_tests(rows[2:end], rows, Set(["forms"])))
        @test compare_stop("the program has no text for SampleProgram.get_number(values::Vector{Any})").leia == "waits"
        stopped = compare_stop("the index 4 is not in the array")
        @test stopped.leia == "stopped" && length(find_test_faults([stopped])) == 1

        # A test that used a function with a refused method waits, because a call can take a more general method.
        used = ["select double_number(Any)", "Box(Any)"]
        @test find_used_gap(Dict("used" => used), Set(["double_number"])) == "double_number"
        @test find_used_gap(Dict("used" => used), Set(["number"])) === nothing && find_used_gap(Dict(), Set(["double_number"])) === nothing
        time_over = Dict("outcome" => "time_over", "used" => used)
        @test get_leia_outcome(time_over) == "time_over" && get_leia_outcome(time_over, Set(["Box"])) == "waits"
        methods = findall(converted -> converted.definition.kind === :method, BOXES.definitions)
        without_one = filter(!=(first(methods)), eachindex(BOXES.definitions))
        @test isempty(find_functions_with_gaps(BOXES, eachindex(BOXES.definitions)))
        @test find_functions_with_gaps(BOXES, without_one) == Set([get_name(BOXES.names, BOXES.definitions[first(methods)].thing)])
    end

    @testset "two runs" begin
        make_rows(program) = make_definition_rows(program, LeiaAnswer("0000000", make_verdicts(program), String[]))
        test_row(leia) = TestRow("boxes", "test_labels()", "test_labels", "passed", leia, 4, "")
        make_record(day, rows, leia) = DayRecord(day, "1111111", "0000000", "1.13.0", rows, [test_row(leia)])
        rows = [make_rows(COUNTED_SAMPLE); make_rows(COUNTED_BOXES)]
        first_day = make_record("2026-01-01", rows, "waits")
        text = sprint(write_day_record, first_day)
        @test sprint(write_day_record, read_day_record(IOBuffer(text))) == text
        call_of_struct = Definition(:method, SampleProgram, "", 1, :((box::Box)(x) = x), :((box::Box)(x) = x), nothing)
        @test get_definition_name(COUNTED_SAMPLE.names, call_of_struct, nothing) == "SampleProgram.(box::Box)(x)"
        form = :(function measure(box::Box, count = 1; scale = x -> begin
                x
            end, name...) end)
        name = get_definition_name(COUNTED_SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing), (SampleProgram, :measure))
        @test startswith(name, "SampleProgram.measure(box::Box, count = 1; scale = ") && endswith(name, ", name...)") && !occursin('\n', name)
        # The file of a record has one space between two words, and so has the name of a definition.
        form = :(function measure(box::Box; prefix = " a  text") end)
        @test get_definition_name(COUNTED_SAMPLE.names, Definition(:method, SampleProgram, "", 1, form, form, nothing), (SampleProgram, :measure)) == "SampleProgram.measure(box::Box; prefix = a text)"
        @test count_day(first_day, "").methods == 992 && count_day(first_day, "").accepted == 832
        @test count_day(first_day, "boxes").running == 0 && count_day(first_day, "boxes").checks == 4

        # Nothing changed: the report has the counts and no name.
        report(record, before) = sprint(write_day_report, "the sample program", record, before, String[])
        same = report(make_record("2026-01-02", rows, "waits"), first_day)
        @test occursin("| the whole program | methods | 992 | 992 | 0 |", same) && occursin("Nothing.", same)
        @test !occursin("## The parts of the program that changed", same) && !occursin("## The tests that changed", same)
        @test !occursin("The run before: none", same) && occursin("The run before: none", report(first_day, nothing))

        # A definition that Leia refuses now has its own list when its Julia code is the same.
        change(row; name = row.name, hash = row.hash, is_accepted = row.is_accepted) =
            typeof(row)(row.part, row.kind, name, row.area, hash, is_accepted, row.can_run, is_accepted ? "" : "a reason")
        accepted = findall(row -> row.part == "" && row.is_accepted && row.kind == "method", rows)
        changed = copy(rows)
        changed[accepted[1]] = change(rows[accepted[1]]; is_accepted = false)
        changed[accepted[2]] = change(rows[accepted[2]]; is_accepted = false, hash = "another")
        changed[accepted[3]] = change(rows[accepted[3]]; name = "SampleProgram.a_new_name()")
        second = report(make_record("2026-01-02", changed, "passed"), first_day)
        @test occursin("| **no longer accepted, with the same Julia code** | 1 |", second)
        @test occursin("No longer accepted, with the same Julia code:\n\n- `$(rows[accepted[1]].name)`: a reason\n", second)
        @test occursin("No longer accepted, with other Julia code:\n\n- `$(rows[accepted[2]].name)`: a reason\n", second)
        @test occursin("Accepted now, and refused or not there before:\n\n- `SampleProgram.a_new_name()`\n", second)
        @test occursin("Gone:\n\n- `$(rows[accepted[3]].name)`\n", second)
        @test occursin("| | **accepted by Leia** | 830 (83.7 %) | 832 (83.9 %) | -2 |", replace(second, "|  |" => "| |"))
        @test occursin("Tests that give the result of Julia since this run:\n\n- `test_labels()` of the part `boxes`\n", second)
    end

    @testset "a whole program that Leia does not get" begin
        unasked = LeiaAnswer("0000000", Dict{Int, LeiaVerdict}(), String[])
        parts = make_definition_rows(COUNTED_BOXES, LeiaAnswer("0000000", make_verdicts(COUNTED_BOXES), String[]))
        make_record(whole) = DayRecord("2026-01-02", "1111111", "0000000", "1.13.0", [whole; parts], TestRow[])
        asked, limited = make_record(make_definition_rows(COUNTED_SAMPLE, LeiaAnswer("0000000", make_verdicts(COUNTED_SAMPLE), String[]))), make_record(make_definition_rows(COUNTED_SAMPLE, unasked))
        @test open(read_day_record, let file = tempname(); open(io -> write_day_record(io, limited), file, "w"); file end).definitions == limited.definitions
        # The count of Leia is not measured, and it is no zero. The converter has a count of its own.
        in_part = first(row.name for row in parts if row.kind == "method")
        only_whole = first(row.name for row in limited.definitions if row.part == "" && row.kind == "method" && !any(part -> part.name == row.name, parts))
        report(record, before) = sprint(io -> write_day_report(io, "the sample program", record, before, String[]; lists = ["two" => [in_part, only_whole]], whole_program_limit = "needs more memory than there is"))
        text = report(limited, asked)
        @test occursin("| the whole program | methods | 992 | 992 | 0 |\n|  | methods that the converter has a text for | ", text)
        @test occursin("|  | **accepted by Leia** | not measured, needs more memory than there is | 832 (83.9 %) | - |\n| the part `boxes` | methods | ", text)
        @test occursin("Leia got the whole program in only one of the two runs, so nothing compares its definitions.", text)
        @test occursin("| Definitions of the part `boxes` | Count |", text) && occursin("| Definitions of the whole program, only by the converter | Count |", report(limited, limited))
        # A method of a list has what a part found about it. A method that no part has is not measured.
        @test occursin("| the list \"two\" | methods | 2 | 2 | 0 |", text) && occursin("that no part has, so Leia did not check them:\n\n- `$only_whole`\n", text)
        list = sprint(write_list_report, "two", limited, [in_part, only_whole])
        @test occursin("- 1 more methods of the list are in no part", list) && occursin("- The list has 1 methods.", list) && occursin("- `$only_whole`: not measured, no part has it\n", list)
        program = sprint(write_report, COUNTED_SAMPLE, unasked)
        @test startswith(program, "# What the converter accepts of the sample program\n") && occursin("**Leia did not get this program.**", program) && !occursin("## The table against Leia", program)
    end

    @testset "the lists of methods" begin
        # The coverage file has the paths of another folder. One line of each of two methods ran, and one method did not run. A load runs the first line of a method with more lines too.
        area, size, mixed = get_sample(:get_area, COUNTED_SAMPLE), get_sample(:get_label_size, COUNTED_SAMPLE), get_sample(:get_mixed, COUNTED_SAMPLE)
        mktempdir() do folder
            coverage = joinpath(folder, "run.info")
            write(coverage, string("SF:/another/folder/", relpath(area.definition.file, SAMPLE_RULES.root), "\nDA:", area.definition.line, ",2\nDA:", mixed.definition.line, ",0\nend_of_record\n",
                "SF:/another/folder/", relpath(size.definition.file, SAMPLE_RULES.root), "\nDA:", size.definition.line + 2, ",1\nend_of_record\n",
                "SF:/another/folder/OtherProgram.jl\nDA:", mixed.definition.line, ",5\nend_of_record\n"))
            names = find_run_methods(COUNTED_SAMPLE, coverage)
            @test sort(names) == ["SampleProgram.get_area(box::Box)", "SampleProgram.get_label_size(label::Label)"]
            list = joinpath(folder, "list.txt")
            open(io -> write_method_list(io, "two boxes", names), list, "w")
            @test read_method_list(list) == names
            # With the list, each other method only stops, but not in a module that stays whole.
            function find_stopping_names(whole_modules)
                program = ConvertedProgram(COUNTED_SAMPLE.names, copy(COUNTED_SAMPLE.definitions), COUNTED_SAMPLE.failures, COUNTED_SAMPLE.part, COUNTED_SAMPLE.replacements)
                stop_idle_methods!(program, names, whole_modules)
                return [name for (index, name) in collect_definition_names(program) if STOPPING_BODY in program.definitions[index].forms]
            end
            stopping = find_stopping_names(Module[])
            @test any(startswith("SampleProgram.get_mixed("), stopping)
            @test isempty(intersect(stopping, names))
            @test isempty(find_stopping_names([SampleProgram]))
            # The sample program adds methods to functions of `Base`, and these stay when `Base` is whole.
            added = filter(startswith("Base."), stopping)
            @test !isempty(added) && issetequal(find_stopping_names([Base]), setdiff(stopping, added))
            @test is_inside_module(Base.Filesystem, [Base]) && !is_inside_module(Base, [Base.Filesystem])
            # The code that a macro makes runs with the lines of the quoted code, so only another line shows that the method ran.
            adder = get_sample(:make_adder, COUNTED_SAMPLE).definition
            @test sort!(collect(find_code_lines(adder))) == adder.line .+ [1, 2, 5, 6, 7, 8, 9]
            for (place, count) in (0 => 0, 1 => 1, 3 => 0, 4 => 0, 6 => 1)
                write(coverage, string("SF:/another/folder/", relpath(adder.file, SAMPLE_RULES.root), "\nDA:", adder.line + place, ",1\nend_of_record\n"))
                @test length(find_run_methods(COUNTED_SAMPLE, coverage)) == count
            end
            # The last line of a method counts also when no statement starts there.
            text = joinpath(folder, "text.jl")
            write(text, "is_small(x) = (@assert begin\n    x isa Int\nend) === nothing\nis_large(x) = false\n@inline function get_large(x)\n    x\nend\n")
            small = Definition(:method, Main, text, 1, Meta.parse(read(text, String), 1; filename = text)[1], nothing, nothing)
            # The call of a macro holds all other lines of this method, so the first line can be the only one that Julia counts.
            @test find_code_lines(small) == Set([1, 2, 3]) && [find_last_line(text, line) for line in (1, 4, 9)] == [3, 4, 9]
            large = Definition(:method, Main, text, 5, last(Meta.parseall(read(text, String); filename = text).args), nothing, nothing)
            @test find_code_lines(large) == Set([6, 7])
            # A call of a method that only gives a function runs no line of this function. A long form has a line of its own for it.
            write(text, "make_reader(name) = (text, place = 1) -> begin\n    text\nend\nfunction make_writer(name)\n    return text -> begin\n        text\n    end\nend\n")
            forms = filter(form -> form isa Expr, Meta.parseall(read(text, String); filename = text).args)
            @test [find_code_lines(Definition(:method, Main, text, line, form, nothing, nothing)) for (line, form) in zip((1, 4), forms)] == [Set(1:3), Set(5:8)]
            # A method with only quoted lines counts when one of them ran.
            code = Definition(:method, Main, "/a.jl", 1, Expr(:quote, LineNumberNode(1, Symbol("/a.jl"))), nothing, nothing)
            @test find_code_lines(code) == Set(1)
        end
        rows = make_definition_rows(COUNTED_SAMPLE, LeiaAnswer("0000000", make_verdicts(COUNTED_SAMPLE), String[]))
        record = DayRecord("2026-01-02", "1111111", "0000000", "1.13.0", rows, TestRow[])
        refused = first(row.name for row in rows if row.kind == "method" && !row.is_accepted)
        names = ["SampleProgram.get_area(box::Box)", refused, "SampleProgram.get_lost_name()"]
        day = sprint((io, lists) -> write_day_report(io, "the sample program", record, record, String[]; lists), ["two boxes" => names])
        @test occursin("| the list \"two boxes\" | methods | 2 | 2 | 0 |", day) && occursin("| **accepted by Leia** | 1 (50.0 %) | 1 (50.0 %) | 0 |", day)
        @test occursin("have no method now:\n\n- `SampleProgram.get_lost_name()`\n", day)
        report = sprint(write_list_report, "two boxes", record, names)
        @test occursin("The list has 2 methods. Leia accepts 1 of them (50.0 %).", report)
        @test occursin("- `SampleProgram.get_area(box::Box)`: can run\n", report) && occursin("- `$(refused)`: refused, ", report)
        @test !occursin("## The lists of methods", sprint(write_day_report, "the sample program", record, nothing, String[]))
    end

    @testset "a call of the type that a function gives" begin
        rules = include(joinpath(@__DIR__, "sample", "LayoutRules.jl"))
        program = Base.invokelatest(convert_program, rules, LIBRARY, "layouts")
        found = collect_definition_names(program)
        names = last.(found)
        get_text(name) = only(program.definitions[index].text for (index, given) in found if startswith(given, string("LayoutProgram.", name, "(")))
        # The type that a function gives is a function itself.
        @test get_text("make_card") == "function make_card(text::String)\n    return find_card_type(ACard)(text)\nend"
        @test get_text("make_memo") == "function make_memo(layout::Layout, text::String)\n    return find_memo_type(layout, AMemo)(text)\nend"
        @test get_text("list_memos") == "function list_memos(layout::Layout)\n    return make_list_of_type(find_memo_type(layout, AMemo), Any[])\nend"
        # A variable holds the type, and each branch can give another one.
        @test endswith(get_text("make_held_memo"), "type = find_memo_type(layout, AMemo)\n    return type(text)\nend")
        @test occursin("return type(text)\n", get_text("make_memo_or_card"))
        # The name of the type stands for a variable that has only one.
        @test get_text("make_known_memo") == "function make_known_memo(text::String)\n    return Note(text)\nend"
        @test occursin("return type(text)\n", get_text("make_held_open")) && occursin("return action(text)\n", get_text("read_or_make"))
        @test occursin("return find_memo_type(layout, ARow)(; text = text, size = 3)\n", get_text("make_row")) && occursin("return type(; text = text)\n", get_text("make_held_row"))
        # The part has the methods that take the values of these types.
        @test "LayoutProgram.describe(memo::Draft)" in names && "LayoutProgram.describe(page::DraftPage)" in names
        # A function that can give each type below another one leaves the call as it is, and so does one that gives no type.
        @test occursin("return find_open_type(types, 1)(text)", get_text("make_open"))
        @test occursin("return find_reader(name)(text)", get_text("read_text"))
        # A type that is only named makes no value.
        @test !("LayoutProgram.describe(memo::Sketch)" in names)
        # The name of a type is the one that Julia has, also when Leia has a longer one.
        @test get_text("name_type_of") == "function name_type_of(value)\n    return string(get_name_in_julia(get_name_of(typeof(value))))\nend"
        answer = only(converted for converted in program.definitions if startswith(converted.text, "function get_name_in_julia("))
        @test is_accepted(answer) && all(owner -> occursin("(name === :Seal_$owner)", answer.text), ("LayoutProgram", "Old")) && count("return :Seal\n", answer.text) == 2
        # The converter writes some of the texts only after it reads the answer of Leia, so a complete run compares the results of both languages.
        isempty(ARGS) || mktempdir() do folder
            @test Base.invokelatest(write_day_reports, rules, abspath(ARGS[1]), folder) == []
            record = open(read_day_record, joinpath(folder, "day-record.tsv"))
            @test [test.name for test in record.tests if test.leia != "passed"] == []
            counts = count_day(record, "layouts")
            @test (counts.tests, counts.same, counts.checks, counts.same_checks) == (9, 9, 14, 14)
        end
    end

    @testset "the replacements that need a person" begin
        make_use(state) = ReplacementUse(first(SAMPLE.replacements).replacement, state, "", nothing)
        @test isempty(find_replacement_faults([make_use(:used), make_use(:unknown)]))      # only the part has the definition
        @test only(find_replacement_faults([make_use(:old), make_use(:old), make_use(:unknown)])) ==
            "The replacement of `SampleProgram.get_label_size(label::Label)` is older than its definition"
        @test endswith(only(find_replacement_faults([make_use(:unknown)])), "has no definition")
    end

    @testset "the methods that Leia does not have yet give their result in Julia" begin
        program = Module(:MissingMethods)
        Base.include(program, MISSING_METHODS)
        @test filter(name -> Base.invokelatest(() -> getglobal(program, name)()) !== true, list_missing_methods()) == []
    end

    @testset "the general program names no program" begin
        source = joinpath(@__DIR__, "..", "source")
        names = r"projectured|editor|widget|@document|reactivecell|(?<!JuliaSyntax\.)syntaxnode"i
        for file in readdir(source; join = true)
            @test !occursin(names, read(file, String))
        end
    end

    if !isempty(ARGS)
        @testset "the table against Leia" begin
            answer = ask_leia(SAMPLE, abspath(ARGS[1]))
            @test isempty(answer.lost)
            @test isempty(find_differences(SAMPLE, answer))
            # Only the checker of Leia knows that the library has no `startswith` for these two types.
            @test [index for index in findall(is_accepted, SAMPLE.definitions) if answer.verdicts[index].outcome === :refused] == find_indices(:starts_with_mark)
            @test join_reasons(SAMPLE, answer)[only(find_indices(:starts_with_mark))] == Dict(Reason(:library_method, "startswith(String, Tuple{Char,Char})") => 1)
            @test answer.verdicts[only(find_indices(:get_total))].outcome === :unknown          # it calls `mapfoldl`
            @test all(name -> answer.verdicts[only(find_indices(name))].outcome === :accepted, (:get_mixed, :get_gauge_level, :get_any_level, :make_shape, :Couple, :Tile, :have_equal_fields, :count_twice!))
        end

        @testset "the run of a day" begin
            mktempdir() do parent
                before, folder = joinpath(parent, "before"), joinpath(parent, "day")
                # The run before had one definition less, and its tests waited.
                mkpath(before)
                rows = make_definition_rows(SAMPLE, LeiaAnswer("0000000", make_verdicts(SAMPLE), String[]))
                filter!(row -> row.name != "SampleProgram.get_area(box::Box)", rows)
                old_record = DayRecord("2026-01-01", "1111111", "0000000", "1.13.0", rows, [TestRow("boxes", "test_labels()", "test_labels", "passed", "waits", 4, "")])
                open(io -> write_day_record(io, old_record), joinpath(before, "day-record.tsv"), "w")
                @test isempty(write_day_reports(SAMPLE_RULES, abspath(ARGS[1]), folder, before))
                @test sort!(readdir(folder)) == ["day-record.tsv", "day-report.md", "list-two-boxes.md", "report-boxes.md", "report-forms.md", "report.md"]
                record = open(read_day_record, joinpath(folder, "day-record.tsv"))
                counts = count_day(record, "forms")
                @test [test.name => test.fault for test in record.tests if test.part == "forms" && test.leia != "passed"] == []          # each form gives the result of Julia
                @test (counts.tests, counts.same, counts.checks, counts.same_checks) == (92, 92, 728, 728)
                counts = count_day(record, "boxes")
                @test (counts.tests, counts.running, counts.same, counts.checks, counts.same_checks) == (5, 4, 4, 15, 14)
                report = read(joinpath(folder, "day-report.md"), String)
                @test occursin("Accepted now, and refused or not there before:\n\n- `SampleProgram.get_area(box::Box)`\n", report)
                @test occursin(r"Tests that give the result of Julia since this run, the first 20 of \d+:\n\n- `test_boxes\(\)` of the part `boxes`\n", report) && occursin("Nothing.", report)
                @test occursin("| the list \"two boxes\" | methods | 2 | 1 | +1 |", report)
            end
        end

        @testset "the table of a module in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "ModuleRules.jl"))
                run = Base.invokelatest(run_part, rules, "modules", abspath(ARGS[1]), folder)
                @test run.faults == [] && !isempty(run.tests) && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "the module of a type in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "HomeRules.jl"))
                run = Base.invokelatest(run_part, rules, "homes", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) >= 2 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        # These tests run in an executable, because only an executable can run new code.
        @testset "the evaluation of code in a module in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "EvaluationRules.jl"))
                run = Base.invokelatest(run_part, rules, "evaluation", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.executable_tests) == 11 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        # An edit and a change of the program also need an executable.
        @testset "the names of a module after a change of the program in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "ChangeRules.jl"))
                run = Base.invokelatest(run_part, rules, "changes", abspath(ARGS[1]), folder)
                @test run.faults == [] && run.executable_tests == ["test_changes_of_a_module()"] && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "the names and the docstrings of all modules in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "NamesRules.jl"))
                run = Base.invokelatest(run_part, rules, "names", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) == 3 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "the unions in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "UnionRules.jl"))
                run = Base.invokelatest(run_part, rules, "unions", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) == 4 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "arrays with two dimensions in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "GridRules.jl"))
                run = Base.invokelatest(run_part, rules, "grids", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) == 3 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "the code for each type in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "GeneratedRules.jl"))
                run = Base.invokelatest(run_part, rules, "generated", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) == 4 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "the jumps in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "JumpRules.jl"))
                run = Base.invokelatest(run_part, rules, "jumps", abspath(ARGS[1]), folder)
                @test is_expected_failure(only(run.faults)) && length(run.tests) == 5 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "the definitions from `@eval` in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "EvaluatedRules.jl"))
                run = Base.invokelatest(run_part, rules, "evaluated", abspath(ARGS[1]), folder)
                # The run tells about the one loop of the sample that has no second run.
                @test endswith(only(run.faults), "@eval: it changes NAMES") && length(run.tests) == 4 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        @testset "the forms of packages in Leia" begin
            # A Leia without connections has no function for them.
            for (file, part) in (("PackageRules.jl", "packages"), ("ConnectionRules.jl", "connections")), folder in [mktempdir()]
                part == "connections" && !has_connections(LIBRARY) && continue
                rules = include(joinpath(@__DIR__, "sample", file))
                run = Base.invokelatest(run_part, rules, part, abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) == length(rules.parts[part].tests) && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        haskey(LIBRARY.types, "Date") && @testset "the days and moments in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "DateRules.jl"))
                run = Base.invokelatest(run_part, rules, "dates", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) == 4 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        haskey(LIBRARY.types, "FolderMonitor") && @testset "the changes of a folder in Leia" begin
            mktempdir() do folder
                rules = include(joinpath(@__DIR__, "sample", "WatchRules.jl"))
                run = Base.invokelatest(run_part, rules, "watches", abspath(ARGS[1]), folder)
                @test run.faults == [] && length(run.tests) == 2 && [test.name => test.fault for test in run.tests if test.leia != "passed"] == []
            end
        end

        # Each test of `MissingForms.leia` starts in Leia, and then stops at a form that Leia does not have yet. Its
        # checker accepts them, because only the run knows the types of the values.
        @testset "a stop at a form that Leia does not have yet" begin
            mktempdir() do folder
                run_leia_server(abspath(ARGS[1]), joinpath(folder, "store")) do command
                    answer = send_text(command, read(joinpath(@__DIR__, "sample", "MissingForms.leia"), String), "main")
                    @test haskey(answer, "program") && get(answer, "errors", []) == []
                    problems = ask_command(command, ["test", TRIAL_BRANCH, "--all"])["problems"]
                    isempty(problems) && error("Leia has each form of `MissingForms.leia` now: find another example of a stop at a form that it does not have")
                    @test [problem["test"] => problem["reason"] for problem in problems if get_leia_outcome(problem) != "waits"] == []
                    for name in ("rethrow", "catch_backtrace")
                        errors = send_text(command, "function read_outside(count::Int)\n    $name()\n    return count\nend\n", "main")["errors"]
                        @test find_message_kind(first(errors)["message"]) === :outside_catch
                    end
                end
            end
        end

        # The checker of Leia refuses a test of `MissingMethods.leia`, or the test stops.
        @testset "the methods that Leia does not have yet" begin
            mktempdir() do folder
                run_leia_server(abspath(ARGS[1]), joinpath(folder, "store")) do command
                    ask_command(command, ["load", LIBRARY.folder, LIBRARY_BRANCH])
                    # The first lines are about the whole file, and Leia takes only a comment of a definition.
                    answer = send_text(command, String(last(split(read(MISSING_METHODS, String), "\n\n"; limit = 2))), LIBRARY_BRANCH)
                    haskey(answer, "error") && error(answer["error"])
                    answer = ask_command(command, ["test", TRIAL_BRANCH, "--all"])
                    stopped = Set(first(eachsplit(entry["test"], "(")) for kind in ("blocked", "problems") for entry in answer[kind])
                    @test filter(name -> !(string(name) in stopped), list_missing_methods()) == []       # Leia has a method of these tests now: move them into the sample
                end
            end
        end

        # The rule `has_one_thread` takes each task of `Threads.@spawn`, and the list of an `@sync` has no lock. Both are right only while all tasks of a program run on one thread.
        @testset "tasks on one thread" begin
            mktempdir() do folder
                run_leia_server(abspath(ARGS[1]), joinpath(folder, "store")) do command
                    ask_command(command, ["load", LIBRARY.folder, LIBRARY_BRANCH])
                    text = "function test_one_thread()\n    return nthreads() == 1 && fetch(Threads.@spawn :default threadid()) == 1 && fetch(Threads.@spawn :interactive threadid()) == 1\nend\n"
                    @test get(send_text(command, text, LIBRARY_BRANCH), "errors", []) == []
                    answer = ask_command(command, ["test", TRIAL_BRANCH, "--all"])
                    @test answer["passed"] >= 1 && isempty(answer["problems"]) && isempty(answer["blocked"])
                end
            end
        end

        @testset "the program in a store" begin
            leia_file = abspath(ARGS[1])
            read_files(folder) = Dict(relpath(joinpath(root, file), folder) => read(joinpath(root, file), String)
                for (root, _, files) in walkdir(folder) for file in files if !occursin(".git", root))
            get_long_numbers(files) = Set(match(r" ([a-z][0-9a-z]{9})( |$)", line)[1] for line in eachsplit(strip(files["numbers"]), "\n"))
            ask_store(ask, store) = run_leia_server(ask, leia_file, store) || error("the server of Leia does not start")
            mktempdir() do parent
                first_store, second_store, loaded_store = (joinpath(parent, name) for name in ("first", "second", "loaded"))
                "The folder with the files that the store writes for the branch of the program, and the results of its tests."
                function save_program(store)
                    saved, outcome = joinpath(mktempdir(parent), "saved"), Ref{Any}()
                    ask_store(store) do command
                        ask_command(command, ["save", "program", saved])
                        outcome[] = ask_command(command, ["test", "program", "--all"])
                    end
                    return saved, outcome[]
                end
                # Two empty stores get the same program, also with the same numbers.
                programs = [BOXES, convert_program(SAMPLE_RULES, LIBRARY, "boxes")]
                asyncmap((program, store) -> ask_leia(program, leia_file; store), programs, [first_store, second_store])
                (folder, results), (second_folder, _) = asyncmap(save_program, [first_store, second_store])
                first_files = read_files(folder)
                @test first_files == read_files(second_folder) && haskey(first_files, "hash")
                @test occursin("stand-ins.leia", join(keys(first_files), " "))
                # The tests of the program run in Leia. One waits, because Leia has no modules.
                @test results["passed"] == 4 && isempty(results["problems"])
                @test [entry["test"] for entry in results["blocked"]] == ["test_boxes_a_set_with_a_form_that_Leia_does_not_have()"]
                # The files of the program give another store the same program.
                for arguments in (["init", "--quiet"], ["add", "--all"], ["commit", "--quiet", "--message", "the converted program"])
                    run(pipeline(`git -C $folder -c user.name=converter -c user.email=converter@localhost $arguments`; stdout = devnull))
                end
                ask_store(command -> ask_for_program(command, ["load", folder, "program"]), loaded_store)
                loaded_folder, loaded_results = save_program(loaded_store)
                @test read_files(loaded_folder) == first_files && loaded_results["passed"] == 4 && loaded_results["blocked"] == results["blocked"]
                # The next program takes the place of the one before, and a definition that stays keeps its number. A conversion without an end left two branches.
                changed = convert_changed_sample(text -> replace(text, "return \"none\"" => "return \"nothing\""), "SampleMethods.jl")
                ask_store(first_store) do command
                    foreach(name -> ask_for_program(command, ["branch", name, "main"]), (TRIAL_BRANCH, "converter-method-3"))
                    ask_leia(changed, leia_file; store = first_store)
                    @test sort!(filter(!=("server"), list_branches(command))) == [LIBRARY_BRANCH, "main", "program"]
                end
                changed_files = read_files(first(save_program(first_store)))
                @test changed_files != first_files
                @test get_long_numbers(changed_files) == get_long_numbers(first_files)
                # An edit of the branch during a conversion stays. An edit of the same definition in both branches is an error, and the branch keeps its program.
                ask_store(first_store) do command
                    function change_both(name, value, other_name, other_value)
                        trial = start_trial(changed, command)
                        for (branch, function_name, number) in (("program", name, value), (TRIAL_BRANCH, other_name, other_value))
                            program = only(entry["program"] for entry in ask_command(command, ["branches"])["branches"] if entry["branch"] == branch)
                            ask_for_program(command, ["set", branch, "--from", string(program)]; input = "function $function_name()\n    return $number\nend\n")
                        end
                        return give_program(changed, command)
                    end
                    change_both("get_own_number", 3, "get_trial_number", 4)
                    text = read_branch_text(command, "program")
                    @test occursin("get_own_number()", text) && occursin("get_trial_number()", text)
                    @test_throws "get_own_number" change_both("get_own_number", 5005, "get_own_number", 6006)
                    @test occursin("return 5005", read_branch_text(command, "program")) && !occursin("return 6006", read_branch_text(command, "program"))
                end
            end
        end
    end
end

include("foreign-call-tests.jl")
include("source-text-tests.jl")
