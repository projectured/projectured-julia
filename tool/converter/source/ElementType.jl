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
The code of each `value for item in items` in `x`, with its line, in the order in which Julia computes them. Julia makes a loop of
`T[value for item in items]`, so this list is not in the result. Some code stands two times in the lowered code of Julia, and `is_copy` says that `x` is
the second one. Its closures are those of the first one, so only the rules outside of a closure come a second time.
"""
function collect_generators!(found::Vector{Pair{Int, Expr}}, x, line::Int; is_copy::Bool = false)
    x isa Expr && x.head !== :inert || return found
    if x.head === :quote
        foreach(part -> collect_generators!(found, part, line; is_copy), list_interpolations(x))
        return found
    end
    is_copy && (x.head === :-> || is_local_function(x)) && return found
    is_loop = x.head === :typed_comprehension && get_head(x.args[2]) === :generator && get_head(x.args[2].args[2]) !== :filter
    if x.head === :generator || is_loop
        generator = is_loop ? x.args[2] : x
        foreach(part -> collect_generators!(found, part, line; is_copy), generator.args[2:end])
        is_loop || push!(found, line => x)
        return is_copy && !is_loop ? found : collect_generators!(found, generator.args[1], line; is_copy)
    end
    is_copy && x.head === :filter && return collect_generators!(found, Expr(:block, x.args[2:end]...), line; is_copy)
    if is_local_function(x)
        collect_body_generators!(found, x, line)
        # Each method for a smaller count of arguments computes the default values of the other ones.
        defaults = [part.args[2] for part in get_signature_call(x.args[1]).args[2:end] if get_head(part) === :kw]
        for first_place in reverse(eachindex(defaults)), place in first_place:lastindex(defaults)
            collect_generators!(found, defaults[place], line; is_copy = place > first_place)
        end
        return found
    end
    x.head === :try && length(x.args) >= 4 && x.args[4] isa Expr &&
        return collect_generators!(collect_generators!(found, Expr(:block, x.args...), line; is_copy), x.args[4], line; is_copy = true)
    for part in list_computed_parts(x)
        part isa LineNumberNode ? (line = part.line) : collect_generators!(found, part, line; is_copy)
    end
    return found
end

"The code behind each dollar sign that Julia computes for the quoted code `x`. A quote inside of the quote needs one more sign."
function list_interpolations(x, depth::Int = 0)
    x isa Expr || return Any[]
    x.head === :$ && depth == 1 && return x.args
    inner = x.head === :quote ? depth + 1 : x.head === :$ ? depth - 1 : depth
    return reduce(vcat, (list_interpolations(part, inner) for part in x.args); init = Any[])
end

"The rules in the body of the function `x`, and then those in the default values of its keywords. Julia makes a function of its own for the body when there are keywords."
function collect_body_generators!(found::Vector{Pair{Int, Expr}}, x::Expr, line::Int)
    collect_generators!(found, x.args[2], line)
    options = filter(part -> get_head(part) === :parameters, get_signature_call(x.args[1]).args)
    foreach(part -> collect_generators!(found, part, line), options)
    return found
end

"""
The code of each rule in a definition, as [`collect_generators!`](@ref) gives it. The default values of the arguments of a method are not in the result, because they
stand in methods of their own, and the search for the types reads only the method with all arguments.
"""
function list_generators(definition::Definition)
    found = Pair{Int, Expr}[]
    return is_local_function(definition.form) ? collect_body_generators!(found, definition.form, definition.line) : collect_generators!(found, definition.form, definition.line)
end

"""
The parts of the code `x` in the order in which Julia computes them. It computes the keywords behind a `;` after the other arguments, and the value of
`table[key] = value` before the key. It makes the closure of a `do` before the arguments of the call.
"""
function list_computed_parts(x::Expr)
    is_reversed = x.head === :do || x.head === :(=) && get_head(x.args[1]) in (:ref, :tuple)
    return is_reversed ? reverse(x.args) : sort(x.args; by = part -> get_head(part) === :parameters)
end

const UNKNOWN_RULE = RuleType(nothing, false)

"The type of the values of `generator`, the code of a list from a rule in a method of the program, or `nothing`."
find_element_type(names::ProgramNames, generator::Expr) = find_rule_type(names, generator).element

"""
What Julia finds for the values of `generator`, the code of a list from a rule in a method of the program. It is `UNKNOWN_RULE`
when Julia does not know the method or finds another count of lists in the method and in
the line. For the code of a constant, Julia makes the list again.
"""
function find_rule_type(names::ProgramNames, generator::Expr)
    haskey(names.rule_types, generator) && return names.rule_types[generator]
    definition = get(names.generator_methods, generator, nothing)
    definition === nothing && return UNKNOWN_RULE
    if definition.kind === :constant
        return names.rule_types[generator] = try
            RuleType(eltype(Base.invokelatest(Core.eval, definition.owner, Expr(:comprehension, find_whole_generator(definition.form, generator)))), false)
        catch
            UNKNOWN_RULE                                # the rule uses a variable of the code around it
        end
    end
    written = list_generators(definition)
    known = find_generator_types(definition)
    if length(known) == length(written)
        foreach(((_, code), (_, type)) -> names.rule_types[code] = type, written, known)
        return names.rule_types[generator]
    end
    for (line, code) in written
        in_line = [other for (place, other) in written if place == line]
        types = [type for (place, type) in known if place == line]
        names.rule_types[code] = length(types) == length(in_line) ? types[findfirst(other -> other === code, in_line)] : UNKNOWN_RULE
    end
    return names.rule_types[generator]
end

"The rule in the code `x` whose values `generator` computes, with all its loops: `value for a in x for b in y` has the loop of `a` outside of `generator`."
function find_whole_generator(x, generator::Expr)
    x isa Expr || return generator
    get_head(x) in (:generator, :flatten) && get_inner_generator(x) === generator && return x
    found = (find_whole_generator(part, generator) for part in x.args)
    return something(Iterators.filter(whole -> whole !== generator, found)..., generator)
end

"Write down the method or the constant of each list from a rule."
function collect_generator_methods!(names::ProgramNames, definitions::Vector{Definition})
    for definition in definitions
        definition.kind in (:method, :constant) || continue
        foreach(((_, code),) -> names.generator_methods[code] = definition, list_generators(definition))
    end
    return nothing
end

"The types that the inference of Julia finds for the values of the lists from a rule in a method, each with its line."
function find_generator_types(definition::Definition)
    signature = compute_call_type(definition)
    signature === nothing && return Pair{Int, RuleType}[]
    return try
        method = Base.invokelatest(which, signature)
        Base.invokelatest(visit_generators!, Pair{Int, RuleType}[], Set{Any}(), signature, method)
    catch
        Pair{Int, RuleType}[]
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
closures that it makes. The rule of a list is a closure too, and its lists follow the list. `needs_item` says that the types of the arguments of such a closure come
from the list of a call around it.
"""
function visit_generators!(found::Vector{Pair{Int, RuleType}}, seen::Set{Any}, signature, method::Method; needs_item::Bool = false)
    signature in seen && return found
    push!(seen, signature)
    results = [code for (code, _) in Base.code_typed_by_type(signature; optimize = false) if code isa Core.CodeInfo && code.parent.def === method]
    length(results) == 1 || return found
    code = results[1]
    lowered = Base.uncompressed_ast(method)
    length(lowered.code) == length(code.code) || return found
    get_type(place) = join_closure_types(Core.Compiler.widenconst(code.ssavaluetypes[place]))
    is_generator(statement) = get_head(statement) === :call && statement.args[1] isa GlobalRef && statement.args[1].name === :Generator
    statements = [get_head(statement) === :(=) ? statement.args[2] : statement for statement in code.code]
    generators = [place for place in eachindex(statements) if is_generator(statements[place])]
    # The type of a closure at its place and in the type of its list can differ in the types of its captured variables, and the name is the same.
    get_name(type) = (plain = Base.unwrap_unionall(type); plain isa DataType ? plain.name : plain)
    rules = Set{Any}(get_name(find_closure_of_rule(Core.Compiler.widenconst(code.ssavaluetypes[place]))) for place in generators)
    function visit_closure!(type, arguments = nothing, has_item::Bool = needs_item)
        is_closure_type(type) || return nothing
        for match in Base._methods_by_ftype(Tuple{type, Vararg{Any}}, -1, Base.get_world_counter())
            parameters = something(arguments, Base.unwrap_unionall(match.method.sig).parameters[2:end])
            visit_generators!(found, seen, Tuple{type, parameters...}, match.method; needs_item = has_item)
        end
        return nothing
    end
    for place in eachindex(statements)
        statement = statements[place]
        if place in generators
            type = Core.Compiler.widenconst(code.ssavaluetypes[place])
            lines = Base.IRShow.buildLineInfoNode(lowered.debuginfo, method, place)      # Julia 1.12 gives none for a short method
            element = Base.infer_return_type(Base._iterator_upper_bound, Tuple{type})
            push!(found, (isempty(lines) ? 0 : Int(first(lines).line)) => RuleType(element, isconcretetype(type), is_open_for_any(type), needs_item))
            plain = Base.unwrap_unionall(get_type(place))
            items = plain isa DataType && !isempty(plain.parameters) ? Base.infer_return_type(Base._iterator_upper_bound, Tuple{plain.parameters[1]}) : Any
            visit_closure!(find_closure_of_rule(type), (items,))
            continue
        end
        type = get_type(place)
        items = is_closure_type(type) && !(get_name(type) in rules) ? find_item_types(code, statements, type) : nothing
        get_name(type) in rules || visit_closure!(type, items, needs_item || items !== nothing)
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

