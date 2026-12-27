# The rules of the sample program for the converter. The last value of the file is the
# `ProgramRules`, which the file that includes it must have.

include(joinpath(@__DIR__, "SampleProgram.jl"))
include(joinpath(@__DIR__, "SampleTest.jl"))

# The functions that the converter adds to the program. Julia has them without a method.
for name in (:make_from_list, :make_typed_holder, :has_length, :has_index, :has_text_of_type, :has_own_show)
    Core.eval(SampleProgram, Expr(:function, name))
end

"The number of the type parameters of a record that no field has as its type."
count_record_parameters(type) = max(0, length(Base.unwrap_unionall(type).parameters) - fieldcount(type))

"The rules for the sample program with its files in the folder `root`."
make_sample_rules(root::String; has_one_thread = false) = ProgramRules("the sample program", root, Module[SampleProgram],
    [joinpath(root, "SampleProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("boxes" => ProgramPart([:test_boxes, :test_labels, :test_library], Module[SampleTest], [joinpath(root, "SampleTest.jl")]; julia_tests = [:test_other]),
        "forms" => ProgramPart([:test_forms], Module[SampleTest], [joinpath(root, "SampleTest.jl")])),
    replacements = [joinpath(root, "SampleReplacements.gl")], has_one_thread, session_function = :print_session, fixed_types = Type[SampleProgram.BoxMove, Vector{SampleProgram.SideName}],
    method_lists = Dict("two boxes" => joinpath(root, "SampleList.txt")), type_functions = Function[SampleProgram.get_stored_type], list_functions = Function[SampleProgram.list_method_names, SampleProgram.list_known_signs],
    list_constructor = ListConstructor(SampleProgram, :make_from_list, SampleProgram.Record, count_record_parameters),
    method_questions = [MethodQuestion(SampleProgram, :has_length, length, [nothing]), MethodQuestion(SampleProgram, :has_index, getindex, [nothing, nothing]),
        MethodQuestion(SampleProgram, :has_text_of_type, SampleProgram.get_type_text, [nothing]), MethodQuestion(SampleProgram, :has_own_show, show, [IO, nothing], Tuple{IO, Any})],
    macro_questions = Function[SampleProgram.get_sign_text], build_macros = [Symbol("@build_ahead")])

make_sample_rules(@__DIR__)
