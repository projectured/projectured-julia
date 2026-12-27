# Finds the types of the values of the lists from a rule, such as `[f(item) for item in items]`.
#
# Julia gives such a list the type of its values, and the inference of Julia knows it before the
# run in most methods. In Giulia the converter writes a loop, which fills a list with a written
# type. So the converter asks the inference for the types of all such lists of a method.
#
# The converter knows a list by its code, and the inference knows it by its place in the lowered
# code. The lists of a method have the same order in both, and so do those of one line. Julia gives
# all lists inside of a test set the line of this set, so the order comes first.

"""
The code of each `value for item in items` in `x`, with its line, in the order in which Julia makes
them. Julia makes a loop of `T[value for item in items]`, so this list is not in the result.
"""
function collect_generators!(found::Vector{Pair{Int, Expr}}, x, line::Int)
    x isa Expr && !(x.head in (:quote, :inert)) || return found
    is_loop = x.head === :typed_comprehension && get_head(x.args[2]) === :generator && get_head(x.args[2].args[2]) !== :filter
    if x.head === :generator || is_loop
        generator = is_loop ? x.args[2] : x
        foreach(part -> collect_generators!(found, part, line), generator.args[2:end])
        is_loop || push!(found, line => x)
        return collect_generators!(found, generator.args[1], line)
    end
    for part in x.args
        part isa LineNumberNode ? (line = part.line) : collect_generators!(found, part, line)
    end
    return found
end

"""
The type of the values of `generator`, the code of a list from a rule in a method of the program, or
`nothing` when Julia does not know the method or finds another count of lists in the method and in
the line. For the code of a constant, Julia makes the list again.
"""
function find_element_type(names::ProgramNames, generator::Expr)
    haskey(names.element_types, generator) && return names.element_types[generator]
    definition = get(names.generator_methods, generator, nothing)
    definition === nothing && return nothing
    if definition.kind === :constant
        return names.element_types[generator] = try
            eltype(Base.invokelatest(Core.eval, definition.owner, Expr(:comprehension, generator)))
        catch
            nothing                                     # the rule uses a variable of the code around it
        end
    end
    written = collect_generators!(Pair{Int, Expr}[], definition.form, definition.line)
    known = find_generator_types(definition)
    if length(known) == length(written)
        foreach(((_, code), (_, type)) -> names.element_types[code] = type, written, known)
        return names.element_types[generator]
    end
    for (line, code) in written
        in_line = [other for (place, other) in written if place == line]
        types = [type for (place, type) in known if place == line]
        names.element_types[code] = length(types) == length(in_line) ? types[findfirst(other -> other === code, in_line)] : nothing
    end
    return names.element_types[generator]
end

"Write down the method or the constant of each list from a rule."
function collect_generator_methods!(names::ProgramNames, definitions::Vector{Definition})
    for definition in definitions
        definition.kind in (:method, :constant) || continue
        foreach(((_, code),) -> names.generator_methods[code] = definition, collect_generators!(Pair{Int, Expr}[], definition.form, definition.line))
    end
    return nothing
end

"The types that the inference of Julia finds for the values of the lists from a rule in a method, each with its line."
function find_generator_types(definition::Definition)
    signature = compute_call_type(definition)
    signature === nothing && return Pair{Int, Any}[]
    return try
        method = Base.invokelatest(which, signature)
        Base.invokelatest(visit_generators!, Pair{Int, Any}[], Set{Any}(), signature, method)
    catch
        Pair{Int, Any}[]
    end
end

"The type of a call of a method, such as `Tuple{typeof(f), Int}`, or `nothing` when Julia can not compute it."
function compute_call_type(definition::Definition)
    signature = compute_signature_type(definition)
    callee = get_signature_call(definition.form.args[1]).args[1]
    signature isa Type && signature !== Any && get_head(callee) !== :(::) || return nothing
    value = try
        Base.invokelatest(Core.eval, definition.owner, callee)
    catch
        return nothing
    end
    return Base.rewrap_unionall(Tuple{Core.Typeof(value), Base.unwrap_unionall(signature).parameters...}, signature)
end