"""
The types of the values that a closure of the type `closure` gets from the lists of a call such as `map(closure, list)` in `statements`, the code of `code`. The
result is `nothing` when there is no such call, or when the type of a list does not say the one type of its values.
"""
function find_item_types(code::Core.CodeInfo, statements, closure)
    get_type(part) = part isa Core.SSAValue ? Core.Compiler.widenconst(code.ssavaluetypes[part.id]) : part isa Core.SlotNumber ? Core.Compiler.widenconst(code.slottypes[part.id]) :
        part isa GlobalRef && isdefined(part.mod, part.name) ? Core.Typeof(getglobal(part.mod, part.name)) : Any
    for statement in statements
        get_head(statement) === :call && length(statement.args) > 2 || continue
        get_type(statement.args[1]) in (typeof(map), typeof(foreach), typeof(filter)) && get_type(statement.args[2]) === closure || continue
        items = Any[find_only_type(Base.infer_return_type(Base._iterator_upper_bound, Tuple{get_type(list)})) for list in statement.args[3:end]]
        return any(isnothing, items) ? nothing : items
    end
    return nothing
end

"The one type that a value of the type `type` can have, or `nothing` when more than one type is possible. An abstract type with one type below it has this type."
function find_only_type(type)
    isconcretetype(type) && return type
    type isa DataType && isabstracttype(type) && type !== Any || return nothing
    below = subtypes(type)
    return length(below) == 1 ? find_only_type(only(below)) : nothing
