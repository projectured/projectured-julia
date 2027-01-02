module UnionTest
using Test
using ..UnionProgram

function test_unions()
    @testset "a person with each part and with none" begin
        person = UnionProgram.read_person(Dict{String,Any}("name" => "Ann", "nickname" => "A", "age" => 5.0, "places" => Any["x", "y"]))
        @test person.name.text == "Ann" && person.nickname.text == "A" && person.age === 5 && person.places == ["x", "y"]
        person = UnionProgram.read_person(Dict{String,Any}("name" => "Ben"))
        @test person.name.text == "Ben" && person.nickname === nothing && person.age === nothing && person.places === nothing
    end
    @testset "a wrong value, and a union without a part" begin
        @test_throws ErrorException UnionProgram.read_person(Dict{String,Any}("name" => "Ben", "age" => "old"))
        @test UnionProgram.read_number(5) === 5 && UnionProgram.read_number(0.5) === 0.5
        @test_throws ErrorException UnionProgram.read_number("5")
        @test UnionProgram.read_key(nothing) == "no key" && UnionProgram.read_key(5) == "the key 5"
    end
    @testset "a type that only the run knows makes a value" begin
        values = Dict{String,Any}("text" => "hello")
        answers = [UnionProgram.read_answer(UnionProgram.Request(type), values) for type in (UnionProgram.Greeting, UnionProgram.Farewell, UnionProgram.Silence)]
        @test answers[1] isa UnionProgram.Greeting && answers[2] isa UnionProgram.Farewell && answers[2].values["text"] == "hello"
        @test answers[3] isa UnionProgram.Silence && isempty(answers[3].values)
        @test_throws ErrorException UnionProgram.read_answer(UnionProgram.Request(UnionProgram.Message), values)
    end
    @testset "a part with a limit" begin
        @test UnionProgram.name_parts() == ["0 or a", "b", "c", "no d"]
    end
end
end
