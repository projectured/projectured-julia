"""
The tests of the package JSON with many texts. A record is a text and what stock Julia makes of it, and `package-tests.jl` writes the file with the
records. So the test in Giulia compares with Julia, although the program has no Julia.
"""
module JsonRecordTest

using JSON, Test

"""
The value of a text and the texts of this value, or the error. Two equal results have one text. An object becomes a `Dict{String,Any}`, and the
texts have its keys in the order of their letters, because the order of a `Dict` is another one in each language.
"""
function describe_text(source)
    try
        value = JSON.parse(source; dicttype = Dict{String,Any})
        texts = [write_text(value; options..., sort_keys = true) for options in ((;), (; pretty = 2), (; allownan = true))]
        return join([describe_value(value); texts], "\n")
    catch problem
        return describe_problem(problem)
    end
end

describe_problem(problem) = occursin("is too large for", sprint(showerror, problem)) ? "a number that is too large" : string(typeof(problem), " ", sprint(showerror, problem))

function write_text(value; options...)
    return try
        JSON.json(value; options...)
    catch problem
        describe_problem(problem)
    end
end

"The text of a value with the type of each part. The keys of a `Dict` are in the order of their letters. Only stock Julia makes a number that is too large."
function describe_value(value)::String
    if value isa Dict{String,Any}
        return string("Dict(", join([string(repr(key), " => ", describe_value(value[key])) for key in sort!(collect(keys(value)))], ", "), ")")
    elseif value isa Vector{Any}
        return string("Any[", join([describe_value(item) for item in value], ", "), "]")
    end
    value isa Number && !(value isa Union{Bool, Int, Float64}) && error("the number is too large for this test")
    return string(typeof(value), " ", repr(value))
end

"The next part of the records, and the place behind it. A part is a line with the count of its bytes, and then the bytes."
function read_part(bytes::Vector{UInt8}, place::Int)
    line = place
    while bytes[line] != UInt8('\n')
        line += 1
    end
    count = parse(Int, String(bytes[place:line-1]))
    return bytes[line+1:line+count], line + count + 1
end

"The records whose text gives another result than in stock Julia. Each one has the text, the result of Julia and the own result."
function find_other_results(bytes::Vector{UInt8}, describe)
    others = String[]
    place = 1
    while place <= length(bytes)
        source, place = read_part(bytes, place)
        expected, place = read_part(bytes, place)
        result = String(expected)
        for own in (describe(source), describe(String(copy(source))))
            own == result || push!(others, string(repr(String(copy(source))), "\n  Julia: ", result, "\n  here:  ", own))
        end
    end
    return others
end

function test_texts()
    others = find_other_results(read(ENV["JSON_RECORD_FILE"]), describe_text)
    @test join(first(others, 5), "\n") == ""
    @test length(others) == 0
end

"The value of a text when `allownan` takes the words for no number and for a number without an end, or the error."
function describe_special_text(source)
    return try
        describe_value(JSON.parse(source; dicttype = Dict{String,Any}, allownan = true))
    catch problem
        describe_problem(problem)
    end
end

"Each text has such a word with small and large letters. The package compares the letters in the method `parsenativespecial`."
function test_special_numbers()
    others = find_other_results(read(ENV["JSON_SPECIAL_FILE"]), describe_special_text)
    @test join(first(others, 5), "\n") == ""
    @test length(others) == 0
    @test isequal(JSON.parse("[+inf, -Infinity, -NaN]"; allownan = true), Any[Inf, -Inf, NaN])
end

"The package finds the length of a value with a walk over it."
function test_lengths()
    find_length = JSON.StructUtils.applylength
    @test [find_length(collect(1:count)) for count in 0:100] == collect(0:100)
    @test [find_length(Dict{String,Any}(string(place) => place for place in 1:count)) for count in 0:100] == collect(0:100)
    @test find_length(Any[nothing, [1, 2], "abc"]) == 3
end

end
