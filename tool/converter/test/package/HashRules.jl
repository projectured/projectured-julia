# The rules of a small program with the packages SHA and Base64 of Julia. The last value of the file is the `ProgramRules`.

import Base64, SHA
include(joinpath(@__DIR__, "HashTest.jl"))

let packages = Module[SHA, Base64]
    ProgramRules("the packages SHA and Base64", "/", packages, String[pathof(package) for package in packages], path -> dirname(path); has_one_thread = true, branch = "hash",
        replacements = ConverterModule.define_package_replacements!(packages), start_constants = mapreduce(make_package_constants, vcat, packages),
        parts = Dict(name => ProgramPart([test], Module[HashTest], [joinpath(@__DIR__, "HashTest.jl")]; stops = true)
                     for (name, test) in ("sha256" => :test_hashes, "hmac" => :test_keyed_hashes, "others" => :test_other_hashes, "base64" => :test_base64)))
end
