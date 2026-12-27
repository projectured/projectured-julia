# The constructor function with names of a program: it makes a value of a struct from the type of the struct, a list with the values
# that have a place, and a dictionary with the values that have a name.
#
# Julia calls a type that only the run knows with keywords, as in `T(values...; names...)`. Giulia does not have such a call.
# So the rules of a program can name a function and a type. The converter then writes one method of the function for each struct below
# this type that has a constructor with keywords. The constructor `Box(label; size = 4)` gives:
#
#     function make_from_names(::Type{<:Box}, values::Vector{Any}, names::Dict{Symbol,Any})
#         if length(values) == 1 && all(name -> name in (:size,), collect(keys(names)))
#             label = values[1]
#             size = haskey(names, :size) ? names[:size] : 4
#             return Box(label; size = size)
#         end
#         return nothing
#     end
#
# The function gives `nothing` when no constructor takes these values and these names. As in Julia, the program gets an error when a
# keyword without a default value has no value. The Julia program does not have these methods, and a replacement calls the function.

"An argument of a constructor: its name, its type or `nothing`, and `Some` with the code of its default value, or `nothing`."
const ConstructorArgument = NamedTuple{(:name, :type, :default), Tuple{Symbol, Any, Any}}

"""
A constructor with keywords, from its `definition`: the arguments `places` with a place and the arguments `names` with a name. `types` has
the type of each argument with a place, or `Any` when only a call knows the type.
"""
struct NamedConstructor
    definition::Definition
    places::Vector{ConstructorArgument}
    names::Vector{ConstructorArgument}
    types::Vector{Type}
end

count_least_values(constructor::NamedConstructor) = count(argument -> argument.default === nothing, constructor.places)
has_shared_count(a::NamedConstructor, b::NamedConstructor) = count_least_values(a) <= length(b.places) && count_least_values(b) <= length(a.places)

"Whether a call with values that both constructors take selects `a`, because its types are below those of `b`."
is_more_exact(a::NamedConstructor, b::NamedConstructor) = a !== b && has_shared_count(a, b) && a.types != b.types && all(((type, other),) -> type <: other, zip(a.types, b.types))

"""
The constructor with keywords that the method `definition` is, or `nothing` for a method with no keyword, and for one that takes each count
of values or each name.
"""
function read_named_constructor(names::ProgramNames, definition::Definition)
    signature = definition.form.args[1]
    arguments = get_signature_call(signature).args[2:end]
    !isempty(arguments) && get_head(arguments[1]) === :parameters && !isempty(arguments[1].args) || return nothing
    all_arguments = [arguments[1].args; arguments[2:end]]
    any(argument -> get_head(argument) === :..., all_arguments) && return nothing
    parameters = Set(find_names_of_bound(bound) for part in find_where_parts(signature) for bound in part.args[2:end])
    c = Conversion(names, definition.owner)
    function read_argument(argument, place)
        default = get_head(argument) === :kw ? Some(argument.args[2]) : nothing
        target = default === nothing ? argument : argument.args[1]
        name, type = get_head(target) === :(::) ? (length(target.args) == 2 ? target.args : (nothing, target.args[1])) : (target, nothing)
        mentions_name(type, parameters) && (type = nothing)
        return ConstructorArgument((name isa Symbol ? name : Symbol("value_", place), type, default))
    end
    places = [read_argument(argument, place) for (place, argument) in enumerate(arguments[2:end])]
    find_type(argument) = (type = argument.type === nothing ? Any : compute_type(c, argument.type)) isa Type ? type : Any
    types = Type[find_type(argument) for argument in places]
    return NamedConstructor(definition, places, [read_argument(argument, 0) for argument in arguments[1].args], types)
end

"The parts `… where T` around a signature."
function find_where_parts(signature)
    parts = Expr[]
    while get_head(signature) in (:where, :(::)) && signature.args[1] isa Expr
        signature.head === :where && push!(parts, signature)
        signature = signature.args[1]
    end
    return parts
end

