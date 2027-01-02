# The methods that answer whether a function of Julia has a method for some values.
#
# Julia code can ask `applicable(length, value)`. Giulia has no such question for a function of the
# language, such as `length`, `getindex` and `show`. So the rules of a program can name a function for
# the question. The converter then reads the methods of Julia and writes the answers as methods:
#
#     function has_length(value)::Bool
#         return false
#     end
#
#     function has_length(value::Box)::Bool
#         return true
#     end
#
# There is one method with `true` for each method that Julia has, with the same types, and one for each
# other type of the program or of Giulia that Julia answers with `true`. A method with a type that
# Giulia does not have is left out. The Julia program does not have these methods.
#
# `applicable(tool.handler, value)` asks a function that only the run knows. The rules then have the
# answer themselves, in a method that a replacement adds.

"The types of all arguments that the function gets, when the question asks for `types`."
function get_asked_types(question::MethodQuestion, types)
    all_types = Any[question.types...]
    all_types[findall(isnothing, question.types)] = collect(Any, types)
    return Tuple{all_types...}
end

"The answer of Julia for values of `types`. The method for `question.default` does not count."
function ask_julia(question::MethodQuestion, types)
    asked = get_asked_types(question, types)
    Base.invokelatest(hasmethod, question.asked, asked) || return false
    return question.default === nothing || Base.invokelatest(which, question.asked, asked).sig != get_default_signature(question)
end

"The signature of the method that does not count, or `nothing`."
get_default_signature(question::MethodQuestion) = question.default === nothing ? nothing : Tuple{typeof(question.asked), question.default.parameters...}

"""
The types of the arguments that the question asks for, in the signature of a method of the function, as one
tuple type. It is `nothing` when the method takes another count of values, or not each fixed type.
"""
function find_answered_types(question::MethodQuestion, method::Method)
    parameters = Any[Base.unwrap_unionall(method.sig).parameters[2:end]...]
    count = length(question.types)
    if !isempty(parameters) && Base.isvarargtype(parameters[end])
        length(parameters) - 1 <= count || return nothing
        last_type = Base.unwrapva(pop!(parameters))
        append!(parameters, fill(last_type, count - length(parameters)))
    end
    length(parameters) == count || return nothing
    get_type(parameter) = Base.rewrap_unionall(parameter, method.sig)
    all(place -> question.types[place] === nothing || question.types[place] <: get_type(parameters[place]), 1:count) || return nothing
    return Base.rewrap_unionall(Tuple{parameters[findall(isnothing, question.types)]...}, method.sig)
end

"The types of Julia that Giulia has: those of the language, and those of its library."
function find_giulia_types(names::ProgramNames)
    from_library = [getglobal(Base, Symbol(name)) for name in sort!(collect(keys(names.library.types))) if isdefined(Base, Symbol(name))]
    filter!(type -> type isa Type && find_library_type(names, type) !== nothing, from_library)
    return unique!(Any[collect(keys(GIULIA_TYPES)); Vector; AbstractVector; Tuple; NamedTuple; from_library])
end

"Whether Giulia has a name for each of the types. A method of Julia with another type, such as `BigInt`, can answer for no value in Giulia."
function can_name_types(names::ProgramNames, types)
    any(==(Type{Union{}}), Base.unwrap_unionall(types).parameters) && return false
    c = Conversion(names, Main)
    for part in Base.unwrap_unionall(types).parameters
        write_type_value!(c, Base.rewrap_unionall(part, types))
    end
    return isempty(c.reasons)
end

"The types that the definitions make."
function find_program_types(names::ProgramNames, definitions::Vector{Definition})
    things = [find_defined_thing(names, definition) for definition in definitions if makes_type(definition)]
    values = [find_meaning(names, thing...).value for thing in things if thing !== nothing]
    return filter!(value -> value isa Type, values)
end

"""
The types for which the answer is `true`, each as one tuple type. A type below another one of the list
is not in it. When two of them have common values, the types of these values are in the list too, so a
call always has one method that fits best.
"""
function find_true_answers(question::MethodQuestion, names::ProgramNames, program_types)
    giulia_types = find_giulia_types(names)
    others = ntuple(_ -> giulia_types, count(isnothing, question.types) - 1)
    found = Any[Tuple{types...} for types in Iterators.product([giulia_types; program_types], others...) if ask_julia(question, types)]
    for method in Base.invokelatest(methods, question.asked)
        types = find_answered_types(question, method)
        types === nothing || method.sig == get_default_signature(question) || push!(found, types)
    end
    filter!(types -> can_name_types(names, types), found)
    return sort!(add_shared_types!(keep_widest_types(found)); by = string)
end

"The types that are not below another one of the list."
function keep_widest_types(types)
    kept = Any[]
    for type in types
        is_below_one(type, kept) && continue
        single = Any[type]
        kept = [filter(other -> !is_below_one(other, single), kept); single]
    end
    return kept
end

"Whether one of `others` has each value of `type`."
function is_below_one(type, others::Vector{Any})
    for other in others
        type <: other && return true
    end
    return false
end

"Add the types of the values that two types of the list have in common."
function add_shared_types!(types)
    place = 2
    while place <= length(types)
        for other in types[1:place-1]
            shared = typeintersect(types[place], other)
            shared === Union{} || shared in types || push!(types, shared)
        end
        place += 1
    end
    return types
end

"One method that gives `answer` for the types, or for each value when `types` is `nothing`."
function make_answer(question::MethodQuestion, neighbor::Definition, types, answer::Bool)
    arguments = Any[Symbol("argument_", place) for place in 1:count(isnothing, question.types)]
    if types !== nothing
        parts = Any[Base.rewrap_unionall(part, types) for part in Base.unwrap_unionall(types).parameters]
        Tuple{parts...} == types || error("the arguments of a method of ", question.asked, " share a type parameter: ", types)
        arguments = Any[Expr(:(::), name, part) for (name, part) in zip(arguments, parts)]
    end
    call = Expr(:call, GlobalRef(question.owner, question.name), arguments...)
    form = Expr(:function, Expr(:(::), call, GlobalRef(Core, :Bool)), Expr(:block, Expr(:return, answer)))
    return Definition(:method, question.owner, neighbor.file, neighbor.line, form, form, ADDED)
end

"The methods for all questions of the rules. They stand at the first definition of the module that has the question."
function make_method_answers(names::ProgramNames, definitions::Vector{Definition})
    made = Definition[]
    program_types = isempty(names.rules.method_questions) ? Type[] : find_program_types(names, definitions)
    for question in names.rules.method_questions
        question.asked === nothing && continue
        place = findfirst(definition -> definition.owner === question.owner, definitions)
        place === nothing && continue
        neighbor = definitions[place]
        push!(made, make_answer(question, neighbor, nothing, false))
        append!(made, [make_answer(question, neighbor, types, true) for types in find_true_answers(question, names, program_types)])
    end
    return made
end

"The question of the rules for a call of `applicable` with `count` values, or `nothing`. The function `asked` is `nothing` when only the run knows it."
function find_method_question(names::ProgramNames, asked, count::Int)
    fits(question) = question.asked === asked && question.default === nothing && length(question.types) == count && all(isnothing, question.types)
    place = findfirst(fits, names.rules.method_questions)
    return place === nothing ? nothing : names.rules.method_questions[place]
end
