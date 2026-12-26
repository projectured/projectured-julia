"The part of the package CEnum that the sample needs: an enumeration of C as a type with numbers."
module SmallEnumeration

export @cenum

abstract type Cenum{T<:Integer} end

(::Type{T})(x::Cenum{S}) where {T<:Integer, S<:Integer} = T(reinterpret(S, x))::T
Base.cconvert(::Type{T}, x::Cenum) where {T<:Integer} = T(x)
Base.:(==)(x::Cenum, y::Integer) = UInt32(x) == y

macro cenum(head, body)
    name = esc(head.args[1])
    values = [:(const $(esc(value.args[1])) = reinterpret($name, UInt32($(value.args[2])))) for value in body.args if value isa Expr]
    return Expr(:toplevel, :(primitive type $name <: Cenum{UInt32} 32 end),
        :($name(x::Integer) = reinterpret($name, UInt32(x))), values...)
end

end # module