"""
The code of a default value with the names in `locals` for the arguments before its own one. In Julia, a default value sees only these
arguments, and each other name in it is a global one. A name of a keyword in a call stays.
"""
function name_local_arguments(x, locals::Dict{Symbol, Symbol})
    x isa Symbol && return get(locals, x, x)
    x isa Expr || return x
    x.head === :parameters && return Expr(:parameters, (part isa Symbol ? Expr(:kw, part, name_local_arguments(part, locals)) : name_local_arguments(part, locals) for part in x.args)...)
    x.head === :kw && return Expr(:kw, x.args[1], name_local_arguments(x.args[2], locals))
    return Expr(x.head, (name_local_arguments(part, locals) for part in x.args)...)
end

"Whether the code `x` uses a global thing with the name `name`. `is_local` tells whether a name without a module means an argument there."
function uses_global_name(x, name::Symbol, is_local::Bool)
    x isa Symbol && return x === name && !is_local
    x isa GlobalRef && return x.name === name
    x isa Expr || return false
    x.head === :. && length(x.args) == 2 && x.args[2] === QuoteNode(name) && return true
    return any(part -> uses_global_name(part, name, is_local), x.args)
end

"The global functions of the library that the method calls."
const CALLED_NAMES = (:length, :all, :in, :collect, :keys, :haskey, :isa, :throw)

"""
The name of the local variable for each argument of the constructors `found` of one method. It is the name of the argument, or another one
when a default value or a type in one of the constructors has this name for a global thing.
"""
function name_arguments(found::Vector{NamedConstructor}, code::Expr, taken::Vector{Symbol})
    global_names = Set{Symbol}(CALLED_NAMES)
    for one in found
        earlier = Symbol[]
        for argument in [one.places; one.names]
            default = argument.default === nothing ? nothing : something(argument.default)
            for name in taken
                uses_global_name(argument.type, name, false) || uses_global_name(default, name, name in earlier) || continue
                push!(global_names, name)
            end
            push!(earlier, argument.name)
        end
    end
    locals = Dict{Symbol, Symbol}()
    for name in unique(taken)
        locals[name] = name in global_names ? find_free_name(Symbol(name, "_value"), code, [taken; collect(values(locals))]) : name
    end
    return locals
end

"""
The lines of the method that call the constructor, when it takes the values in `values` and the names in `names`.
`locals` has the name of the local variable for each argument.
"""
function make_named_call(constructor::NamedConstructor, values::Symbol, names::Symbol, locals::Dict{Symbol, Symbol})
    call(value, arguments...) = Expr(:call, GlobalRef(Base, value), arguments...)
    least, most = count_least_values(constructor), length(constructor.places)
    given = call(:length, values)
    counts = least == most ? Any[call(:(==), given, most)] : Any[call(:>=, given, least), call(:<=, given, most)]
    listed = Expr(:tuple, (QuoteNode(argument.name) for argument in constructor.names)...)
    name = find_free_name(:name, listed, (values, names))
    checks = Any[counts; call(:all, Expr(:->, name, Expr(:block, call(:in, name, listed))), call(:collect, call(:keys, names)))]
    for (place, argument) in enumerate(constructor.places)
        constructor.types[place] === Any && continue
        fits = Expr(:call, GlobalRef(Core, :isa), Expr(:ref, values, place), argument.type)
        push!(checks, argument.default === nothing ? fits : Expr(:||, call(:<, given, place), fits))
    end
    every = Symbol[argument.name for argument in [constructor.places; constructor.names]]
    lines = Any[]
    function add_value!(argument, place, is_given, value)
        default = argument.default === nothing ? nothing : name_local_arguments(something(argument.default), Dict(name => locals[name] for name in every[1:place-1]))
        text = argument.default === nothing && is_given === nothing ? value :
            Expr(:if, is_given, value, argument.default === nothing ? Expr(:call, GlobalRef(Core, :throw), Expr(:call, GlobalRef(Core, :UndefKeywordError), QuoteNode(argument.name))) : default)
        push!(lines, Expr(:(=), locals[argument.name], argument.type === nothing ? text : Expr(:(::), text, argument.type)))
    end
    for (place, argument) in enumerate(constructor.places)
        add_value!(argument, place, argument.default === nothing ? nothing : call(:>=, given, place), Expr(:ref, values, place))
    end
    for (place, argument) in enumerate(constructor.names)
        add_value!(argument, length(constructor.places) + place, call(:haskey, names, QuoteNode(argument.name)), Expr(:ref, names, QuoteNode(argument.name)))
    end
    named = Expr(:parameters, (Expr(:kw, argument.name, locals[argument.name]) for argument in constructor.names)...)
    push!(lines, Expr(:return, Expr(:call, get_constructor_name(constructor.definition), named, (locals[argument.name] for argument in constructor.places)...)))
    return Expr(:if, foldl((left, right) -> Expr(:&&, left, right), checks), Expr(:block, lines...))
