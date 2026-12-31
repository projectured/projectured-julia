# The methods that only stop. Giulia checks a program before it runs, so one definition that is not there
# blocks each test that can reach it, also when no run of the test calls it. For a run of a program, each
# such method can get a body that stops with an error, and the error names the method. A constant gets the
# value that Julia computed. The report still counts the method as refused.
#
# A part of a program can also have a list of the methods that its runs call in Julia. Then each other method
# of the part has such a body too, and the part does not reach what only this method needs. A list has only
# files of the program, so a method of a library of C keeps its body.

"The form of a method whose body only stops, because Giulia does not take its own body."
const STOPPING_BODY = :stopping_body

"The form of such a method whose default values only stop too, because Giulia does not take one of them."
const STOPPING_DEFAULTS = :stopping_defaults

"The form of a method in which only the statements without a text stop. Nothing reads the value of such a statement, so the method needs no other value in its place."
const STOPPING_STATEMENTS = :stopping_statements

"Why a method only stops: the converter or Giulia refused it, the list of a part does not have it, or no code of the part makes a value for it. The error starts with this text."
const STOP_CAUSES = (refused = "the program has no text for ", idle = "the list of the methods that run does not have ", unmade = "no code of the part makes a value for ")

"The function of Giulia that stops at a form that is not there. It ends a test, and no `catch` of the test takes the stop. An executable throws a `MissingFormError`."
const MISSING_FORM_STOP = "stop_at_missing_form"

"The cause in the text of a method that only stops."
find_stop_cause(converted::ConvertedDefinition) = something(findfirst(cause -> occursin(cause, converted.text), STOP_CAUSES), :refused)

"""
The definition `index` with a body that only stops, or `nothing` when it is no method, a test, a function that starts the
program, or a method whose head Giulia does not take. The error has the text of `cause` and then the name of the method, with
the names of the methods that the program leaves out because of it.
A method that stops already needs one more form in `forms`.
"""
function write_stopping_method(program::ConvertedProgram, index::Int, cause::Symbol = :refused; forms = ())
    names = program.names; old = program.definitions[index]; definition = old.definition
    definition.kind === :method && old.thing !== nothing && !haskey(names.tests, old.thing) && !(old.thing in names.starts) || return nothing
    STOPPING_BODY in old.forms && issubset(forms, old.forms) && return nothing
    text = string(STOP_CAUSES[cause], join([get_definition_name(names, definition, old.thing); get(names.left_out, definition, String[])], ", or "))
    body = Expr(:block, Expr(:support, MISSING_FORM_STOP, text))
    signature = STOPPING_DEFAULTS in forms ? stop_defaults(definition.form.args[1], text) : definition.form.args[1]
    form = Expr(definition.form.head, signature, body)
    new = convert_definition(names, Definition(definition.kind, definition.owner, definition.file, definition.line, definition.written, form, definition.macro_name), Set([:result_type, STOPPING_BODY, forms...]))
    is_accepted(new) || return nothing
    return ConvertedDefinition(definition, new.thing, new.counts, new.text, new.reasons, new.needs, new.forms)
end

"""
The refused method `index` with a stop in the place of each statement that has no text and whose value nobody reads, or `nothing` when
the converter still refuses it. A run of the method works until it reaches such a statement. When the first statement is one of them, the
result is `nothing` too, because a body that only stops says the same.
"""
function write_partial_method(program::ConvertedProgram, index::Int)
    names = program.names; old = program.definitions[index]; definition = old.definition
    definition.kind === :method && old.thing !== nothing && !is_accepted(old) && !haskey(names.tests, old.thing) && !(old.thing in names.starts) || return nothing
    new = convert_definition(names, definition, union(old.forms, Set([STOPPING_STATEMENTS])))
    lines = split(new.text, '\n')
    return is_accepted(new) && !(length(lines) > 1 && startswith(lines[2], string("    ", MISSING_FORM_STOP, "("))) ? new : nothing
end

