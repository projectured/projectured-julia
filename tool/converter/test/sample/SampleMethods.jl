function get_total(items)
    return mapfoldl(item -> item.size, *, items)
end

get_area(box::Box) = box.width * box.width

function describe(label::Union{Nothing, SecondName})
    isnothing(label) && return "none"
    return label.size > LIMIT ? "large" : "small"
end

function choose(count::Int)
    result = if count > 1
        "many"
    else
        "one"
    end
    count += 1
    return result
end

@define_reader size

measure(box::Box) = get_area(box)
measure(name::String) = get(TABLE, name, 0)
"The area with a keyword, and an argument with an open type."
measure_scaled(value; scale::Int = 1) = scale
measure_any(value) = measure(value)
measure_total(items) = get_total(items)
measure_box(box::Box) = get_area(box)

open_holder(holder::Holder{T}) where {T} = holder.value
get_label_type() = Label
Shape(width::Int) = Box(width)

# The size of the text in bytes.
function get_label_size(label::Label)
    # A comment changes no hash.
    return sizeof(label.text)
end

@define_double get_double
make_shape(::Type{Box}, width::Int) = Box(width)
make_any(type::Type{<:Shape}, width::Int) = make_shape(type, width)
is_type(value::Union{Type, Int}) = !(value isa Int)
get_module_name() = nameof(@__MODULE__)      # Giulia has no modules, so it never gets this form

# These call functions that the library of Giulia has, and `is_continuation` has the name of a helper there.
Base.isempty(texts::Texts) = length(texts.items) == 0
get_width(text::String) = isempty(text) ? 0 : max(ncodeunits(text), LIMIT)
get_largest(a::Int, b::Int, c::Int, d::Int, e::Int, f::Int) = max(a, b, c, d, e, f)
get_mixed(a::Int, b::Float64) = max(a, b)
is_vowel(letter::Char) = letter in ('a', 'e', 'i', 'o', 'u')
has_letter(text::String, letter::Char) = letter in text
starts_with_mark(text::String) = startswith(text, ('<', '>'))
is_continuation(label::Label) = isempty(label.text) || isempty(Texts(["a"]))

call_newest(box::Box) = Base.invokelatest(get_area, box) + @invokelatest(get_area(box))
call_default(box::Box) = @invoke measure(box::Box)

# These use forms of the language with values of open types, and methods of its functions for the types of the program.
Base.length(texts::Texts) = length(texts.items)
Base.getindex(texts::Texts, index::Int) = texts.items[index]
Base.:(==)(a::Box, b::Box) = a.width == b.width
get_first(items) = items[1]
get_size(label) = label.size + 1
call_action(action::Function, box::Box) = action(box)::Int
call_get_area(box::Box) = call_action(get_area, box)
make_boxes(width::Integer) = Shape[Box(width)]
add_box!(box::Box) = push!(make_boxes(1), box)
get_distance(a, b) = a == b ? 0.0 : hypot(a, b)

# A field of a `Gauge` holds a list, and a reader of `level` gets its first value.
Base.getproperty(gauge::Gauge, name::Symbol) = getfield(gauge, name)[1]
get_gauge_level(gauge::Gauge) = gauge.level
get_any_level(value) = value.level

# Each of these uses `...` in another place.
get_largest_part(parts::Vector{Int}) = max(parts...)
repeat_text(text::String; options...) = repeat_letter(text; options...)
add_last(items::Vector{Int}, last::Int) = [items..., last]
get_rest(items::Vector{Int}) = ((first, rest...) = items; rest)

"The code of a method that adds a number. The quoted lines run only where a use of this code runs."
function make_adder(name::Symbol)
    is_open = name === :any
    return quote
        number = 1
        number + $(is_open ?
            begin
                2
            end : 3)
    end
end
