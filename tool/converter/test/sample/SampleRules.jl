# The rules of the sample program for the converter. The last value of the file is the
# `ProgramRules`, which the file that includes it must have.

include(joinpath(@__DIR__, "SampleProgram.jl"))
include(joinpath(@__DIR__, "SampleTest.jl"))

"The rules for the sample program with its files in the folder `root`."
make_sample_rules(root::String; has_one_thread = false) = ProgramRules("the sample program", root, Module[SampleProgram],
    [joinpath(root, "SampleProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("boxes" => ProgramPart([:test_boxes, :test_labels, :test_library], Module[SampleTest], [joinpath(root, "SampleTest.jl")]; julia_tests = [:test_other]),
        "forms" => ProgramPart([:test_forms], Module[SampleTest], [joinpath(root, "SampleTest.jl")])),
    replacements = [joinpath(root, "SampleReplacements.gl")], has_one_thread, session_function = :print_session,
    method_lists = Dict("two boxes" => joinpath(root, "SampleList.txt")), type_functions = Function[SampleProgram.get_stored_type])

make_sample_rules(@__DIR__)
