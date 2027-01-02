# The rules of a program with the server side of the package HTTP and with a small test of it. The last value of the file is the `ProgramRules`.

import HTTP
include(joinpath(@__DIR__, "HttpServerTest.jl"))
include(joinpath(@__DIR__, "ServerConstants.jl"))
include(joinpath(@__DIR__, "KnownGaps.jl"))

let packages = Module[only(package for package in values(Base.loaded_modules) if nameof(package) === name && pathof(package) !== nothing)
                      for name in (:URIs, :LoggingExtras, :ConcurrentUtilities, :SimpleBufferStream, :ExceptionUnwrapping, :HTTP)],
    second_julia = make_second_julia(packages)
    ProgramRules("the package HTTP", "/", packages, String[normpath(pathof(package)) for package in packages], path -> dirname(path); has_one_thread = true, branch = "http",
        replacements = ConverterModule.define_package_replacements!(packages), build_macros = [Symbol("@setup_workload"), Symbol("@compile_workload")],
        start_constants = list_server_constants(packages, second_julia), second_julia, known_gaps = list_known_gaps(packages),
        parts = Dict("server" => ProgramPart([:test_addresses, :test_queries, :test_client_parts, :test_log_levels, :test_server], Module[HttpServerTest], [joinpath(@__DIR__, "HttpServerTest.jl")]; stops = true)))
end
