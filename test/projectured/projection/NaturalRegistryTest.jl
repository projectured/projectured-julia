using ProjecturedKernel.DocumentModule: Document
using ProjecturedKernel.ProjectionModule: Projection
using ProjecturedKernel.ToolModule: collect_method_keys
using ProjecturedPlatform: NaturalModule
using ProjecturedPlatform.NaturalModule: get_natural_syntax_entries,
    make_natural_syntax_rows
using ProjecturedPlatform.StyleModule: Appearance

struct NaturalRegistryTestDocument <: Document end
struct NaturalRegistryTestOtherDocument <: Document end
struct NaturalRegistryTestProjection <: Projection
    name::Symbol
    appearance::Appearance
end

# The methods that `test_natural_registry` adds, for the keys of the test.
function _delete_natural_registry_test_methods()
    for key in (:natural_registry_test_a, :natural_registry_test_b)
        foreach(Base.delete_method, methods(make_natural_syntax_rows, Tuple{Val{key}}))
        foreach(Base.delete_method,
                methods(Core.kwcall, Tuple{Any, typeof(make_natural_syntax_rows), Val{key}}))
    end
end

"""
    test_natural_registry()

A syntax row is built by a method for the key of its domain, on every table build
with the `Appearance` that the build is given, so two editors get two projections,
each with the appearance of its editor. The rows come in the order of their keys,
whatever the order of the methods. The test removes its methods, so no test row
stays in the table.
"""
function test_natural_registry()
    saved = collect_method_keys(make_natural_syntax_rows)
    try
        # The method of the key `b` is made first, and its rows still come second.
        @eval NaturalModule.make_natural_syntax_rows(::Val{:natural_registry_test_b}; appearance) =
            Pair{Type,Any}[NaturalRegistryTestOtherDocument =>
                           NaturalRegistryTestProjection(:second, appearance)]
        @eval NaturalModule.make_natural_syntax_rows(::Val{:natural_registry_test_a}; appearance) =
            Pair{Type,Any}[NaturalRegistryTestDocument =>
                           NaturalRegistryTestProjection(:first, appearance)]
        test_types = (NaturalRegistryTestDocument, NaturalRegistryTestOtherDocument)
        rows_of(entries) = [e for e in entries if first(e) in test_types]
        entries_of(appearance) =
            Base.invokelatest(get_natural_syntax_entries; appearance = appearance)

        @testset "the rows come in the order of their keys" begin
            rows = rows_of(entries_of(Appearance()))
            @test first.(rows) == [NaturalRegistryTestDocument, NaturalRegistryTestOtherDocument]
            @test [last(row).name for row in rows] == [:first, :second]
        end

        @testset "each build gets its own row, with the appearance it is given" begin
            one, two = Appearance(), Appearance()
            first_row = last(first(rows_of(entries_of(one))))
            second_row = last(first(rows_of(entries_of(two))))
            @test first_row !== second_row
            @test first_row.appearance === one
            @test second_row.appearance === two
        end
    finally
        _delete_natural_registry_test_methods()
    end

    @testset "the test leaves the natural table as it found it" begin
        @test collect_method_keys(make_natural_syntax_rows) == saved
    end
end
