"The tests of the small program with the forms of packages."
module PackageTest

using Test, Logging
using ..PackageProgram: PackageProgram, Pairing, Edition, Tool

"The text of the error that a call throws."
function get_problem(action::Function)
    try
        action()
    catch problem
        return sprint(showerror, problem)
    end
    return "no error"
end

test_limits() = @testset "a limit that names another type" begin
    pairing = Pairing(["a", "b"], Any[1, "two"])
    @test PackageProgram.get_name_type(pairing) === String && PackageProgram.get_value_type(pairing) === Any
    @test PackageProgram.take_value!(pairing, "a") == 1 && PackageProgram.take_value!(pairing, "c") === nothing && pairing.names == ["b"]
    @test PackageProgram.add_value!(pairing, "c", 3).values == Any["two", 3]
    @test_throws ArgumentError PackageProgram.take_value!(Pairing((1, 2), (3, 4)), 1)
    @test_throws ArgumentError Pairing([1], [2, 3])
    one = Pairing{String, Any}("a" => 1)
    two = Pairing{String, Any}("a" => 1, "b" => "two")
    @test one.names == ["a"] && one.values == Any[1] && two.names == ["a", "b"] && two.values == Any[1, "two"]
end

test_own_names() = @testset "the name of the function around a macro" begin
    @test PackageProgram.divide_evenly(6, 3) == 2
    @test get_problem(() -> PackageProgram.divide_evenly(6, 0)) == "ArgumentError: divide_evenly() needs `parts > 0`"
    @test get_problem(() -> PackageProgram.divide_evenly(7, 2)) == "ArgumentError: divide_evenly() needs a count without a rest"
    @test PackageProgram.take_part([4, 5]; place = 2) == 5
    @test occursin("take_part", get_problem(() -> PackageProgram.take_part([4, 5]; place = 3)))
    @test PackageProgram.has_monitor() == "new"
end

test_language_methods() = @testset "methods for functions of the language" begin
    @test Edition("2.10") === Edition(2, 10) && tryparse(Edition, "2") === nothing && parse(Edition, "3.4").minor == 4
    @test get_problem(() -> Edition("two")) == "ArgumentError: no edition: two"
    @test string(Edition(1, 2)) == "1.2" && repr(Edition(1, 2)) == "Edition(\"1.2\")"
    @test PackageProgram.name_edition(Edition(1, 2)) == "edition 1.2" && PackageProgram.get_edition_text(Edition(1, 2)) == "1.2"
    @test PackageProgram.get_edition_text(12) == "12"
    @test PackageProgram.read_words(PackageProgram.WordReader(["a", "b", "c"]), 2) == ["a", "b"] && PackageProgram.read_mark(IOBuffer([0x02, 0x01, 0x00, 0x00, 0x09])) == 258
    @test PackageProgram.add_bytes(UInt8[200, 100]) == 300 && PackageProgram.add_bytes((0x01, 0x02, 0x03)) == 6 && PackageProgram.add_bytes(()) == 0
    @test PackageProgram.find_key_type(Dict(1 => 2), Dict(1.5 => 2)) === Float64 && PackageProgram.find_key_type(Dict("a" => 1)) === String
    @test PackageProgram.find_key_type(Dict("a" => 1), Dict("b" => 1), Dict(1 => 2)) === Any
    @test PackageProgram.find_word(["ab", "c", "def"], 3) == "def"
end

test_errors_and_tasks() = @testset "an error that goes on, and a task in a group" begin
    @test PackageProgram.read_number("12") == 12 && PackageProgram.read_number("twelve") == -1
    @test_throws MethodError PackageProgram.read_number(nothing)
    @test_throws DomainError PackageProgram.read_number_or_stop("twelve")
    @test PackageProgram.count_in_group(4) == 10 && PackageProgram.count_in_own_group(5) == 15
    @test PackageProgram.double_in_own_group([1, 2, 3]) == [2, 4, 6]
end

test_log_lines() = @testset "a macro around a line of the log" begin
    @test_logs (:warn, "the size 12 is large") match_mode = :all @test(PackageProgram.check_size(12) == 1)
    @test_logs (:error, "the size is negative") @test(PackageProgram.check_size(-1) == 1)
    @test_logs @test(PackageProgram.check_size(3) == 0)
    logger = TestLogger()
    @test PackageProgram.report_problem(logger, "no size") == "PackageProgram.jl"
    @test length(logger.logs) == 1 && logger.logs[1].message == "no size" && logger.logs[1].level == Logging.Error
    # Julia puts the module of the test around the name of a module that this file loads.
    @test with_logger(() -> PackageProgram.Workers.report_end("ann"), logger) == "ann"
    name, is_own = PackageProgram.describe_origin(logger.logs[2]._module)
    @test endswith(name, "PackageProgram.Workers") && is_own && !last(PackageProgram.describe_origin(nothing))
end

test_asked_functions() = @testset "a question for the methods of a function in a field" begin
    join_words = Tool((words, user = "nobody") -> string(user, ": ", join(words, ' ')))
    @test PackageProgram.run_tool(join_words, ["open", "door"], "ann") == "ann: open door"
    @test PackageProgram.is_list([1]) && PackageProgram.is_list(()) && !PackageProgram.is_list("text")
end

