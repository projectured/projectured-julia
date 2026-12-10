"""
    ImmutableTable{K,V}(pairs...)
    ImmutableTable(pairs...)
    ImmutableTable(table::AbstractDict)
    ImmutableTable(iterator_of_pairs)

A table that can not change. It holds a copy of its entries, and it reads as a
`Dict` does: a read of a key, `get`, `haskey`, `keys`, `values` and the
iteration over its pairs. With no type parameters, the types of the keys and of
the values come from the entries, as for a `Dict`.

```julia
const _WEEKDAYS = ImmutableTable(:mon => 1, :tue => 2)
_WEEKDAYS[:tue]             # 2
get(_WEEKDAYS, :sun, 0)     # 0
_WEEKDAYS[:sun] = 7         # MethodError: no `setindex!`
```
"""
struct ImmutableTable{K,V} <: AbstractDict{K,V}
    entries::Dict{K,V}

    ImmutableTable{K,V}(entries::AbstractDict) where {K,V} = new{K,V}(Dict{K,V}(entries))
end

ImmutableTable{K,V}(pairs::Pair...) where {K,V} = ImmutableTable{K,V}(Dict{K,V}(pairs...))
ImmutableTable{K,V}(pairs) where {K,V} = ImmutableTable{K,V}(Dict{K,V}(pairs))
ImmutableTable(table::AbstractDict{K,V}) where {K,V} = ImmutableTable{K,V}(table)
ImmutableTable(pairs::Pair...) = ImmutableTable(Dict(pairs...))
ImmutableTable(pairs) = ImmutableTable(Dict(pairs))
ImmutableTable() = ImmutableTable{Any,Any}(Dict{Any,Any}())

Base.length(table::ImmutableTable) = length(table.entries)
Base.iterate(table::ImmutableTable) = iterate(table.entries)
Base.iterate(table::ImmutableTable, state) = iterate(table.entries, state)
Base.haskey(table::ImmutableTable, key) = haskey(table.entries, key)
Base.get(table::ImmutableTable, key, default) = get(table.entries, key, default)
Base.get(f::Base.Callable, table::ImmutableTable, key) = get(f, table.entries, key)
Base.getkey(table::ImmutableTable, key, default) = getkey(table.entries, key, default)
Base.keys(table::ImmutableTable) = keys(table.entries)
Base.values(table::ImmutableTable) = values(table.entries)
