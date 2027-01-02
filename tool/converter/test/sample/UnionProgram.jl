# A program that reads a value by its type, and takes the type `Union{Nothing,T}` apart.
module UnionProgram

struct Name
    text::String
end

struct Person
    name::Name
    nickname::Union{Nothing,Name}
    age::Union{Nothing,Int}
    places::Union{Nothing,Vector{String}}
end

"Another union, which no method of `read_as` takes apart."
const NUMBER = Union{Int,Float64}

read_as(::Type{Int}, value::Real) = Int(value)
read_as(::Type{Name}, value::AbstractString) = Name(String(value))
read_as(::Type{String}, value::AbstractString) = String(value)
read_as(::Type{Vector{T}}, value::AbstractVector) where {T} = T[read_as(T, item) for item in value]
read_as(::Type{Union{Nothing,T}}, value) where {T} = value === nothing ? nothing : read_as(T, value)
read_as(::Type{T}, value) where {T} = T isa Union && value isa T ? value : error("wrong shape for ", T)

read_person(values::Dict{String,Any}) = Person(read_as(Name, values["name"]), read_as(Union{Nothing,Name}, get(values, "nickname", nothing)),
    read_as(Union{Nothing,Int}, get(values, "age", nothing)), read_as(Union{Nothing,Vector{String}}, get(values, "places", nothing)))

read_number(value) = read_as(NUMBER, value)

"A union with a method of its own, so the method for `Union{Nothing,T}` does not get it."
const KEY = Union{Nothing,Int,String}
read_as(::Type{KEY}, value) = value === nothing ? "no key" : string("the key ", value)
read_key(value) = read_as(KEY, value)

"The name of the part beside `Missing`, for the unions with a number."
name_part(::Type{Union{Missing,T}}, default::String) where {T <: Number} = string(zero(T), " or ", default)
name_part(::Type{Union{}}, default::String) = string("no ", default)
name_part(type::Type, default::String) = default
name_parts() = [name_part(Union{Missing,Int}, "a"), name_part(Union{Missing,String}, "b"), name_part(Int, "c"), name_part(Union{}, "d")]

abstract type Message end
struct Greeting <: Message
    values::Dict{String,Any}
end
struct Farewell <: Message
    values::Dict{String,Any}
end
struct Silence <: Message
    values::Dict{String,Any}
end
read_as(::Type{T}, value::AbstractDict) where {T <: Message} = isabstracttype(T) ? error("no exact message") : T(Dict{String,Any}(value))
read_as(::Type{Silence}, value::AbstractDict) = Silence(Dict{String,Any}())

"Only the run knows the type of the answer."
struct Request
    answer_type::DataType
end
read_answer(request::Request, value) = read_as(request.answer_type, value)

"The variable stands in two arguments, so the union alone does not decide it."
fill_missing(::Type{Union{Nothing,T}}, default::T) where {T} = default
end
