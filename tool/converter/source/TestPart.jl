# Takes the part of a program that some tests choose.
#
# The converter follows the names in the code from the tests on. It does not take the lines
# that ran in Julia, because Giulia checks a whole method: a method that no test runs is
# still necessary when a method of the part names it.
#
# A name reaches each method of a function, but a method can run only when each of its
# arguments can have a value. A type of the program has a value only when some code of the
# part names the type. So a method with an argument of another type stays out, until the
# part reaches this type.
#
# The type of an argument, of a field and of a result makes no value. For them alone the part takes the
# definition of the type, but no method that makes or takes a value of it. A type in a list of types is a
# value itself. For it alone the part also takes the methods for this type, such as `get_title(::Type{Box})`.
# When the part also calls a type that only the run knows, such as `type(json)` with `type::Type{<:Message}`, each such
# type below `Message` has values.
#
# The list of a list function can have values of many types, such as all file formats of the packages that are loaded. Such a
# list alone gives no type a value, because each part with the list would then be almost the whole program. So the list of a
# part has only the values whose types have a value there for another reason, and this includes each type in the braces of a type. A table of names, `NAME_TABLE(…)` in a replacement, follows the same
# rule for its types and its functions. The rules can ask for all values with `whole_lists`, such as for the tests of whole packages.
#
# Giulia refuses a call of a function that has no method for the count of the values. So when each
# method for a call stays out, the part takes them with a body that only stops, because none of them can run.

"""
The definitions that the tests `tests` reach, by their places in the program. `tests` are the
names of functions of the program in Julia, and a test set with a function of its own
belongs to the function that had it. A name can also be the one of such a test set, and then the part has only this set. A method that stays out, although the part has a call for it, gets
a body that only stops in `program`. Without `whole_lists`, the list of a list function there keeps only the values of the part, and
`listed_things` in the names of `program` says which, for a later conversion of the same definition.
"""
function find_test_part(program::ConvertedProgram, tests::Vector{Symbol}; whole_lists::Bool = false)
    definitions = program.definitions
    by_thing = Dict{Thing, Vector{Int}}(); without_name = Int[]; roots = Int[]
    for (index, converted) in enumerate(definitions)
        thing, kind = converted.thing, converted.definition.kind
        kind === :other && continue
        if thing !== nothing && is_own_thing(program.names, thing)
            foreach(given -> push!(get!(by_thing, given, Int[]), index), (thing, find_struct_functions(program.names, converted.definition)...))
            (get_test_name(program.names, thing) in tests || thing[2] in tests) && push!(roots, index)
        elseif kind === :method
            push!(without_name, index)                      # a method of a function of a library, or of a value
        end
    end
    found_names = Set(name for index in roots for name in (get_test_name(program.names, definitions[index].thing), definitions[index].thing[2]))
    issubset(tests, found_names) || error("the program has no test with the name ", join(setdiff(tests, found_names), ", "))
    # `named` has each thing that the part names, `reached` those that can have a value, and `given` those and the types that are a value
    # themselves. `without_value` has the structs of the part that have no value, so nothing calls the constructors inside them.
    part = Set(roots); reached = Set{Thing}(); given = Set{Thing}(); named = Set{Thing}(); without_value = Set{Int}(); signatures = Dict{Int, Any}()
    get_signature(index) = get!(() -> compute_signature_type(definitions[index].definition), signatures, index)
    can_run(index) = definitions[index].definition.kind !== :method ||
        can_have_value(program.names, get_signature(index), reached; given)
    limits = Set{Thing}(); made_counts = (0, 0)             # the limits of the types that the part calls, and the counts of `limits` and `given` at the last search
    waiting = copy(roots); own_methods = Dict{Int, ConvertedDefinition}()       # the own text of each method that only stops
    lists = findall(converted -> VALUE_LIST in converted.forms, definitions); listed_things = program.names.listed_things
    function write_lists!(is_kept)
        found = filter(thing -> listed_things[thing] != is_kept(thing), collect(keys(listed_things)))
        foreach(thing -> listed_things[thing] = is_kept(thing), found)
        for index in (isempty(found) ? Int[] : lists)
            owner = haskey(own_methods, index) ? own_methods : definitions
            owner[index] = write_lists_again(program, owner[index])
            index in part && push!(waiting, index)
        end
    end
    whole_lists || write_lists!(Returns(false))
    while true
        while !isempty(waiting)
            index = pop!(waiting)
            for need in definitions[index].needs
                push!(named, need.thing)
                need.count == MADE_TYPE && (push!(limits, need.thing); continue)
                (need.count == TYPE_ONLY || index in without_value) && continue
                need.thing in given || add_with_types_above!(given, program.names, need.thing)
                need.count == LISTED_TYPE || need.thing in reached || add_with_types_above!(reached, program.names, need.thing)
            end
        end
        if made_counts != (length(limits), length(given))
            made_counts = (length(limits), length(given))
            foreach(thing -> add_with_types_above!(reached, program.names, thing), filter(thing -> !(thing in reached) && is_below_limit(program.names, thing, limits), collect(given)))
        end
        for thing in reached, index in get(by_thing, thing, ())
            index in without_value && (delete!(without_value, index); push!(waiting, index))
            haskey(own_methods, index) && can_run(index) && (definitions[index] = pop!(own_methods, index); push!(waiting, index))
            index in part || !can_run(index) || (push!(part, index); push!(waiting, index))
        end
        for thing in named, index in get(by_thing, thing, ())
            kind = definitions[index].definition.kind
            (index in part || kind === :method) && continue
            push!(part, index); push!(waiting, index)
            kind === :struct && push!(without_value, index)
        end
        for index in without_name
            index in part || !names_own_type(program.names, get_signature(index)) || !can_run(index) || (push!(part, index); push!(waiting, index))
        end
        isempty(waiting) || continue
        whole_lists || write_lists!(in(reached))
        isempty(waiting) || continue
        for index in find_methods_of_calls(definitions, by_thing, part)
            stopping = write_stopping_method(program, index, :unmade)
            stopping === nothing || (own_methods[index] = definitions[index]; definitions[index] = stopping)
            push!(part, index); push!(waiting, index)
        end
        isempty(waiting) && return sort!(collect(part))
    end
