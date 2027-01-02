# A program that reads the names, the docstrings and the values of a module.
module ModuleProgram

"The shapes of a drawing."
module Shapes
using Base.ScopedValues: ScopedValue
export Box, measure_box, SIDE_COUNT

"A box with a width."
struct Box
    width::Int
end

"""
Measure a box.
"""
function measure_box end

"Measure a box and add an edge."
measure_box(box::Box, edge::Int) = box.width + 2 * edge

const SIDE_COUNT = 4

# A union has a name here, and no module of its own.
const BoxOrWidth = Union{Box, Int}

# A type with an open part before a written one is no value in Giulia yet, so the table has only its name.
const PairWithNumber = Pair{<:Any, Int}

struct Pile{T, S}
    items::T
    size::S
end

# A method has this type in its head, so the program keeps the constant. Its value has an open part too.
const SizedPile = Pile{<:Any, <:Integer}

count_items(pile::SizedPile) = Int(pile.size)

# Giulia reads this value only in the place of its value. The other names of the module keep their row in the table.
const LEVEL = ScopedValue(2)
get_level() = LEVEL[]

hide_box(box::Box) = Box(0)

# Giulia has no type for a type variable, so this function has no method there. It keeps its row, and a call of it throws an error.
count_letters(variable::TypeVar) = length(string(variable.name))

"The module of this code."
get_home() = @__MODULE__

get_label() = "shapes"

macro draw(box)
    return esc(box)
end
end

"No module that the rules name."
module Colors
export mix_colors
mix_colors(one::Int, other::Int) = one + other
get_label() = "colors"
end

list_known_modules() = Module[Shapes]

list_exported_names(mod::Module) = [name for name in names(mod) if name !== nameof(mod)]

"The value of a name of a module, or `nothing`."
find_value(mod::Module, name::Symbol) = isdefined(mod, name) ? getfield(mod, name) : nothing

"The name of the value that a module has for a name."
find_value_name(mod::Module, name::Symbol) = nameof(getfield(mod, name))

"The value of a name of `Shapes`."
get_shape_value(name::Symbol) = getproperty(Shapes, name)

"The first known module that has a name, and whether it exports it."
function find_owner(name::Symbol)
    for mod in list_known_modules()
        isdefined(mod, name) && return mod => Base.isexported(mod, name)
    end
    return nothing
end

find_shape_module() = Shapes
find_color_module() = Colors

"The answers that got a method at the run."
function run_answer end

"The value of an answer. A finished value needs no new code. Another answer gets a method first, and only a run can write it."
function compute_answer(answer, steps::Vector{Symbol})
    push!(steps, :read)
    answer isa Expr || return answer
    push!(steps, :look)
    key = Symbol(string(answer))
    hasmethod(run_answer, Tuple{Val{key}}) || Core.eval(ModuleProgram, :(run_answer(::Val{$(QuoteNode(key))}) = $answer))
    return Base.invokelatest(run_answer, Val(key))
end

"Whether a value is a module, and not the name of one."
is_module(value) = value isa Module
end
