# A program that asks a value for the module of its type.
module HomeProgram

"The shapes of a drawing."
module Shapes
abstract type Shape end

struct Box <: Shape
    width::Int
end

module Round
using ..Shapes: Shape

struct Circle <: Shape
    radius::Int
end
end
end

"A type of this module has the name of a type of `Shapes`."
module Signs
struct Box
    letter::Char
end
end

"The whole name of the type of a value, for a message."
describe_type(value) = string(parentmodule(typeof(value)), ".", nameof(typeof(value)))

find_home(type::Type) = parentmodule(type)
find_outer_module(value) = parentmodule(parentmodule(typeof(value)))

"Whether the type of a value belongs to this program."
is_own_value(value) = Base.moduleroot(parentmodule(typeof(value))) === Base.moduleroot(@__MODULE__)

get_module_path(type::Type) = join(String.(fullname(parentmodule(type))), "/")
count_outer_modules(mod::Module) = length(fullname(mod)) - 1

"The count of the values of each struct. All types of one struct share the key."
function count_by_struct(values::Vector{Any})
    counts = Dict{Any, Int}()
    for value in values
        key = Base.typename(typeof(value))
        counts[key] = get(counts, key, 0) + 1
    end
    return counts
end

"The types of the program below each type, with the name of the type above them as the key."
function group_by_type_above(types::Vector{Type})
    groups = Dict{Core.TypeName, Vector{Any}}()
    foreach(type -> push!(get!(Vector{Any}, groups, supertype(Base.unwrap_unionall(type)).name), type), types)
    return groups
end

function find_types_below(groups::Dict{Core.TypeName, Vector{Any}}, type::Type)
    plain = Base.unwrap_unionall(type)
    return get(groups, plain.name, ())
end

"Whether the type of a value belongs to the package `id`."
is_from_package(value, id::Base.PkgId) = Base.PkgId(parentmodule(typeof(value))) == id

get_name_text(value) = string(Base.typename(typeof(value)).name)

# The converter knows these answers, so the program does not search for them.
get_box_home() = parentmodule(Shapes.Box)
get_circle_home() = parentmodule(parentmodule(Shapes.Round.Circle))
end
