"The tests of the small program that calls C. They run in both languages."
module ForeignTest

using Test
using ..ForeignProgram

function test_foreign_calls()
    @testset "numbers" begin
        @test ForeignProgram.compute_power(2, 3.0) == 8.0 && ForeignProgram.compute_power(2.0f0, Int32(3)) == 8.0
        @test ForeignProgram.split_number(40) == (0.625, 6) && ForeignProgram.split_number(0.5) == (0.5, 0)
        @test ForeignProgram.find_absolute(-3) == 3 && ForeignProgram.find_absolute(Int8(-4)) == 4 && ForeignProgram.find_absolute(-5.0) == 5
        @test_throws InexactError ForeignProgram.find_absolute(-5.5)
        @test ForeignProgram.draw_number(5) == ForeignProgram.draw_number(5)
    end

    @testset "a number as a Bool" begin
        @test ForeignProgram.is_letter("a") && !ForeignProgram.is_letter("1")
        @test_throws InexactError ForeignProgram.is_one(2)
        @test ForeignProgram.is_one(true) && ForeignProgram.HALF_COUNT == 16
    end

    @testset "texts" begin
        @test ForeignProgram.count_part_bytes(SubString("aéb", 1, 2)) == 3 && ForeignProgram.count_part_bytes("aéb") == 4
        @test ForeignProgram.count_bytes("aé") == 3 && ForeignProgram.count_signs("abc", 2) == ForeignProgram.count_signs("abc", Int8(2)) == 2
        @test ForeignProgram.count_letters("aé") == 3 && ForeignProgram.count_copied_letters("four") == 4
        @test ForeignProgram.describe_error(2) == "No such file or directory"
        @test ForeignProgram.read_unknown_setting()
    end

    @testset "addresses" begin
        @test ForeignProgram.write_address(ForeignProgram.NetworkAddress(127, 0, 1, 200)) == "127.0.1.200"
        @test ForeignProgram.compare_clocks()
        @test ForeignProgram.fill_bytes(4, 200) == [200, 200, 200, 1]
        @test ForeignProgram.use_memory() == (9, 3, 9, 0)
        @test ForeignProgram.copy_divisions([ForeignProgram.Division(1, 2), ForeignProgram.Division(3, 4)]) == 34
    end

    @testset "declarations" begin
        address = ForeignProgram.read_computer_address("fff8:102:0:1::ffff:ffff:3fc0")
        @test address.halves == (0xf8ff, 0x0201, 0x0000, 0x0100, 0x0000, 0xffff, 0xffff, 0xc03f)
        @test ForeignProgram.get_address_parts(address) == (513, 3225419775, -8, 72057594071611647, -65536, Float32(reinterpret(Float32, 0xc03fffff)), false)
        @test ForeignProgram.get_address_parts(ForeignProgram.read_computer_address("0200::"))[7]
        card = ForeignProgram.read_card_address("1:2:3:4:5:ff")
        @test card.octets == (1, 2, 3, 4, 5, 255) && ForeignProgram.make_card_address(9).octets[1] == 9
        cards = [ForeignProgram.make_card_address(1), card]
        @test ForeignProgram.compare_cards(cards, cards) == 0 && ForeignProgram.compare_cards(cards, [card, card]) < 0
    end
    @testset "the memory of a list" begin
        @test ForeignProgram.read_byte_parts(ForeignProgram.fill_places(16)) == (258, 0x8000000000010200, true)
        @test ForeignProgram.read_rows(3) == [1, 2, 3, 5, 6, 7]
    end
end

