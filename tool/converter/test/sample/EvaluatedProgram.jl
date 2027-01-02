"A small program that makes some of its definitions with `@eval` while it loads."
module EvaluatedProgram

struct Box
    width::Int
    height::Int
end

# A name and a field from a list of symbols, and a local name of the loop.
for (part, word) in ((:width, "wide"), (:height, "high"))
    name = Symbol(:get_, part)
    @eval begin
        "The size in one direction."
        $name(box::Box) = box.$part
        describe(box::Box, ::Val{$(QuoteNode(part))}) = string($name(box), " ", $word)
    end
end

# A struct, its constructor and a method of `Base` for each name.
for unit in (:Meter, :Foot)
    text = lowercase(string(unit))
    @eval struct $unit
        count::Int
    end
    @eval $unit(text::String) = $unit(parse(Int, text))
    @eval Base.show(io::IO, length::$unit) = print(io, length.count, " ", $text)
end

# A function and a type of Julia as values, and an operator behind `Base.`.
for call in (+, max), type in (Int, Float64)
    @eval join_sizes(::typeof($call), left::$type, right::$type) = $call(left, right)
end

for name in (:(==), :isless), unit in (:Meter, :Foot)
    @eval Base.$name(left::$unit, right::$unit) = $name(left.count, right.count)
end

let factor = 3
    @eval function get_factor()
        return $factor
    end
end

@eval get_size(box::Box) = $(Expr(:call, :*, :(box.width), :(box.height)))

# The methods from a macro have the file of the macro.
include("EvaluatedMacro.jl")

for basket in (:FruitBasket, :BreadBasket)
    @eval struct $basket
        items::Vector{Int}
    end
    @eval @ask_field $basket items [Base.length, Base.isempty]
end

# This loop also changes a list of the program, so the converter does not run it a second time.
const NAMES = Symbol[]

for name in (:first_name, :second_name)
    push!(NAMES, name)
    @eval $name() = $(string(name))
end

count_names() = length(NAMES)

end
