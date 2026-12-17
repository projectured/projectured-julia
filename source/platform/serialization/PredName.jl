# Fragment of `SerializationModule` — the types and the functions that a file may
# name, and how a reader finds the one of a name.
#
# A file names a document by the name of its schema, the name written after
# `struct`, and the reader builds the type that the schema's module binds to
# that name, because that is the type a programmer calls. Every loaded subtype
# of `Document` may be named, so no package lists its types, and a type that is
# data but not a document may be named when its package says so with
# `is_pred_constructible`, as a function may be.
#
# The reader asks each loaded module for the name, so a package that is loaded
# later brings types of its own. The list of the modules costs about ten
# milliseconds, because only the names of a module tell its submodules, and the
# search of one name in the list costs about ten microseconds. So one read of a
# text, one load of a set of files and one write hold the list and what they found.

"""
    is_pred_constructible(::Type) -> Bool
    is_pred_constructible(f::Function) -> Bool

Whether a file may name a type and have one built. `true` for a `Document`, and
`false` for anything else unless the package that owns the type adds a method,
as a wire format that is data does. A type that must not be built from a file
says so in its method of [`make_pred_document`](@ref).

For a function, whether a file may name it: a file writes it as its bare name, and
the reader looks the name up among the loaded modules, as it looks up a type.
`false` unless the package that owns the function adds a method for its type, as
`is_pred_constructible(::typeof(f)) = true`. A file never calls a function that it
names, and a function with no name, such as a closure, is never written.
"""
is_pred_constructible(::Type{T}) where {T} = T <: Document
is_pred_constructible(::Function) = false

# The types and the functions that one read or one write looked up by their names.
mutable struct _PredNames
    world::UInt                  # the state of the loaded code that `modules` is for
    modules::Vector{Module}      # each loaded module, listed at the first search of a type
    found::Dict{Symbol, Any}     # the type or the function of each name that was found
end

_PredNames() = _PredNames(UInt(0), Module[], Dict{Symbol, Any}())

"""
    get_pred_type(name) -> Type, Function or nothing

The loaded type or function that a file names with `name`, or `nothing` when no
loaded type or function that [`is_pred_constructible`](@ref) has that name. A
name that two of them have is an error that names both, because a file can not
say which one it means.
"""
get_pred_type(name::AbstractString) = _find_pred_type(_PredNames(), Symbol(name))

# The type or the function of `name`, or `nothing`. A read can load a package, so a
# name that the listed modules do not have is searched again when the loaded code
# changed after the list. The searches run in the latest world, because a window
# keeps the world of its start.
function _find_pred_type(names::_PredNames, name::Symbol)
    haskey(names.found, name) && return names.found[name]
    found = Base.invokelatest(_collect_pred_values, names.modules, name)
    world = Base.get_world_counter()
    if isempty(found) && names.world != world && _is_type_name(name)
        names.modules = Base.invokelatest(_collect_named_modules)
        names.world = world
        found = Base.invokelatest(_collect_pred_values, names.modules, name)
    end
    isempty(found) && return nothing
    length(found) == 1 ||
        error("the name ", name, " names more than one loaded type that a file may build: ",
              join((string(parentmodule(T), ".", nameof(T)) for T in found), " and "),
              ", so a file can not say which one it means")
    names.found[name] = only(found)
end

# Each function and each type of `modules` that a file can name `name`, once. A type
# answers to its own name and to the name of its schema.
function _collect_pred_values(modules::Vector{Module}, name::Symbol)
    found = _collect_pred_functions(name)
    for m in modules
        (Base.isdeprecated(m, name) || !isdefined(m, name)) && continue
        value = getglobal(m, name)
        ((value isa DataType || value isa UnionAll) && is_pred_constructible(value)) || continue
        (nameof(value) === name || get_document_schema_name(value) === name) || continue
        type = _get_schema_type(value)
        any(T -> T === type, found) || push!(found, type)
    end
    found
end

# Each function named `name` that a file may name. A package lets a file name a
# function with a method of `is_pred_constructible` for the type of the function, so
# the method table lists them.
function _collect_pred_functions(name::Symbol)
    found = Any[]
    for method in methods(is_pred_constructible)
        type = Base.unwrap_unionall(method.sig).parameters[2]
        (type isa DataType && type <: Function && Base.issingletontype(type)) || continue
        value = type.instance
        nameof(value) === name && is_pred_constructible(value) && push!(found, value)
    end
    found
end

# Each loaded module, each module inside it, and `Main`, which holds the types that a
# person defines at the prompt.
function _collect_named_modules()
    pending = unique!(push!(Base.loaded_modules_array(), Main))
    seen = Set{Module}(pending)
    found = Module[]
    while !isempty(pending)
        m = pop!(pending)
        push!(found, m)
        for name in Base.unsorted_names(m; all = true)
            (Base.isdeprecated(m, name) || !isdefined(m, name)) && continue
            value = getglobal(m, name)
            (value isa Module && parentmodule(value) === m && !(value in seen)) || continue
            push!(seen, value)
            push!(pending, value)
        end
    end
    found
end

# The type a module binds to the schema name of `T`, or `T` when the name is not
# bound to a type there. A layout of a `@document` schema is a type of its own,
# and a concrete layout has no keyword constructor.
function _get_schema_type(T::Type)
    home = parentmodule(T)
    schema = get_document_schema_name(T)
    isdefined(home, schema) || return T
    bound = getfield(home, schema)
    bound isa Type ? bound : T
end