end

"The method of the constructor function with names for the struct with the constructors `found`, as a definition of the module of these constructors."
function make_name_constructor(constructor::NameConstructor, type::Type, found::Vector{NamedConstructor})
    first_one = first(found).definition
    plain = Base.unwrap_unionall(type)
    # A struct with fixed type parameters can have more than one name, so the type itself stands in the code.
    owner = type === plain.name.wrapper ? GlobalRef(plain.name.module, plain.name.name) : type
    taken = Symbol[argument.name for one in found for argument in [one.places; one.names]]
    code = Expr(:block, (one.definition.form for one in found)...)
    values, names = find_free_name(:values, code, taken), find_free_name(:names, code, taken)
    locals = name_arguments(found, code, [taken; values; names])
    ordered, left = NamedConstructor[], copy(found)
    while !isempty(left)
        push!(ordered, popat!(left, findfirst(one -> !any(other -> is_more_exact(other, one), left), left)))
    end
    call = Expr(:call, GlobalRef(constructor.owner, constructor.name), Expr(:(::), Expr(:curly, :Type, Expr(:<:, owner))), Expr(:(::), values, :(Vector{Any})), Expr(:(::), names, :(Dict{Symbol, Any})))
    form = Expr(:function, call, Expr(:block, (make_named_call(one, values, names, locals) for one in ordered)..., Expr(:return, nothing)))
    return Definition(:method, first_one.owner, first_one.file, first_one.line, form, form, ADDED)
end

"""
The methods of the constructor function with names, one for each struct of the program below its type that has a constructor with keywords.
The code of a default value has the names of its module, so a constructor in another module than the first one of its struct is an error.
A struct with fixed type parameters that has a name, such as `const RedBox = Box{Red}`, has constructors and a method of its own.
"""
function make_name_constructors(constructor::NameConstructor, names::ProgramNames, definitions::Vector{Definition})
    found = Dict{Type, Vector{NamedConstructor}}(); types = Type[]
    for definition in definitions
        type = find_named_struct(names, definition, constructor)
        type === nothing && continue
        one = read_named_constructor(names, definition)
        one === nothing && continue
        others = get!(() -> (push!(types, type); NamedConstructor[]), found, type)
        isempty(others) || first(others).definition.owner === definition.owner || error("the constructors of ", nameof(type), " with keywords are in two modules")
        push!(others, one)
    end
    return Definition[make_name_constructor(constructor, type, found[type]) for type in types]
end

"""
The struct of the program that the method `definition` constructs, when a run can find it by a name and can make a value of it with
`constructor`, or `nothing`. A head such as `Box{T}(size)` takes type parameters that a name does not give.
"""
function find_named_struct(names::ProgramNames, definition::Definition, constructor::NameConstructor)
    definition.kind === :method || return nothing
    meaning = find_global(Conversion(names, definition.owner), get_constructor_name(definition))
    meaning !== nothing && meaning.kind in (:type, :type_value) || return nothing
    type = meaning.value; plain = Base.unwrap_unionall(type)
    return type <: constructor.supertype && plain isa DataType && isstructtype(plain) && is_own_module(names, plain.name.module) && constructor.has_name(type) ? type : nothing
end

"The code of the function that the method `definition` has in its head, without the type parameters of the method."
get_constructor_name(definition::Definition) = find_constructed_type(get_signature_call(definition.form.args[1]).args[1])