end

"""
One type for the types in a union, or `type` itself for another type. A closure that captures a value which can be `nothing` has two types, one for each type of
the value, and so has its rule. Both have the same code, and this type stands for both.
"""
join_closure_types(type) = type isa Union ? typejoin(Base.uniontypes(type)...) : type

"The type of the closure in `type`, the type of a rule as `Base.Generator` has it, or `Any` when the type does not say it."
function find_closure_of_rule(type)
    found = map(Base.uniontypes(type)) do part
        plain = Base.unwrap_unionall(part)
        plain isa DataType && length(plain.parameters) == 2 || return Any
        closure = plain.parameters[2]
        return closure isa TypeVar ? closure.ub : Base.rewrap_unionall(closure, part)
    end
    return isempty(found) ? Any : typejoin(found...)
end

"""
Whether Julia finds no exact type for the values of a rule in a run where the source is a `Vector{Any}`. `type` is the type of the rule, which
leaves only the type of its source open. A value that the closure of the rule captures can have a more exact type in the run, so the
type of the closure must be exact.
"""
function is_open_for_any(type)
    closure = find_closure_of_rule(type)
    !isconcretetype(type) && isconcretetype(closure) || return false
    element = Base.infer_return_type(Base._iterator_upper_bound, Tuple{Base.Generator{Vector{Any}, closure}})
    return element !== Union{} && !(element isa DataType)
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