test_struct_functions() = @testset "functions in the body of a struct" begin
    lists = PackageProgram.group_words(["bee", "ant", "bear"], "zero")
    @test length(lists) == 2 && PackageProgram.get_item!(lists, 'b') == ["zero", "bee", "bear"] && PackageProgram.get_item!(lists, 'c') == ["zero"]
    @test get_problem(() -> PackageProgram.FilledDict{Int, Int, Nothing}(nothing, Dict{Int, Int}())) == "ArgumentError: no start for a key of the type Int64"
    counts = PackageProgram.FilledDict{String, Int}(() -> 7, "a" => 1, "b" => 2)
    @test PackageProgram.get_item!(counts, "a") == 1 && PackageProgram.get_item!(counts, "c") == 7 && length(counts) == 3
    named = PackageProgram.NamedDict{String, Int, Function}(() -> 5, "a" => 1; name = "sizes")
    @test named.name == "sizes" && PackageProgram.get_item!(named.filled, "b") == 5 && length(named.filled) == 2
    @test get_problem(() -> PackageProgram.NamedDict{String, Int, Nothing}(nothing)) == "ArgumentError: no start for a key of the type String"
end

test_computed_types() = @testset "types that only the run knows" begin
    mixed = Dict{Union{Int, String}, Real}(1 => 2.5, "a" => 3)
    whole = Dict{Integer, Any}(1 => "one")
    is_dictionary_of = PackageProgram.is_dictionary_of
    # A union and an abstract type are the types of the keys here, and no key has such a type itself.
    @test is_dictionary_of(typeof(mixed), Union{Int, String}, Real) && !is_dictionary_of(typeof(mixed), Int, Real) && !is_dictionary_of(typeof(mixed), Any, Any)
    @test is_dictionary_of(typeof(whole), Integer, Any) && !is_dictionary_of(typeof(whole), Int, Any) && !is_dictionary_of(Vector{Int}, Int, Int)
    @test PackageProgram.get_entry_type(mixed) == Tuple{Int, Union{Int, String}} && PackageProgram.get_entry_type(whole) == Tuple{Int, Integer}
    @test PackageProgram.get_entry_type(Dict("a" => 1)) == Tuple{Int, String}
    @test PackageProgram.get_open_type(1) == Union{Nothing, Int} && PackageProgram.get_open_type(nothing) == Nothing
    @test PackageProgram.get_list_types("a") == (Vector{String}, Tuple{Vararg{Vector{String}}})
    @test PackageProgram.make_empty_list(1.5) isa Vector{Float64} && isempty(PackageProgram.make_empty_list("a"))
    @test PackageProgram.repeat_value("a", 2) == ["a", "a"] && PackageProgram.repeat_value('b', 1) isa Vector{Char}
    @test PackageProgram.count_entries([("a", 1), ("b", 2)]) == (2, String) && PackageProgram.count_entries([1, 2, 3]) == (3, Nothing)
end

test_streams() = @testset "a stream that gets the address of the bytes" begin
    @test PackageProgram.write_texts(PackageProgram.CountedStream(UInt8[], 0), "one ", "é") == (6, "one é", 2)
end

test_versions() = @testset "the numbers of a version" begin
    message = PackageProgram.make_message()
    @test message.version === PackageProgram.ProtocolVersion(1, 1) && message.version == v"1.1" && PackageProgram.keeps_connection(message)
    @test !PackageProgram.keeps_connection(PackageProgram.Message(PackageProgram.ProtocolVersion(1, 0))) && !PackageProgram.keeps_connection(PackageProgram.Message(PackageProgram.ProtocolVersion(2, 0)))
    @test PackageProgram.describe_version(v"1.10.3") == "version 1.10.3 is v\"1.10.3\"" && VersionNumber(2) == v"2.0"
    @test sort([v"1.10", v"1.9.9", v"0.12", v"1.9"]) == [v"0.12", v"1.9", v"1.9.9", v"1.10"]
    @test PackageProgram.read_major_number("1.1") === 0x01
    @test_throws ArgumentError PackageProgram.read_major_number("x")
end

test_tickets() = @testset "values that nobody can know before" begin
    tickets = [PackageProgram.make_ticket(), PackageProgram.make_ticket(), PackageProgram.make_secret_ticket()]
    @test allunique(tickets) && all(ticket -> occursin(r"^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", ticket), tickets)
    @test length(PackageProgram.make_key(300)) == 300 && PackageProgram.make_key(0) == UInt8[] && PackageProgram.make_key(32) != PackageProgram.make_key(32)
end

test_one_test_and_events() = @testset "a list with one test, and an event that only the run knows" begin
    @test PackageProgram.read_or_ignore("12") == 12 && PackageProgram.read_or_ignore("x") === nothing
    @test PackageProgram.take_or_ignore([3, 4], 2) == 4 && PackageProgram.take_or_ignore([3, 4], 5) === nothing && PackageProgram.join_bits(6) == 6
    @test PackageProgram.tell_and_wait(Base.Event()) == 5 && PackageProgram.tell_and_wait(Condition()) == 5
end

test_permits() = @testset "a condition with a lock" begin
    pool = PackageProgram.PermitPool(1)
    @test PackageProgram.take_permit!(pool) == 1
    tasks = [@async(PackageProgram.take_permit!(pool)) for place in 1:2]
    yield()
    @test PackageProgram.give_permit!(pool) == 1 && count(istaskdone, tasks) == 0
    @test fetch(tasks[1]) == 1 && !istaskdone(tasks[2]) && PackageProgram.give_permit!(pool) == 1 && fetch(tasks[2]) == 1
    @test PackageProgram.give_permit!(pool) == 0 && pool.taken == 0
end

test_task_stores() = @testset "a value that belongs to a task" begin
    # In Julia the store lasts until the end of the task, and in Giulia until the end of the function. So each call has a task of its own.
    @test fetch(@async(PackageProgram.answer_words("ann", ["yes", "no"]))) == "ann yes 1, ann no 2 (2)"
    @test fetch(@async(PackageProgram.answer_two_users(["yes"]))) == (["ann yes 1 (1)", "bob yes 1 (1)"], "nobody", false)
end

end
