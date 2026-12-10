# Fragment of `ToolModule`.
#
# The keys of a function that has a method for each part.
#
# A table that parts fill is such a function: each part adds a method for its own
# key, in a file that it already has, and a reader of the table calls the function
# with each key. So no part writes into a table when it loads, and an edit of a part
# changes one method.

"""
    collect_method_keys(f) -> Vector{Any}

The keys of the methods of `f`, each once: `key` for a method whose first
argument is `::Val{key}`, and `T` for a method whose first argument is
`::Type{T}`. A method for another first argument gives no key.

The keys come sorted by their text, so the order of the entries of a table comes
from its keys, and not from the order in which the packages load.
"""
function collect_method_keys(f)
    keys = Any[]
    for method in methods(f)
        signature = Base.unwrap_unionall(method.sig)
        length(signature.parameters) >= 2 || continue
        argument = signature.parameters[2]
        is_keyed = Base.isType(argument) ||
                   (argument isa DataType && argument <: Val && length(argument.parameters) == 1)
        is_keyed || continue
        key = argument.parameters[1]
        key isa TypeVar || push!(keys, key)
    end
    sort!(unique!(keys); by = string)
end
