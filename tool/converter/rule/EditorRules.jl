# The rules of the projectured editor for the converter. The last value of the file is the
# `ProgramRules`, which the file that includes it must have.
#
# The packages of the program are those that hold its code. The packages of the tests,
# the examples and the builds are not in the list. A part names those that its tests need. The
# list also has no package without code of `source/`, such as the one of the measurements.

import ProjecturedKernel, ProjecturedPlatform
include(joinpath(@__DIR__, "EditorSettings.jl"))

const EDITOR_PREFIX = "Projectured"
const LEAF_SUFFIXES = ("Test", "Example", "Repl", "Build")

"The names of the packages whose entry includes code of `source/`, with the kernel and the platform first."
function find_editor_packages()
    is_code(name) = startswith(name, EDITOR_PREFIX) && !any(suffix -> endswith(name, suffix), LEAF_SUFFIXES) &&
        includes_file_of(only(get_editor_entries([name])), joinpath(EDITOR_ROOT, "source"))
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

# The tests of the methods that a key press runs. They are only for the converter, so they are in no package.
include(joinpath(@__DIR__, "EditorThinChainTest.jl"))
include(joinpath(@__DIR__, "EditorKeyPress.jl"))

"The parts of the editor that a run can take, by the tests that choose them."
const EDITOR_PARTS = Dict(
    # No test calls `make_smaller_graph`, but `compare-cell-graphs.jl` does.
    "cells" => ProgramPart(
        [:test_cell, :test_cell_example, :test_cell_fault_scope, :test_cell_writer_check, :test_untracked_cell, :test_cell_graph, :make_smaller_graph],
        get_editor_modules(KERNEL_TEST_PACKAGES), get_editor_entries(KERNEL_TEST_PACKAGES); julia_tests = [:test_cell_world_age], must_run = true),
    # The recorded calls of the methods of a key press, and a whole key press with its two draws. A method that Giulia does not
    # take yet only stops here, and these tests call none of them.
    "thin chain" => ProgramPart([:test_recorded_calls, :test_small_calls], [EditorThinChainTest], [joinpath(@__DIR__, "EditorThinChainTest.jl")]; stops = true, must_run = true),
    "key press" => ProgramPart([:test_key_press], [EditorKeyPress], [joinpath(@__DIR__, "EditorKeyPress.jl")]; stops = true, must_run = true))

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

make_editor_rules(
    "the projectured editor", get_editor_modules(find_editor_packages()), get_editor_entries(find_editor_packages()), find_editor_area;
    branch = "editor", parts = EDITOR_PARTS, replacements = ["EditorReplacements.gl"],
    session_function = :_print_walkthrough,
    # One process of Giulia can have 4 GB. The first check of the whole editor, 36,022 definitions, needs more.
    whole_program_limit = "needs more memory than Giulia has",
    method_lists = Dict("thin chain" => joinpath(@__DIR__, "EditorThinChain.txt")))
