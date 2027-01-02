"""
The sample program with methods whose code Julia makes for each type, for [`GeneratedMethod.jl`](../../source/GeneratedMethod.jl).
The forms are those of the package `StructUtils`. The last value of the file is the module.
"""
module GeneratedProgram

struct Options
    depth::Int
    has_lines::Bool
end

struct Place
    line::Int
    column::Int
end

"A type that the rules do not name."
struct Page
    title::String
end

"Values for the fields of a `T`, and a count of the values that are there."
mutable struct FieldList{T, V}
    values::V
    count::Int
end

make_field_list(::Type{T}, values::V) where {T, V} = FieldList{T, V}(values, 0)

@generated function get_field_names(::Type{T}) where {T}
    names = Expr(:tuple)
    for place in 1:fieldcount(T)
        push!(names.args, String(fieldname(T, place)))
    end
    return names
end

"This type has a method of its own, so it gets no code of the method with `@generated`."
get_field_names(::Type{Place}) = ("line and column",)

"Give `place` back when the field there has the name `name`. The code around it has `name` and `T`."
macro give_place(place)
    return esc(:(name == get_field_names(T)[$place] && return $place))
end

@generated function find_field(::Type{T}, name::String) where {T}
    code = Expr(:block, :(Base.@_inline_meta))
    for place in 1:fieldcount(T)
        push!(code.args, :(@give_place($place)))
    end
    push!(code.args, :(return 0))
    return code
end

@generated function set_field!(list::FieldList{T}, place::Int, value) where {T}
    code = Expr(:block)
    for index in 1:fieldcount(T)
        push!(code.args, quote
            if place == $index
                value isa $(fieldtype(T, index)) || return false
                list.values[$index] = value
                list.count += 1
                return true
            end
        end)
    end
    push!(code.args, :(return false))
    return code
end

"Both forms of this method do the same. The second one holds for each type."
function count_fields(value::T) where {T}
    if @generated
        return fieldcount(T)
    else
        return length(fieldnames(T))
    end
end

mutable struct ShortContext
    state::Int
end

mutable struct LongContext
    state::Int
end

"The code has one step for each round. The type of the argument gives their count, as in `transform!` of the package SHA."
@generated function count_rounds(context::Union{ShortContext, LongContext})
    count = context <: ShortContext ? 4 : 16
    code = :()
    for _ in 1:count
        code = :($code; context.state += 1)
    end
    return quote
        $code
        return context.state
    end
end

"The code of this method depends on the types of two arguments."
@generated function is_same_type(value, other)
    return value === other
end

end