function test_process_state()
    @testset "constants that change" begin
        @test ForeignProgram.get_last_name() === nothing && ForeignProgram.count_call("a") == 1
        @test ForeignProgram.count_call("b") == 2 && ForeignProgram.get_last_name() == "b"
        ForeignProgram.forget_calls()
        @test ForeignProgram.count_call("c") == 1
        ForeignProgram.forget_calls()
        @test ForeignProgram.run_guarded(ForeignProgram.is_call_running) && !ForeignProgram.is_call_running()
        @test ForeignProgram.PROGRAM_FOLDER == "sample" && !ForeignProgram.IS_CHECKED
    end

    @testset "constants that the start computes" begin
        @test ForeignProgram.is_same_label_list() && ForeignProgram.get_corner_label(2) == "corner left"
        @test ForeignProgram.start_labels(3) == "corner right"
        @test ForeignProgram.is_same_key_list() && ForeignProgram.get_corner_key(6) == "right 2"
    end

    @testset "a list that the program fills" begin
        empty!(ForeignProgram.CORNER_VISITS)
        @test ForeignProgram.visit_corner!(1) == 1 && ForeignProgram.visit_corner!(3) == 2
        ForeignProgram.rename_visit!(2, "the last one")
        @test ForeignProgram.CORNER_VISITS == ["corner top", "the last one"]
    end

    @testset "the same list in another test" begin
        empty!(ForeignProgram.CORNER_VISITS)
        @test ForeignProgram.visit_corner!(2) == 1 && ForeignProgram.CORNER_VISITS == ["corner left"]
    end

    @testset "questions to Julia" begin
        @test ForeignProgram.measure_work(() -> 3) === (3, true, nothing) && !ForeignProgram.is_compiling() && !ForeignProgram.has_lost_package()
        @test ForeignProgram.name_grid_marks() == "left1 left2 right1 right2"
        @test ForeignProgram.name_system() == "Linux" && isdir(ForeignProgram.get_program_folder()) && isabspath(ForeignProgram.get_program_folder()) && ForeignProgram.count_workers() >= 1
    end

    @testset "assertions" begin
        @test ForeignProgram.check_size(3) == 3 && ForeignProgram.get_size_fault(0) == "the size is 0" && ForeignProgram.get_size_fault(200) == "too large: 200"
        @test_throws AssertionError ForeignProgram.check_size(-1)
    end

    @testset "round to digits" begin
        @test ForeignProgram.add_rounded(1000) == 3.845729913000007e7 && ~0x05 == 0xfa && ~7 == -8
        @test round(1.0e300; digits = 20) == 1.0e300 && round(2.5e-9; digits = 9) == 2.0e-9 && round(3.0; digits = 400) == 3.0
    end
end

function test_number_types()
    @testset "large numbers" begin
        @test 0xffffffffffffffff == ~UInt64(0) && 0x8000000000000000 == UInt64(1) << 63 && 0x7fffffffffffffff + 0x0000000000000001 == 0x8000000000000000
    end

    @testset "a file of C with an open type" begin
        @test ForeignProgram.write_letter_row("/dev/null", "tea") && ForeignProgram.write_letter_row("/dev/null", "")
    end

    @testset "texts of characters and bytes" begin
        @test ForeignProgram.name_key(Int32(97)) === :a && ForeignProgram.name_key(Int32(13)) === :other && Symbol('b') === :b
        @test ForeignProgram.make_text(3) == "abc" && ForeignProgram.make_text(0) == ""
    end

    @testset "tables that never change" begin
        @test ForeignProgram.get_corner_count(:square) == 4 && ForeignProgram.get_corner_count(:line) == 0 && ForeignProgram.count_all_corners() == 7
        @test ForeignProgram.get_known_count(:triangle) == 3 && length(ForeignProgram.CORNER_COUNTS) == 2 && ForeignProgram.CORNER_COUNTS isa AbstractDict
        @test_throws KeyError ForeignProgram.get_known_count(:line)
        @test ForeignProgram.add_side_places() == 26 && ForeignProgram.get_side_size(2) == 40
        @test [ForeignProgram.describe_size(size) for size in (1, 5)] == ["small", "more than 2"]
    end

    @testset "a table that only Julia computes" begin
        mark = ForeignProgram.get_level_mark(1)
        @test mark.share === 1 / 7 && mark.name == "low" && mark.place === (1, :level) && mark.before === nothing
        @test size(ForeignProgram.LEVEL_MARKS) == (2,) && ForeignProgram.get_level_mark(2).share === 6 / 7
    end

    @testset "small whole numbers" begin
        @test ForeignProgram.touch_pixels(-2.5, 7.2) === (Int32(-3), Int32(8), 0xffffffff)
        @test_throws InexactError ForeignProgram.touch_pixels(1.0e10, 7.2)
    end
end

"It reaches no call of C, so Giulia can keep its result."
test_without_foreign_calls() = @test ForeignProgram.NetworkAddress(1, 2, 3, 4).third_part == 3

end # module
