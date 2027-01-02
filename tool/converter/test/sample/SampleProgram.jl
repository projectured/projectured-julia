"A small program for the tests of the converter."
module SampleProgram

using Base.ScopedValues: ScopedValue, with
using Base64: base64decode, base64encode
using SHA: hmac_sha256, sha256
using Test: Test

"Defines a function that reads one field of a `Label`."
macro define_reader(name)
    return esc(:($(Symbol(:read_, name))(label::Label) = label.$name))
end

"Defines a function whose variable gets its name from the macro."
macro define_double(name)
    return :(function $(esc(name))(number::Int)
        value = number + number
        return value
    end)
end

struct Label
    size::Int
    text::String
end

abstract type Shape end

struct Box <: Shape
    width::Int
end

"A list of texts, which has its own method of `isempty`."
struct Texts
    items::Vector{String}
end

mutable struct Holder{T}
    value::T
end

"A struct with its own `getproperty`."
struct Gauge
    level::Vector{Int}
end

const LIMIT = 10
const TABLE = Dict{String, Int}()
const SecondName = Label

include("SampleMethods.jl")
include("SampleForms.jl")

end # module
