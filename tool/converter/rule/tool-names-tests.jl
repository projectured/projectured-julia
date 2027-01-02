# Tests the table of the names that the tools of the assistant answer from: each answer of the table must be the one that the tools give in Julia.
#
#     julia --startup-file=no --project=environment/all tool/converter/rule/tool-names-tests.jl
#
# The table has the packages that this file loads. The replacements of `ToolReplacements.leia` read it with the same functions.
# The tests are in a module, because Julia prints a type that `Main` imports without the name of its module.

module ToolNamesTest

using Test
import ProjecturedKernel, ProjecturedPlatform, ProjecturedConsole, ProjecturedJSON, ProjecturedPDF
include(joinpath(@__DIR__, "ToolNames.jl"))
using .ToolNames: find_tool_fields, find_tool_module, find_tool_name, has_tool_mark, list_tool_docstrings, list_tool_modules, list_tool_names
using ProjecturedKernel.ToolModule: ToolModule, ApiEntry, collect_marked_api, get_api_entry_bindings
using ProjecturedPlatform.DomainModule: is_domain_placeholder

const SURFACE_MODULES = ToolModule._collect_surface_modules()

"The docstrings as the table gives them: a signature is a text, and it is empty for the docstring of the generic function."
get_table_docstrings(docs) = Pair{String, String}[(signature === Union{} ? "" : string(signature)) => text for (signature, text) in docs]

"The names that the table offers for the marks `marks`, by their modules."
function find_offered_names(marks::String)
    found = Dict{Symbol, Vector{Symbol}}()
    for row in list_tool_modules()
        names = Symbol[name for (name, value) in list_tool_names(row.name) if any(mark -> has_tool_mark(value, mark), marks)]
        isempty(names) || (found[row.name] = names)
    end
    return found
end

@testset "the table of the names for the tools" begin
    @testset "the modules" begin
        rows = list_tool_modules()
        @test [row.bound_name => row.name for row in rows if row.kind == "surface"] == [name => nameof(owner) for (name, owner) in SURFACE_MODULES]
        @test [row.name for row in rows if row.kind == "package"] == nameof.(ToolModule._collect_surface_packages())
        @test allunique(row.name for row in rows)
        @test find_tool_module(:NoSuchModule) === nothing && isempty(list_tool_names(:NoSuchModule)) && find_tool_name(:NoSuchModule, :ToolSet) === nothing
        @test all(((_, owner),) -> list_tool_docstrings(find_tool_module(nameof(owner))) ==
            get_table_docstrings(ToolModule._collect_binding_docs(parentmodule(owner), nameof(owner))), SURFACE_MODULES)
    end
    @testset "the names of each module" begin
        wrong = String[]
        for (_, owner) in SURFACE_MODULES
            rows = list_tool_names(nameof(owner))
            exported = Symbol[name for (name, value) in rows if has_tool_mark(value, 'e')]
            types = Symbol[name for (name, value) in rows if has_tool_mark(value, 's') && !has_tool_mark(value, 'c')]
            sort(exported) == sort(first.(get_api_entry_bindings(ApiEntry(owner, nothing)))) || push!(wrong, "the exported names of $owner")
            types == first.(ToolModule._api_types(ApiEntry[], owner)) || push!(wrong, "the types of $owner")
        end
        @test wrong == String[]
        @test find_tool_name(:ToolModule, :no_such_name) === nothing
    end
    @testset "each name" begin
        wrong, values = String[], Dict{Tuple{Symbol, Symbol}, Any}()
        for (_, owner) in SURFACE_MODULES, (name, row) in list_tool_names(nameof(owner))
            has_tool_mark(row, 'e') || continue
            value, found = getfield(owner, name), find_tool_name(nameof(owner), name)
            found == row || push!(wrong, "the row of $owner.$name")
            (has_tool_mark(row, 't'), has_tool_mark(row, 'f')) == (value isa Type, value isa Function) || push!(wrong, "the kind of $owner.$name")
            list_tool_docstrings(row) == get_table_docstrings(ToolNames.collect_docstrings(owner, name, value)) || push!(wrong, "the docstrings of $owner.$name")
            get!(values, (row.module_name, row.name), value) === value || push!(wrong, "the home of $owner.$name has another value")
        end
        @test wrong == String[]
        # A name that a module takes from another one has the row of its value.
        @test allunique(objectid(value) for value in Base.values(values) if value isa Function)
    end
    @testset "the fields of a type with no docstring" begin
        texts = Tuple{String, String}[]
        for (bound_name, owner) in SURFACE_MODULES, (name, _) in ToolModule._api_types(ApiEntry[], owner)
            fields = find_tool_fields(find_tool_name(nameof(owner), name))
            isempty(fields) || push!(texts, ("# $name\n\n## Fields\n$fields", ToolModule.read_type_documentation(String(bound_name), String(name))))
        end
        @test !isempty(texts) && all(((given, expected),) -> given == expected, texts)
    end
    @testset "the names that the marks offer" begin
        get_names(api) = Dict{Symbol, Vector{Symbol}}(nameof(entry.module_) => first.(entry.names) for entry in api)
        @test find_offered_names("ap") == get_names(collect_marked_api())
        @test find_offered_names("a") == get_names(collect_marked_api(; exclude = is_domain_placeholder))
    end
end

end # module
