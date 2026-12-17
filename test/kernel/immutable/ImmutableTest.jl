# `ImmutableModule` — the table, the list and the set that can not change.
#
# Confirms:
# - each reads as the collection of Julia that it stands for, and its types of
#   keys, values and items come from the items when the call names none;
# - a constructor copies its items, so a later write of the source changes no
#   read;
# - each function that writes throws a `MethodError`;
# - a function that makes a new collection from one gives a plain collection of
#   Julia.

using Test
using ProjecturedKernel.ImmutableModule

function test_immutable()
@testset "Immutable collections" begin

    @testset "a table reads as a Dict" begin
        table = ImmutableTable(:a => 1, :b => 2)
        @test table isa ImmutableTable{Symbol,Int}
        @test table isa AbstractDict{Symbol,Int}
        @test table[:b] == 2
        @test get(table, :c, 0) == 0
        @test get(() -> 9, table, :c) == 9
        @test haskey(table, :a) && !haskey(table, :c)
        @test_throws KeyError table[:c]
        @test sort(collect(keys(table))) == [:a, :b]
        @test sort(collect(values(table))) == [1, 2]
        @test length(table) == 2
        @test table == Dict(:a => 1, :b => 2)
        @test ImmutableTable{Symbol,Float64}(:a => 1) == Dict(:a => 1.0)
        @test ImmutableTable([:a => 1]) == Dict(:a => 1)
        @test isempty(ImmutableTable())
    end

    @testset "a table copies its entries and takes no write" begin
        source = Dict("x" => 1)
        table = ImmutableTable(source)
        source["x"] = 2
        @test table["x"] == 1
        @test_throws MethodError table["y"] = 3
        @test_throws MethodError push!(table, "y" => 3)
        @test_throws MethodError delete!(table, "x")
        @test_throws MethodError empty!(table)
        @test filter(entry -> last(entry) > 0, table) isa Dict{String,Int}
    end

    @testset "a list reads as a Vector" begin
        list = ImmutableList(["a", "b", "c"])
        @test list isa ImmutableList{String}
        @test list isa AbstractVector{String}
        @test list[2] == "b"
        @test list[2:3] == ["b", "c"]
        @test list[2:3] isa Vector{String}
        @test "c" in list && !("d" in list)
        @test length(list) == 3
        @test collect(list) == ["a", "b", "c"]
        @test ImmutableList(x for x in 1:2) == [1, 2]
        @test ImmutableList{Float64}([1, 2]) == [1.0, 2.0]
        @test isempty(ImmutableList{Int}())
        # A vector converts to a list, so a field of the type of a list takes it.
        converted = convert(ImmutableList{String}, ["a"])
        @test converted isa ImmutableList{String} && converted == ["a"]
        @test convert(ImmutableList{String}, list) === list
        @test NamedTuple{(:names,),Tuple{ImmutableList{String}}}((["a"],)).names isa
              ImmutableList{String}
    end

    @testset "a list copies its items and takes no write" begin
        source = [1, 2]
        list = ImmutableList(source)
        source[1] = 5
        @test list[1] == 1
        @test_throws Exception list[1] = 3
        @test_throws MethodError push!(list, 3)
        @test_throws MethodError empty!(list)
        @test map(x -> 2x, list) isa Vector{Int}
    end

    @testset "a set reads as a Set" begin
        set = ImmutableSet([:a, :b, :a])
        @test set isa ImmutableSet{Symbol}
        @test set isa AbstractSet{Symbol}
        @test :a in set && !(:c in set)
        @test length(set) == 2
        @test set == Set([:a, :b])
        @test issubset(ImmutableSet([:a]), set)
        @test isempty(ImmutableSet{Int}())
    end

    @testset "a set copies its items and takes no write" begin
        source = Set([1])
        set = ImmutableSet(source)
        push!(source, 2)
        @test !(2 in set)
        @test_throws MethodError push!(set, 2)
        @test_throws MethodError delete!(set, 1)
        @test_throws MethodError empty!(set)
        @test union(set, [2]) isa Set{Int}
    end
end
end
