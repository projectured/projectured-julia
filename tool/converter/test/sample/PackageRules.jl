# The rules of the sample program with the forms of packages. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "PackageProgram.jl"))
include(joinpath(@__DIR__, "PackageTest.jl"))

# The answer to `applicable(tool.action, words, user)`. Julia has it without a method.
Core.eval(PackageProgram, Expr(:function, :takes_user))

ProgramRules("the sample program with the forms of packages", @__DIR__, Module[PackageProgram], [joinpath(@__DIR__, "PackageProgram.jl")], path -> first(splitext(basename(path)));
    has_one_thread = true, task_store_functions = [(PackageProgram, :answer_words), (PackageProgram, :answer_two_users)], method_questions = [MethodQuestion(PackageProgram, :takes_user, nothing, [nothing, nothing])], replacements = [joinpath(@__DIR__, "PackageReplacements.leia")],
    parts = Dict("packages" => ProgramPart([:test_limits, :test_own_names, :test_language_methods, :test_errors_and_tasks, :test_log_lines, :test_asked_functions, :test_struct_functions, :test_computed_types, :test_streams, :test_versions, :test_tickets, :test_one_test_and_events, :test_permits, :test_task_stores],
        Module[PackageTest], [joinpath(@__DIR__, "PackageTest.jl")])))