"The signature of a method in which each default value stops with the error `text`."
function stop_defaults(x, text::String)
    x isa Expr || return x
    x.head === :kw || return Expr(x.head, map(part -> stop_defaults(part, text), x.args)...)
    stop = Expr(:support, "stop_call", text)
    return Expr(:kw, x.args[1], get_head(x.args[1]) === :(::) ? Expr(:(::), stop, x.args[1].args[end]) : stop)
end

"""
Give the definition `index` a body that stops, and write down the `verdict` about its own body. In a method that the converter refuses,
only the statements without a text stop when this is possible (`write_partial_method`). When Giulia refuses this text, the whole body
only stops. When the converter or Giulia refuses the method with such a body too, the default values of the method stop. A constant gets
the value that Julia computed. The result is `false` when the definition has no such text.
"""
function stop_method!(answer::GiuliaAnswer, program::ConvertedProgram, index::Int, verdict::GiuliaVerdict)
    stored = STORED_VALUE in program.definitions[index].forms ? nothing : write_stored_value(program, index)
    if stored !== nothing
        program.definitions[index] = stored
        answer.stored_values[index] = [verdict.message]
        return true
    end
    old = program.definitions[index]
    is_stopped = STOPPING_BODY in old.forms; is_partial = STOPPING_STATEMENTS in old.forms
    stopping = is_stopped ? nothing : write_partial_method(program, index)
    stopping === nothing && (stopping = is_stopped ? write_stopping_method(program, index, find_stop_cause(old); forms = [old.forms..., STOPPING_DEFAULTS]) : write_stopping_method(program, index))
    stopping === nothing && !is_stopped && (stopping = write_stopping_method(program, index; forms = [STOPPING_DEFAULTS]))
    stopping === nothing && return false
    program.definitions[index] = stopping
    STOPPING_STATEMENTS in stopping.forms ? push!(answer.partial_methods, index) : delete!(answer.partial_methods, index)
    (is_stopped || is_partial) && return true
    answer.own_definitions[index] = old
    answer.stopping_methods[index] = verdict
    return true
end

"""
Give each method that only stops because of an answer of Giulia its own text again, and give the indices of these methods. The text has
the forms that the answers asked for before. A call of a method with an error has no complete type, so a message about a correct caller
can come from this error. After the last question such an error is gone, and the next answer shows which methods Giulia really refuses.
"""
function restore_stopped_methods!(answer::GiuliaAnswer, program::ConvertedProgram)
    restored = sort!([index for index in keys(answer.stopping_methods) if is_accepted(answer.own_definitions[index])])
    for index in restored
        program.definitions[index] = pop!(answer.own_definitions, index)
        delete!(answer.stopping_methods, index)
    end
    return restored
end

"""
Give back each method that only stops because of an answer of Giulia and that Giulia accepts when only this method changes. Methods that
call each other stop in the same round, also when only one of them has an error. And a method that stops gives a more general result, so a
correct caller can have an error because of it. A method that comes back can change this answer for another one, so the search ends when no
method comes back. The result has the indices of the methods that came back.
"""
function restore_accepted_methods!(answer::GiuliaAnswer, program::ConvertedProgram, trial::TrialProgram)
    restored = Int[]
    while true
        waiting = sort!([index for index in keys(answer.stopping_methods) if is_accepted(answer.own_definitions[index])])
        found = filter(index -> restore_accepted_method!(answer, program, trial, index), waiting)
        isempty(found) && return sort!(restored)
        append!(restored, found)
    end
end

"Send the own text of the method `index` alone, also in another form when the answer asks for it. When Giulia refuses it, the method keeps the body that only stops, and the result is `false`."
function restore_accepted_method!(answer::GiuliaAnswer, program::ConvertedProgram, trial::TrialProgram, index::Int)
    stopping = program.definitions[index]
    program.definitions[index] = answer.own_definitions[index]
    slot = compute_slot(stopping)
    while true
        entries = try_definition!(trial, write_source_form(program.names, program.definitions[index]).text)
        if isempty(entries)
            delete!(answer.stopping_methods, index); delete!(answer.own_definitions, index)
            answer.verdicts[index] = GiuliaVerdict(:accepted, "")
            return true
        end
        messages = [entry["message"] for entry in entries if normalize_slot(get(entry, "slot", slot)) == slot]
        has_other_form = count(message -> write_other_form!(program, index, message), messages) > 0 && is_accepted(program.definitions[index])
        has_other_form || leave_source_form!(program, index, first(entries)["message"]) || break
    end
    program.definitions[index] = stopping
    return false
