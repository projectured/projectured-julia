# The rules of the program with the tests of the adapter to an agent, which speaks the Agent Client Protocol. The last value of the file is the `ProgramRules`.
# `SuiteRules.jl` says what such a program is. The tests need no real agent: most of them talk to a fake agent in the same process, and the others start a small
# child process in plain Julia.

import ProjecturedKernel, ProjecturedACP, ProjecturedKernelExample, ProjecturedKernelTest, ProjecturedACPTest
include(joinpath(@__DIR__, "SuiteRules.jl"))

# The types of the requests that the handler of the editor answers, which the replacement of `_is_request_served` lists with `TYPE_NAMES`.
Core.eval(ProjecturedACP.AcpModule, Expr(:function, :find_agent_program))
Core.eval(ProjecturedACP.AcpModule.ACP, :(list_served_requests(handler::Type) =
    [fieldtype(method.sig, 3) for method in methods(answer_request) if fieldtype(method.sig, 2) === handler && fieldtype(method.sig, 3) <: ProtocolObject]))

let packages = Module[only(package for package in values(Base.loaded_modules) if nameof(package) === name && pathof(package) !== nothing) for name in (:StructUtils, :JSON, :AgentClientProtocol)]
    make_suite_rules(make_kernel_rules, "acp", ProjecturedACPTest.test_acp, ["ProjecturedKernel", "ProjecturedACP"], ["ProjecturedKernelExample", "ProjecturedKernelTest", "ProjecturedACPTest"];
        replacements = ["EditorReplacements.leia", "KernelReplacements.leia", "ModuleTableReplacements.leia", "AgentReplacements.leia", "AgentTestReplacements.leia", ConverterModule.define_package_replacements!(packages)...],
        helpers = [package => normpath(pathof(package)) for package in packages],
        # The guard of the layers reads the source files as Julia code.
        julia_tests = [:test_acp_layering],
        # The answers of the fake agent have a computed value. No test changes them.
        test_constants = [ProjecturedACPTest => (:FAKE_INITIALIZE_RESULT, :FAKE_CONFIG_OPTIONS)],
        # The tables of the variants of a message, and the version that the client says to the agent.
        fixed_types = Type[Dict{String, DataType}, Vector{Pair{DataType, Vector{String}}}, VersionNumber],
        # They read the methods of a function, which Leia can not do.
        list_functions = Function[ProjecturedKernel.ToolModule.collect_method_keys, ProjecturedKernel.LlmModule.get_llm_backend_names,
            ProjecturedKernel.AgentModule._collect_val_kinds, ProjecturedKernel.EditorModule.collect_backend_types])
end
