# A program that walks over all its modules: it asks for their names, for the values of the names and for the docstrings.
module NamesProgram

"The shapes of a drawing."
module Shapes
export Shape, Box, measure_box, EDGE_COUNT, ROUND_COUNT

abstract type Shape end

"""
    Box(width)

A box with a width.
"""
struct Box <: Shape
    "The width in points."
    width::Int
    name::String
end

struct Line <: Shape end

"Measure a box."
function measure_box end

"Measure a box and add an edge."
measure_box(box::Box, edge::Int) = box.width + 2 * edge

const EDGE_COUNT = 4
const SIDE_NAMES = ["left", "right"]

macro draw(box)
    return esc(box)
end

"The round shapes."
module Round
using ..Shapes: Shapes, Shape
# Two modules that are no part of the program. `collect_modules` asks each of them for the module around it.
using Base: Iterators
using Logging: Logging
export Circle, measure_circle
struct Circle <: Shape end
measure_circle(::Circle) = 3
"The number of the round shapes."
const ROUND_COUNT = 1
"The width of a line in the drawing of round shapes."
Shapes.measure_box(::Circle, edge::Int) = edge
"A circle has no edges."
Base.length(::Circle) = 0
end

using .Round: Circle, ROUND_COUNT, measure_circle as measure_round
export Circle
end

using .Shapes

"The loaded package with a name, or `nothing`."
function find_package(name::String)
    for (id, mod) in Base.loaded_modules
        id.name == name && return mod
    end
    return nothing
end

"The names that the package exports of the names `wanted`, or nothing for a package that the process does not have."
function find_exported_names(package::Base.PkgId, wanted::Vector{Symbol})
    Base.root_module_exists(package) || return Symbol[]
    return [name for name in wanted if Base.isexported(Base.root_module(package), name)]
end

"A type of a library of Julia, which the call loads when the process does not have it yet."
load_type(package::Base.PkgId, name::Symbol) = getfield(Base.require(package), name)

"`NamesProgram` and each module inside it."
function collect_modules()
    found = Module[]
    waiting = Module[mod for mod in Base.loaded_modules_array() if nameof(mod) === :NamesProgram]
    push!(waiting, NamesProgram)
    while !isempty(waiting)
        mod = pop!(waiting)
        mod in found && continue
        push!(found, mod)
        for name in names(mod; all = true)
            (Base.isdeprecated(mod, name) || !isdefined(mod, name)) && continue
            value = getglobal(mod, name)
            value isa Module && value !== mod && parentmodule(value) === mod && push!(waiting, value)
        end
    end
    return found
end

"The names of the structs below `type`, in the modules that define them."
function collect_structs(type::Type)
    found = Symbol[]
    for mod in collect_modules(), name in Base.unsorted_names(mod; all = true)
        value = isdefined(mod, name) ? getfield(mod, name) : nothing
        value isa Type && isstructtype(value) && value <: type && which(mod, name) === mod && push!(found, name)
    end
    return sort!(found)
end

"The functions that a module exports, each with the module that defines it."
function list_exported_functions(mod::Module)
    found = Pair{Symbol, Module}[]
    for name in names(mod)
        value = getfield(mod, name)
        value isa Function && push!(found, nameof(value) => parentmodule(value))
    end
    return found
end

"The docstrings of a name, each with what it stands for: `nothing` for the name itself, and a text for a method."
function read_docstrings(mod::Module, name::Symbol)
    binding = Base.Docs.Binding(mod, name)
    found = Pair{Union{String, Nothing}, String}[]
    for documenting in Base.Docs.modules
        table = Base.Docs.meta(documenting; autoinit = false)
        (table === nothing || !haskey(table, binding)) && continue
        multidoc = table[binding]
        for signature in multidoc.order
            document = multidoc.docs[signature]
            push!(found, (signature === Union{} ? nothing : string(signature)) => strip(join(document.text)))
        end
    end
    return found
end

"The name of a type behind the name of its module, from the value that all types of one struct share."
function get_type_binding(type::Type)
    body = Base.unwrap_unionall(type)
    return Base.Docs.Binding(body.name.module, body.name.name)
end

"The docstrings of the fields of a struct."
function read_field_docstrings(mod::Module, name::Symbol)
    multidoc = get(Base.Docs.meta(mod), Base.Docs.Binding(mod, name), nothing)
    multidoc isa Base.Docs.MultiDoc || return Dict{Symbol, String}()
    fields = get(multidoc.docs[first(multidoc.order)].data, :fields, nothing)
    return fields === nothing ? Dict{Symbol, String}() : Dict{Symbol, String}(field => string(text) for (field, text) in fields)
end

"The functions that have a docstring in a module, also those of other modules."
function list_documented_functions(mod::Module)
    found = Symbol[]
    for (binding, multidoc) in Base.Docs.meta(mod)
        isdefined(binding.mod, binding.var) || continue
        getfield(binding.mod, binding.var) isa Function && push!(found, binding.var)
    end
    return sort!(found)
end

"The names of a module that have a docstring there, in the order of their letters."
function list_documented_names(mod::Module)
    table = Base.Docs.meta(mod; autoinit = false)
    table === nothing && return String[]
    return sort!([string(binding.mod, ".", binding.var) for (binding, multidoc) in table if !isempty(multidoc.docs)])
end
end
