# The rules of the sample program that reads a module. The last value of the file is the `ProgramRules`.

include(joinpath(@__DIR__, "ModuleProgram.jl"))
include(joinpath(@__DIR__, "ModuleTest.jl"))

make_module_rules(; options...) = ProgramRules("the sample program that reads a module", @__DIR__, Module[ModuleProgram], [joinpath(@__DIR__, "ModuleProgram.jl")], path -> first(splitext(basename(path)));
    parts = Dict("modules" => ProgramPart([:test_modules], Module[ModuleTest], [joinpath(@__DIR__, "ModuleTest.jl")]; stops = true)), options...)

make_module_rules(; module_tables = Module[ModuleProgram.Shapes])
