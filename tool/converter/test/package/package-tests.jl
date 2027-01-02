# Tests the rules for the package JSON, with the tests of the package itself and with many texts.
#
#     julia --startup-file=no --project=<a project with JSON> tool/converter/test/package/package-tests.jl [<giulia> [<folder>]]
#
# Without <giulia>, all tests run in Julia only. Three checks fail there, because the tests stand in a module of their own and in functions. With
# it, the tests run in both languages. <folder> gets the reports of the converter and the file `tests.tsv`, which names the outcome of each test
# in both languages and the cause of a difference. Such a difference is no error of this script, because the package can do more than the program.

using Random, Tar, Test
using JSON: JSON
include(joinpath(@__DIR__, "..", "..", "source", "ConverterModule.jl"))
using .ConverterModule
using .ConverterModule: run_part

const RESULT_FOLDER = length(ARGS) > 1 ? mkpath(abspath(ARGS[2])) : mktempdir()
const PACKAGE_TEST_FOLDER = mkpath(joinpath(RESULT_FOLDER, "tests"))
const JSON_RULES = include(joinpath(@__DIR__, "JsonRules.jl"))

"The bytes of each file in an archive of the package."
function read_archive(name::String)
    folder = Tar.extract(joinpath(JSON_FOLDER, "test", name))
    texts = [read(joinpath(parent, file)) for (parent, _, files) in walkdir(folder) for file in sort(files)]
    rm(folder; recursive = true)
    return texts
end

"A random value of JSON. A text has many letters that need an escape or more than one byte."
function make_random_value(rng, depth::Int)
    kind = rand(rng, depth > 3 ? (1:5) : (1:8))
    kind == 1 && return rand(rng, (nothing, true, false))
    kind == 2 && return rand(rng, (rand(rng, Int), rand(rng, -100:100)))
    kind == 3 && return make_random_number(rng)
    kind <= 5 && return make_random_text(rng)
    kind == 8 && return Any[make_random_value(rng, depth + 1) for _ in 1:rand(rng, 0:4)]
    return Dict{String,Any}(make_random_text(rng) => make_random_value(rng, depth + 1) for _ in 1:rand(rng, 0:4))
end

function make_random_number(rng)
    number = rand(rng, (reinterpret(Float64, rand(rng, UInt64)), rand(rng), 1000 * randn(rng), Float64(rand(rng, -1000:1000)), rand(rng, 1:9) * 10.0^rand(rng, -30:30)))
    return isfinite(number) ? number : 0.0
end

make_random_text(rng) = join(rand(rng, ['a':'z'; '"'; '\\'; '/'; '\n'; '\t'; '\b'; '\f'; '\r'; '\0'; '\x1f'; '\x7f'; 'é'; '漢'; '😀'; '\u2028'], rand(rng, 0:8)))

"A text with one byte more, one byte less or another byte, which is often no JSON."
function change_text(rng, text::Vector{UInt8})
    changed = copy(text)
    place = rand(rng, eachindex(changed))
    byte = rand(rng, [codeunits("{}[]\",:\\u0019eE+-. tfn"); 0x80; 0xff; 0x00])
    kind = rand(rng, 1:3)
    kind == 1 ? insert!(changed, place, byte) : kind == 2 ? deleteat!(changed, place) : (changed[place] = byte)
    return changed
end

