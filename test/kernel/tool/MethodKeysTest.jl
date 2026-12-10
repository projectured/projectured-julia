"""
The keys of a function that has a method for each part, as
`collect_method_keys` reads them from its methods.
"""

using Test
using ProjecturedKernel.ToolModule

# A table that parts fill: two parts add a method for a `Val` key and one for a
# type. A method for any key and a method for a string give no key.
module MethodKeysFixture
make_method_keys_entry(::Val{:second}) = 2
make_method_keys_entry(::Val{:first}) = 1
make_method_keys_entry(::Type{Int}) = 3
make_method_keys_entry(::Val{K}) where {K} = 0
make_method_keys_entry(text::String) = 4
make_no_keyed_entry(text::String) = text
end

function test_method_keys()
    @testset "collect_method_keys" begin
        entry = MethodKeysFixture.make_method_keys_entry
        @testset "a key for each keyed method, sorted by its text" begin
            @test collect_method_keys(entry) == Any[Int, :first, :second]
        end
        @testset "a function with no keyed method has no key" begin
            @test isempty(collect_method_keys(MethodKeysFixture.make_no_keyed_entry))
        end
        @testset "a method that a part adds later adds its key" begin
            part = Module(:MethodKeysPart)
            Core.eval(part, :(make_entry(::Val{:first}) = 1))
            @test collect_method_keys(Core.eval(part, :make_entry)) == Any[:first]
            Core.eval(part, :(make_entry(::Val{:second}) = 2))
            @test collect_method_keys(Core.eval(part, :make_entry)) == Any[:first, :second]
        end
    end
end
