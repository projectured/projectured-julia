"""
    ImmutableList{T}(items)
    ImmutableList(items)
    ImmutableList{T}()

A list that can not change. It holds a copy of its items, and it reads as a
`Vector` does: an index, a range, `length`, `in` and the iteration over its items.
With no type parameter, the type of the items comes from `items`. A vector converts
to a list, so a field or an item of the type `ImmutableList{T}` takes a vector.

```julia
const _COLUMNS = ImmutableList(["name", "size"])
_COLUMNS[2]                 # "size"
"name" in _COLUMNS          # true
push!(_COLUMNS, "date")     # MethodError: no `push!`
```
"""
struct ImmutableList{T} <: AbstractVector{T}
    items::Vector{T}

    ImmutableList{T}(items) where {T} = new{T}(collect(T, items))
end

ImmutableList(items::AbstractVector{T}) where {T} = ImmutableList{T}(items)
ImmutableList(items) = ImmutableList(collect(items))
ImmutableList{T}() where {T} = ImmutableList{T}(T[])

Base.convert(::Type{ImmutableList{T}}, items::AbstractVector) where {T} =
    items isa ImmutableList{T} ? items : ImmutableList{T}(items)

Base.size(list::ImmutableList) = size(list.items)
Base.IndexStyle(::Type{<:ImmutableList}) = IndexLinear()
Base.@propagate_inbounds Base.getindex(list::ImmutableList, index::Int) = list.items[index]
