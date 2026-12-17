# The collections that can not change

> **Kind:** reference · **For:** developer · **Status:** current · **Stands on:** nothing

This guide says what the three collections that can not change hold, how a constant
uses them, and why a global constant must not hold a `Dict`, a `Vector` or a `Set`.
The layer is the folder [source/kernel/immutable/](../../../source/kernel/immutable/),
and `ImmutableModule` is its one module. It is the lowest layer of the kernel, and it
uses no other layer.

## Why

A global constant of a module is shared by each editor of the process. When it holds a
`Dict`, a `Vector` or a `Set`, a write into it by one editor reaches each other editor,
and a package image keeps what a workload wrote into it while the image was built.
PAR-PER-EDITOR-STATE forbids such a value, and the check at a load
(`check_global_state`) finds each one. A constant that holds data that no code changes
holds one of the collections of this layer, so a write fails at once with a
`MethodError`.

## The three collections

| type | reads as | made from |
|---|---|---|
| `ImmutableTable{K,V} <: AbstractDict{K,V}` | a `Dict`: `table[key]`, `get`, `haskey`, `keys`, `values`, the pairs | pairs, a table, or an iterator of pairs |
| `ImmutableList{T} <: AbstractVector{T}` | a `Vector`: `list[i]`, a range, `length`, `in`, the items | a vector or an iterator |
| `ImmutableSet{T} <: AbstractSet{T}` | a `Set`: `in`, `length`, `issubset`, the items | a set or an iterator |

```julia
const _OPERATOR_NAMES = ImmutableTable("+" => :plus, "-" => :minus)
const _COLUMNS = ImmutableList(["name", "size", "date"])
const _KEYWORDS = ImmutableSet(["if", "else", "end"])

_OPERATOR_NAMES["+"]        # :plus
_COLUMNS[2:3]               # ["size", "date"], a Vector
"end" in _KEYWORDS          # true
push!(_COLUMNS, "owner")    # MethodError
```

With no type parameters, the types come from the items, as for the collections of
Julia. A constructor copies the items, so no other value shares them, and a later write
of the source changes no read. A vector converts to an `ImmutableList`, so a field or an
item of the type `ImmutableList{T}` takes a vector. A function that makes a new collection, such as
`filter`, `map`, `union` or a range of a list, gives the plain collection of Julia, which
the caller can change.

## A short list

A short list of constants that the code only reads can also be a tuple, as many
constants of the sources are: `const _ALIGNS = (:left, :center, :right)`. A tuple is a
value of its own type for each length and each type of item, so a long list, or a list
whose items have many types, is an `ImmutableList`.