end

"""
The methods for each call in `part` that has no method there with the count of its values. A function that is a value, and one that a replacement
names, gives all its methods when `part` has none of them. `by_thing` has the places of the definitions of each thing.
"""
function find_methods_of_calls(definitions::Vector{ConvertedDefinition}, by_thing::Dict{Thing, Vector{Int}}, part::Set{Int})
    found = Set{Int}()
    get_kind(index) = definitions[index].definition.kind
    is_function(thing) = all(index -> get_kind(index) in (:method, :function_name), get(by_thing, thing, ()))
    for need in Set(need for index in part for need in definitions[index].needs if need.count >= 0 || need.count == -1 && is_function(need.thing))
        fitting = [index for index in get(by_thing, need.thing, ()) if get_kind(index) === :method && (need.count == -1 || need.count in definitions[index].counts)]
        any(in(part), fitting) || union!(found, fitting)
    end
    return found
end

"Add a thing to `reached`, and for a type also each type of the program above it, because a value of the type is a value of these types too."
function add_with_types_above!(reached::Set{Thing}, names::ProgramNames, thing::Thing)
    push!(reached, thing)
    meaning = find_meaning(names, thing...)
    meaning.kind in (:type, :type_value) || return nothing
    type = Base.unwrap_unionall(meaning.value)
    while type isa DataType && type !== Any
        type = Base.unwrap_unionall(supertype(type))
        above = (type.name.module, type.name.name)
        is_own_thing(names, above) && push!(reached, above)
    end
    return nothing
end

"Whether `thing` is a type that can have a value and that is below one of the types `limits`."
function is_below_limit(names::ProgramNames, thing::Thing, limits::Set{Thing})
    isempty(limits) && return false
    meaning = find_meaning(names, thing...)
    return meaning.kind in (:type, :type_value) && !isabstracttype(meaning.value) && any(limit -> meaning.value <: find_meaning(names, limit...).value, limits)
