"The tests of the small program."
module SampleTest

using Test
using ..SampleProgram
using ..SampleProgram: Box, Label, Texts, describe, get_area, get_label_size, get_width, is_continuation, measure_box

"A type that only the tests have, below a type of the program."
struct Square <: SampleProgram.Shape
    side::Int
end
SampleProgram.get_area(square::Square) = square.side * square.side

"A type whose values only `test_other` makes, so the part `boxes` has neither the type nor its method."
struct Triangle <: SampleProgram.Shape
    base::Int
    height::Int
end
SampleProgram.get_area(triangle::Triangle) = div(triangle.base * triangle.height, 2)

"A type without a value in the part `boxes`. The part has the function for it as a value, so it needs a method of the function."
struct Ring
    radius::Int
end
get_radius(ring::Ring) = ring.radius
find_size_function(name::Symbol) = name === :ring ? get_radius : get_area

"A sign that only the tests have. The program without its tests has one method less."
SampleProgram.get_sign_text(::Val{:square}) = "square"

function test_boxes()
    @testset "boxes" begin
        box = Box(3)
        @test get_area(box) == 9
        @test measure_box(box) == 9
        @test find_size_function(:box)(box) == 9

        @testset "a set with the variable of the function" begin
            @test box.width == 3
        end

        @testset "a set that can stand alone" begin
            small = Box(1)
            @test get_area(small) == 1
            @test get_area(Square(2)) == 4
        end

        @testset "a set with a form that Leia does not have" begin
            @test SampleProgram.get_module_name() === :SampleProgram
        end
    end
end

function test_labels()
    @test describe(nothing) == "none"
    @test describe(Label(20, "x")) == "large"
    @test get_label_size(Label(1, "abc")) == 3
    @test_throws ErrorException error("a fault")
end

function test_library()
    @test get_width("") == 0
    @test get_width("a long line of text") == 19
    @test isempty(Texts(String[])) && !isempty(Texts(["a"]))
    @test is_continuation(Label(1, "")) && !is_continuation(Label(1, "a"))
end

function test_other()
    @test SampleProgram.get_label_type() === Label
    @test get_area(Triangle(2, 3)) == 3
end

const SHAPE_SESSION_TEXT = """
> # The variables of a session stay until its end.
> side = 2; box = SampleProgram.Box(side); SampleProgram.get_side(box)
2
> side = side + 1
3
> add_side(number::Int) = number + side; add_side(4)
7
> side = 5; add_side(4)
9
> struct Room <: SampleProgram.Shape; side::Int; end
> SampleProgram.get_side(room::Room) = room.side; nothing
> SampleProgram.get_side(Room(7))
7
> slot = SampleProgram.Slot(String[]); try slot[] = 1 catch exception; typeof(exception) end
MethodError
> try SampleProgram.get_side(SampleProgram.Slot(String[])) catch exception; typeof(exception) end
ErrorException
"""

