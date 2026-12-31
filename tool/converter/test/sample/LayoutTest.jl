"The test of the small program that calls the type that a function gives. It runs in both languages. Each set names the form of the converter that it covers."
module LayoutTest

using Test
using ..LayoutProgram

function test_layouts()
    @testset "a call of the type that a function gives" begin
        plain, draft = LayoutProgram.PlainLayout(), LayoutProgram.DraftLayout()
        @test LayoutProgram.describe(LayoutProgram.make_memo(plain, "b")) == "note b" && LayoutProgram.describe(LayoutProgram.make_memo(draft, "b")) == "draft b"
    end

    @testset "a call of the type that a variable holds" begin
        plain, draft = LayoutProgram.PlainLayout(), LayoutProgram.DraftLayout()
        @test LayoutProgram.describe(LayoutProgram.make_held_memo(plain, "f")) == "note f" && LayoutProgram.describe(LayoutProgram.make_held_memo(draft, "f")) == "draft f"
        @test LayoutProgram.describe(LayoutProgram.make_memo_or_card(draft, "g", true)) == "card g" && LayoutProgram.describe(LayoutProgram.make_memo_or_card(draft, "h", false)) == "draft h"
        @test LayoutProgram.describe(LayoutProgram.make_known_memo("l")) == "note l"
    end

    @testset "a variable that holds a type or a function" begin
        @test LayoutProgram.describe(LayoutProgram.read_or_make("", "m")) == "card m" && LayoutProgram.read_or_make("upper", "n") == "N"
    end

    @testset "names for the values of a type that a function gives" begin
        plain, draft = LayoutProgram.PlainLayout(), LayoutProgram.DraftLayout()
        @test LayoutProgram.describe(LayoutProgram.make_row(plain, "i")) == "row i 3" && LayoutProgram.describe(LayoutProgram.make_row(draft, "i")) == "draft of a row i 3"
        # The default of the struct gives the value that has no name in the call.
        @test LayoutProgram.describe(LayoutProgram.make_held_row(plain, "j")) == "row j 1" && LayoutProgram.describe(LayoutProgram.make_held_row(draft, "j")) == "draft of a row j 2"
    end

    @testset "the name of a type in Julia" begin
        @test LayoutProgram.name_type_of(LayoutProgram.Seal("o")) == "Seal" && LayoutProgram.name_type_of(LayoutProgram.Old.Seal(1)) == "Seal"
    end

    @testset "the parts of a tuple in the head of a method" begin
        @test LayoutProgram.find_end((nothing, "a")) == "a" && LayoutProgram.find_end((1, 2)) == 3
        places = Any[(nothing, "a"), (1, 2), (1, "a"), (nothing, 2, 3), "a"]
        @test Any[LayoutProgram.find_end(place) for place in places] == Any["a", 3, 0, 0, 0]
    end

    @testset "all forms, with records of an open type" begin
        answer = "card a, note b, page c, note f, card g, note h, row i 3, row j 1, draft b, draft of a page c, draft f, card g, draft h, draft of a row i 3, " *
            "draft of a row j 2, note l, card m, E, N, Seal, Seal, Card"
        @test LayoutProgram.write_layouts() == answer
    end

    # Giulia does not have the type `Type{<:Record}` yet, so this set waits there.
    @testset "a type that only the run knows" begin
        @test LayoutProgram.describe(LayoutProgram.make_open(Type[LayoutProgram.Note], "d")) == "note d"
        @test LayoutProgram.describe(LayoutProgram.make_held_open(Type[LayoutProgram.Note], "k")) == "note k"
    end

    # The print of Giulia does not read the option `:compact` yet and writes all digits, so this set waits there.
    @testset "the short text of a number" begin
        @test LayoutProgram.write_short_text(1 / 3) == "0.333333" && LayoutProgram.write_short_text([1 / 3]) == "[0.333333]"
    end
end

end
