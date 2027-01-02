# The rules of a program with the packages JSON and StructUtils and with the tests of JSON. The last value of the file is the `ProgramRules`.
#
# The test files of the package become a module in the folder `PACKAGE_TEST_FOLDER`, which the file that includes this one defines.

import JSON
import JSON.StructUtils
include(joinpath(@__DIR__, "PackageTestFile.jl"))
include(joinpath(@__DIR__, "JsonRecordTest.jl"))

const JSON_FOLDER = normpath(joinpath(dirname(pathof(JSON)), ".."))

const JSON_TEST_MODULE = joinpath(PACKAGE_TEST_FOLDER, "JsonPackageTest.jl")
const JSON_TESTS = write_test_module(JSON_TEST_MODULE, "JsonPackageTest", [joinpath(JSON_FOLDER, "test", file) for file in ("object.jl", "lazy.jl", "parse.jl", "escaped_keys.jl", "json.jl")])
include(JSON_TEST_MODULE)

let packages = Module[JSON, StructUtils]
    ProgramRules("the package JSON", "/", packages, String[pathof(package) for package in packages], path -> dirname(path); has_one_thread = true, branch = "json",
        replacements = ConverterModule.define_package_replacements!(packages), build_macros = [Symbol("@setup_workload"), Symbol("@compile_workload")],
        parts = Dict("records" => ProgramPart([:test_texts, :test_special_numbers, :test_lengths], Module[JsonRecordTest], [joinpath(@__DIR__, "JsonRecordTest.jl")]; stops = true),
            "package" => ProgramPart(JSON_TESTS, Module[JsonPackageTest], [JSON_TEST_MODULE]; stops = true)))
end
