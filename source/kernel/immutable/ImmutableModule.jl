"""
    ImmutableModule

Collections that can not change: a table, a list and a set. A global constant
that holds data holds one of them, so no code can write into it, and two editors
in one process can not share a write through it (PAR-PER-EDITOR-STATE).

- `ImmutableTable{K,V}` is an `AbstractDict{K,V}`;
- `ImmutableList{T}` is an `AbstractVector{T}`;
- `ImmutableSet{T}` is an `AbstractSet{T}`.

Each has the read functions of its abstract type of Julia, and no function that
writes: a call of `setindex!`, `push!`, `delete!` or `empty!` throws a
`MethodError`. A constructor copies its items, so no other value shares them. A
function that makes a new collection from one of them, such as `filter`, `map`
or `union`, gives the plain collection of Julia.

The module has three fragments: [`ImmutableTable.jl`](ImmutableTable.jl),
[`ImmutableList.jl`](ImmutableList.jl) and [`ImmutableSet.jl`](ImmutableSet.jl).
"""
module ImmutableModule

export ImmutableTable
export ImmutableList
export ImmutableSet

include("ImmutableTable.jl")
include("ImmutableList.jl")
include("ImmutableSet.jl")

end # module
