# The rules of the projectured editor for the converter. The last value of the file is the
# `ProgramRules`, which the file that includes it must have.
#
# The packages of the program are those that hold its code. The packages of the tests,
# the examples and the builds are not in the list. A part names those that its tests need.

const EDITOR_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
const EDITOR_PREFIX = "Projectured"
const LEAF_SUFFIXES = ("Test", "Example", "Repl", "Build")

"The names of the packages whose entry includes code of `source/`, with the kernel and the platform first."
function find_editor_packages()
    is_code(name) = startswith(name, EDITOR_PREFIX) && !any(suffix -> endswith(name, suffix), LEAF_SUFFIXES)
    names = filter(is_code, readdir(joinpath(EDITOR_ROOT, "package")))
    first_names = ["ProjecturedKernel", "ProjecturedPlatform"]
    return [first_names; filter(name -> !(name in first_names), names)]
end

for name in find_editor_packages()
    @eval import $(Symbol(name))
end

"The packages with the tests and the examples of the kernel."
const KERNEL_TEST_PACKAGES = ["ProjecturedKernelExample", "ProjecturedKernelTest"]

for name in KERNEL_TEST_PACKAGES
    @eval import $(Symbol(name))
end

# The declarations of the library SDL, which the backend of the window calls.
import SimpleDirectMediaLayer

# The tests of the methods that a key press runs. They are only for the converter, so they are in no package.
include(joinpath(@__DIR__, "EditorThinChainTest.jl"))

# The functions that the converter adds to the editor. Julia has them without a method.
for name in (:make_from_values, :make_typed_cell, :make_schema_type, :has_own_show)
    Core.eval(ProjecturedKernel.DocumentModule, Expr(:function, name))
end
for name in (:has_length, :has_index)
    Core.eval(ProjecturedKernel.SelectionModule, Expr(:function, name))
end

"The questions of the editor whether a function of Julia has a method for some values."
const EDITOR_METHOD_QUESTIONS = [
    MethodQuestion(ProjecturedKernel.DocumentModule, :has_own_show, show, [IO, nothing], Tuple{IO, Any}),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_length, length, [nothing]),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_index, getindex, [nothing, nothing])]

"""
The number of the type parameters of a document that its schema has. A copy keeps them, as `_apply_schema_parameters` of the
editor does. `make_schema_type` has a method for each document with such a parameter, so another one is an error here.
"""
function count_schema_parameters(type)
    documents = ProjecturedKernel.DocumentModule
    documents.get_document_family(type) === type && return 0        # a document without a schema
    count = length(Base.unwrap_unionall(type).parameters)
    type === documents.get_document_native_type(type) || (count -= fieldcount(type))
    lists, files = ProjecturedPlatform.CollectionModule, ProjecturedPlatform.SerializationModule
    count == 0 || type in (lists.CellVector, lists.MCellVector, files.File, files.MFile) ||
        error(type, " has a type parameter of its own, so `make_schema_type` in EditorReplacements.gl needs a method for it")
    return count
end

get_editor_modules(names) = Module[getglobal(Main, Symbol(name)) for name in names]
get_editor_entries(names) = String[joinpath(EDITOR_ROOT, "package", name, "src", string(name, ".jl")) for name in names]

"The parts of the editor that a run can take, by the tests that choose them."
const EDITOR_PARTS = Dict(
    # No test calls `make_smaller_graph`, but `compare-cell-graphs.jl` does.
    "cells" => ProgramPart(
        [:test_cell, :test_cell_example, :test_cell_fault_scope, :test_cell_writer_check, :test_untracked_cell, :test_cell_graph, :make_smaller_graph],
        get_editor_modules(KERNEL_TEST_PACKAGES), get_editor_entries(KERNEL_TEST_PACKAGES); julia_tests = [:test_cell_world_age]),
    "thin chain" => ProgramPart([:test_recorded_calls, :test_small_calls], [EditorThinChainTest], [joinpath(@__DIR__, "EditorThinChainTest.jl")]))

"""
The part of the report for a file: `kernel/cell` for `source/kernel/cell/ReactiveCell.jl`, `test/kernel/cell` for its
tests, and `declaration` for the package with the declarations of SDL.
"""
function find_editor_area(path::String)
    parts = splitpath(path)
    parts[1] == "declaration" && return "declaration"
    parts[1] in ("test", "example") && return joinpath(parts[1:end-1]...)
    parts[1] == "source" || return "package"
    return length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[2]
end

ProgramRules(
    "the projectured editor", EDITOR_ROOT, get_editor_modules(find_editor_packages()), get_editor_entries(find_editor_packages()), find_editor_area;
    branch = "editor", parts = EDITOR_PARTS, replacements = [joinpath(@__DIR__, "EditorReplacements.gl")],
    has_one_thread = true, # all tasks of a program run on one thread in Giulia
    session_function = :_print_walkthrough,
    method_lists = Dict("thin chain" => joinpath(@__DIR__, "EditorThinChain.txt")),
    foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
    type_functions = Function[ProjecturedKernel.DocumentModule._get_cell_layout_value_type],
    list_constructor = ListConstructor(ProjecturedKernel.DocumentModule, :make_from_values, ProjecturedKernel.DocumentModule.Document, count_schema_parameters),
    method_questions = EDITOR_METHOD_QUESTIONS,
    fixed_types = Type[ProjecturedKernel.ImmutableModule.ImmutableTable, ProjecturedKernel.ImmutableModule.ImmutableList, ProjecturedPlatform.StyleModule.TablePalette,
        Vector{ProjecturedKernel.GestureBindingModule.GestureBinding}],
    macro_questions = Function[ProjecturedKernel.DocumentModule.get_cell_layout_field_type, ProjecturedKernel.DocumentModule.is_collection_field_type])