"""
Add the types of the lists in the code of `method` for the call `signature`, and those in the
closures that it makes. The rule of a list is a closure too, and its lists follow the list.
"""
function visit_generators!(found::Vector{Pair{Int, Any}}, seen::Set{Any}, signature, method::Method)
    signature in seen && return found
    push!(seen, signature)
    results = [code for (code, _) in Base.code_typed_by_type(signature; optimize = false) if code isa Core.CodeInfo && code.parent.def === method]
    length(results) == 1 || return found
    code = results[1]
    lowered = Base.uncompressed_ast(method)
    length(lowered.code) == length(code.code) || return found
    get_type(place) = Base.unwrap_unionall(Core.Compiler.widenconst(code.ssavaluetypes[place]))
    is_generator(statement) = get_head(statement) === :call && statement.args[1] isa GlobalRef && statement.args[1].name === :Generator
    statements = [get_head(statement) === :(=) ? statement.args[2] : statement for statement in code.code]
    generators = [place for place in eachindex(statements) if is_generator(statements[place])]
    get_rule(type) = type isa DataType && length(type.parameters) == 2 ? (type.parameters[2] isa TypeVar ? type.parameters[2].ub : type.parameters[2]) : Any
    # The type of a closure at its place and in the type of its list can differ in the types of its captured variables, and the name is the same.
    get_name(type) = (plain = Base.unwrap_unionall(type); plain isa DataType ? plain.name : plain)
    rules = Set{Any}(get_name(get_rule(get_type(place))) for place in generators)
    function visit_closure!(type, arguments = nothing)
        is_closure_type(type) || return nothing
        for match in Base._methods_by_ftype(Tuple{type, Vararg{Any}}, -1, Base.get_world_counter())
            parameters = something(arguments, Base.unwrap_unionall(match.method.sig).parameters[2:end])
            visit_generators!(found, seen, Tuple{type, parameters...}, match.method)
        end
        return nothing
    end
    for place in eachindex(statements)
        statement = statements[place]
        if place in generators
            type = Core.Compiler.widenconst(code.ssavaluetypes[place])
            lines = Base.IRShow.buildLineInfoNode(lowered.debuginfo, method, place)      # Julia 1.12 gives none for a short method
            push!(found, (isempty(lines) ? 0 : Int(first(lines).line)) => Base.infer_return_type(Base._iterator_upper_bound, Tuple{type}))
            plain = Base.unwrap_unionall(type)
            items = plain isa DataType && !isempty(plain.parameters) ? Base.infer_return_type(Base._iterator_upper_bound, Tuple{plain.parameters[1]}) : Any
            visit_closure!(get_rule(plain), (items,))
            continue
        end
        type = get_type(place)
        get_name(type) in rules || visit_closure!(Core.Compiler.widenconst(code.ssavaluetypes[place]))
        # The body of a method with keywords is a function of its own. A keyword without a default value throws, and up to
        # Julia 1.13 the body stands behind this `throw`, where only the code without types names it.
        plain_statement = get_head(lowered.code[place]) === :(=) ? lowered.code[place].args[2] : lowered.code[place]
        for part in (plain_statement isa Expr ? plain_statement.args : Any[plain_statement])
            part isa GlobalRef && isdefined(part.mod, part.name) && startswith(string(part.name), '#') || continue
            value = getglobal(part.mod, part.name)
            value isa Function && visit_closure!(typeof(value))
        end
    end
    return found
end

"Whether a type is that of a closure, which has a name with a `#` and a number."
function is_closure_type(type)
    plain = Base.unwrap_unionall(type)
    return plain isa DataType && plain <: Function && plain !== Union{} && occursin(r"^#.*#", string(plain.name.name))
end

"Whether a type has the type of a closure of Julia in it, which the converted text can not name."
has_closure_type(type) = is_closure_type(type)
has_closure_type(type::Union) = has_closure_type(type.a) || has_closure_type(type.b)
has_closure_type(type::UnionAll) = has_closure_type(type.var.ub) || has_closure_type(type.body)
has_closure_type(type::DataType) = is_closure_type(type) || any(has_closure_type, type.parameters)

"""
The type of a list for values of the type `value`, which holds each of them. A limit in Giulia
names no other variable of its type, so `Box{S} where {T,S<:Cell{T}}` gives `Box{<:Cell}`. This is
a little wider, so it is only for a list that then gets the type of the values that it has.
"""
function widen_limits(value)
    value isa UnionAll || return value
    own = find_own_variables(value); plain = Base.unwrap_unionall(value)
    any(variable -> any(other -> Base.has_typevar(other.ub, variable), own), own) || return value
    bind(type, variables) = foldr((variable, inner) -> Base.has_typevar(inner, variable) ? UnionAll(variable, inner) : inner, variables; init = type)
    wide = Dict(variable => TypeVar(variable.name, bind(variable.ub, own)) for variable in own)
    result = bind(plain.name.wrapper{Any[part isa TypeVar ? get(wide, part, part) : part for part in plain.parameters]...}, TypeVar[wide[variable] for variable in own])
    return !any(variable -> Base.has_typevar(result, variable), own) && value <: result ? result : value
end