end

"The functions in the list `tests` of a part that are no tests, such as the start function of a program."
find_start_functions(names::ProgramNames, converted::Vector{ConvertedDefinition}, tests::Vector{Symbol}) =
    Thing[definition.thing for definition in converted if definition.definition.kind === :method && definition.thing !== nothing &&
        is_own_thing(names, definition.thing) && definition.thing[2] in tests && !haskey(names.tests, definition.thing)]

"The function of the program in Julia that a test comes from, and the name of each other thing."
get_test_name(names::ProgramNames, thing::Thing) = haskey(names.tests, thing) ? names.tests[thing].name : thing[2]

"The types of the arguments of a method as one tuple type of Julia, or `Any` when Julia can not compute it after the load."
function compute_signature_type(definition::Definition)
    signature = definition.form.args[1]
    bounds = Any[]
    while get_head(signature) in (:where, :(::)) && signature.args[1] isa Expr
        get_head(signature) === :where && append!(bounds, signature.args[2:end])
        signature = signature.args[1]
    end
    get_head(signature) === :call || return Any
    get_type(argument) = get_head(argument) === :kw ? get_type(argument.args[1]) : get_head(argument) === :... ? get_type(argument.args[1]) :
        get_head(argument) === :(::) ? argument.args[end] : :Any
    types = Any[get_type(argument) for argument in signature.args[2:end] if get_head(argument) !== :parameters]
    callee = signature.args[1]
    get_head(callee) === :(::) && push!(types, callee.args[end])
    tuple = Expr(:curly, GlobalRef(Core, :Tuple), types...)
    return try
        Base.invokelatest(Core.eval, definition.owner, isempty(bounds) ? tuple : Expr(:where, tuple, reverse(bounds)...))
    catch
        Any
    end
end

"""
Whether a value of a type can exist, when only the types `reached` of the program have values. A type is a value too, and the
program has it when the code gives the type to a function or has it in a list, so `Type{Box}` asks for `Box` in `given`.
"""
function can_have_value(names::ProgramNames, type, reached::Set{Thing}, depth::Int = 0; given::Set{Thing} = reached)
    type isa TypeVar && return depth > 8 || can_have_value(names, type.ub, reached, depth + 1; given)
    type isa Core.TypeofVararg && return true
    type isa Type || return true
    plain = Base.unwrap_unionall(type)
    plain isa Union && return any(member -> can_have_value(names, member, reached, depth; given), Base.uniontypes(plain))
    inside = find_type_inside(plain)
    inside === nothing || return can_have_value(names, inside, given, depth + 1)
    plain isa DataType || return true
    is_address_type(plain) && return true                      # an address comes from C, and needs no value of its target
    # The type of one function, such as `typeof(close_box)`, has a value when the part names the function.
    thing = is_function_type(plain) ? (parentmodule(plain.instance), nameof(plain.instance)) : (plain.name.module, plain.name.name)
    is_own_thing(names, thing) && !(thing in reached) && return false
    return all(parameter -> can_have_value(names, parameter, reached, depth + 1; given), plain.parameters)
end

"Whether a type names a type of the program."
function names_own_type(names::ProgramNames, type, depth::Int = 0)
    type isa TypeVar && return depth <= 8 && names_own_type(names, type.ub, depth + 1)
    type isa Core.TypeofVararg && return isdefined(type, :T) && names_own_type(names, type.T, depth)
    type isa Type || return false
    plain = Base.unwrap_unionall(type)
    plain isa Union && return any(member -> names_own_type(names, member, depth), Base.uniontypes(plain))
    inside = find_type_inside(plain)
    inside === nothing || return names_own_type(names, inside, depth + 1)
    plain isa DataType || return false
    return is_own_thing(names, (plain.name.module, plain.name.name)) || any(parameter -> names_own_type(names, parameter, depth + 1), plain.parameters)
end
