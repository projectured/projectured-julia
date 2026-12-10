"""
    ImmutableSet{T}(items)
    ImmutableSet(items)
    ImmutableSet{T}()

A set that can not change. It holds a copy of its items, and it reads as a `Set`
does: `in`, `length`, `issubset` and the iteration over its items. With no type
parameter, the type of the items comes from `items`.

```julia
const _KEYWORDS = ImmutableSet(["if", "else"])
"if" in _KEYWORDS           # true
push!(_KEYWORDS, "for")     # MethodError: no `push!`
```
"""
struct ImmutableSet{T} <: AbstractSet{T}
    items::Set{T}

    ImmutableSet{T}(items) where {T} = new{T}(Set{T}(items))
end

ImmutableSet(items::AbstractSet{T}) where {T} = ImmutableSet{T}(items)
ImmutableSet(items) = ImmutableSet(Set(items))
ImmutableSet{T}() where {T} = ImmutableSet{T}(T[])

Base.length(set::ImmutableSet) = length(set.items)
Base.iterate(set::ImmutableSet) = iterate(set.items)
Base.iterate(set::ImmutableSet, state) = iterate(set.items, state)
Base.in(item, set::ImmutableSet) = in(item, set.items)