function test_forms()
    @testset "closures" begin
        @test SampleProgram.add_all([1, 2, 3], 10) == 36
        @test SampleProgram.hide_name(3) == (3, 6)
        @test SampleProgram.keep_apart(2) == ("a", 3)
        @test SampleProgram.share_value() == (10, 3, 2)
        @test SampleProgram.make_counters() == (12, 21)
        @test SampleProgram.call_local(4) == 12
        @test SampleProgram.take_apart([(3, 4)]) == 17
        @test SampleProgram.weigh_pair(3) == 3 && SampleProgram.weigh_pair(3, (7, 2)) == 15
        @test SampleProgram.ignore_value("a") == 7
        @test SampleProgram.default_action(3) == 4
    end

    @testset "tuples" begin
        @test SampleProgram.swap(1, 2) == (2, 1)
        @test SampleProgram.nest(((1, 2), 3)) == 321
        @test SampleProgram.read_parts(height = 5) == 9
        @test SampleProgram.read_fields(Label(3, "a")) == "a3"
        @test SampleProgram.get_corner((x = 5, y = 3)) == 2
        @test SampleProgram.take_open((1, "a")) == "a1"
        @test SampleProgram.sum_pairs(Any[(1, 2), (3, 4)]) == 14
        @test SampleProgram.only_part(3) == (3,)
        @test SampleProgram.count_parts((1, 2, 3), ("a", 2)) == 32
        @test SampleProgram.join_items((1, "a"), [2, 3], (4,)) == (0, 1, "a", 2, 3, 4)
        @test SampleProgram.copy_items([1, 2]) == (1, 2) && SampleProgram.copy_items(()) == ()
        @test SampleProgram.rotate!([1, 2, 3]) == [2, 1, 3]
    end

    @testset "values with lines" begin
        @test SampleProgram.keep_order(true) == "abcd11"
        @test SampleProgram.keep_order(false) == "abd5"
        @test SampleProgram.keep_keyword_order(true) == "qprtvuabcde"
        @test SampleProgram.keep_keyword_order(false) == "qpstvuabde"
        @test SampleProgram.keep_place_order(SampleProgram.Counter(1, [1, 2])) == "cabdefghilmjkon3213"
        @test SampleProgram.keep_object(SampleProgram.Counter(1, [1, 2])) == "xvx4"
        @test SampleProgram.call_at_once(2) == 8
        @test SampleProgram.change_outer_variable(2) == 45
        @test SampleProgram.hide_twice(2) == (336, 1)
        @test SampleProgram.keep_parts_order([1, 2]) == "ba819"
        @test SampleProgram.keep_condition(true) == "truetruea"
        @test SampleProgram.keep_condition(false) == "falsetrueb"
        @test SampleProgram.keep_variable(2) == (5, 52)
        @test SampleProgram.choose_branch(11) == "large"
        @test SampleProgram.choose_branch(7) == "middle8y"
        @test SampleProgram.choose_branch(0) == "zeroy"
        @test SampleProgram.choose_branch(1) == "smally"
        @test SampleProgram.read_until([1, 2, 3, 9], 9) == 4
        @test SampleProgram.find_divisor(7, 2) == 4 && SampleProgram.find_divisor(7, 0) == 0
        @test SampleProgram.read_count("4", 9) == 5 && SampleProgram.read_count("a", "none") == "none"
        @test SampleProgram.find_reading(["a", "3", ""]) == 3 && SampleProgram.find_reading(["a", "", "3"]) === nothing && SampleProgram.find_reading(["a"]) == -1
        @test SampleProgram.shadow_let(3) == (3, 16, 3) && SampleProgram.compute_shares([5, 6, 9], 2) == (8, 19, 14)
        @test SampleProgram.chain(String[], 0) == "falsea"
        @test SampleProgram.chain(String[], 5) == "trueab"
        @test SampleProgram.grow_once!([1, 2, 3], String[]) == "62a"
        @test SampleProgram.leave_early(nothing) == "none" && SampleProgram.leave_early(3) == "some4"
        @test SampleProgram.store_value!([1]) == 14
        @test SampleProgram.read_ends([1, 2, 3], [2, 1]) == 123
        @test SampleProgram.count_down(5) == "5,3,1,"
        @test SampleProgram.describe_all("a", 1) == "a: 2 \"one\" \$"
        @test SampleProgram.grow_value!([1]) == 6
    end

    @testset "other forms" begin
        @test SampleProgram.push_all!([5], 7) == 6
        @test SampleProgram.get_first_field(Label(3, "a")) == 3 && SampleProgram.get_first_field(Texts(["b"])) == ["b"] && SampleProgram.get_first_field((4, "b")) == 4
        @test SampleProgram.list_first_fields(Label(3, "a"), 2) == Any[3, "a"] && SampleProgram.list_first_fields((1, "b"), 2) == Any[1, "b"] && SampleProgram.list_first_fields((x = 1, y = "c"), 2) == Any[1, "c"]
        @test_throws BoundsError SampleProgram.list_first_fields(Label(3, "a"), 3)
        @test_throws BoundsError SampleProgram.list_first_fields((1, "b"), 3)
        @test SampleProgram.find_field_place(Label(3, "a"), :other) == 0
        @test SampleProgram.find_field_place(Texts(["b"]), fieldnames(Texts)[1]) == 1 && SampleProgram.find_field_place(Label(3, "a"), fieldnames(Label)[2]) == 2
        @test SampleProgram.get_changed_type() === Texts && SampleProgram.get_kept_type() === Box && SampleProgram.get_run_type(Box(1)) === Box
        @test SampleProgram.get_small_width() == 3 && SampleProgram.is_small_box(Box(3)) && !SampleProgram.is_small_box(Box(4))
        @test SampleProgram.get_wide_label() === Label(4, "wide")
        @test SampleProgram.raise_level() == 2 && SampleProgram.read_level() == 1
        @test SampleProgram.call_box(Box(2)) == 6
        @test SampleProgram.stop_or_give(3) == 3
        @test_throws ErrorException SampleProgram.stop_or_give(1)
        @test SampleProgram.count_even(3) == "odd"
        @test SampleProgram.find_number(SampleProgram.Envelope(Any[SampleProgram.Envelope(3)])) == 3
        @test SampleProgram.double_number(Any[Any[3]]) == 6
        @test SampleProgram.measure_depth(SampleProgram.Envelope(Any[3])) == 3 && SampleProgram.measure_depth("four") == 4 && SampleProgram.measure_depth(:one) == 3 && SampleProgram.Nest("ab")("c") == 3
        @test SampleProgram.find_shape(2) == Box(2) && (SampleProgram.find_shape(1)::Label).size == 1
    end

    @testset "type parameters" begin
        @test SampleProgram.fill_drawer("a") == "1ab2b"
        @test SampleProgram.compare_shelves() == (true, false, false, true, true)
        @test SampleProgram.count_pair(Box(1), Box(2)) == 2
        @test length(SampleProgram.OpenDrawer(1, "a", nothing).items) == 2
        @test SampleProgram.get_first_width(SampleProgram.double_shape(Box(4))) == 4
        @test SampleProgram.make_shape(Box, 2).width == 2 && SampleProgram.make_any(Box, 3) isa Box
        shelves = SampleProgram.ShelfWall(SampleProgram.Drawer(1, 1), SampleProgram.Drawer(2, "a"), SampleProgram.OpenDrawer(3), SampleProgram.Drawer(4, 'a'))
        @test SampleProgram.get_wall_key(shelves) == 5
        couple = SampleProgram.Couple(1, "a")
        @test couple.first_part == 1 && couple isa SampleProgram.Couple{Int, String} && !SampleProgram.has_text_first(couple)
        @test SampleProgram.has_text_first(SampleProgram.Couple(1, "a"; is_swapped = true))
        @test SampleProgram.Tile(1, Box(2)) isa SampleProgram.Tile{Int, Box} && SampleProgram.Tile(1, nothing) isa SampleProgram.Tile{Any, SampleProgram.Shape}
        @test SampleProgram.Tile("a", Box(2)) isa SampleProgram.Tile{String, Box} && SampleProgram.Tile("a", Box(2)).shape.width == 2
    end

    @testset "own properties and an own comparison" begin
        gauge = SampleProgram.Gauge([3, 4])
        @test SampleProgram.get_gauge_level(gauge) == 3
        @test SampleProgram.count_twice!(SampleProgram.Tally(1, 0)) == (5, 10, 2)
        @test propertynames(SampleProgram.Tally(1, 0)) == (:count, :double) && hasproperty(SampleProgram.Tally(1, 0), :double)
        @test SampleProgram.compare_shapes(SampleProgram.Shape[Box(1), Box(1)]) && !SampleProgram.compare_shapes(SampleProgram.Shape[Box(1), Box(2)])
        @test SampleProgram.Wrapped(1) == SampleProgram.Wrapped(1.0) && SampleProgram.Wrapped("a") != SampleProgram.Wrapped(1)
        @test SampleProgram.Wrapped(SampleProgram.Wrapped("a")) == SampleProgram.Wrapped(SampleProgram.Wrapped("a"))
    end

    @testset "lists" begin
        boxes = [Box(1), Box(2), Box(3)]
        @test SampleProgram.list_boxes(3) == "123truetruen1n2"
        @test SampleProgram.count_steps([1, 2]) == 2 && SampleProgram.count_steps([1], Any[]) == 0
        @test SampleProgram.make_steps(3) == 40
        @test SampleProgram.list_open(Any[1, 2]) == (true, 2) && SampleProgram.list_open(Any["a"]) == (false, 1)
        @test SampleProgram.list_pairs(3) == 3
        @test SampleProgram.add_rule(boxes) == 12 && SampleProgram.add_list([1, 2]) == 3 && SampleProgram.add_list(Any[1, 2.5]) == 3.5
        @test SampleProgram.stop_early(boxes) == "truexxtrue"
        @test SampleProgram.visit_all(boxes) == (40, true, 2, true, 7)
        @test SampleProgram.join_lists([1], 2) == [1, 2, 8, 9]
        @test SampleProgram.add_new!([1, 2], 2) == 2 && SampleProgram.add_new!([1, 2], 3) == 3
        @test SampleProgram.read_slots([SampleProgram.Slot(String[])]) == 2
        @test SampleProgram.find_missing_write(SampleProgram.Slot(String[]))
        @test SampleProgram.read_number("12") == 12
        @test SampleProgram.get_known_width(Box(2)) == 5
        @test SampleProgram.get_known_value()
        @test SampleProgram.hold_local_function()
        @test SampleProgram.make_first_value() == "48truete"
        @test SampleProgram.check_count(1) == "one"
        @test_throws AssertionError SampleProgram.check_count(2)
        new_names = String[]
        @test SampleProgram.choose_name("a", nothing, new_names) == "a" && SampleProgram.choose_name(nothing, "b", new_names) == "b" && isempty(new_names)
        @test SampleProgram.choose_name(nothing, nothing, new_names) == "new" && new_names == ["new"]
        @test SampleProgram.has_name_part("a", nothing, "a") && SampleProgram.has_name_part("a", "a", 2.5) && !SampleProgram.has_name_part("a", nothing, "b")
        @test SampleProgram.get_constants() == (5.0, 'q')
    end

    @testset "questions and prints" begin
        entry = SampleProgram.Entry("a")
        @test !SampleProgram.has_value(entry)
        entry.value = 3
        @test SampleProgram.has_value(entry)
        @test SampleProgram.is_part_of(Box, SampleProgram.Shape) && !SampleProgram.is_part_of(Int, String)
        @test SampleProgram.get_parent_name(Box) === :Shape
        @test SampleProgram.has_item([1, 2], 2) && !SampleProgram.has_item([1, 2], "a")
        @test SampleProgram.add_places(["a", "b"]) == 3
        @test SampleProgram.join_names("a", "b") == "a b!"
        @test repr(SampleProgram.Slot(["a"])) == "Slot(1)"
        @test SampleProgram.count_things(entry, SampleProgram.Entry("a")) == (2, true)
        slot = SampleProgram.Slot(String[])
        @test_throws MethodError slot[] = 1
        @test_throws MethodError SampleProgram.ItemKind()       # no argument gives its type parameter
        @test_throws MethodError SampleProgram.ItemKind(1)
    end

    @testset "tasks" begin
        @test SampleProgram.add_in_tasks([1, 2]) == (3, 6)
        @test SampleProgram.read_with_lock(ReentrantLock(), number -> number + 1) == (2, false)
        @test SampleProgram.pass_values() == (nothing, 1, "a")
        @test SampleProgram.IteratorSize(2) && !SampleProgram.IteratorSize(1)
        @test SampleProgram.pass_lines(["one", "", "two"]) == (["one", "", "two"], true, false)
        @test SampleProgram.gather_numbers(3) == [1, 2, 3] && isempty(SampleProgram.gather_numbers(0))
        @test_throws ArgumentError SampleProgram.gather_numbers(2, ArgumentError("no more"))
        @test SampleProgram.run_work_line() == (3, [1, 2, 3], Int[], false, 3, -1, false, true)
        @test SampleProgram.start_later(Task(() -> 5))
        @test SampleProgram.double_in_tasks([4, 5]) == [8, 10, -1] && SampleProgram.count_ended_tasks() == ("last", 2)
        faults = try SampleProgram.double_in_tasks([-4, 5, -6]) catch exception; exception end
        @test faults isa CompositeException && length(faults.exceptions) == 2 && faults.exceptions[1] isa TaskFailedException
        @test [fault.task.exception.msg for fault in faults.exceptions] == ["the number -4 is below zero", "the number -6 is below zero"]
        @test SampleProgram.list_block_ends() == ["one", "two", "the inner block", "a task of the outer block", "the outer block", "a task of the function"]
        @test SampleProgram.find_join_name() == "no name" && SampleProgram.find_join_name("a") == "a" && SampleProgram.find_join_name("a"; other = :b) == "b"
        @test map(SampleProgram.holds_one_value, Any[SampleProgram.SingleValue("a"), Ref(3), [3], Any[], 3, nothing]) == [true, true, false, false, false, false]
        @test SampleProgram.count_directions(SampleProgram.SingleValue(3)) == 0 && SampleProgram.count_directions([3]) == 1
        @test SampleProgram.use_sections() == ("a/b/", "", "")
        @test SampleProgram.has_waiting_calls()
        @test SampleProgram.give_turn!(SampleProgram.Turn("a", 0), "b") == "ab"
    end

    @testset "tuples with parts of open types" begin
        @test SampleProgram.round_corners(Any[(1.2, 2.7), (3, 4)]) == [(1, 3), (3, 4)]
        @test SampleProgram.split_points(Any[(1, 9), (4, 2), (3, 7)]) == ([(1, 2, 4, 9)], [(1, 9), (3, 7)])
        @test SampleProgram.make_box_move(3, (1, 2), nothing).offset == (2, 1)
        @test SampleProgram.find_best_rank([(2, 5), (1, 7), (1, 3), (3, 1)]) == 3 && SampleProgram.find_best_rank([]) == 0
        @test SampleProgram.add_note!(SampleProgram.PlaceNotes(), 2, "a") == 2
    end

    @testset "the parts and the bits of numbers" begin
        @test SampleProgram.add_square_sum(1) == 31
        @test SampleProgram.set_part!(zeros(Int32, 4), 2, (Int32(7), Int32(8))) == [0, 7, 8, 0] && SampleProgram.set_part!(zeros(Int32, 2), 1, Int32(5)) == [5, 5]
        @test_throws DimensionMismatch SampleProgram.set_part!(zeros(Int32, 4), 2, (Int32(7), Int32(8), Int32(9)))
        @test SampleProgram.add_to_each!([1.0, 2.5], 1.5) == [2.5, 4.0] && SampleProgram.copy_each!([1, 2], (3, 4)) == 7 && SampleProgram.copy_each!([1, 2], 5) == 10
        @test SampleProgram.list_wide_sizes(1, 2) == [(2, 1), (1, 2)] && (row = only(SampleProgram.list_named_steps("a", 3)); row.item == "a" && row.steps == Any[3] && row.parent === 3)
        @test (rest = only(SampleProgram.list_rest_of("a", [1, 2, 3])); rest[1] == "a" && rest[2] isa Vector{Any} && rest[2] == Any[2, 3])
        @test map(string, SampleProgram.list_language_words()) == ("in", "isa", "where", "inner")
        @test SampleProgram.has_good_bytes('a') && SampleProgram.has_good_bytes("é"[1]) && SampleProgram.hide_type(3) === 3
        @test SampleProgram.keep_reading!(SampleProgram.LastReading(nothing), [1, 2]).result == (1.5, [1, 2])
        @test SampleProgram.split_key_words("a+b") == ["a", "b"]
        @test (bytes = UInt8[0x61, 0x62, 0x63]; SampleProgram.take_first_text!(bytes, 2) == "ab" && bytes == [0x63]) && SampleProgram.take_all_text!(UInt8[0x61, 0x62]) == ("ab", 0)
        @test SampleProgram.measure_circle(1) === 4.71238898038469 && SampleProgram.measure_circle(0.5) === 1.5707963267948966
        @test SampleProgram.measure_line(3.0, 4.0) == (5.0, (0.052335956242943835, 0.9986295347545738), true) && SampleProgram.measure_line(90.0, 0.5) == (90.00138887817232, (1.0, 0.0), false)
        @test SampleProgram.scale_bits(0x80, UInt64(0x00ff0000)) == 0x00800000 && SampleProgram.scale_bits(0xff, UInt64(0x7c00)) == 0x7c00
        @test SampleProgram.get_wide_edge(Int32(3), Int32(9)) === 6 && SampleProgram.join_second_parts(Any[("a", [1, 2]), ("b", [3])]) == [1, 2, 3] && SampleProgram.get_outer_side(4, 1, 8, 5) == 7
        @test SampleProgram.drop_repeats!(["a", "b", "a"]) == ["a", "b"]
    end

    @testset "conversions" begin
        @test SampleProgram.change_value!(SampleProgram.Holder{Int}(1), 2.0) === 2
        @test SampleProgram.change_value!(SampleProgram.Holder{Any}(1), 2.0) === 2.0
        @test SampleProgram.change_value!(SampleProgram.Holder{Any}(1), "a") == "a"
        @test SampleProgram.change_value!(SampleProgram.Holder{Union{Nothing, Int}}(nothing), 2.0) === 2
        @test SampleProgram.keep_value(SampleProgram.Holder{Int}(1), 2.5)
        @test SampleProgram.Kept{Int}(2.0).value === 2 && SampleProgram.Kept{String}("a").value == "a"
        @test SampleProgram.get_real(3) === 3.0
    end

    @testset "the call of a value" begin
        @test SampleProgram.measure_text(SampleProgram.Scale(3), "ab") == 6
    end

    @testset "a value in a tuple" begin
        @test SampleProgram.is_vowel('e') && !SampleProgram.is_vowel('x')
    end

    @testset "names" begin
        @test SampleProgram.repeat_twice() == "aabbb"
        @test SampleProgram.add_in_order([3, 1, 2]) == (1, 3)
        @test SampleProgram.find_largest_side(Any[1.5, 2]) === 4.0 && SampleProgram.find_largest_side([-1, -2]) === 1
        @test SampleProgram.join_long_path("h") == ("a/b/c/d/e/f/g/h", "a/b/c/d/e/f/h")
        @test SampleProgram.compute_exponentials(-745.0, 1) === (5.0e-324, 2.718281828459045) && SampleProgram.compute_exponentials(0.1, 710) === (1.1051709180756477, Inf)
        @test SampleProgram.describe_packages() == (["Dates", "Printf"], "ade2ca70-3891-5945-98fb-dc099432e06a", "Base.PkgId(Base.UUID(\"de0858da-6303-5e67-8744-51eddeeeb8d7\"), \"Printf\")", false)
        @test startswith(SampleProgram.describe_calls(), "a stop") && occursin("describe_calls", SampleProgram.describe_calls())
        @test SampleProgram.double_open_values(Any[(1, 2), [2, 3, 4]]) == ((2, 4), [3, 5], [2])
        @test SampleProgram.double_open_values(Any[[1, 2], (2, 3)]) == ([2, 4], [3, 5], [2])
    end

    @testset "folds" begin
        @test SampleProgram.hash_fields(SampleProgram.Label(3, "a"), UInt(7)) == hash("a", hash(3, UInt(7)))
        chain = SampleProgram.make_chain(Any[1, "b"])
        @test chain.head === 1 && chain.rest.head == "b" && chain.rest.rest isa SampleProgram.ChainEnd
        @test SampleProgram.make_chain(Any[]) isa SampleProgram.ChainEnd
        built = SampleProgram.build_chain([1, 2])
        @test built.head === 1 && built.rest.head === 2 && built.rest.rest isa SampleProgram.ChainEnd
        @test SampleProgram.join_backwards(["a", "b", "c"]) == "cba"
        labels = [SampleProgram.Label(size, "a") for size in (1, 2, 3)]
        sizes = SampleProgram.list_sizes(["ab", "", "abc"])
        @test length(sizes) == 2 && sizes["size of ab"] == 2 && sizes["size of abc"] == 3
        letters = SampleProgram.count_letters(["ab", "c", "ab"])
        @test length(letters) == 2 && letters["ab"] === 2
        @test SampleProgram.write_marks(3) == (["<bbbb!", "ccc?", "- 1 1"], 6, 12, "1 <bbbb! ccc? - 1 1", "2")
        @test_broken SampleProgram.write_marks(3) == "a mark"
        @test_broken error("this check throws")
        @test_skip "a check that never runs"
        open_sizes = SampleProgram.list_open_sizes(Any[(:a, 1), (:b, nothing)])
        @test open_sizes isa Dict{Symbol, Any} && open_sizes[:a] === 1 && open_sizes[:b] == "none"
        @test SampleProgram.list_open_sizes(Any[(:a, 1), (:b, 2)]) isa Dict{Symbol, Int}
        @test SampleProgram.list_open_sizes(Any[]) isa Dict{Any, Any} && isempty(SampleProgram.list_open_sizes(Any[]))
        @test SampleProgram.list_filled_sizes(Any[(:a, nothing), (:b, 2)], 3) == Dict(:a => 3, :b => 2)
        @test typeof.(SampleProgram.list_line_sizes(SampleProgram.Leaflet[SampleProgram.LinedLeaflet(String[])])) == [Dict{String, Int}]
        @test length(SampleProgram.index_open_pairs(Any[:round => 1, :flat => "two"])) == 2 && SampleProgram.index_open_pairs(Any[:round => 1, :flat => "two"])[:flat] == "two"
        @test SampleProgram.list_row_sizes(Any[]) isa Dict{Any, Any} && isempty(SampleProgram.list_row_sizes(Any[]))
        @test SampleProgram.list_row_sizes(Any[(:a, 1), (:b, 2)]) isa Dict{Symbol, Int} && SampleProgram.list_row_sizes(Any[(:a, 1), (:b, "b")]) isa Dict{Symbol, Any}
        @test SampleProgram.count_open_parts(Any[(1, "a"), (2, "b"), (3, :c)]) == 3 && SampleProgram.find_other_letter(["aa", "ab"]) == 'b'
        @test SampleProgram.write_wide_sides((left = 1, right = 2)) == "2 4 3"
        @test SampleProgram.read_shade("ff0") == (4080, nothing, 2, true) && SampleProgram.list_first_words(["a 'b c'", "d e"], 3) == ["a", "b c", "d"]
        @test SampleProgram.read_sized_shade("ff") === 0xff && SampleProgram.read_sized_shade("0ff") === 0x00ff && SampleProgram.read_sized_shade("ffffffffffffffff") === typemax(UInt64)
        @test_throws ArgumentError SampleProgram.read_sized_shade("fg")
        @test SampleProgram.drop_middle((left = 1, middle = 2, right = "a")) === (left = 1, right = "a")
        rows = SampleProgram.split_named_sizes(Any[(:a, 1), (:b, 2), (:c, 3)])
        @test rows[1].names == [:a] && rows[1].sizes == [2] && rows[2].names == [:b, :c] && rows[2].sizes == [3, 4]
        @test SampleProgram.find_first_long(["a", "abc", ""], 1) == "abc"
        @test_throws ErrorException SampleProgram.find_first_long(["a", ""], 1)
        @test_throws ArgumentError SampleProgram.find_first_long(["a", "b"], 1)
        joined = SampleProgram.join_named_values([:a, :b], [4])
        @test joined isa Vector{Pair{Symbol, Any}} && length(joined) == 5 && joined[2].second == "a" && joined[3].second === 2 && joined[4].second === 4 && joined[5].first === :last
        @test SampleProgram.is_type_choice(SampleProgram.ShapeChoice(SampleProgram.Box)) && !SampleProgram.is_type_choice(SampleProgram.ShapeChoice(SampleProgram.Box(1)))
        @test SampleProgram.add_sizes(labels) === 15 && SampleProgram.get_most(labels) === 3 && SampleProgram.get_most_of([5, 7, 6]) === 7
        @test SampleProgram.join_texts(["a", "b"]) == "/a/b"
        @test SampleProgram.add_mark("a") == "<a" && SampleProgram.show_short(Any[1, "a"]) == "Any[1, \"a\"]"
    end

    @testset "the start of an application" begin
        @test SampleProgram.measure_stamps(2) == [true, true] && SampleProgram.measure_stamps(1; now = () -> 0) == [false] && SampleProgram.find_names(["a", "1", "b2"]) == ["a", "b2"]
        rows = SampleProgram.list_type_rows(Any[Vector => 2.5])
        @test rows isa Vector{Pair{Type, Any}} && length(rows) == 3 && rows[2].first === Int && rows[2].second === 1 && rows[3].second === 2.5
        @test SampleProgram.is_after("b", "ab") && !SampleProgram.is_after("a", "ab")
        found = SampleProgram.collect_values_of(Any[1, "a", 2], Int)
        @test found isa Vector{Int} && found == [1, 2] && isempty(SampleProgram.collect_values_of(Any[1], String))
        @test !SampleProgram.is_below(Int) && SampleProgram.is_below(Int, Number) && SampleProgram.make_seed(Union{}) == "" && SampleProgram.make_seed(SampleProgram.Blank) isa SampleProgram.Blank
        steps = SampleProgram.make_named_steps(0.5)
        @test length(steps) == 3 && steps[:base] === (0.5, 1.0, 2.0) && steps[:second] === (4.5, 7.5, 0.5)
        @test SampleProgram.join_three((1, 2), ("a", "b"), (:c, :d)) == ("1ac", "2bd") && SampleProgram.measure_angle(-1.0, 0.0) === (3.141592653589793, -1.0)
        @test SampleProgram.get_left_side(3) === 3 && SampleProgram.describe_sides(1).title == "box" && SampleProgram.make_new_record(SampleProgram.Blank) == SampleProgram.Blank("blank", 1)
        @test SampleProgram.make_file_record(SampleProgram.RecordFile{SampleProgram.Blank}("a")) === SampleProgram.Blank("blank", 1)
        @test only(SampleProgram.list_file_records(Any[SampleProgram.RecordFile{SampleProgram.Blank}("a")])) === SampleProgram.Blank("blank", 1)
        @test SampleProgram.make_sized_record(SampleProgram.Note, "a", 2) === SampleProgram.Note("a", 2) && SampleProgram.make_number(Float64, 2) === 2.0
        named = SampleProgram.list_name_sizes([:a, :bc])
        @test named isa Vector{Pair{Symbol, Any}} && [pair.second for pair in named] == Any[1, 2, 1.5]
        joined = SampleProgram.join_rows(Pair{Symbol, Int}[:a => 1], Pair{Symbol, Any}[:b => "b"])
        @test joined isa Vector{Pair{Symbol, Any}} && [pair.second for pair in joined] == Any[1, "b", 1] && SampleProgram.list_known_signs() == Any[:square, :star]
    end

    @testset "pairs, types and functions from outside" begin
        rows = SampleProgram.add_type_rows!(Pair{Type, Any}[], "a")
        @test rows isa Vector{Pair{Type, Any}} && length(rows) == 4 && rows[1].first === String && rows[4].first === Char
        @test length(SampleProgram.add_type_rows!(Any[], 1)) == 4
        @test (pairs = SampleProgram.pair_sizes(Any[(size = 1,), (size = 2.5,)]); pairs isa Vector{Pair{String, Real}} && pairs[1] == ("item 0" => 1) && pairs[2].second === 2.5)
        copied = SampleProgram.copy_type_rows([Int => 1])
        @test copied isa Vector{Pair{Type, Any}} && length(copied) == 2 && copied[2].second === 1
        sizes = SampleProgram.change_name_sizes!(Pair{Symbol, Any}[:a => 1, :b => 2], 2)
        @test sizes[2].first === :small && sizes[2].second === 0.5 && SampleProgram.change_name_sizes!(Pair{Symbol, Any}[:a => 3, :b => 2], 2)[2].second === 3
        @test SampleProgram.sum_as_numbers([1, 2]) === 3.0 && SampleProgram.get_seed((seed = 4,)) === 4 && SampleProgram.get_seed((;)) isa SampleProgram.Blank
        @test SampleProgram.move_event(SampleProgram.Event(1), 2) == SampleProgram.Event(3) && SampleProgram.move_event(SampleProgram.Note("a", 1), 2) == SampleProgram.Note("a", 3) && SampleProgram.move_event(1, 2) == 1
        @test SampleProgram.drop_letters("abcd", 2) == "cd"
        shelf = SampleProgram.NoteShelf(SampleProgram.NoteList([SampleProgram.Note("a", 1)]))
        note = SampleProgram.Note("c", 3)
        @test_throws Base.CanonicalIndexError SampleProgram.replace_first_note!(shelf.notes, note)
        @test_throws Base.CanonicalIndexError SampleProgram.replace_first_item!(shelf.notes, note)
        @test startswith(SampleProgram.explain_write(shelf.notes, note), "CanonicalIndexError: setindex! not defined for ") && endswith(SampleProgram.explain_write(shelf.notes, note), "NoteList")
        counted = SampleProgram.replace_first_item!(SampleProgram.CountedList([1, 2], Int[]), 5)
        @test counted.items == [5, 2] && counted.places == [1]
        @test shelf.notes[1] == SampleProgram.Note("a", 1) && SampleProgram.explain_write([1, 2], 3) == "written" && SampleProgram.replace_first_item!(Any[1, 2], "a") == Any["a", 2]
        @test SampleProgram.add_note(shelf, "b", 2) == Any[SampleProgram.Note("a", 1), SampleProgram.Note("b", 2)] && SampleProgram.add_note(SampleProgram.NoteShelf((text, size) -> string(text, size), (1, 2)), "b", 2) == Any[1, 2, "b2"]
        @test SampleProgram.make_two_notes("a")[2] == SampleProgram.Note("a", 2) && SampleProgram.make_twice((text, size) -> string(text, size), "a") == ("a1", "a2")
        @test SampleProgram.keep_long(("a", "bc")) == ("bc",) && SampleProgram.keep_long(["a", "bc"]) == ["bc"]
        @test length(SampleProgram.list_named_rows(Any[(a = 1,), (b = "c",)])) == 2 && isempty(SampleProgram.list_named_rows(Any[]))
        kept = SampleProgram.keep_items([1, 2], [3])
        @test kept isa SampleProgram.RowKeep{Int} && kept.count == 1 && SampleProgram.keep_items(Any["a"], Any[]) isa SampleProgram.RowKeep{Any}
        @test SampleProgram.keep_first(["a"], ("b",)) isa SampleProgram.RowKeep{String} && SampleProgram.keep_shape(SampleProgram.Box(1)) isa SampleProgram.ShapeKeep{SampleProgram.Box}
        @test SampleProgram.is_kind_of(SampleProgram.find_item_kind(1), 2) && !(SampleProgram.find_item_kind(1) === SampleProgram.find_item_kind("a"))
        @test SampleProgram.choose_items([5, 6, 7], [3, 1])::Vector{Int} == [7, 5] && SampleProgram.list_same_type(Any[], 1, "a") isa Vector{Any}
        named = SampleProgram.list_named_shapes("a", SampleProgram.Box(1))
        @test named isa Vector{Tuple{String, SampleProgram.Shape}} && named[1] === ("a", SampleProgram.Box(1)) && SampleProgram.make_small_symbol('A') === :a
        @test SampleProgram.join_symbols(:width, 3, "a title") === (:width, Symbol("3"), Symbol("a title"))
        @test hash(SampleProgram.PartBag(Any[1, "a"]), UInt(3)) === hash("a", hash(1, UInt(3)))
        @test SampleProgram.order_items([1, 2], true) == [2, 1] && SampleProgram.order_items([1, 2], false) == [1, 2]
        @test SampleProgram.measure_values(Dict(:a => 3, :b => 1)) == (1, 3) && SampleProgram.count_lines_with("ab\nb\nac", "a") == 2
        found = Any[]
        @test SampleProgram.visit_values(item -> push!(found, item), Set([3])) === 3 && found == Any[3]
    end

    @testset "a type as an argument" begin
        @test SampleProgram.check_shelves(Any[String, Union{Nothing, Int}, Any]) == Any["each", "none", "each", "none", "last", "each"]
        types = Any[SampleProgram.Box, Int]
        @test SampleProgram.describe_type(types[1]) == (SampleProgram.Box, 1, :Box) && SampleProgram.describe_type(types[2]) == (Int, 0, :Int64)
        @test SampleProgram.make_type_list(Any, 1) == Any[1] && SampleProgram.name_type(Int, 2) == (2, Int)
    end
    @testset "a type that only the run knows, as a function" begin
        records = Any[SampleProgram.Note("a", 2), SampleProgram.Bundle{SampleProgram.Box}("b"), SampleProgram.Bundle{Int}(3)]
        copies = Any[SampleProgram.copy_record(record) for record in records]
        @test copies == records && copies[2] isa SampleProgram.Bundle{SampleProgram.Box, String} && copies[3] isa SampleProgram.Bundle{Int, Int}
        @test SampleProgram.fill_holder(SampleProgram.Holder, 1) isa SampleProgram.Holder{Any} && SampleProgram.fill_holder(SampleProgram.Holder, "a") isa SampleProgram.Holder{String}
    end
    @testset "questions for a method, and functions of the language as values" begin
        records = Any[SampleProgram.Note("a", 2), SampleProgram.Bundle{Int}("b")]
        @test [SampleProgram.find_record_part(record, 1) for record in records] == ["a", "no parts"] && SampleProgram.find_record_part(records[1], "x") == "no parts"
        crowd = SampleProgram.Crowd(Any["a", 4])
        @test Any[SampleProgram.find_indexed_item(items, 2) for items in Any[crowd, [1, 2], records[1], ("a", "b"), :a]] == Any[4, 2, nothing, "b", nothing]
        @test [SampleProgram.has_written_form(value) for value in Any[records[1], records[2], 3, "a", [1], nothing, :a]] == Bool[false, false, true, true, true, true, true]
        @test SampleProgram.read_clock() isa Float64 && SampleProgram.read_clock(; now = () -> 2) == 2
        @test SampleProgram.list_texts([1, 20]) == ["1", "20"] && SampleProgram.get_second(["a", "b"]) == "b"
        @test SampleProgram.make_new_value(SampleProgram.ChainEnd) isa SampleProgram.ChainEnd
        @test SampleProgram.double_length(3) == SampleProgram.Length{Int}(6, "mm")
    end
    @testset "a constructor with the name of an abstract type or of a constant" begin
        @test SampleProgram.make_wide_shape(2).width === 4
        @test SampleProgram.pack_twice("a").second === 2 && SampleProgram.pack_twice([1, 2, 3]).second === 3
    end
    @testset "a limit with a type variable of its own" begin
        pages = SampleProgram.list_pages(SampleProgram.TagHolder[SampleProgram.TagHolder{Int}(SampleProgram.PlainTag(3))])
        @test pages isa Vector{SampleProgram.Page{SampleProgram.PlainTag{Int}}} && pages[1].tag.value === 3
    end
    @testset "ranges" begin
        @test length(SampleProgram.list_numbers(3)[1]) === 3 && SampleProgram.list_numbers(3)[1][3] === 3 && SampleProgram.list_numbers(3)[2][1] === 3
    end
    @testset "branches that give values of two types, and a tuple without items" begin
        @test SampleProgram.count_chosen([4, 5], true) === 4 && SampleProgram.count_chosen([4, 5], false) === 3
        @test SampleProgram.count_by_branch("bc", true) === 3 && SampleProgram.count_by_branch("bc", false) === 13 && SampleProgram.count_by_branch("abc", false) === 2.0
        @test SampleProgram.describe_growth([1], 5) == "the list: [1, 5]" && SampleProgram.describe_growth([1, 2], 5) == "the list: false"
        @test SampleProgram.has_no_arguments() && !SampleProgram.has_no_arguments(1) && !SampleProgram.has_no_arguments(; size = 1)
    end
    @testset "a loop from the last value on, a part of a list, and a list of the same type" begin
        @test SampleProgram.join_backwards_in_loop([1, 2, 3]) == "321" && SampleProgram.join_backwards_in_loop(["a"]) == "a"
        @test SampleProgram.find_in_part([5, 1, 2, 3, 4], 1, 5) === 3 && SampleProgram.find_in_part([5, 1], 1, 2) === nothing
        @test SampleProgram.list_from_last([1, 2, 3]) == Any[3, 2, 1]
        @test SampleProgram.fill_similar([1], Any[2, 3]) isa Vector{Int} && SampleProgram.fill_similar([1], Any[2, 3]) == [2, 3]
        @test SampleProgram.collect_shapes(Box(1), Box(2)) isa Vector{Box} && length(SampleProgram.collect_shapes(Box(1), Square(2))) === 2
    end
    @testset "tuples with names from a macro, and a function that gives one value" begin
        @test SampleProgram.make_corner(2.5) === (x = 2.5, y = 1) && SampleProgram.make_no_corner(true) === SampleProgram.make_no_corner(false) === (;)
        @test SampleProgram.list_answers([1, 2]) == Any[false, false] && SampleProgram.list_fixed_answers(["a", 2]) == Any[Any["a"], Any[2], Any[nothing]]
        @test SampleProgram.list_sign_names() == ["square!", "star!"]
    end
    @testset "a method that gives its arguments to a function of the language" begin
        @test SampleProgram.change_crowd("a") == "a33a"
        @test SampleProgram.get_last_member(SampleProgram.Crowd(Any["a", 4])) === 4
        @test SampleProgram.measure_team(SampleProgram.Team([1, 2, 3]), 3) === (13, 2, true, -1) && !SampleProgram.measure_team(SampleProgram.Team([1]), 3)[3]
        @test SampleProgram.find_members(SampleProgram.Team([1, 4, 2]), 2) == (2, 3, Any[2, 1, 4, 2]) && SampleProgram.find_members(SampleProgram.Team([5]), 2) == (1, nothing, Any[2, 5])
        @test (swaps = SampleProgram.list_swaps([:a => 1]; more = ("b" => :c,)); typeof(swaps) == Vector{Pair{Any, Any}} && swaps == Any[:a => 1, "b" => :c])
        @test (table = SampleProgram.put_corner!(Dict{Any, Any}(), 1, 2, "near"); table[1] == (2, "near") && table[("near", 2)] == 1 && table[:named] == (left = 2, right = "near"))
        @test ((mixed, same) = SampleProgram.list_message_parts("near", 2); last(mixed[1]) == "near" && last(mixed[2]) == 2 && last(same[2]) == "flat")
        @test SampleProgram.count_all_values((3, 4)) == (1, "near", 2) && SampleProgram.count_all_values([3]) == (1, "near", 1) && SampleProgram.count_all_values("far") == (1, "near", 3)
        @test SampleProgram.list_members(SampleProgram.Team([1, 2])) == [1, 2] && SampleProgram.write_item_type(SampleProgram.list_members(SampleProgram.Team([SampleProgram.Box(1)]))) == "Box"
        @test SampleProgram.write_item_type(SampleProgram.Team([SampleProgram.Box(1)])) == "Box" && SampleProgram.write_item_type(SampleProgram.Crowd(Any["a", 4])) == "Any"
        @test SampleProgram.get_only_member(SampleProgram.Team(["a"])) == "a" && SampleProgram.count_places((1, "a", 2.5)) == 3 && SampleProgram.count_places([4, 5]) == 2
        @test SampleProgram.list_members(SampleProgram.Crowd(Any["a", 4])) == Any["a", 4]
        @test SampleProgram.has_only_numbers(Any[1, 2]) && !SampleProgram.has_only_numbers(Any[1, "a"])
    end
    @testset "a value that selects a method" begin
        @test SampleProgram.get_color(Val(:dark)) == "gray" && SampleProgram.find_color(:dark) == "gray"
        @test SampleProgram.find_color(3) == "blue" && SampleProgram.find_color(:light) == "black" && SampleProgram.print_choice(Val(:dark), 2) == "dark2"
        @test SampleProgram.is_named_type(SampleProgram.Holder) && SampleProgram.is_named_type(SampleProgram.Holder{Int}) && !SampleProgram.is_named_type(3)
        @test SampleProgram.has_choice(1) && !SampleProgram.has_choice("a")
    end
    @testset "calls that no method takes" begin
        failures = SampleProgram.list_call_failures()
        @test failures[1] == "MethodError: no method matching add_marks(::Int64, ::Int64, ::Int64)"
        @test failures[2] == "MethodError: no method matching add_marks(::Int64, ::String; scale::Int64)"
        @test failures[3] == "MethodError: no method matching find_outside_mark(::Int64)"
        @test failures[4] == "MethodError: no method matching find_outside_mark(::Int64; is_wide::Bool)"
        @test startswith(failures[5], "MethodError: no method matching ") && endswith(failures[5], "ShelfLabel(::Vector{String}, ::Int64)") && failures[6] == "2"
    end
    @testset "a type without its braces" begin
        @test SampleProgram.is_same_family(SampleProgram.Holder{Int}(1), SampleProgram.Holder{String}("a")) && !SampleProgram.is_same_family(1, "a")
        @test SampleProgram.get_family(SampleProgram.Holder{Int}(1)) === SampleProgram.Holder && SampleProgram.get_family(SampleProgram.Note("a", 1)) === SampleProgram.Note
        @test SampleProgram.get_stem(SampleProgram.Holder{Int}) === SampleProgram.Holder && SampleProgram.get_stem(SampleProgram.Holder) === SampleProgram.Holder
    end
    @testset "functions for lists and pairs" begin
        @test SampleProgram.make_typed_table(Symbol, :a => 1, :b => 2)[:b] == 2
        boxes = Dict(3 => (1, 2, 3, 4))
        @test SampleProgram.find_moved_box(boxes, 3, (10, 20)) === (11, 22, 13, 24) && SampleProgram.find_moved_box(boxes, 4, (10, 20)) === nothing
        @test SampleProgram.find_last_large([1, 5, 7, 2], 4) === 3 && SampleProgram.find_last_large([1], 4) === nothing
        @test SampleProgram.put_at([1, 3], 2, 2) == [1, 2, 3] && SampleProgram.drop_at([1, 2, 3], 2) == [1, 3]
        @test SampleProgram.sort_down([1, 3, 2]) == ([3, 2, 1], [2, 3, 1], (1, 3)) && SampleProgram.get_sides(1 => "a") == ("a", 1)
        @test SampleProgram.copy_open([1, 2]) == (Any[1, 2], Any[1, 2])
        @test SampleProgram.get_least([SampleProgram.Note("a", 4), SampleProgram.Note("b", 2)]) === 2
        @test SampleProgram.has_plain_fields(SampleProgram.Note("a", 2)) && !SampleProgram.has_plain_fields(SampleProgram.Holder{Any}(SampleProgram.draw_later("a")))
        @test SampleProgram.has_plain_fields(Any[1, "a" => 2.5]) && !SampleProgram.has_plain_fields(Dict{String, Any}("b" => SampleProgram.draw_later("a")))
        @test SampleProgram.has_plain_fields(SampleProgram.make_new_value) && !SampleProgram.has_plain_fields(SampleProgram.draw_later("a"))
        @test haskey(SampleProgram.make_table(2, :a), (:a, 1)) && length(SampleProgram.make_table([1], "a")) === 2
        @test sprint(SampleProgram.show_size, 3) == "size 3" && SampleProgram.show_size(IOBuffer(), nothing) === true
    end
    @testset "tuples whose types only the run knows" begin
        area = SampleProgram.Area([(0, 0, 4, 4), (9, 9, 10, 10)])
        @test SampleProgram.take_box!(area, (1, 1, 2, 2)) == 2 && SampleProgram.take_box!(area, (8, 8, 12, 12)) == 2 && SampleProgram.take_box!(area, (20, 0, 21, 1)) == 3
        @test area.boxes == [(0, 0, 4, 4), (8, 8, 12, 12), (20, 0, 21, 1)]
        @test SampleProgram.name_box((1, 2, 3, 4), :small).corners === (1, 2, 3, 4)
        @test SampleProgram.add_moved_boxes!([(0, 0, 1, 1)], Any[(1, 2, 3, 4), nothing], (1, 1)) == [(0, 0, 1, 1), (2, 3, 4, 5)]
        @test SampleProgram.count_both_sides((1, 2, 3, 4), 7) === 5
    end
    @testset "two lists together, and calls with a point" begin
        @test SampleProgram.has_same_letters("Mono", "Mono") && !SampleProgram.has_same_letters("Mono", "Mone") && SampleProgram.has_same_letters("dé", "dé")
        @test SampleProgram.has_same_items([1, 2], (1, 2)) && !SampleProgram.has_same_items(Any[1, "a"], [1, 2]) && SampleProgram.count_own_places([1, 5, 3]) == 2
        @test SampleProgram.find_smallest_step([1, 5], [4, 7]) == 2 && SampleProgram.list_letter_places("aé b") == [1, 2, 5] && SampleProgram.list_letter_places("") == Int[]
        @test SampleProgram.add_shared_products(Float32[1, 2], Float32[3, 4]) === 11.0f0
        @test_throws DimensionMismatch SampleProgram.add_shared_products(Float32[1, 2], Float32[3])
        @test SampleProgram.sum_middle([1, 2, 3, 4]) == 36 && SampleProgram.get_checked_item([4, 5], 2) == 5 && SampleProgram.get_sample_folder() == "sample"
        @test_throws BoundsError SampleProgram.get_checked_item([4, 5], 3)
        @test SampleProgram.write_number_file(["aé", ""], Float32[1, -2]) == UInt8[3, 0, 0, 0, 0x61, 0xc3, 0xa9, 0, 0, 0, 0, 0, 0, 0x80, 0x3f, 0, 0, 0, 0xc0]
        @test SampleProgram.write_number_file(String[], Float32[]) == UInt8[]
        @test SampleProgram.get_kind_name(Val(:dark)) == "kind dark" && SampleProgram.get_kind_name(Val(3)) == "kind 3" && SampleProgram.has_ticket_field(:seat) && !SampleProgram.has_ticket_field(:color)
        @test SampleProgram.take_three_bytes("aé") === (Int8(97), Int8(-61), Int8(-87)) && SampleProgram.take_three_bytes("") === (Int8(0), Int8(0), Int8(0))
        @test SampleProgram.count_marked_texts(["ab", "ba b", "a"], "a") == (2, 2, 3, 1)
        @test SampleProgram.run_steps(["a", "b"]) == ["first", "a", "b", "last"]
        @test SampleProgram.add_products([1, 2, 3], (4, 5)) == 14 + 26 && SampleProgram.add_products(Any[1.5], [2]) == 29.0
        @test SampleProgram.find_long_texts(["a", "abc", "ab", "abcd"], 2) == [2, 4]
        @test SampleProgram.compute_outer_sides([(3, 0, 5, 0), (1, 0, 4, 0)]) === (1, 5) && SampleProgram.find_most_letters(["a", "", "abc"]) == 3
        @test_throws ArgumentError SampleProgram.compute_outer_sides(NTuple{4, Int}[])
        @test SampleProgram.list_kinds(Any[1, "a", 2]) == [true, false]
        @test SampleProgram.subtract_sides((5, 1), (2, 3)) === (3, 0) && SampleProgram.has_sides((0, 2)) === (false, true)
        @test SampleProgram.measure_texts(["a", "abc"]) == [1, 3]
        @test SampleProgram.has_text_list(String[]) && SampleProgram.has_text_list(Any["a", "bc"]) && !SampleProgram.has_text_list(("a", "b"))
        @test SampleProgram.list_name_texts(Any["a", "bc"]) == ["a", "bc"] && SampleProgram.list_name_texts(("a", "b")) == ("a", "b")
    end
    @testset "functions for the parts of a list" begin
        @test SampleProgram.has_part(Any[1, nothing], 2) && !SampleProgram.has_part(Any[1, nothing], 3)
        @test SampleProgram.find_name((:a, :b), :b) == 2 && SampleProgram.find_name([:a, :b], :c) === nothing
        @test SampleProgram.drop_value([1, 2, 1], 1) == [2] && SampleProgram.count_missing(Any[nothing, 1, nothing]) == 2
        @test SampleProgram.is_blank(" \t") && !SampleProgram.is_blank(" a") && SampleProgram.get_high_byte(0x1234) === 0x0012
        @test SampleProgram.drop_first((1, 2.5, "a")) === (2.5, "a") && SampleProgram.change_part((1, 2, 3), 2) === (1, 0, 3)
        @test SampleProgram.keep_small([1, 5, 2], 3) === (1, 2) && SampleProgram.make_tuple((1, "a")) === (1, "a") && SampleProgram.make_tuple(Int[]) === ()
        @test SampleProgram.put_first!([3], (1, 2)) == [1, 2, 3] && SampleProgram.find_largest([1, 3, 3]) == 2
        @test SampleProgram.make_two_slots() === (5, 1)
    end
    @testset "lists as arguments" begin
        @test SampleProgram.count_others(1) === (1, 0) && SampleProgram.count_others("a", 2, "b") == ("a", 2)
        @test SampleProgram.count_all([4, 5, 6]) === (4, 2) && SampleProgram.count_twice([4, 5], "x") == ("x", 4)
        @test SampleProgram.put_between([1, 2], "a") == Any[1, 2, "a", 1, 2]
        @test SampleProgram.count_halves([2, 4, 6]) === (1.0, 2)
    end
    @testset "keywords from a value" begin
        @test SampleProgram.draw_title("a") == "a 20 black" && SampleProgram.draw_title("a"; color = "red", size = 3) == "a 3 red"
        @test SampleProgram.draw_known("a"; color = "red") == "a 1 red" && SampleProgram.draw_known("a"; size = 7) == "a 7 black"
        @test SampleProgram.draw_later("a"; size = 5)() == "a 5 black"
        @test SampleProgram.draw_counted("a"; size = 7, color = "red") == "a 7 1" && SampleProgram.draw_counted("a") == "a 12 0"
        @test SampleProgram.draw_given("a", (size = 7, color = nothing)) == SampleProgram.draw_text("a"; size = 7) && SampleProgram.draw_given("a", (;)) == SampleProgram.draw_text("a")
        @test SampleProgram.name_options(; width = 3) === (kind = "title", width = 3)
    end
    @testset "local functions and closures" begin
        @test SampleProgram.label_twice("x") == ("xax1", "xabc2", "xab7")
        @test SampleProgram.get_shares(5) === (2, 5, 50)
        @test SampleProgram.measure_kinds(Any[4, "ab", "xyz", 2.5], Dict("ab" => 7)) == ([4, 7, 3, -1, 0], 3, 100)
        @test SampleProgram.get_outer_kind(1) == ("a number first", true, "only a")
    end
    @testset "sets, joined lists, pairs and digits" begin
        kinds = SampleProgram.join_kinds(Pair{Type, Any}[Int => 1], SampleProgram.Label(1, "a"))
        @test [kind.first for kind in kinds] == [Int, SampleProgram.Label, SampleProgram.Box] && kinds[2].second.text == "a" && kinds[3].second == "a"
        @test SampleProgram.collect_even_sides([SampleProgram.Box(2), SampleProgram.Box(3), SampleProgram.Box(2)]) == Set([2])
        @test SampleProgram.collect_numbers(Any[1, "a", 2]) == Set([1, 2]) && SampleProgram.collect_kinds(Any[1, "a", 2]) == Set(["number", "text"])
        @test typeof(SampleProgram.collect_even_sides(SampleProgram.Box[])) === Set{Int}
        @test SampleProgram.join_sides(1, [5, 6]) == [1, 5, 6, 2, 5] && SampleProgram.join_others([5], 6) == [5, 6]
        @test typeof(SampleProgram.join_sides(1, [5])) === Vector{Int}
        @test SampleProgram.list_option_pairs((width = 3, name = "a")) == ["width=3", "name=a"] && SampleProgram.list_option_pairs((;)) == String[]
        @test SampleProgram.sum_counts(Dict{String, Int}("ab" => 3, "c" => 5)) == 11
        @test SampleProgram.write_digits(255) == ("00ff", "11111111", "255") && SampleProgram.write_digits(-10) == ("-000a", "-1010", "-010")
        @test SampleProgram.write_digits(0x0a) == ("000a", "1010", "010") && SampleProgram.write_digits(typemin(Int))[1] == "-8000000000000000"
    end
    @testset "a text many times, and a field with an open name" begin
        @test SampleProgram.indent_text("a", 2) == "    a" && SampleProgram.indent_text("a", 0) == "a"
        @test SampleProgram.underline_text("ab") == "ab==" && SampleProgram.repeat_mark(3) == "<<<"
        @test SampleProgram.read_field(SampleProgram.Box(4), :width) == 4
        @test SampleProgram.describe_fields(SampleProgram.Box) == "width Int64" && SampleProgram.describe_fields(Label) == "size Int64, text String"
        counter = SampleProgram.Counter(1, Int[]); SampleProgram.write_field!(counter, :count, 5)
        @test SampleProgram.read_field(counter, :count) == 5
    end
    @testset "a type, keywords, a place and a rule as one value" begin
        @test SampleProgram.make_first_note("a") === SampleProgram.Note("a", 1)
        @test SampleProgram.make_short_note("a") === SampleProgram.Note("a", 7)
        marks = Pair{Symbol, Any}[:a => 1, :hidden => 2]; other_marks = Any[[:b => 2, :c => 3]]
        @test SampleProgram.make_mark_table(marks).marks === marks
        table = SampleProgram.make_mark_table(other_marks[1])
        @test table.marks isa Vector{Pair{Symbol, Any}} && length(table.marks) == 2 && table.marks[2].second === 3
        @test SampleProgram.count_shown_marks(SampleProgram.make_mark_table(marks)) == 1 && SampleProgram.count_shown_marks(table) == 2
        joined = SampleProgram.join_mark_lists(Any[marks, other_marks[1], marks])
        @test joined isa Vector{Pair{Symbol, Any}} && length(joined) == 6 && joined[4].second === 3
        @test SampleProgram.add_mark_group!(Any[1], Any[2, "three"]) == Any[1, :group, 2, "three"] && SampleProgram.add_mark_group!(Any[], ()) == Any[:group]
        @test SampleProgram.sum_item_places(:a, 1, "b") == (6, [1, 2, 3]) && SampleProgram.sum_item_places() == (0, Int[])
        @test SampleProgram.get_mark_size("abc"; color = :red) == 3 && SampleProgram.get_mark_size("abc"; size = 1, color = :red) == 1
        @test SampleProgram.is_run_name(SampleProgram.RUN_NAME) && !SampleProgram.is_run_name(:run)
        @test SampleProgram.change_record(SampleProgram.Note("a", 2), value -> value isa Int ? value + 1 : value) === SampleProgram.Note("a", 3)
        @test SampleProgram.renew_record(SampleProgram.Note("a", 2), "b", 5) === SampleProgram.Note("b", 5) && SampleProgram.rebuild_record(SampleProgram.Note("a", 2), Any["c", 7]) === SampleProgram.Note("c", 7)
        @test SampleProgram.describe_types_above(SampleProgram.Ticket) == "Ticket < Paper" && SampleProgram.describe_types_above(SampleProgram.Ticket{Int}) == "Ticket < Paper"
        @test SampleProgram.describe_types_above(SampleProgram.Sheet) == "Sheet < Paper" && SampleProgram.describe_types_above(Union{SampleProgram.Sheet, SampleProgram.Card}) == "a union"
        @test SampleProgram.write_size_of_options("x") == "x1313x1004" && string(SampleProgram.list_answer_names()[2]) == "true"
        @test SampleProgram.write_options(size = 3, name = "a") == "sized size=3;name=a;" && SampleProgram.write_options() == ""
        @test occursin("SampleForms.jl:", SampleProgram.write_place())
        @test SampleProgram.write_open_name(SampleProgram.get_mark) == "get_mark" && SampleProgram.write_open_name(SampleProgram.Box) == "Box"
        @test SampleProgram.has_kind_text(:number) && !SampleProgram.has_kind_text(:text) && SampleProgram.has_type_text(SampleProgram.Box(1)) && !SampleProgram.has_type_text(1)
        @test SampleProgram.has_text_for_type(SampleProgram.Box) && !SampleProgram.has_text_for_type(Int)
        @test SampleProgram.can_place_stub() && SampleProgram.takes_keywords(SampleProgram.Stub, (:place,)) && !SampleProgram.takes_keywords(SampleProgram.Stub, (:size,))
        @test SampleProgram.has_own_empty(SampleProgram.Stub) && !SampleProgram.has_own_empty(SampleProgram.Bundle)
        @test SampleProgram.write_kinds([:a, :b], Dict(:c => 4)) == "a, b a-2 4" && SampleProgram.write_short([1.5, 2.0]) == "[1.5, 2.0]"
        @test SampleProgram.describe_part(Any["a", Any[1, "b"], 2.5]) == "(a + (1 + b) + 2.5)"
        @test SampleProgram.measure_steps(3) == 3110
        @test SampleProgram.make_open_record(true, value -> value + 1) === SampleProgram.Note("ab", 3) && SampleProgram.make_open_record(false, value -> value) === SampleProgram.Note("ab", 2)
        @test SampleProgram.read_named_part(SampleProgram.Box(5), SampleProgram.FieldName(:width)) == 5 && SampleProgram.read_named_part(SampleProgram.Box(5), SampleProgram.FieldName(:other)) === nothing
        @test SampleProgram.is_blank_part(['a', ' ', ' '], 2, 3) && !SampleProgram.is_blank_part(['a', ' ', ' '], 1, 3) && SampleProgram.drop_up_to(["a", "b", "c"], 1) == ["b", "c"]
        @test [SampleProgram.describe_limits(limits) for limits in SampleProgram.list_limits()] == ["0.1 to 1.0 by 0.05", "1 to 5 by 1", "no limits"]
        @test SampleProgram.list_axis_values() == [1.0, 0.75, 0.5, 0.25, 0.0]
        @test sprint(SampleProgram.write_marked, "a") == "<a>"
        @test SampleProgram.measure_ends(3, true) == 3 && SampleProgram.measure_ends(0, true) == 0 && SampleProgram.measure_ends(3, false) == 1
        @test SampleProgram.get_place_line(SampleProgram.CodePlace(nothing, 4)) == 4
        @test SampleProgram.join_open_texts("ab", SubString("abcd", 3, 4)) == ("<abcd>", "abcd")
    end
    @testset "the count of a new array, and a constructor with a list" begin
        @test SampleProgram.list_open_items((1, "a")) == Any[1, "a"] && isempty(SampleProgram.list_open_items(Int[]))
        @test SampleProgram.make_tint((25, 50, 75), 0.5) == SampleProgram.Tint(0.25, 0.5, 0.75, 0.5)
        @test SampleProgram.make_tint([25, 50], 0.5) == SampleProgram.Tint(0.25, 0.5, 0.5, 1.0)
        @test SampleProgram.join_tint((0.25, 0.75)) == SampleProgram.Tint(0.5, 0.25, 0.75, 1.0)
    end
    @testset "an empty reference and an own collection" begin
        @test SampleProgram.find_last_text(Any["a", 1, "b", 2]) == "b" && SampleProgram.find_last_text(Any[1]) == "none"
        @test SampleProgram.collect_members(1) == Any[1, "b"]
        @test SampleProgram.find_place_item(7, 1) == 7 && SampleProgram.find_place_item(7, 2) === nothing && SampleProgram.find_place_item(:a, 1) == "no items"
    end
    @testset "two open texts and an early function" begin
        @test SampleProgram.join_open("ab", SubString("abc", 3, 3)) == "abc"
        @test SampleProgram.add_open_mark("ab") == "<ab" && SampleProgram.add_open_mark(SubString("abc", 3)) == "<c" && SampleProgram.add_open_mark('c') == "<c"
        @test_throws MethodError SampleProgram.add_open_mark(nothing)
        @test SampleProgram.read_joined_number("1", SubString("a2", 2, 2)) === 12 && SampleProgram.read_joined_number("1", ".5") === 1.5
        @test SampleProgram.read_joined_number("", "") === nothing && SampleProgram.read_joined_number("1", "a") === nothing
        @test SampleProgram.write_letters("baé") == (6, "b<a>é")
        @test SampleProgram.find_place_twice(["a", "b"], true) == 3 && SampleProgram.find_place_twice(["a", "b"], false) == "a"
        @test SampleProgram.measure_early("abc") == 3 && SampleProgram.measure_early(Any["ab", Any["c"]]) == 3
        @test SampleProgram.Crate{Int}().items isa Vector{Int} && SampleProgram.Crate().items isa Vector{Any}
        pairs = SampleProgram.list_shape_pairs((SampleProgram.Box => 1, SampleProgram.Slot => "a"))
        @test typeof(pairs) === Vector{Pair{Type, Any}} && pairs[1].first === SampleProgram.Box && pairs[2].second == "a"
    end
    @testset "a list with two structs, and a dictionary of tuples" begin
        @test SampleProgram.count_by_name(Any["a", 1, "a"]) == [2, 1, 2]
        @test length(SampleProgram.list_two_records("a", 2)) == 2 && SampleProgram.list_two_records("a", 2)[2] === SampleProgram.Envelope(2) && SampleProgram.list_two_notes("a", 2)[2].size == 3
        @test SampleProgram.write_item_type(SampleProgram.list_mixed_values(Any[1, 2])) == "Box" && SampleProgram.write_item_type(SampleProgram.list_mixed_values(Any[1, "a"])) == "Any"
    end
    @testset "the order of tuples" begin
        @test SampleProgram.is_rank_after(2, "a", (1, "b")) && SampleProgram.is_rank_after(1, "b", (1, "a"))
        @test !SampleProgram.is_rank_after(1, "a", (1, "a")) && !SampleProgram.is_rank_after(1, "a", (2, "a"))
        spring, autumn, winter = SampleProgram.ReleaseMonth(2025, 3), SampleProgram.ReleaseMonth(2025, 11), SampleProgram.ReleaseMonth(2026, 1)
        @test SampleProgram.is_released_before(spring, autumn) && SampleProgram.is_released_before(autumn, winter)
        @test !SampleProgram.is_released_before(autumn, spring) && !SampleProgram.is_released_before(winter, autumn) && !SampleProgram.is_released_before(spring, spring)
    end
    @testset "jumps, marks and signs" begin
        @test SampleProgram.add_readings(["1", "a", "20", "stop", "300"]) == 21 && SampleProgram.add_readings(["2#"]) == 0
        @test SampleProgram.name_scaled(SampleProgram.Box(2); factor = 3) == "a shape times 3 with width 2"
        @test SampleProgram.has_mark(nothing) && !SampleProgram.has_mark(1)
        @test map(ncodeunits, SampleProgram.list_signs("a")) == (4, 4, 4, 4, 4) && SampleProgram.list_signs("a")[4] == string("a", Char(0), "b", Char(0))
        @test SampleProgram.list_signs("b")[1] == string(Char(27), "[2K") && SampleProgram.list_signs("b")[2] == string(Char(127), Char(133), "a")
        @test SampleProgram.count_corners(SampleProgram.Box(1)) == 4 && SampleProgram.count_corners(SampleProgram.Box(1), 2, "a") == 4
        @test SampleProgram.get_corner_name(SampleProgram.Box(1)) == "corner"
    end
    @testset "short questions and a sort with a method" begin
        @test SampleProgram.is_other_kind(:tile) && !SampleProgram.is_other_kind(:box)
        @test SampleProgram.keep_known!([1, 2, 3, 2], [2, 5]) == [2, 2]
        @test SampleProgram.read_point_text("7,seven") == (7, ["7", "7", "7", "seven"], :seven, Label(1, "seven"), false)
        @test SampleProgram.find_first_word("one two") == "one" && SampleProgram.find_last_word("one two") == "two." && SampleProgram.find_last_word("") == "." && SampleProgram.get_side_name(2) == "bottom"
        @test SampleProgram.copy_side_name!(SampleProgram.SideName[], 1) == 1
        @test [box.width for box in SampleProgram.sort_by_width!([SampleProgram.Box(3), SampleProgram.Box(1), SampleProgram.Box(2)])] == [1, 2, 3]
    end
    @testset "a function that only throws, open names, a missing task and mixed literals" begin
        @test SampleProgram.use_marker(:line, 4, 2) == 4
        @test_throws ErrorException SampleProgram.use_marker(:line, 4, 1)
        @test_throws ErrorException SampleProgram.name_marker(:line)
        @test SampleProgram.count_set_fields(Label(1, "a"), Any[:size, :text, :other]) == 2
        @test SampleProgram.fetch_work(SampleProgram.LateWork(nothing)) === nothing && SampleProgram.fetch_work(SampleProgram.LateWork(@async 5)) == 5
        @test SampleProgram.finish_work(SampleProgram.LateWork(@async 5))
        counted = SampleProgram.CountedWork(Int[])
        @test SampleProgram.finish_any_work(counted) && counted.waits == [1] && SampleProgram.finish_any_work(@async 5)
        @test SampleProgram.rest_for(0.001) === 0.001 && SampleProgram.rest_for(0) === 0
        @test SampleProgram.count_given_parts(SampleProgram.LateWork(nothing)) == 0 && SampleProgram.count_given_parts(SampleProgram.Team([1, 2])) == 1
        @test SampleProgram.list_content_fields(SampleProgram.LateWork) == [:task] && SampleProgram.get_field_kind(SampleProgram.WorkState, :count) === Int
        @test SampleProgram.get_field_kind(nothing, :count) === Any && SampleProgram.has_content_field(SampleProgram.WorkState, :count) && !SampleProgram.has_content_field(SampleProgram.WorkState, :size)
        @test SampleProgram.list_mixed_literals() == (["cut it", nothing, "sort"], Any[1, "a"], [:a, nothing])
        @test SampleProgram.list_mixed_literals()[1] isa Vector{Union{Nothing, String}} && SampleProgram.list_mixed_literals()[2] isa Vector{Any}
        @test SampleProgram.list_pair_rows()[2] == ("far" => (nothing, "b")) && SampleProgram.list_pair_rows()[1].second[1] == "a"
        @test SampleProgram.list_mixed_rows()[1][1] == (:run, "D", nothing) && SampleProgram.list_mixed_rows()[1][2][3] == 1.5
        @test length(SampleProgram.list_mixed_rows()[2][1][1]) == 3 && SampleProgram.list_mixed_rows()[2][2] == ((:d,), 2.5)
        @test SampleProgram.list_mixed_rows()[3][1].second === 1.0 && SampleProgram.list_mixed_rows()[3][2] == ("far" => 2.5)
        @test [(row.name, length(row.rows)) for row in SampleProgram.list_literal_rows()] == [(:run, 2), (:stop, 1)] && SampleProgram.list_literal_rows()[2].rows[1] == ("D", 1.5)
    end
    @testset "a union with a type that Leia does not have" begin
        @test SampleProgram.count_matches(["near", "far", "nearest"], "near") == 2 && SampleProgram.count_matches(["near", "far"], item -> length(item) == 3) == 1
        mixed = SampleProgram.list_mixed_tags(1, SampleProgram.PlainTag("a"))
        @test length(mixed) == 2 && mixed[1].value == 1 && mixed[2].value == "a" && SampleProgram.list_mixed_tags(1, SampleProgram.PlainTag(2))[2].value == 2
        @test SampleProgram.list_views(1, "a") isa Vector{Any} && SampleProgram.list_views(1, 2) == [1, 2] && SampleProgram.list_views("a", nothing)[1] == "a" && SampleProgram.join_edges(5, [5, 1]) == [0, 5, 5, 1]
        @test SampleProgram.describe_query("near") == "the text near" && !SampleProgram.is_expression("near")
        @test SampleProgram.measure_query("near") == 4 && SampleProgram.measure_query("", 1) == 0 && SampleProgram.name_outcome(:good) == "good"
        @test SampleProgram.measure_title("near") == 4 && SampleProgram.TitleRow(3, "far").size == 3
        @test (record = SampleProgram.make_work_record("near"); !SampleProgram.is_started(record) && record.words == ["near"] && SampleProgram.count_open_rules(record) == 0)
        @test SampleProgram.start_work(SampleProgram.Box(2)).process == SampleProgram.Box(2) && SampleProgram.start_work(nothing).process === nothing
    end
    @testset "patterns and the groups that they find" begin
        @test SampleProgram.read_page_size("12X3cm") == (12, 3, "cm") && SampleProgram.read_page_size("12x3") == (12, 3, "") && SampleProgram.read_page_size("12") === nothing
        @test SampleProgram.list_word_pair("near far away") == ["near", "far"] && SampleProgram.list_word_pair("near far") isa Vector{String}
        @test_throws MethodError SampleProgram.list_word_pair("near")
        @test SampleProgram.count_marks_in("One. Two! Three?") == (3, false) && SampleProgram.count_marks_in("5 \$") == (0, true) && SampleProgram.count_marks_in("a \"b\"") == (0, true)
        @test ((letter, text) = SampleProgram.list_loose_bytes(); !isvalid(letter) && codeunits(string(letter)) == UInt8[0x80] && codeunits(text) == UInt8[0x61, 0xff, 0x62])
    end
    @testset "functions with the name of their module" begin
        @test SampleProgram.join_other_words(["near", "far", "nearest"]) == "far nearest" && SampleProgram.find_free_number([2, 3, 5]) == 4
        @test SampleProgram.count_groups([1, 2, 3, 4, 5], 2) == [3, 7, 5] && SampleProgram.write_raw_word("a\"b\\") == "a\\\"b\\\\"
        @test SampleProgram.multiply_safely(3, 4) == (12, false) && SampleProgram.multiply_safely(typemax(Int), 2) == (-2, true) && SampleProgram.encode_bytes(UInt8[1, 2, 3]) == "AQID"
        @test SampleProgram.decode_text("U0dW QnQ=!YQ==") == "SGVBta" && SampleProgram.decode_text("") == ""
        @test_throws ArgumentError SampleProgram.decode_text("QUJDR")
        @test SampleProgram.make_digest("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        @test SampleProgram.sign_text(UInt8[1, 2, 3], "a message") == "dbd8368dcb486fffa7dc9287bb06cf8b4eac56840c5d6edd7f41e46fb5b9f828"
    end
    @testset "the programs of the computer" begin
        @test SampleProgram.has_program("sh") && !SampleProgram.has_program("a-program-that-is-not-there")
    end
    @testset "a local function with the name of an earlier variable" begin
        @test SampleProgram.place_rows(4, true) == 9 && SampleProgram.place_rows(4, false) == 15
    end
    @testset "functions of the language as a value" begin
        @test SampleProgram.finish_tasks((@async(1 + 1), @async("a"))) && SampleProgram.finish_tasks(())
    end
    @testset "the lines of a text" begin
        @test SampleProgram.measure_lines("near\r\nfar\n\nnearest") == [4, 3, 0, 7] && SampleProgram.measure_lines("") == Int[]
        @test SampleProgram.list_text_lines("near\nfar\r\n") == ["near", "far"] && SampleProgram.list_text_lines("\nnear\r") == ["", "near\r"]
    end
    @testset "a change of a place in a list behind another value" begin
        @test SampleProgram.change_tray(Any[1, 2, 3], :near) == Any[1, "near", 3] && SampleProgram.change_tray(Any[1, 2], 5) == Any[1, 5]
        @test_throws BoundsError SampleProgram.change_tray(Any[1], 5)
    end
    @testset "characters, parts of a text, and two values for one output" begin
        @test SampleProgram.read_character("41") == "A" && SampleProgram.read_character("20ac") == "€"
        @test SampleProgram.read_character("d800") == "?" && SampleProgram.read_character("110000") == "?" && SampleProgram.read_character("x") == "?"
        @test SampleProgram.keep_first_line!(SampleProgram.FaultNote(nothing), "near\nfar") == "near"
        @test (output = IOBuffer(); SampleProgram.print_marked_line(SampleProgram.LinePrinter(output), "né") == 4 && String(take!(output)) == "né\n")
        @test SampleProgram.is_wide_count("12cm wide") && !SampleProgram.is_wide_count("a 12cm wide") && !SampleProgram.is_wide_count("12cm")
        @test SampleProgram.has_word("near far", "far") && !SampleProgram.has_word("near far", "x") && SampleProgram.has_word("near", 'a')
    end
    @testset "the key of a value" begin
        @test SampleProgram.find_described_key(Dict(:near => 1, :far => 2), 2) == "the key far" && SampleProgram.find_described_key(Dict{Symbol, Any}(:near => 1), 2) == "nothing"
        @test SampleProgram.find_described_key((near = 1, far = 2), 2) == "the key far" && SampleProgram.find_described_key([5, 2, 2], 2) == "the place 2"
    end
    @testset "a table with functions in its tuples" begin
        @test SampleProgram.describe_step("near") == "one step" && SampleProgram.describe_step("far") == "two steps" && SampleProgram.describe_step("up") == "no step"
    end
    @testset "one text and one value from a rule" begin
        @test SampleProgram.join_long_names(["near", "far", "nearest"], 4) == "near+nearest near!, far!, nearest!" && SampleProgram.join_long_names(String[], 4) == " "
        @test SampleProgram.find_long_name(["near", "far", "nearest"], 5) == "nearest"
        @test SampleProgram.join_part(["near", "far", "nearest"], 2, 3) == "far nearest"
        @test_throws ArgumentError SampleProgram.find_long_name(["near", "far"], 5)
    end
    @testset "words in the text of an exception" begin
        @test_throws "no marker for" SampleProgram.name_marker(:line)
        @test_throws "for line" SampleProgram.name_marker(:line)
        words = "no marker"
        @test_throws words SampleProgram.name_marker(:line)
    end
    @testset "places in a list and digits" begin
        @test SampleProgram.take_names(["near", "far", "nearest"], [3, 1, 3]) == ["nearest", "near", "nearest"]
        @test SampleProgram.take_names(["near"], Int[]) == String[]
        @test_throws BoundsError SampleProgram.take_names(["near", "far"], [1, 3])
        @test SampleProgram.change_names(["near", "far", "nearest"], [3, 1], name -> string(name, "!")) == ["near!", "far", "nearest!"]
        @test SampleProgram.round_number(2.346; digits = 2) == 2.35 && SampleProgram.round_number(2.346) == 2.3
        @test SampleProgram.round_to_places(1234.5) == 1230.0 && SampleProgram.round_to_places(-0.0012345) == -0.00123 && SampleProgram.round_to_places(0.0) == 0.0
        @test SampleProgram.read_truth("true") === true && SampleProgram.read_truth(" false") === false && SampleProgram.read_truth("1") === true && SampleProgram.read_truth("yes") === nothing
        @test SampleProgram.find_home_path(" ~/a ") == string(homedir(), "/a") && SampleProgram.find_home_path("/b") == "/b"
        @test SampleProgram.describe_error_number(2) == "No such file or directory" && SampleProgram.describe_small_error(Int32(-2)) == "No such file or directory" && startswith(SampleProgram.make_free_path("/tmp"), "/tmp/")
    end
    @testset "own methods of a conversion, and a dictionary of pairs" begin
        @test SampleProgram.make_label("ab").size == 2 && SampleProgram.make_label("ab").text == "ab"
        @test SampleProgram.convert_part(Any[1.5, 2], 1) === 2.0 && SampleProgram.convert_part(Any[SampleProgram.make_label("a"), "abc"], 1).size == 3
        @test_throws MethodError SampleProgram.convert_part(Any[1, "a"], 1)
        numbers = Any[[1.5], Any[1, 2], [3, 4], [5.0]]
        @test SampleProgram.convert_part(numbers, 1) isa Vector{Float64} && SampleProgram.convert_part(numbers, 1) == [1.0, 2.0] && SampleProgram.convert_part(numbers, 3) == [5]
        @test SampleProgram.name_size(:medium) == "M" && SampleProgram.name_size(:huge) == "?"
    end
    @testset "a number that several tasks change" begin
        line = SampleProgram.WorkLine(1)
        @test SampleProgram.change_state!(line, 2) == 0 && SampleProgram.change_state!(line, 3) == 2
        @test line.state[] == 5
    end
    @testset "a check with an option" begin
        @test 1.0 ≈ 1.05 atol = 0.1
    end
    @testset "a check that runs each part before the first comparison" begin
        sizes = [1]
        @test sizes == [1, 2] == push!(sizes, 2)
        @test 0 < length(sizes) <= 2
    end
    @testset "the time of some code" begin
        seconds = @elapsed name = SampleProgram.find_long_name(["near", "far away"], 5)
        @test name == "far away" && 0.0 <= seconds < 60.0
        @test (@elapsed SampleProgram.find_long_name(["near", "far away"], 5)) < 60.0
    end
    @testset "exact types for open values" begin
        @test SampleProgram.name_couples() == "onetwo" && SampleProgram.TWO_COUPLES isa Tuple{SampleProgram.Couple{Int, String}, SampleProgram.Couple{Int, String}}
        @test SampleProgram.shrink_box(3).width == 1
        @test SampleProgram.measure_default(2) == 12 && SampleProgram.measure_default(2; box = SampleProgram.Box(1)) == 2 && SampleProgram.measure_first() == 6
    end
    @testset "a type that only the run knows, with names for its values" begin
        make_paper(name, values, names...) = SampleProgram.make_paper(name, collect(Any, values), Pair{Symbol, Any}[names...])
        list_parts(sheet) = (sheet.title, sheet.width, sheet.color, sheet.lines)
        @test list_parts(make_paper(:Sheet, ("ab",), :lines => ["x"])) == ("ab", 3, :small, ["x"]) && list_parts(make_paper(:Sheet, ("ab",), :lines => ["x"], :width => 5)) == ("ab", 5, :wide, ["x"])
        @test list_parts(make_paper(:Sheet, ("ab",), :color => :red, :lines => String[], :width => 1)) == ("ab", 1, :red, String[])
        # The constructor for a symbol is more exact, and it takes one value or two values.
        @test list_parts(make_paper(:Sheet, (:ab,), :color => :green)) == ("ab", 3, :green, String[]) && list_parts(make_paper(:Sheet, (:ab, 6), :color => :green)) == ("ab", 6, :green, String[])
        @test list_parts(make_paper(:Sheet, (), :size => 4)) == ("empty", 4, :none, String[])
        @test_throws UndefKeywordError make_paper(:Sheet, ("ab",), :width => 5)
        # The default value of a constructor without the type in braces reads this type, and it has no value there.
        @test SampleProgram.Parcel(2; text = "b").text == "b" && make_paper(:Parcel, (3,), :text => "c").weight == 3
        @test_throws UndefVarError SampleProgram.Parcel(2)
        @test_throws UndefVarError make_paper(:Parcel, (2,))
        @test_throws TypeError make_paper(:Sheet, ("ab",), :color => "red", :lines => String[])
        # The names of a call come from a dictionary, from a list of pairs or from a tuple with names. The last value of a name wins.
        wide = SampleProgram.make_wide_paper(SampleProgram.Sheet, "ab", Dict{Symbol, Any}(:lines => ["x"]))
        @test list_parts(wide) == ("ab", 30, :wide, ["x"]) && list_parts(SampleProgram.make_wide_paper(SampleProgram.Sheet, "ab", Any[:lines => String[], :width => 2])) == ("ab", 2, :small, String[])
        red = SampleProgram.make_red_sheet("ab", Pair{Symbol, Any}[:lines => ["x"], :width => 7, :width => 8])
        @test list_parts(red) == ("ab", 8, :red, ["x"]) && list_parts(SampleProgram.make_red_sheet("ab", (lines = ["y"], color = :blue))) == ("ab", 3, :blue, ["y"])
        @test_throws UndefKeywordError SampleProgram.make_red_sheet("ab", Dict{Symbol, Any}(:width => 7))
        @test list_parts(SampleProgram.make_blue_sheet("ab", :lines => ["x"], :width => 7)) == ("ab", 7, :blue, ["x"])
        @test map(list_parts, SampleProgram.list_made_sheets("ab")) == [("ab", 5, :wide, ["ab"]), ("ab", 7, :green, ["ab"])]
        @test map(make -> list_parts(SampleProgram.make_with_field(make, "ab", :lines, ["x"])), Any[SampleProgram.Sheet, SampleProgram.make_red_card]) == [("ab", 3, :small, ["x"]), ("ab", 3, :red, ["x"])]
        @test list_parts(SampleProgram.make_sheet_of_kind(:green, "ab", [:width => 8])) == ("ab", 9, :green, ["ab"]) && list_parts(SampleProgram.make_sheet_of_kind(:red, "ab", [])) == ("ab", 3, :red, ["ab"])
        @test SampleProgram.make_sheet_of_kind(:other, "ab", [:width => 8]) == "ab81"
        @test SampleProgram.write_other_sides(Dict{Symbol, Any}(:left => 1, :right => "b")) == "1 0 b" && SampleProgram.write_other_sides(Any[(:left, 4), (:right, 5), (:middle, 6)]) == "4 6 5"
        @test SampleProgram.write_one_side(:right, "r") == "1 3 r" && SampleProgram.write_one_side(:left, nothing) == "nothing 3 2"
        card = make_paper(:Card, ("abc",), :size => 2)
        @test card.text == "abc" && card.shade == 26 && make_paper(:Card, (12,), :find_shade => value -> value + 1).shade == 13
        @test SampleProgram.find_paper_type(:Paper) === SampleProgram.Paper && SampleProgram.find_paper_type(:CountTicket) === SampleProgram.CountTicket
        ticket = make_paper(:CountTicket, (7,), :price => 5)
        @test ticket isa SampleProgram.CountTicket && ticket.price === 5 && ticket.seat == 7
    end
    @testset "the name of a module, functions with two values, and commands" begin
        @test SampleProgram.list_shelf_sides(SampleProgram.Box(3)) == [4, 5, 10]
        note = SampleProgram.Slot(["a"])
        @test SampleProgram.has_same_objects(Any[note, 1], Any[note, 1]) && !SampleProgram.has_same_objects([note], [SampleProgram.Slot(["a"])])
        @test SampleProgram.has_types(Any[note, 1], SampleProgram.Slot, Int) && !SampleProgram.has_types(Any[note, 1], Int, Any) && !SampleProgram.has_types([note], Any, Any)
        @test SampleProgram.find_addends([1, 2, 3], [4, 5], 7) == ((2, 5), 4) && SampleProgram.find_addends([1, 2], [4, 5], 1) == ((0, 0), 4)
        @test SampleProgram.compare_numbers([1, 2, 4, 2], [4, 1, 2]) == (true, false, true, true, [1, 2, -2], Int[], true)
        @test SampleProgram.compare_numbers([3], [-1, 5]) == (false, true, false, false, Int[], [3], false)
        @test SampleProgram.list_command_words("b", ["c d", "e"]) == ["sh", "-c", "b", "a/b.txt", "two words", "-x=1,2", "c d", "e", string("b", Char(96))]
    end
    @testset "values that change their type" begin
        @test SampleProgram.count_steps_to([4, 5, 6], 6) == 2 && SampleProgram.count_steps_to([4, 5, 6], 7) == 3
        names, paths = Any["a"], [[1]]
        @test SampleProgram.replace_first_path!(names, paths, Any[(:a, [3]), (:b, [1, 2])]) == 3 && names == Any[:b] && paths == [[1, 2]]
        @test SampleProgram.make_width_row([3, 4], true).widths == [3, 4] && SampleProgram.make_width_row([3, 4], false).count == 0
        @test SampleProgram.find_open_places([2, 0]) == Any[(2, 3), nothing]
        @test SampleProgram.list_grid_places(3) == [(2, 1), (3, 1), (3, 2)]
        @test SampleProgram.count_known_places(["a", "b"], [2.0], Any[nothing, (1.0, 2.0)]) == 1 && SampleProgram.count_known_places(["a"], [2.0], Any[nothing]) == 0
    end
    @testset "a check of an exception" begin
        row = SampleProgram.FixedRow([4, 5])
        # Leia knows the types of these calls and refuses them, so the values get an open type.
        @test_throws MethodError push!(row, 3)
        @test_throws MethodError row[1] = 3
        @test_throws MethodError SampleProgram.count_row([4, 5])
        @test_throws MethodError SampleProgram.count_row([4, 5]; start = 1)
        @test_throws UndefKeywordError SampleProgram.add_named(second = 2)
        @test_throws UndefKeywordError SampleProgram.add_named()
        @test SampleProgram.try_additions(4) == (5, "UndefKeywordError")
        @test SampleProgram.count_row_marks(true) == 3 && SampleProgram.count_row_marks(false) == 5
        @test SampleProgram.list_edge_names() === ("left", "right")
        @test SampleProgram.has_line_break("ab\ncd", 2, 4) && !SampleProgram.has_line_break("ab\ncd", 1, 2)
        # The other side of a check can be the exception itself, or a regular expression for its text.
        @test_throws KeyError(:b) Dict(:a => 1)[:b]
        @test_throws DimensionMismatch("the sides differ") throw(DimensionMismatch("the sides differ"))
        @test_throws r"^no m.rker" SampleProgram.name_marker(:line)
    end
    @testset "a function in a variable and an open work" begin
        join = SampleProgram.join_marked
        @test join("a", "b"; mark = "-") == "a-b" && join("a", "b") == "a b"
        @test SampleProgram.fetch_any_work(@async 5) == 5 && SampleProgram.fetch_any_work(SampleProgram.CountedWork([1, 1])) == 2
        @test SampleProgram.list_first_numbers(3) == (1, 2, 3)
        named = NamedTuple{(:width, :name), Tuple{Float64, String}}((1, "a"))
        @test named.width === 1.0 && named.name == "a"
    end
    @testset "a local name of a type, a hidden function, bytes and pairs" begin
        @test map(SampleProgram.count_join_names, Any[:a, "a", "a" => "b", ["a", "b"], Symbol[]]) == [1, 1, 1, 2, 0]
        @test SampleProgram.is_tag_of_value(3) && SampleProgram.sum_side_steps(Box(4), [1, 2]) == 5 + 4
        @test SampleProgram.list_value_bytes("aé") == UInt8[0x61, 0xc3, 0xa9] && SampleProgram.list_value_bytes([1, 2]) == UInt8[0x01, 0x02]
        options = SampleProgram.list_tag_options("a", 2)
        @test length(options) == 2 && options[2].first === :count && options[2].second === 2
        @test SampleProgram.list_mark_places([4, 5]) == [41, 7, 8, 52, 5, 2]
        @test SampleProgram.list_other_items([5, 6, 7, 8, 9], 1, 5) == [5, 7, 8, 9] && SampleProgram.list_other_items([5, 6, 7, 8, 9], 1, 0) == [5, 7, 8]
        @test SampleProgram.double_parts((1, (a = 2, b = "c"))) === (2, (a = 4, b = "c")) && SampleProgram.double_parts((;)) === (;)
        @test SampleProgram.list_filled_values(Any["a", "bc"], [Box(3), Box(4)]) == (3, [3, 4])
        @test SampleProgram.find_first_present(item -> item > 1 ? item : nothing, [1, 2, 3]) == 2 && SampleProgram.find_first_present(item -> nothing, [1]) == "none"
        @test SampleProgram.take_outer_values((1, "a", :b)) === (1, :b) && SampleProgram.take_outer_values([4, 5, 6]) == [4, 6]
        @test SampleProgram.list_named_results(3) == ["near3", "far6"]
        @test SampleProgram.make_named_side(:middle, 5) == ((middle = 5,), "1 5 2")
        @test SampleProgram.find_both_ends(Any[2, 1.5, 3]) == (1.5, 3) && SampleProgram.find_both_ends(Any[4, 2, 3]) == (2, 4)
        @test SampleProgram.list_half_steps(3) == [0.5, 1.5, 2.5] && SampleProgram.list_half_steps(0) == Float64[]
        @test SampleProgram.list_named_kinds(Any[2, "a"]) == [(size = 2, kind = :whole), (size = "a", kind = :other)] && isempty(SampleProgram.list_named_kinds(Any[]))
        @test SampleProgram.describe_fault(() -> 3, "work") == 3 && SampleProgram.describe_fault(() -> error("no size"), "work") == "work: no size somewhere"
        @test SampleProgram.list_parts_of(Any[1, "a", 2], Int, false) == [1, 2] && SampleProgram.list_parts_of(3, Int, false) == [3] && SampleProgram.list_parts_of("a", String, true) == ["a", "a"]
        @test SampleProgram.choose_kind(:box) === Box && SampleProgram.choose_kind(:near) == "near"
        @test SampleProgram.read_lost_name(1) == 1 && SampleProgram.call_lost_name(2) == 2
        @test_throws UndefVarError SampleProgram.read_lost_name(3)
        @test_throws UndefVarError SampleProgram.call_lost_name(3)
        @test SampleProgram.get_own_mark() == "NEAR" && SampleProgram.count_code_steps() == 10 + 2 + 3
        near, far = [1], [1]
        @test SampleProgram.find_own_size(near, far, far) == 2 && SampleProgram.find_own_size(near, far, [1]) == 0
        @test SampleProgram.count_own_sizes(near, far, near) == 2 && SampleProgram.count_own_sizes(near, far, far) == 3
        @test SampleProgram.make_size_tables(2, 5) == (Any["near" 2; "far" 5], [2 6], [2.0 -5.0; 5.0 0.0])
        @test SampleProgram.press_keys("d") == ["ab", "dcc", "abbb"] && SampleProgram.change_two_ways([1, 2]) == ([2, 4], [2, 3])
        @test SampleProgram.count_after_change(Dict("old" => 2)) == 2
        @test SampleProgram.count_grouped_rows([SampleProgram.FixedRow([1]), SampleProgram.FixedRow([2])]) == (2, 1, 3, 0)
        @test SampleProgram.have_one_family(SampleProgram.PlainTag(1), SampleProgram.PlainTag("a")) && !SampleProgram.have_one_family(1, "a")
        @test SampleProgram.find_passed_tests(0) == ["none", "digit"] && SampleProgram.find_passed_tests(12) == ["large"]
        @test SampleProgram.get_compared_value(<(3)) == 3 && SampleProgram.get_compared_value(sqrt) === nothing
        calls = Int[]
        @test SampleProgram.read_both_ends(() -> (push!(calls, 1); [3, 4, 5])) == [3, 5] && calls == [1]
        @test SampleProgram.count_word("ab", "abcab") == 2 && SampleProgram.count_word("c", "ab") == 0
    end
    @testset "a type parameter outside of its limit" begin
        @test_throws TypeError SampleProgram.keep_shape(3)
    end
    @testset "a closure takes any number of arguments, a local function takes a type, and a call with a point takes keywords" begin
        @test SampleProgram.count_given_values(call -> call(1, "a", :b)) === (3, :b) && SampleProgram.count_given_values(call -> call(7)) === (1, 7)
        @test isequal(SampleProgram.list_items_of_kinds(Any[1, "a", 2, :b]), ([1, 2], ["a"], 4))
        @test SampleProgram.are_near([1.0, 2.0], [1.05, 2.0], () -> 0.1) && !SampleProgram.are_near([1.0, 2.0], [1.05, 2.0], () -> 0.01)
        @test SampleProgram.have_small_sums([1, 2], 6) === (true, 0) && SampleProgram.have_small_sums([1, 2], 4) === (false, 3)
        limits = Float64[]
        @test SampleProgram.are_near((1.0, 2.0), (1.0, 2.0), () -> (push!(limits, 0.1); 0.1)) && limits == [0.1]
    end
    @testset "the lines of a file" begin
        @test map(SampleProgram.count_file_lines, ["", "a", "a\n", "a\n\nb"]) == [0, 1, 1, 3]
    end
    @testset "random numbers" begin
        @test SampleProgram.measure_normal_numbers(2000) == (2000, true, true)
        is_share, are_places, name = SampleProgram.pick_names(["a", "b"], 5)
        @test is_share && are_places && name in ("a", "b")
    end
    @testset "the lines of the log" begin
        @test (@test_logs (:warn, "a number is too large") SampleProgram.keep_limit(7, 5)) == 5
        @test (@test_logs SampleProgram.keep_limit(3, 5)) == 3
        @test (@test_logs (:warn, r"too large") match_mode = :any (SampleProgram.log_steps(1); SampleProgram.keep_limit(7, 5))) == 5
        @test (@test_logs min_level = Base.CoreLogging.Error SampleProgram.keep_limit(7, 5)) == 5
        calls = Int[]
        logger = Test.TestLogger()
        @test SampleProgram.list_log_lines(() -> (SampleProgram.keep_limit(7, 5, calls); SampleProgram.log_steps(4); SampleProgram.log_without_place("lost")), logger) ==
              ["Warn a number is too large somewhere", "Info step 1 somewhere", "Info step 2 somewhere", "Error lost nowhere"]
        @test logger.logs[1].kwargs[:twice] == 14 && calls == [7]
        Base.CoreLogging.with_logger(() -> SampleProgram.keep_limit(7, 5, calls), Test.TestLogger(min_level = Base.CoreLogging.Error))
        @test calls == [7]
        output = IOBuffer()
        show(IOContext(output, :compact => true), SampleProgram.Slot(["a", "b"]))
        @test endswith(String(take!(output)), "Slot([\"a\", \"b\"])")   # the fields, as for a type without a `show` of its own
    end
    @testset "code as a value" begin
        code = SampleProgram.make_sum_code()
        @test code.head === :call && length(code.args) == 3
        @test SampleProgram.list_code_names(code) == ["sum", "+", "left", "get", ":size"]
        @test code == SampleProgram.make_sum_code() && hash(code) == hash(SampleProgram.make_sum_code()) && code != code.args[3]
        push!(code.args[3].args, :more)
        @test last(SampleProgram.list_code_names(code)) == "more" && code != SampleProgram.make_sum_code()
        method = SampleProgram.make_method_code(:run, Any[1, :right])
        @test method.head === :(=) && method.args[1] == :(run(value)) && last(method.args[2].args) == :(work(value, :size, 1, right))
        @test last(SampleProgram.make_method_code(:run, Any[]).args[2].args) == :(work(value, :size))
        @test SampleProgram.list_code_statements(4) == Any[:(left = 5), :(show(left))]
        one, other = SampleProgram.make_copy_code(:size), SampleProgram.make_copy_code(:size)
        @test one.head === :-> && last(one.args[2].args) === one.args[1] && one.args[1] !== other.args[1] && startswith(string(one.args[1]), "##size#")
        nested = SampleProgram.make_code_of_code(3)
        @test nested.args[1] === :(=>) && nested.args[3] === 3 && nested.args[2].args[1].args[3] == Expr(:$, :right)
        @test SampleProgram.is_stronger(:*, :+) && !SampleProgram.is_stronger(:+, :*) && !SampleProgram.is_stronger(:left, :+)
    end
    @testset "methods of functions of Julia that Leia does not have" begin
        inner = SampleProgram.CutBox(SampleProgram.Box(9), [1, 2]); outer = SampleProgram.CutBox(inner, [0])
        @test SampleProgram.count_directions(inner) == 1
        @test SampleProgram.describe_cut(outer) == (SampleProgram.Box(9), [[1], [2, 3]])
        @test last(SampleProgram.list_whole_boxes([outer, inner])) == SampleProgram.Box(9)
        @test SampleProgram.name_missing_whole(inner) == string(SampleProgram.Box(9)) && SampleProgram.name_missing_whole(3) == "MethodError"
    end
    @testset "small forms that packages use" begin
        cut = SampleProgram.CutBox(SampleProgram.Box(9), [1, 2])
        @test SampleProgram.sum_first_two([3, 4, 5]) == 7 && SampleProgram.count_line_ending() == (Sys.iswindows() ? 2 : 1)
        @test SampleProgram.add_numbers(2, 3) == 5 && SampleProgram.has_known_names() && SampleProgram.get_version_mark(4) == 4
        @test SampleProgram.get_old_width(cut.whole) == 9
        @test SampleProgram.move_cut(cut).places == [2, 3] && copy(cut).places == [1, 2] && copy(cut).places !== cut.places
    end
    @testset "each place of a table" begin
        table = SampleProgram.NumberTable([[1, 2], [3, 4], [5, 6]])
        @test table[2, 3] == 6 && SampleProgram.get_first_row(table) == [1, 3, 5]
        column = SampleProgram.get_last_column(table)
        @test column == [5, 6] && column !== table.columns[3]
        first_column = table.columns[1]
        @test SampleProgram.replace_first_column!(table, [7, 8]) === table && first_column == [7, 8]
        @test_throws DimensionMismatch SampleProgram.replace_first_column!(table, [7, 8, 9])
        @test [SampleProgram.name_rows(), SampleProgram.name_rows(1), SampleProgram.name_rows([1, 2])] == ["each row", "the first row", "some rows"]
        @test SampleProgram.sum_rows([4, 5, 6]) == 15 && SampleProgram.sum_rows([4, 5, 6], [1, 3]) == 10
    end
    @testset "a choice, a question about a type, and a number of a type" begin
        steps = Int[]
        @test SampleProgram.select_smaller(3, 2) === 2 && SampleProgram.select_smaller(2.5, 3) === 2.5
        @test SampleProgram.select_with_steps(steps, true) === 2 && SampleProgram.select_with_steps(steps, false) == "6" && steps == [1, 2, 3, 1, 2, 3]
        @test SampleProgram.takes_missing(Union{Int, Missing}[1]) && !SampleProgram.takes_missing([1])
        @test SampleProgram.has_whole_numbers(Number) && !SampleProgram.has_whole_numbers(String)
        @test SampleProgram.has_whole_numbers(Any[Int, Number], [1, 2]) && !SampleProgram.has_whole_numbers(Any[Int, Number], [2, 1])
        @test SampleProgram.get_unit([5, 6, 7]) === 1 && SampleProgram.get_unit([0.5]) === 1.0 && SampleProgram.get_next_number(1.5) === 2.5
    end
    @testset "a macro that refuses wrong code" begin
        @test SampleProgram.get_first_level() == 1
        @test_throws LoadError @eval SampleProgram.@level "high"
        @test_throws "needs a number" @macroexpand SampleProgram.@level "high"
        wrong = :(SampleProgram.@level high)
        @test_throws "needs a number" macroexpand(@__MODULE__, wrong)
        @testset "with a list" begin
            @test_throws ErrorException macroexpand(@__MODULE__, :(SampleProgram.@level [1]))
        end
    end
    @testset "a print with a format" begin
        note = SampleProgram.PrintedNote("tea")
        @test repr(note) == "note(tea)" && SampleProgram.print_for_person(note) == "a note: tea"
        @test SampleProgram.print_for_page(note) == "<p>a note: tea</p>"
        @test SampleProgram.print_for_model(note) == "a note: tea" && SampleProgram.print_for_model(:tea) == ":tea"
        @test SampleProgram.print_for_person("tea") == "\"tea\"" && SampleProgram.print_for_person((1, :two)) == "(1, :two)"
        @test SampleProgram.list_endings() == [".html", ".txt"]
    end
    @testset "calls that need another form" begin
        @test SampleProgram.add_each(1) == 1 && SampleProgram.add_each(1, 2, 3) == 6
        @test SampleProgram.join_each() == "row: " && SampleProgram.join_each("a", "b") == "row: ab"
        @test SampleProgram.write_with_hint("tea") == "tea"
        write_with_options(io, value) = print(io, value, " ", get(io, :limit, false), " ", get(io, :compact, false), " ", get(io, :color, false))
        @test SampleProgram.print_for_small_place(write_with_options, "tea") == "tea true true false"
        @test SampleProgram.apply_held(Ref{Any}(abs), -3) == 3 && SampleProgram.take_held_value(Ref{Any}("tea")) == "tea"
        @test SampleProgram.open_tin("tea") == 1
        @test_throws ArgumentError SampleProgram.open_tin("cup")
        @test_throws ErrorException SampleProgram.open_tin("sand")
    end
    @testset "a list type with a name" begin
        places = [1, 2]
        @test isempty(SampleProgram.make_no_places()) && SampleProgram.count_new_places(3) == 3
        @test SampleProgram.copy_places(places) == [1, 2] && SampleProgram.copy_places(places) !== places
    end
    @testset "copies, common values and the better method" begin
        boxes = [SampleProgram.Box(1), SampleProgram.Box(2)]
        copied = deepcopy(boxes)
        @test copied == boxes && copied !== boxes
        counter = SampleProgram.Counter(1, [3, 4])
        other = deepcopy(counter)
        push!(other.items, 5)
        @test counter.items == [3, 4] && other.items == [3, 4, 5]
        @test intersect((:open, :close), (:close, :value)) == [:close] && intersect([1, 2, 3], (3, 1)) == [1, 3]
        first_box::Any = boxes[1]; last_box::Any = boxes[2]
        @test SampleProgram.choose_box(first_box, last_box) == "two" && SampleProgram.choose_box(first_box) == "many"
        @test SampleProgram.get_facet(first_box, Val(:kind)) == "a box and a shape"
        @test supertype(UnionAll) !== UnionAll && supertype(supertype(UnionAll)) === Any
        @test SampleProgram.describe_crate(SampleProgram.make_crate(2), 3) == ((count = 3, size = 2, name = "crate"), (7, 4), "middle")
        @test SampleProgram.measure_boxes([first_box, first_box], 3) == 2 * first_box.width + 3 && SampleProgram.sum_lengths([2, 3]) == 7
        @test SampleProgram.check_width(first_box) === true && SampleProgram.check_name!(["a"], "b") === true && SampleProgram.check_name!(String[], "b") === false
        @test SampleProgram.describe_share(0.126) == "0.13" && SampleProgram.list_places_of((4, 5)) == [2, 3] && SampleProgram.list_places_of([4]) == [2]
        @test SampleProgram.collect_marks(["a", "b"]) == (["a", "b", "full", "y", "z", "end", "c", "c"], nothing, "marks: a") && SampleProgram.collect_marks(String[]) == (["y", "z", "end", "c", "c"], nothing, "marks: y")
        @test SampleProgram.join_marks((1, 2), 3) == (Any[1, 2, 3], (3, 1, 2), 2) && SampleProgram.join_marks([2, 1], 3) == (Any[2, 1, 3], (3, 2, 1), 2)
        @test SampleProgram.is_first_between(1, (2, 5), 3) && !SampleProgram.is_first_between(1, (4, 5), 3) && SampleProgram.make_first_test(1, 3)((2, 3)) && !SampleProgram.make_first_test(1, 3)((3, 3))
        @test SampleProgram.count_place_kinds() == 0 && length(SampleProgram.make_place_lists(2)) == 2 && SampleProgram.find_ticket_kind(SampleProgram.OpenTicket) == "open"
        @test SampleProgram.is_crate_type(SampleProgram.Box) && !SampleProgram.is_crate_type(Int)
        @test SampleProgram.walk_lengths(["a", "", "bc"], true) == 2 && SampleProgram.walk_lengths(["a", "", "bc"], false) == (3, [1, 2])
        @test SampleProgram.list_steps(2, 3, 5) == ([2, 4], true, 4) && SampleProgram.split_steps(55) == (3, 2, "0037", [55, 1, 2]) && SampleProgram.find_lonely_mark(:a)
        @test SampleProgram.is_no_address(C_NULL, Ptr{Cvoid}[])
        raised = SampleProgram.Counter(1, Int[]); marks = ["", ""]
        @test SampleProgram.raise_count!(raised, 2) == 3 && raised.count == 3 && SampleProgram.keep_items!(raised, [4]) == [4] && raised.items == [4]
        @test SampleProgram.mark_place!(marks, 2, "") == "none" && SampleProgram.mark_place!(marks, 1, "a") == "a" && marks == ["a", "none"]
        @test SampleProgram.sum_crates(SampleProgram.make_crates([1, 2])) == 3
        @test SampleProgram.count_bytes(Int32[1, 2], UInt64(9)) === Int32(4)
        @test SampleProgram.is_label_or_box(first_box) && SampleProgram.is_label_or_box(SampleProgram.make_crate(1)) && !SampleProgram.is_label_or_box("a")
        @test SampleProgram.find_crate_type(true) === SampleProgram.Label && SampleProgram.find_crate_type(false) === SampleProgram.Box
    end
    @testset "forms that stay as they are" begin
        marks = [("a", 2), ("bc", 2), ("d", 1)]
        @test SampleProgram.pair_marks(["a", "b"], [3, 4, 5]) == [("a", 3), ("b", 4)] && SampleProgram.name_first_places(["a", "b"]) == [1, 2]
        @test SampleProgram.find_same_mark(marks) == 2 && SampleProgram.find_same_mark(marks[1:1]) == 0 && SampleProgram.list_mark_counts(marks) == [2, 2, 1]
        @test SampleProgram.add_corners((1, 2), (3, 5)) == (4, 7) && SampleProgram.measure_corner((2, 3)) == 6 && SampleProgram.measure_corner((0, 3)) == 0
        @test SampleProgram.indent_mark(2) == "  \x1b[7m" && SampleProgram.is_mark_text("Marks") && !SampleProgram.is_mark_text("a mark")
        @test SampleProgram.name_mark("a", 2) === :a_2 && SampleProgram.check_mark(1, 2) == 1
        @test_throws ErrorException SampleProgram.check_mark(3, 2)
        @test SampleProgram.count_known_mark(:close) == 2 && SampleProgram.count_known_mark(:other) == 0
        @test SampleProgram.make_mark_words("a") == Dict{String, Any}("value" => "a", "size" => 2)
        box = SampleProgram.Box(4)
        @test :width in SampleProgram.list_field_names(box) && SampleProgram.find_wide_field(box) == 4 && SampleProgram.find_wide_field(1 => 2) === nothing
        @test map(SampleProgram.describe_absent, Any[nothing, missing, Union{}, 1]) == ["nothing", "missing", "no type", "a value"]
        @test SampleProgram.keep_known([1, nothing, 2]) == [1, 2] && SampleProgram.is_whole_range(:) && !SampleProgram.is_whole_range(1) && isempty(SampleProgram.make_empty_list())
        @test SampleProgram.add_unsigned(1, UInt(2)) === UInt(3) && SampleProgram.sort_marks(marks) == [("d", 1), ("a", 2), ("bc", 2)]
        @test SampleProgram.round_share(0.126, 2) == 0.13 && SampleProgram.find_place() == 1 && SampleProgram.find_place(; where = 2) == 2
        @test SampleProgram.print_short([1, 2]) == "[1, 2]" && SampleProgram.list_line_lengths("ab\n\nc") == [2, 0, 1]
        @test SampleProgram.is_place_in_text((2, 1), "ab") && !SampleProgram.is_place_in_text((3, 1), "ab")
        counts = Dict{String, Int}(); counter = SampleProgram.Counter(1, Int[])
        @test SampleProgram.set_mark_count!(counts, "a", 3) == 3 && counts == Dict("a" => 3)
        @test SampleProgram.raise_items!(counter, [1, 2]) == [2, 4] && counter.count == 4
        @test sprint(SampleProgram.write_mark_line, "a", "2") == "a:2\n" && SampleProgram.make_small_letters("AbC") == "abc"
        @test SampleProgram.list_all_parts(box) == Tuple(getfield(box, name) for name in fieldnames(typeof(box)))
        @test SampleProgram.count_marks_together(["a", "b"], [1, 2]) == [2, 2] && SampleProgram.give_one_always(["a"], [1]) == [1] && SampleProgram.count_all_marks(["a", "b"]) == 2
        @test SampleProgram.count_place_rows(Dict{Tuple, Int}((1, "a") => 1, () => 0)) == 2 && SampleProgram.find_mark_place("bottom") == 2 && SampleProgram.find_mark_place("a") == 0
        @test SampleProgram.sum_shares([1, 2]) === 3.0 && SampleProgram.find_last_count([4.0, 5.0]) === (5, 6) && SampleProgram.find_last_count([]) === (0, 1)
        @test SampleProgram.read_mark(SampleProgram.SideMark(Ref(1), 2)) === 2
    end
    @testset "a session" begin
        @test sprint(SampleProgram.print_shape_session) == SHAPE_SESSION_TEXT
    end

    @testset "definitions of a macro" begin
        @test SampleProgram.use_lamp() == (true, true, true, 9)
        @test SampleProgram.describe_lamp(SampleProgram.Lamp(SampleProgram.lamp_on)) == "the state is lamp_on, and not lamp_broken"
        @test SampleProgram.double_square(3) == 18
        @test SampleProgram.list_plans(4) == ["double 4 and 1", "versions of 6", "no versions"]
        @test (SampleProgram.get_lower_limit(), SampleProgram.get_upper_limit()) == (3, 8)
        @test SampleProgram.count_versions(3) == 4
    end
end

end # module