function make_texts()
    rng = Xoshiro(1)
    texts = [read_archive("JSONTestSuite.tar"); read_archive("jsonchecker.tar")]
    append!(texts, Vector{UInt8}.(["", " ", "\ufeff[1]", "1e400", "-1e400", "0e347", "9223372036854775808", raw"\"\ud83d\ude00\"", raw"\"x\ud83dy\"", raw"\"\ud83d\u0041\"", raw"\"\udc00\"", raw"\"\u0000\"", raw"{\"a\":1,\"\u0061\":2}"]))
    append!(texts, Vector{UInt8}.(string.([make_random_number(rng) for _ in 1:400])))
    append!(texts, [Vector{UInt8}(string(rand(rng, ("", "-")), rand(rng, 0:10^rand(rng, 0:18)), ".", lpad(rand(rng, 0:10^rand(rng, 0:18)), rand(rng, 0:20), '0'), rand(rng, ("", "e", "E-", "e+")), rand(rng, 0:330))) for _ in 1:400])
    values = [Vector{UInt8}(JSON.json(make_random_value(rng, 0); pretty = rand(rng, (0, 2)))) for _ in 1:400]
    append!(texts, values)
    append!(texts, [change_text(rng, rand(rng, values)) for _ in 1:800])
    return unique!(texts)
end

"Texts with a word for no number or for a number without an end, and with words that are nearly such a word."
function make_special_texts()
    rng = Xoshiro(2)
    make_word() = join(rand(rng, Bool) ? uppercase(letter) : letter for letter in rand(rng, ("nan", "inf", "infinity", "infinit", "infinityx", "na", "in")))
    make_number() = string(rand(rng, ("", "-", "+", "+-")), make_word(), rand(rng, ("", "", "", " ", "1", "x", ".")))
    return unique!([Vector{UInt8}(rand(rng, Bool) ? make_number() : string('[', make_number(), ", ", make_number(), ']')) for _ in 1:2000])
end

"Whether a value has a `BigFloat` that is a `Float64` too. The package makes one from a text such as `0e347`, and a program in Giulia makes a `Float64`."
has_rounded_number(value) = value isa BigFloat ? isfinite(Float64(value)) : value isa Union{AbstractDict, Vector{Any}} && any(has_rounded_number, values(value))

"""
Write each text and the result of the package into a file. These texts have no record:

- a text with a number of `has_rounded_number`
- a text with so many brackets that the stack is full, because each language has another size of the stack
- a text such as `1.5f3`: version 2 of the package Parsers takes the letter `f` for an exponent, and JSON does not allow it
"""
function write_records(path::String, texts, describe)
    is_other_number(text) = try
        has_rounded_number(JSON.parse(text; dicttype = Dict{String,Any}))
    catch
        false
    end
    open(path, "w") do io
        for text in texts
            (occursin(r"\.\d+[fF]", String(copy(text))) || is_other_number(text)) && continue
            result = describe(text)
            startswith(result, "StackOverflowError") && continue
            print(io, length(text), '\n')
            write(io, text)
            print(io, ncodeunits(result), '\n', result)
        end
    end
    return path
end

ENV["JSON_RECORD_FILE"] = write_records(joinpath(RESULT_FOLDER, "records"), make_texts(), JsonRecordTest.describe_text)
ENV["JSON_SPECIAL_FILE"] = write_records(joinpath(RESULT_FOLDER, "special-records"), make_special_texts(), JsonRecordTest.describe_special_text)

if isempty(ARGS)
    @testset "the package JSON in Julia" begin
        for part in values(JSON_RULES.parts), test in part.tests
            Base.invokelatest(getglobal(only(part.packages), test))
        end
    end
else
    open(joinpath(RESULT_FOLDER, "tests.tsv"), "w") do io
        for name in sort!(collect(keys(JSON_RULES.parts)); rev = true)
            run = run_part(JSON_RULES, name, abspath(ARGS[1]), RESULT_FOLDER)
            foreach(fault -> println(name, " fault: ", first(replace(fault, r"\s+" => " "), 600)), run.faults)
            foreach(row -> println(io, join((name, row.name, row.julia, row.giulia, replace(row.fault, r"\s+" => " ")), '\t')), run.tests)
            println(name, ": ", length(run.tests), " tests, ", count(row -> row.julia == "passed" && row.giulia == "passed", run.tests), " pass in both languages")
            flush(stdout); flush(io)
        end
    end
end
