# Tests the converter with the small program in `sample/`.
#
#     julia --startup-file=no tool/converter/test/run-tests.jl [<giulia>]
#
# <giulia> is the file `giulia` in the root folder of a checkout of Giulia. Without it,
# the tests start no server, and they do not compare the table with Giulia.

using Test
include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
include(joinpath(@__DIR__, "sample", "SampleProgram.jl"))
using .ConverterModule: ConverterModule, ProgramRules, GiuliaAnswer, GiuliaVerdict, Reason, convert_program, ask_giulia,
    write_report, is_accepted, find_runnable, find_differences, read_json, compute_slot, sort_unions, find_message_kind, REASON_ROWS, MESSAGE_ROWS

const SAMPLE_ROOT = joinpath(@__DIR__, "sample")
const SAMPLE_RULES = ProgramRules("the sample program", SAMPLE_ROOT, Module[SampleProgram],
    [joinpath(SAMPLE_ROOT, "SampleProgram.jl")], path -> first(splitext(basename(path))))
const SAMPLE = convert_program(SAMPLE_RULES)

find_indices(name::Symbol) = findall(converted -> converted.thing !== nothing && converted.thing[2] === name, SAMPLE.definitions)
get_sample(name::Symbol) = SAMPLE.definitions[only(find_indices(name))]
get_kinds(converted) = sort!([reason.kind for reason in keys(converted.reasons)])

"The verdicts of a Giulia that accepts each definition that the table accepts."
make_verdicts(program) = Dict(index => GiuliaVerdict(:accepted, "") for (index, converted) in enumerate(program.definitions) if is_accepted(converted))

@testset "the converter" begin
    @testset "the reasons of a definition" begin
        total = get_sample(:get_total)
        @test get_kinds(total) == [:closure, :library_function, :open_field]
        @test Reason(:library_function, "sum") in keys(total.reasons)
        @test get_kinds(get_sample(:Holder)) == [:type_parameter]
        @test get_kinds(get_sample(:open_holder)) == [:type_parameter]
        @test get_kinds(get_sample(:TABLE)) == [:computed_constant, :dictionary]
        @test get_kinds(SAMPLE.definitions[last(find_indices(:Shape))]) == [:method_of_abstract_type]
        @test get_kinds(get_sample(:measure_scaled)) == [:open_keywords]
        @test get_sample(:measure_scaled).definition.line == 27         # the line of the method, and not of its docstring
        @test isempty(SAMPLE.failures)
    end

    @testset "the text of a definition" begin
        @test get_sample(:Box).text == "struct Box <: Shape\n    width::Int\nend"
        @test get_sample(:get_area).text == "function get_area(box::Box)\n    return (box.width * box.width)\nend"
        @test get_sample(:get_label_type).text == "function get_label_type()\n    return Label\nend"
        # A second name of a type becomes the first one, and `isnothing` and `a ? b : c` get the forms of Giulia.
        @test get_sample(:describe).text == """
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
        # An `if` gives no value in Giulia, so each branch sets the variable.
        @test get_sample(:choose).text == """
            function choose(count::Int)
                if (count > 1)
                    result = "many"
                else
                    result = "one"
                end
                count = (count + 1)
                return result
            end"""
        @test isempty(find_indices(:SecondName))
    end

    @testset "a macro of the program" begin
        made = get_sample(:read_size)
        @test made.definition.macro_name === Symbol("@define_reader")
        @test made.text == "function read_size(label::Label)\n    return label.size\nend"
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

    @testset "the answer of Giulia" begin
        value = read_json("""{"program": 4, "errors": [{"slot": "f(Union{B, A})", "line": 2, "message": "a \\"b\\"\\n\\u00e9"}], "left": null, "ok": true}""")
        @test value["program"] == 4 && value["left"] === nothing && value["ok"] === true
        @test value["errors"][1]["message"] == "a \"b\"\né"
        @test sort_unions("f(Union{B,Vector{Int},A},Int)") == "f(Union{A,B,Vector{Int}},Int)"
        @test compute_slot(get_sample(:describe)) == "describe(Union{Label,Nothing})"
        @test compute_slot(get_sample(:Box)) == "Box"
        @test find_message_kind("the field size needs a value of an exact type, item gives Any; test it with `isa` first") === :open_field
        @test find_message_kind("another message") === nothing
        @test all(row -> haskey(REASON_ROWS, last(row)), MESSAGE_ROWS)
    end

    @testset "the report" begin
        verdicts = make_verdicts(SAMPLE)
        answer = GiuliaAnswer("0000000", verdicts, String[])
        report = sprint(write_report, SAMPLE, answer)
        @test occursin("| methods that a person wrote | 13 | 8 | 61.5 % |", report)
        @test occursin("| a closure or a local function | B, step 3 | 1 | 0 | 1 |", report)
        @test occursin("| `sum` | 1 | 0 | 1 |", report)
        @test occursin("| a method with the name of an abstract type | no plan | 1 | 1 | `SampleMethods.jl:34` |", report)
        @test occursin("Differences without a cause: 0.", report)
        # A refusal without a row is a difference, and so is a refused method that Giulia accepts.
        verdicts[only(find_indices(:measure_box))] = GiuliaVerdict(:refused, "another message")
        verdicts[only(find_indices(:get_total))] = GiuliaVerdict(:accepted, "")
        @test length(find_differences(SAMPLE, answer)) == 2
    end

    @testset "the general program names no program" begin
        source = joinpath(@__DIR__, "..", "source")
        names = r"projectured|editor|widget|@document|reactivecell|syntaxnode"i
        for file in readdir(source; join = true)
            @test !occursin(names, read(file, String))
        end
    end

    if !isempty(ARGS)
        @testset "the table against Giulia" begin
            answer = ask_giulia(SAMPLE, abspath(ARGS[1]))
            @test isempty(answer.lost)
            @test isempty(find_differences(SAMPLE, answer))
            @test all(index -> answer.verdicts[index].outcome !== :refused, findall(is_accepted, SAMPLE.definitions))
            @test answer.verdicts[only(find_indices(:get_total))].outcome === :refused
        end
    end
end
