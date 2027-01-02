# The constants with the value that Julia computed. The program computes the value of a constant of a fixed
# type, as `ComputedConstant.jl` says. When Giulia can not run this computation, the constant gets the value as written data. The report names each such constant.

"The form of a constant with the value that Julia computed."
const STORED_VALUE = :stored_value

"""
The code that makes `value` from plain values, or `nothing` when a part of it has no such code: a function
that captures values, or a struct whose constructors do not take its fields.
"""
function make_value_code(value)
    value === nothing && return GlobalRef(Core, :nothing)
    value isa Union{Symbol, Number, Char, String} && return wrap_literal(value)
    value isa Union{Type, Module} && return value
    value isa Enum && return GlobalRef(parentmodule(typeof(value)), Symbol(value))
    isprimitivetype(typeof(value)) && return wrap_literal(value)
    value isa Function && return is_global_function(value) ? value : nothing
    value isa Tuple && return make_parts_code(parts -> Expr(:tuple, parts...), value)
    value isa NamedTuple && return make_parts_code(parts -> Expr(:tuple, Expr(:parameters, map((name, part) -> Expr(:kw, name, part), keys(value), parts)...)), values(value))
    value isa Vector && return make_parts_code(parts -> Expr(:ref, eltype(value), parts...), value)
    if value isa Dict
        make_pair(key, part) = Expr(:call, GlobalRef(Base, :(=>)), mark_exact_tuple(keytype(value), key), mark_exact_tuple(valtype(value), part))
        return make_parts_code(collect(keys(value))) do key_codes
            make_parts_code(parts -> Expr(:call, typeof(value), map(make_pair, key_codes, parts)...), collect(values(value)))
        end
    end
    isstructtype(typeof(value)) && !ismutabletype(typeof(value)) || return nothing
    fields = Any[getfield(value, place) for place in 1:fieldcount(typeof(value))]
    constructor = find_field_constructor(value, fields)
    return constructor === nothing ? nothing : make_parts_code(parts -> Expr(:call, constructor, parts...), fields)
end

"""
The code of a tuple with its exact `type`, or the same code for another type. The parts of the tuple can come from
constructors that have an open result type in Giulia, and a dictionary there takes only a tuple whose parts have the exact types.
"""
mark_exact_tuple(type, code) = type <: Tuple && isconcretetype(type) ? Expr(:(::), code, type) : code

"The code that `join_codes` makes from the codes of `values`, or `nothing` when a value has no code."
function make_parts_code(join_codes::Function, values)
    codes = Any[make_value_code(value) for value in values]
    return any(isnothing, codes) ? nothing : join_codes(codes)
end

is_global_function(value::Function) =
    isdefined(parentmodule(value), nameof(value)) && getglobal(parentmodule(value), nameof(value)) === value

"The type that makes `value` again from its `fields`, without its type parameters when the fields give them, or `nothing`."
function find_field_constructor(value, fields)
    type = typeof(value)
    for constructor in unique((type.name.wrapper, type))
        copy = try
            Base.invokelatest(constructor, fields...)
        catch
            continue
        end
        has_same_content(copy, value) && return constructor
    end
    return nothing
end

"The definition `index` with the value that Julia computed, or `nothing` when it is no constant with a computed value of a fixed type."
function write_stored_value(program::ConvertedProgram, index::Int)
    names = program.names; converted = program.definitions[index]
    converted.definition.kind === :constant && converted.thing in names.computed_constants && !(:replacement in converted.forms) || return nothing
    has_fixed_type(names.rules.fixed_types, find_meaning(names, converted.thing...).value) || return nothing
    stored = convert_definition(names, converted.definition, Set([STORED_VALUE]))
    return is_accepted(stored) ? stored : nothing
end

"The constants of the program that can have the value that Julia computed, by their indices, each with this text."
function write_stored_values(program::ConvertedProgram)
    texts = Dict(index => write_stored_value(program, index) for index in eachindex(program.definitions))
    return Dict{Int, ConvertedDefinition}(filter!(row -> row.second !== nothing, texts))
end

"The start of the name of each branch of the new store that has questions for the constants."
const QUESTION_BRANCH = "questions"

"The most questions of one request. Giulia answers a request in one memory region, which a large program fills almost."
const LARGEST_QUESTION_COUNT = 100