end

"Give each method that the converter refuses a body that only stops, each such constant the value that Julia computed, and each function without a method one that stops."
function stop_unconverted_methods!(answer::GiuliaAnswer, program::ConvertedProgram)
    for (index, converted) in enumerate(program.definitions)
        is_accepted(converted) || stop_method!(answer, program, index, make_refused_verdict(converted))
    end
    stop_empty_functions!(answer, program)
    return nothing
end

"The verdict of the converter about a definition that it refuses: the texts of its reasons."
make_refused_verdict(converted::ConvertedDefinition) = GiuliaVerdict(:refused, join(sort!([get_reason_text(reason) for reason in keys(converted.reasons)]), "; "))

"""
Give each method that a person wrote and that is not in the list `run_methods` a body that only stops. A method that is
written in one of the modules `whole_modules` keeps its own body, and so does a method that another module adds to one of
their functions. The error of a stopping body says that the list does not have the method, so a run that calls it shows
what the list lacks. Some of these methods with a tuple in their signature leave the program (`leave_out_tuple_methods!`).
"""
function stop_idle_methods!(program::ConvertedProgram, run_methods::Vector{String}, whole_modules::Vector{Module})
    in_list = Set(run_methods); idle = Dict{Int, ConvertedDefinition}()
    for (index, name) in collect_definition_names(program)
        name in in_list && continue
        converted = program.definitions[index]
        is_inside_module(converted.definition.owner, whole_modules) && continue
        converted.thing === nothing || !is_inside_module(first(converted.thing), whole_modules) || continue
        is_foreign_module(program.names.rules, program.definitions[index].definition.owner) && continue
        stopping = write_stopping_method(program, index, :idle)
        stopping === nothing || (program.definitions[index] = stopping; idle[index] = converted)
    end
    return leave_out_tuple_methods!(program, idle)
end

"""
Take each method out of the program that has a tuple with written part types in its signature, such as `Tuple{Nothing, Any}`, when
another method stops for all its calls. Only the methods of `idle` take part. They stop because the list does not have them, and `idle` has
each of them with its own body. Giulia selects no method by the types in a tuple that only the run knows, so one such method stops each open
call of its function, also in the library. The error of the other method has both names, and the report has the count.
"""
function leave_out_tuple_methods!(program::ConvertedProgram, idle::Dict{Int, ConvertedDefinition})
    empty!(program.names.left_out)
    by_thing = Dict{Thing, Vector{Int}}()
    foreach(index -> push!(get!(Vector{Int}, by_thing, idle[index].thing), index), sort!(collect(keys(idle))))
    left_out = Int[]; changed = Set{Int}()
    for indices in filter!(indices -> length(indices) > 1, collect(values(by_thing)))
        types = Dict(index => compute_call_type(idle[index].definition) for index in indices)
        filter!(index -> types[index] !== nothing, indices)
        others = filter(index -> !has_tuple_parts(types[index]), indices)
        waiting = filter(index -> has_tuple_parts(types[index]) && has_one_method(idle[index].definition), indices)
        gone = Any[]
        while true
            find_other(index) = findfirst(other -> takes_all_calls(types[other], types[index], gone), others)
            place = findfirst(index -> find_other(index) !== nothing, waiting)
            place === nothing && break
            index = popat!(waiting, place); other = others[find_other(index)]
            push!(get!(Vector{String}, program.names.left_out, idle[other].definition), get_definition_name(program.names, idle[index].definition, idle[index].thing))
            push!(left_out, index); push!(changed, other); push!(gone, types[index])
        end
    end
    for index in changed
        program.definitions[index] = idle[index]
        program.definitions[index] = write_stopping_method(program, index, :idle)
    end
    deleteat!(program.definitions, sort!(left_out))
    return nothing
end

