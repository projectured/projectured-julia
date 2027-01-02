"The tests of the small program with methods whose code Julia makes for each type."
module GeneratedTest

using Test
using ..GeneratedProgram: GeneratedProgram, Options, Place, Page

test_code_for_types() = @testset "the code for the types of the rules" begin
    @test GeneratedProgram.get_field_names(Options) == ("depth", "has_lines")
    @test [GeneratedProgram.find_field(Options, name) for name in ("has_lines", "depth", "line")] == [2, 1, 0]
    list = GeneratedProgram.make_field_list(Options, Any[nothing, nothing])
    @test GeneratedProgram.set_field!(list, 2, true) && GeneratedProgram.set_field!(list, 1, 4)
    @test !GeneratedProgram.set_field!(list, 2, 4) && !GeneratedProgram.set_field!(list, 3, 4)
    @test list.values == [4, true] && list.count == 2
    @test GeneratedProgram.count_fields(Options(1, true)) == 2
end

test_named_types() = @testset "a method that names its types itself" begin
    @test GeneratedProgram.count_rounds(GeneratedProgram.ShortContext(4)) == 8 && GeneratedProgram.count_rounds(GeneratedProgram.LongContext(4)) == 20
    context = GeneratedProgram.ShortContext(3)
    @test GeneratedProgram.count_rounds(context) == 7 && context.state == 7
end

test_own_method() = @testset "a type with a method of its own" begin
    @test GeneratedProgram.get_field_names(Place) == ("line and column",)
end

"The name of the first field, or the text of the error that says that there is no code for the type."
function read_first_name(::Type{T}) where {T}
    return try
        GeneratedProgram.get_field_names(T)[1]
    catch problem
        problem isa ErrorException ? problem.msg : "another error"
    end
end

# Julia makes the code for each type. The program in Giulia stops with a message, and never gives a code of another type.
test_other_type() = @testset "a type that the rules do not name" begin
    @test read_first_name(Options) == "depth"
    @test read_first_name(Page) == "title" || startswith(read_first_name(Page), "neither the method nor `generated_types` in the rules of the program names this type")
end

end