"""
Those of the constants `indices` that get a value when Giulia runs their computation. The trial branch has the program. When
the server has a fault, such as a full memory region, each half of the constants gets a request of its own. A constant that
has a fault alone gives no value, and `faults` gets the text of this fault.
"""
function find_running_constants(program::ConvertedProgram, indices, command::String, faults::Dict{Int, String} = Dict{Int, String}())
    isempty(indices) && return Int[]
    length(indices) > LARGEST_QUESTION_COUNT &&
        return reduce(vcat, [find_running_constants(program, part, command, faults) for part in Iterators.partition(indices, LARGEST_QUESTION_COUNT)])
    answer = ask_constant_questions(program, indices, command)
    if is_server_fault(answer)
        length(indices) == 1 && (faults[only(indices)] = answer["error"]; return Int[])
        middle = length(indices) ÷ 2
        return reduce(vcat, [find_running_constants(program, part, command, faults) for part in (indices[1:middle], indices[middle+1:end])])
    end
    without_value = Set(entry["test"] for entry in [answer["problems"]; answer["blocked"]])
    return filter(index -> !(string(make_question_name(index), "()") in without_value), indices)
end

make_question_name(index::Int) = string("test_constant_value_", index)

"The answer of Giulia to one question for each of the constants `indices`: a run of their computations, or the fault of the server."
function ask_constant_questions(program::ConvertedProgram, indices, command::String)
    get_text(thing) = string(get_name(program.names, thing), is_constant_function(program.names, thing) ? "()" : "")
    question(index) = string("function ", make_question_name(index), "()\n    value = ", get_text(program.definitions[index].thing), "\n    return true\nend\n\n")
    # A branch with the name of a deleted one gets its process, and the first change there reads the whole program again.
    branch = string(QUESTION_BRANCH, '-', first(indices), '-', last(indices))
    ask_command(command, ["delete-branch", branch])
    number = ask_command(command, ["branch", branch, TRIAL_BRANCH])["program"]
    answer = ask_command(command, ["set", branch, "--from", string(number), "--all"]; input = join(question(index) for index in indices))
    haskey(answer, "errors") && !haskey(answer, "program") && error("Giulia refuses the questions for the constants: ", first(string(answer["errors"]), 1000))
    haskey(answer, "program") && (answer = ask_command(command, ["test", branch, "--again", map(make_question_name, indices)..., "--all"]))
    ask_command(command, ["delete-branch", branch])
    haskey(answer, "problems") || is_server_fault(answer) || error("Giulia does not run the questions for the constants: ", first(string(answer), 1000))
    return answer
end

"""
The definitions that the constant `index` needs and that Giulia does not take, each with its reasons. The nearest one
is the first. The converter does not know which method a call selects, so a definition of the list can be one that the
computation does not call.
"""
function find_missing_parts(program::ConvertedProgram, answer::GiuliaAnswer, kept, index::Int)
    definitions = program.definitions
    kept = Set(kept)
    places = Dict{Thing, Vector{Int}}()
    foreach(place -> definitions[place].thing === nothing || push!(get!(places, definitions[place].thing, Int[]), place), eachindex(definitions))
    can_call(need, place) = definitions[place].definition.kind !== :method || need.count == -1 || need.count in definitions[place].counts
    texts = String[]
    seen = Set([index]); waiting = [index]
    while !isempty(waiting)
        place = popfirst!(waiting)
        if !(place in kept)
            verdict = get(answer.verdicts, place, nothing)
            reasons = sort!([get_reason_text(reason) for reason in keys(definitions[place].reasons)])
            isempty(reasons) && verdict !== nothing && !isempty(verdict.message) && (reasons = [verdict.message])
            push!(texts, string("`", get_name(program.names, definitions[place].thing), "`", isempty(reasons) ? "" : ": ", join(reasons, "; ")))
            place == index || continue
        end
        for need in definitions[place].needs, next in get(places, need.thing, Int[])
            can_call(need, next) && !(next in seen) && (push!(seen, next); push!(waiting, next))
        end
    end
    return texts
end

"""
Give the value that Julia computed to each constant of a fixed type whose computation Giulia can not run. `kept` has the
definitions of the program in the trial branch. The result has the indices of the constants that changed.
"""
function store_missing_values!(answer::GiuliaAnswer, program::ConvertedProgram, kept::Vector{Int}, command::String)
    stored = write_stored_values(program)
    faults = Dict{Int, String}()
    running = find_running_constants(program, sort!([index for index in keys(stored) if index in kept]), command, faults)
    changed = sort!(setdiff!(collect(keys(stored)), running))
    foreach(index -> answer.stored_values[index] = find_missing_parts(program, answer, kept, index), changed)
    foreach(((index, fault),) -> pushfirst!(answer.stored_values[index], string("a request for this constant alone gives ", fault)), faults)
    foreach(index -> program.definitions[index] = stored[index], changed)
    return changed
end