"Whether an argument of a call with the types `type` has a tuple type with written part types, also as one type of a union."
function has_tuple_parts(type)
    has_parts(x) = x isa TypeVar ? has_parts(x.ub) : x isa Core.TypeofVararg ? isdefined(x, :T) && has_parts(x.T) : x isa UnionAll ? has_parts(Base.unwrap_unionall(x)) :
        x isa Union ? any(has_parts, Base.uniontypes(x)) : x isa DataType && x.name === Tuple.name && x !== Tuple
    return any(has_parts, Base.unwrap_unionall(type).parameters[2:end])
end

"Whether a definition makes only one method: it has no default value and no keyword."
has_one_method(definition::Definition) = !any(argument -> get_head(argument) in (:kw, :parameters), get_signature_call(definition.form.args[1]).args)

"""
Whether each call that Julia gives to the method for the types `type` goes to the method for the types `other` when the first one is not
there. No other method is between them, and the methods for the types `gone` left the program before.
"""
function takes_all_calls(other, type, gone::Vector{Any} = Any[])
    type <: other || return false
    all_methods = Base._methods_by_ftype(Tuple{Base.unwrap_unionall(type).parameters[1], Vararg{Any}}, -1, Base.get_world_counter())
    is_between(signature) = typeintersect(signature, type) !== Union{} && !(signature in [type, other, gone...]) &&
        !Base.morespecific(signature, type) && !Base.morespecific(other, signature)
    return !any(match -> is_between(match.method.sig), all_methods)
end

"Whether `owner` is one of `modules`, or a module inside of one."
is_inside_module(owner::Module, modules::Vector{Module}) =
    owner in modules || parentmodule(owner) !== owner && is_inside_module(parentmodule(owner), modules)

"""
Give each function that has no method in the program one that takes no value of a run, because no value has the type `Never`. So a call of
the function throws a `MethodError` in the run, and `hasmethod` gives `false`, both as in Julia. Giulia refuses a call of a function
without a method before the run, and its message about this method asks for a call that selects its method in the run.

A function that is a value gets such a method too when none of its methods can have a text, for example because each one takes a type that
Giulia does not have. Else the code with the value stops too, such as the table of a module.
"""
function stop_empty_functions!(answer::GiuliaAnswer, program::ConvertedProgram)
    names = program.names
    with_methods = Set(converted.thing for converted in program.definitions if converted.definition.kind !== :function_name && (converted.definition.kind !== :method || is_accepted(converted)))
    values = Set(need.thing for converted in program.definitions for need in converted.needs if need.count == -1)
    for (index, converted) in enumerate(program.definitions)
        (; definition, thing) = converted
        (thing === nothing || thing in with_methods) && continue
        is_lost_value = definition.kind === :method && thing in values && is_own_thing(names, thing) && !haskey(names.tests, thing) && !(thing in names.starts)
        definition.kind === :function_name || is_lost_value || continue
        name = get_name(names, thing)
        text = string("function ", name, "(value::Never, values...)::Any\n    ", MISSING_FORM_STOP, "(\"no method of ", name, " is in the program\")\nend")
        answer.own_definitions[index] = converted
        is_lost_value && (answer.stopping_methods[index] = make_refused_verdict(converted); push!(with_methods, thing))
        program.definitions[index] = ConvertedDefinition(definition, thing, 0:typemax(Int), text, Dict{Reason, Int}(), is_lost_value ? Set{Need}() : converted.needs, union(converted.forms, (STOPPING_BODY,)))
    end
    return nothing
end

"Give each method and each function that stops its own text again, for the report about a program with such methods."
restore_own_texts!(answer::GiuliaAnswer, program::ConvertedProgram) = foreach(((index, own),) -> program.definitions[index] = own, answer.own_definitions)

"""
The definitions of `wrong` that need another one of `wrong`, also through other definitions, when this one does not
need them. A call of a method with an error has no complete type, so the error of the caller can go away with it.
At least one definition of `wrong` is not in the result.
"""
function find_waiting_callers(program::ConvertedProgram, sent, wrong)
    users = make_user_table(program, sent)
    callers = Dict(index => intersect!(find_blocked(program, sent, [index]; with_library = true, users), wrong) for index in wrong)
    return Set{Int}(index for index in wrong if any(other -> index in callers[other] && !(other in callers[index]), wrong))
end
