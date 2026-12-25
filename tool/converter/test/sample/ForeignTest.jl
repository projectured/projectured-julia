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
        @test ForeignProgram.count_bytes("aé") == 3 && ForeignProgram.count_signs("abc", 2) == ForeignProgram.count_signs("abc", Int8(2)) == 2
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
        @test ForeignProgram.get_address_parts(address) == (513, 3225419775, -8, 72057594071517439, -65536, Float32(reinterpret(Float32, 0xc03fffff)), false)
        @test ForeignProgram.get_address_parts(ForeignProgram.read_computer_address("0200::"))[7]
        card = ForeignProgram.read_card_address("1:2:3:4:5:ff")
        @test card.octets == (1, 2, 3, 4, 5, 255) && ForeignProgram.make_card_address(9).octets[1] == 9
        cards = [ForeignProgram.make_card_address(1), card]
        @test ForeignProgram.compare_cards(cards, cards) == 0 && ForeignProgram.compare_cards(cards, [card, card]) < 0
    end
end

"It reaches no call of C, so Giulia can keep its result."
test_without_foreign_calls() = @test ForeignProgram.NetworkAddress(1, 2, 3, 4).third_part == 3

end # module
