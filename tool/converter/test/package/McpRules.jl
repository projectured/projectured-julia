# The rules of a program with the server side of the package ModelContextProtocol and with a small test of it. The last value of the file is the `ProgramRules`.
# The package must be the version that uses the package JSON.

import HTTP, JSON, ModelContextProtocol
include(joinpath(@__DIR__, "HttpServerTest.jl"))
include(joinpath(@__DIR__, "McpServerTest.jl"))
include(joinpath(@__DIR__, "ServerConstants.jl"))
include(joinpath(@__DIR__, "KnownGaps.jl"))

let packages = Module[only(package for package in values(Base.loaded_modules) if nameof(package) === name && pathof(package) !== nothing)
                      for name in (:URIs, :LoggingExtras, :ConcurrentUtilities, :SimpleBufferStream, :ExceptionUnwrapping, :StructUtils, :JSON, :OrderedCollections, :DataStructures, :HTTP, :ModelContextProtocol)],
    protocol = ModelContextProtocol, second_julia = make_second_julia(packages)
    replacements = ConverterModule.define_package_replacements!(packages)
    foreach(name -> Core.eval(protocol, Expr(:function, name)), (:has_items,))
    ProgramRules("the package ModelContextProtocol", "/", packages, String[normpath(pathof(package)) for package in packages], path -> dirname(path); has_one_thread = true, branch = "mcp",
        replacements, build_macros = [Symbol("@setup_workload"), Symbol("@compile_workload")],
        start_constants = list_server_constants(packages, second_julia), second_julia, known_gaps = list_known_gaps(packages),
        # Whether a function of a tool takes a second value, and whether its result has items.
        method_questions = [MethodQuestion(protocol, :takes_second_value, nothing, [nothing, nothing]), MethodQuestion(protocol, :has_items, iterate, [nothing])],
        # The loop of the server, the end of a request that it gave to another task, and the functions of the log, which any task can call.
        task_store_functions = [(protocol, name) for name in (:run_server_loop, :process_message, :handle_modern_request, :handle_message, :send_notification, :legacy_session_notification)],
        parts = Dict("session" => ProgramPart([:test_local_hosts, :test_session], Module[HttpServerTest, McpServerTest], [joinpath(@__DIR__, "HttpServerTest.jl"), joinpath(@__DIR__, "McpServerTest.jl")]; stops = true)))
end
