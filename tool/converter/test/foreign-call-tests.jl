# Tests how the converter writes a call of C, with the small program `sample/ForeignProgram.jl`.
#
#     julia --startup-file=no tool/converter/test/foreign-call-tests.jl [<giulia>]
#
# `run-tests.jl` runs this file too. With <giulia>, the tests of the program also run in Giulia.

using Test
isdefined(@__MODULE__, :ConverterModule) || include(joinpath(@__DIR__, "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: add_support_files!, read_library_files, read_day_record, count_day, is_accepted, find_versioned_file, count_log_lines, has_log, write_log_count, fill_value_names, has_same_content, SUPPORT_FOLDER,
    is_missing_function, make_emptied_place, Meaning, make_value_code, write_stored_values, store_missing_values!, find_missing_parts, GiuliaAnswer, GiuliaVerdict, convert_definition

const FOREIGN_RULES = include(joinpath(@__DIR__, "sample", "ForeignRules.jl"))
const FOREIGN_LIBRARY = isempty(ARGS) ? add_support_files!(read_library_files(joinpath(@__DIR__, "library")), SUPPORT_FOLDER) : read_giulia_library(ARGS[1])
const FOREIGN_CALLS = convert_program(FOREIGN_RULES, FOREIGN_LIBRARY)
const FOREIGN_PART = convert_program(FOREIGN_RULES, FOREIGN_LIBRARY, "calls")

find_foreign(name::Symbol, program = FOREIGN_CALLS) = program.definitions[only(findall(converted -> converted.thing !== nothing && converted.thing[2] === name, program.definitions))]

@testset "calls of C" begin
    @testset "the text" begin
        # The small library of the tests has no `AbstractDict`, no `haskey`, no `size`, no `unsafe_convert` and no list of packages.
        refused = unique(converted.thing[2] for converted in FOREIGN_CALLS.definitions if converted.thing !== nothing && !is_accepted(converted))
        @test filter(!in((:FixedTable, :CORNER_COUNTS, :haskey, :size, :unsafe_convert, :get_loaded_modules)), refused) == [:print_number, :read_own_memory, :LAST_BYTES, :CORNER_KEYS, :read_levels]
        @test find_foreign(:compute_power).text == """
            function compute_power(base::T, exponent::T2) where {T, T2}
                return ccall((:pow, LIBRARY_libm_so_6), Float64, (Float64, Float64), Float64(base), Float64(exponent))
            end"""
        @test startswith(find_foreign(:count_signs).text, "function count_signs(text::String, most::T) where {T<:Integer}\n")
        @test occursin("(Ptr{UInt8},), String(text))", find_foreign(:count_part_bytes).text) && !occursin("String(", find_foreign(:count_bytes).text)
        # Two calls name one library, and a call without a library gets the one that has its function.
        @test find_foreign(:LIBRARY_libm_so_6).text == "const LIBRARY_libm_so_6 = \"libm.so.6\""
        @test find_foreign(:find_absolute).text == """
            function find_absolute(number::T) where {T}
                return Int(ccall((:abs, LIBRARY_libc_so_6), Int32, (Int32,), Int32(number)))
            end"""
        @test startswith(find_foreign(:HALF_COUNT).text, "const HALF_COUNT::UInt8 = ")
        # A result without a value is a statement, and an array stands for its own address.
        @test occursin("\n    ccall((:srand, LIBRARY_libc_so_6), Cvoid, (UInt32,), UInt32(seed))\n", find_foreign(:draw_number).text)
        @test occursin("(Ptr{UInt8}, Int32, UInt64), bytes, Int32(value), UInt64((count - 1)))", find_foreign(:fill_bytes).text)
        # An address without a type for its target, and an object of the program with an address.
        @test occursin("read_clock(Ptr{Nothing}(C_NULL))", find_foreign(:compare_clocks).text)
        @test occursin("(Ptr{UInt32},), convert_to_address(Ptr{UInt32}, memory)::Ptr{UInt32})", find_foreign(:use_memory).text)
        @test occursin("Ptr{Division}(address)", find_foreign(:use_memory).text)
        # `unsafe_store!` gives no value in Giulia. The address gets a line only where the code uses the value of the call.
        @test occursin(r"\n    unsafe_store!\(memory\.address, [^\n]+\)\n    unsafe_store!\(memory\.address, [^\n]+\)\n    address = memory\.address\n", find_foreign(:use_memory).text)
        # C takes a text as it is where it needs the address of letters. An object with such an address goes through its own method.
        @test occursin("(Ptr{Int8}, UInt64), text, UInt64(most))", find_foreign(:count_signs).text)
        @test occursin("(Ptr{Int8},), convert_to_address(Ptr{Int8}, text))", find_foreign(:count_letters).text)
        # The methods of the program for `unsafe_convert` belong to the function that these calls name. Those of `ShortName` change no call.
        find_addresses(program) = sort!([converted.text for converted in program.definitions if converted.thing == (Base, :unsafe_convert) && !occursin("ShortName", converted.text)])
        @test find_addresses(FOREIGN_CALLS) == find_addresses(FOREIGN_PART) == ["function convert_to_address(::Type{Ptr{$type}}, memory::$memory)\n    return memory.address\nend" for (type, memory) in (("Int8", "LetterMemory"), ("UInt32", "NumberMemory"))]
        # Julia itself calls these functions, or the language has them. So none of them becomes a function of the program, also when the program has methods of it.
        @test !any(name -> is_missing_function(FOREIGN_CALLS.names, Meaning(:function, (Base, name), getglobal(Base, name))), (:unsafe_convert, :cconvert, :convert, :show, :getproperty, :setproperty!, :iterate, :hash))
        # A struct of four bytes goes to C as one number.
        @test occursin("(UInt32(temporary_1.first_part) | (UInt32(temporary_1.second_part) << 8) | (UInt32(temporary_1.third_part) << 16) | (UInt32(temporary_1.fourth_part) << 24))",
            find_foreign(:write_address).text)
    end

    @testset "the declarations of a package" begin
        # The converter takes only the declarations that the program names. An enumeration is a number.
        declared = [converted.thing[2] for converted in FOREIGN_CALLS.definitions if converted.thing !== nothing && endswith(converted.definition.file, "ForeignDeclarations.jl")]
        @test sort!(unique(declared)) == [:AddressEnd, :C_LIBRARY, :CardAddress, :ComputerAddress, :FAMILY_VERSION_4, :FAMILY_VERSION_6, :LetterFile, :ether_aton_r, :fclose, :fopen, :fputs, :getproperty, :inet_pton, :memcmp]
        @test find_foreign(:FAMILY_VERSION_6).text == "const FAMILY_VERSION_6::UInt32 = UInt32(10)"
        texts(name) = [converted.text for converted in FOREIGN_CALLS.definitions if converted.thing !== nothing && converted.thing[2] === name]
        # A text and the address of a value without known parts get an exact type in a method of their own.
        @test [match(r"^function fputs\((.*?)\)(?: where|::|\n)", text)[1] for text in texts(:fputs)] == ["text::T, file::T2", "text::String, file::T", "text::String, file::Ptr{Nothing}"]
        @test length(texts(:fopen)) == 2 && [match(r"^function fclose\((.*?)\)(?: where|::|\n)", text)[1] for text in texts(:fclose)] == ["file::T", "file::Ptr{Nothing}"]
        # The address of a struct with fields gets no method: `memcmp` takes two of them.
        @test length(texts(:memcmp)) == 1
        # An array of C becomes a field for each value, and a union becomes numbers of 64 bits.
        @test texts(:CardAddress)[1] == string("struct CardAddress\n", ["    octets_$place::UInt8\n" for place in 1:6]..., "end")
        @test startswith(texts(:CardAddress)[2], "function CardAddress(octets::Tuple)\n    return CardAddress(octets[1], octets[2]")
        @test texts(:ComputerAddress) == ["struct ComputerAddress\n    data_1::UInt64\n    data_2::UInt64\nend"]
        reader = only(text for text in texts(:getproperty) if occursin("value::ComputerAddress", text))
        @test startswith(reader, "function Base.getproperty(value::ComputerAddress, name::Symbol)::Any\n") && occursin("error(\"Giulia makes no address", reader)
        @test occursin("    if (name === :last_part)\n        return AddressEnd(Int32((((Int((getfield(value, :data_2) & 4294967295)) + 2147483648) & 4294967295) - 2147483648)), reinterpret(Float32", reader)
        # An array stands for its own address, and Giulia gets the size of a struct as a number.
        @test occursin("memcmp(cards, others, (length(cards) * 6))", find_foreign(:compare_cards).text)
    end

    @testset "a test says that it reaches C" begin
        has_word(name) = occursin("\n    declares(outside_effect)\n", find_foreign(name, FOREIGN_PART).text)
        @test has_word(:test_foreign_calls_numbers) && has_word(:test_foreign_calls_addresses) && !has_word(:test_without_foreign_calls)
    end

    @testset "constants that change" begin
        @test find_foreign(:CALL_COUNT).text == "const CALL_COUNT = ScopedValue{Union{Nothing,Ref{Int}}}(nothing)"
        @test find_foreign(:get_last_name).text == "function get_last_name()\n    return (LAST_NAME[]::Ref{Union{Nothing,String}})[]\nend"
        @test occursin("\n    (CALL_COUNT[]::Ref{Int})[] += 1\n", find_foreign(:count_call).text)
        # Each test that reaches the constants gives them their first values, and each other test stays as it is.
        test = find_foreign(:test_process_state_constants_that_change, FOREIGN_PART).text
        @test occursin("()\n    return with(CALL_COUNT => Ref{Int}(0), CALL_LOCK => ReentrantLock(), LAST_NAME => Ref{Union{Nothing,String}}(nothing)) do\n        if !", test) && endswith(test, "\n        return true\n    end\nend")
        @test !occursin("with(", find_foreign(:test_process_state_assertions, FOREIGN_PART).text)
        # A lock has the same form, and a computed value stays that of the load of the program.
        @test find_foreign(:CALL_LOCK).text == "const CALL_LOCK = ScopedValue{Union{Nothing,ReentrantLock}}(nothing)"
        @test find_foreign(:PROGRAM_FOLDER).text == "const PROGRAM_FOLDER = \"sample\"" && find_foreign(:IS_CHECKED).text == "const IS_CHECKED = false"
    end

    @testset "constants with a table that never changes" begin
        @test startswith(find_foreign(:CORNER_COUNTS).text, "const CORNER_COUNTS::") && occursin("get(CORNER_COUNTS, name, 0)", find_foreign(:get_corner_count).text)
        @test occursin("for (index, side) in pairs(SIDE_LENGTHS)\n", find_foreign(:add_side_places).text)
        # The load of the program fills this list, so a new computation gives an empty one.
        @test endswith(find_foreign(:SIDE_SIZES).text, " = UInt16[UInt16(30), UInt16(40), UInt16(50)]")
        same(value, other) = has_same_content(value, other)
        @test same(Dict(:a => [1, "b"]), Dict(:a => [1, "b"])) && !same(Dict(:a => [1]), Dict(:a => [2])) && !same([1], [1.0]) && same((1, [2]), (1, [2])) && !same(Ref(1), Ref(1))
        # Two closures are the same when they have the same code and the same captured values.
        make_test(limit) = size -> size < limit
        make_copy(limit) = size -> size < limit
        make_other(limit) = size -> size > limit
        @test same(make_test(3), make_copy(3)) && !same(make_test(3), make_copy(4)) && !same(make_test(3), make_other(3)) && !same(length, size)
        @test find_foreign(:GRID_MARKS).text == "const GRID_MARKS::Vector{GridMark} = [GridMark(name, place) for name in (:left, :right) for place in (1, 2)]"
        @test startswith(find_foreign(:SIZE_RULES).text, "const SIZE_RULES::") && occursin("for rule in SIZE_RULES\n", find_foreign(:describe_size).text)
    end

    @testset "constants that the start computes" begin
        @test find_foreign(:CORNER_NAMES_AT_START).text == "const CORNER_NAMES_AT_START = ScopedValue{Union{Nothing,FixedList{String}}}(nothing)"
        @test startswith(find_foreign(:CORNER_LABELS).text, "function CORNER_LABELS()::FixedList{String}\n    value_at_start = CORNER_LABELS_AT_START[]\n")
        scope = "CORNER_LABELS_AT_START => CORNER_LABELS(), CORNER_NAMES_AT_START => CORNER_NAMES()) do\n"
        @test startswith(find_foreign(:start_labels, FOREIGN_PART).text, "function start_labels(place::Int)\n    return with($scope")
        # The converter has no text for one of the constants yet, and the test still gives it its value.
        @test !is_accepted(find_foreign(:CORNER_KEYS)) && find_foreign(:CORNER_KEYS_AT_START).text == "const CORNER_KEYS_AT_START = ScopedValue{Union{Nothing,FixedList{String}}}(nothing)"
        @test startswith(find_foreign(:test_process_state_constants_that_the_start_computes, FOREIGN_PART).text, "function test_process_state_constants_that_the_start_computes()\n    return with(CORNER_KEYS_AT_START => CORNER_KEYS(), $scope")
        @test !occursin("with(", find_foreign(:start_labels).text)          # only a part has a start function
        # A start gives no value to a constant that no definition of the program gives.
        start = find_foreign(:start_labels, FOREIGN_PART); lost_things = FOREIGN_PART.names.lost_things
        push!(lost_things, find_foreign(:CORNER_LABELS).thing)
        @test startswith(convert_definition(FOREIGN_PART.names, start.definition).text, "function start_labels(place::Int)\n    return with(CORNER_NAMES_AT_START => CORNER_NAMES()) do\n")
        empty!(lost_things)
        # The program changes this list. The guard for a changed constant does not hold for it, and each test starts with a new one.
        @test find_foreign(:CORNER_VISITS_AT_START).text == "const CORNER_VISITS_AT_START = ScopedValue{Union{Nothing,Vector{String}}}(nothing)"
        # Giulia has no text for a type with only the names of the parts, so such rows have the type `NamedTuple`.
        rows = Core.eval(Module(:NamedRows), :(const ROWS = [(name = "a", size = 1), (name = "b", size = nothing)]; @__MODULE__))
        Base.invokelatest(make_start_constant, rows, :ROWS)
        @test Base.invokelatest(getglobal, rows, :ROWS) isa Vector{NamedTuple{(:name, :size)}}
        @test Base.invokelatest(getglobal, rows, :ROWS_AT_START) isa Base.ScopedValues.ScopedValue{Union{Nothing, Vector{NamedTuple}}}
        @test !any(reason -> reason.kind === :changed_constant, keys(find_foreign(:visit_corner!).reasons)) && isempty(find_foreign(:rename_visit!).reasons)
        # The small library has no `empty!`, so this test has no text without Giulia.
        isempty(ARGS) || @test occursin("CORNER_VISITS_AT_START => CORNER_VISITS()) do\n", find_foreign(:test_process_state_a_list_that_the_program_fills, FOREIGN_PART).text)
    end

    @testset "constants with the value of Julia" begin
        @test make_value_code(Any[1, nothing, :a]) == Expr(:ref, Any, 1, GlobalRef(Core, :nothing), QuoteNode(:a))
        @test make_value_code(length) === length && make_value_code(ForeignProgram.SIZE_RULES) === nothing
        @test make_value_code(Ref(1)) === nothing && make_value_code((; a = 1, b = "b")) == :((; a = 1, b = "b"))
        @test make_value_code(ForeignProgram.CORNER_COUNTS).args[1] === ForeignProgram.FixedTable && has_same_content(eval(make_value_code(ForeignProgram.CORNER_COUNTS)), ForeignProgram.CORNER_COUNTS)
        # A dictionary of Giulia takes a tuple only with the exact type of its values.
        marks = Dict(:low => (1, "a")); code = make_value_code(marks)
        @test code.args[2].args[3] == Expr(:(::), :((1, "a")), Tuple{Int, String}) && eval(code) == marks
        @test make_value_code(Dict{Symbol, Any}(:low => (1, "a"))).args[2].args[3] == :((1, "a"))
        # Only a constant of a fixed type gets this text, and only when each part of its value has a code. The small library has no dictionary.
        texts = write_stored_values(FOREIGN_CALLS)
        @test Set(FOREIGN_CALLS.definitions[place].thing[2] for place in keys(texts)) == Set(vcat([:SIDE_LENGTHS, :SIDE_SIZES, :LEVEL_MARKS, :CORNER_NAMES, :CORNER_LABELS, :CORNER_KEYS, :GRID_MARKS], isempty(ARGS) ? Symbol[] : [:CORNER_COUNTS]))
        text = only(stored.text for stored in values(texts) if stored.thing[2] === :LEVEL_MARKS)
        @test occursin("LevelMark(0.14285714285714285, \"low\", (1, :level), nothing)", text) && !occursin("read_levels", text) && startswith(text, "const LEVEL_MARKS::")
        # The report names the constant with the definitions that Giulia does not take.
        answer = GiuliaAnswer("0000000", Dict{Int, GiuliaVerdict}(), String[])
        place = findfirst(converted -> converted.thing !== nothing && converted.thing[2] === :LEVEL_MARKS, FOREIGN_CALLS.definitions)
        kept = [index for (index, converted) in enumerate(FOREIGN_CALLS.definitions) if is_accepted(converted)]
        answer.stored_values[place] = find_missing_parts(FOREIGN_CALLS, answer, kept, place)
        report = sprint(write_stored_values, FOREIGN_CALLS, answer)
        # A fault of the server for one constant stands there with its text.
        mktempdir() do folder
            command = joinpath(folder, "giulia"); write(command, "#!/bin/sh\ncase \$1 in\nbranch) echo '{\"program\": 1}' ;;\nset) cat > /dev/null; echo '{\"error\": \"a fault in the server: the memory is full\"}' ;;\n*) echo '{}' ;;\nesac\n"); chmod(command, 0o700)
            changed = convert_program(FOREIGN_RULES, FOREIGN_LIBRARY); full = GiuliaAnswer("0000000", Dict{Int, GiuliaVerdict}(), String[])
            @test place in store_missing_values!(full, changed, kept, command) && occursin("LevelMark(0.14285714285714285", changed.definitions[place].text)
            @test occursin(r"- `LEVEL_MARKS` \(ForeignProgram\.jl:\d+\)\n  - a request for this constant alone gives a fault in the server: the memory is full\n", sprint(write_stored_values, changed, full))
        end
        @test occursin("- `LEVEL_MARKS` (ForeignProgram.jl:", report) && occursin("  - `read_levels`: a function of the library of Julia: `cumsum`", report)
    end

    @testset "numbers and texts" begin
        @test occursin("reinterpret(UInt64, (-1))", find_foreign(:test_number_types_large_numbers, FOREIGN_PART).text)
        @test occursin("Symbol(Char(code))", find_foreign(:name_key).text) && occursin("return String(UInt8[UInt8((96 + place)) for place in 1:count])", find_foreign(:make_text).text)
    end

    @testset "calls that talk to Julia" begin
        # Without a log in the library of Giulia, the line of the log stays out, and the report counts it. The small library of the tests has no log.
        has_text = has_log(FOREIGN_CALLS.names)
        @test isempty(ARGS) ? !has_text : has_text
        @test occursin("the call", find_foreign(:count_call).text) == has_text
        @test count_log_lines(FOREIGN_CALLS.names, find_foreign(:count_call).definition) == (has_text ? 0 : 1)
        @test sprint(write_log_count, FOREIGN_CALLS) == (has_text ? "" :
            "## The lines of the log\n\nThe converter has no text for 2 lines such as `@warn` in 2 accepted definitions, so they write nothing.\n\n")
        @test find_foreign(:has_lost_package).text == "function has_lost_package()\n    return false\nend" && find_foreign(:has_own_package).text == "function has_own_package()\n    return true\nend"
        # The function in C that takes an item out of an array counts the places from 0. `package/DictionaryTest.jl` runs such a call in both languages.
        @test make_emptied_place(:ccall, Any[QuoteNode(:jl_arrayunset), :Cvoid, :((Any, UInt)), :items, :(place - 1)]) ==
            :($(GlobalRef(Base, :_unsetindex!))(items, $(GlobalRef(Base, :+))(place - 1, 1)))
        @test make_emptied_place(:ccall, Any[QuoteNode(:jl_arraylen), :Csize_t, :((Any,)), :items]) === make_emptied_place(:push!, Any[:items, 1, 2, 3, 4]) === nothing
        @test find_foreign(:is_compiling).text == "function is_compiling()\n    return ((Int32(0) != 0) || false)\nend"
        @test occursin("\n    if !(size > 0)\n        throw(AssertionError(\"the size is \$(size)\"))\n    end\n", find_foreign(:check_size).text)
        # The folder of Julia and the count of the processors belong to the computer that converts, so the run asks for its own.
        @test find_foreign(:get_program_folder).text == "function get_program_folder()\n    return find_program_directory()\nend"
        @test find_foreign(:count_workers).text == "function count_workers()\n    return max(1, count_processors())\nend"
        # The part for another system stays out.
        @test find_foreign(:name_system).text == """
            function name_system()
                is_apple = false
                return ((is_apple || false) ? "another" : (true ? "Linux" : "none"))
            end"""
        # In a replacement, a word stands for the names of the methods with a `Val`.
        @test fill_value_names(ForeignProgram, "for name in VALUE_NAMES(count_corners)") == "for name in Symbol[:line, :square]"
        @test occursin("load_from_bytes(Int32, bytes, 2, 4)", find_foreign(:read_byte_parts).text)
        @test occursin("copy_from_address!(bytes, ((row * width) + 1), (memory + (row * (width + 1))), width)", find_foreign(:read_rows).text)
    end

    @testset "the file of a library" begin
        mktempdir() do folder
            touch(joinpath(folder, "libshape-2.0.so.0.3.1"))
            foreach(name -> symlink("libshape-2.0.so.0.3.1", joinpath(folder, name)), ("libshape.so", "libshape-2.0.so.0"))
            touch(joinpath(folder, "libother.so.1"))
            @test find_versioned_file(joinpath(folder, "libshape.so")) == "libshape-2.0.so.0"
            @test find_versioned_file(joinpath(folder, "libmissing.so")) == "libmissing.so" && find_versioned_file("libc.so.6") == "libc.so.6"
        end
    end

    isempty(ARGS) || @testset "the tests in both languages" begin
        mktempdir() do folder
            @test write_day_reports(FOREIGN_RULES, abspath(ARGS[1]), folder) == String[]
            record = open(read_day_record, joinpath(folder, "day-record.tsv"))
            counts = count_day(record, "calls")
            # A check that fails in both languages gives the same outcome too, so each test must pass.
            @test all(test -> test.julia == "passed", record.tests)
            @test !occursin("## The lines of the log", read(joinpath(folder, "report.md"), String))   # each line has a text
            @test occursin("- `LEVEL_MARKS` (ForeignProgram.jl:", read(joinpath(folder, "report-calls.md"), String))
            @test counts.tests == counts.same == 20 && counts.checks == counts.same_checks == 56
            counts.tests == counts.same || print(read(joinpath(folder, "day-record.tsv"), String))
        end
    end
end
