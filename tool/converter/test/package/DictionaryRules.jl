# The rules of a program with the packages OrderedCollections and DataStructures and with a test of their dictionaries. The last value of the file is the `ProgramRules`.

import DataStructures, OrderedCollections
include(joinpath(@__DIR__, "DictionaryTest.jl"))

let packages = Module[OrderedCollections, DataStructures]
    ProgramRules("the dictionaries of the packages OrderedCollections and DataStructures", "/", packages, String[normpath(pathof(package)) for package in packages], path -> dirname(path);
        has_one_thread = true, branch = "dictionaries",
        parts = Dict("dictionaries" => ProgramPart([:test_numbers_and_texts_as_keys, :test_keys_of_other_types, :test_growing_dictionaries, :test_ordered_sets, :test_hash_tables, :test_deleted_keys],
            Module[DictionaryTest], [joinpath(@__DIR__, "DictionaryTest.jl")]; stops = true)))
end
