# The rules of the sample program with connections. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "ConnectionProgram.jl"))
include(joinpath(@__DIR__, "ConnectionTest.jl"))

ProgramRules("the sample program with connections", @__DIR__, Module[ConnectionProgram], [joinpath(@__DIR__, "ConnectionProgram.jl")], path -> first(splitext(basename(path)));
    has_one_thread = true, parts = Dict("connections" => ProgramPart([:test_connections, :test_many_clients, :test_waiting_bytes, :test_addresses], Module[ConnectionTest], [joinpath(@__DIR__, "ConnectionTest.jl")])))
