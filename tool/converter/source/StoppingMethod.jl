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
program, or a method whose head Giulia does not take. The error has the text of `cause` and then the name of the method.
The default values stop too (`make_stopping_signature`).
A method that stops already needs one more form in `forms`.
"""
function write_stopping_method(program::ConvertedProgram, index::Int, cause::Symbol = :refused; forms = ())
    names = program.names; old = program.definitions[index]; definition = old.definition
    definition.kind === :method && old.thing !== nothing && !haskey(names.tests, old.thing) && !(old.thing in names.starts) || return nothing
    STOPPING_BODY in old.forms && issubset(forms, old.forms) && return nothing
    text = string(STOP_CAUSES[cause], get_definition_name(names, definition, old.thing))
    body = Expr(:block, Expr(:support, MISSING_FORM_STOP, text))
    form = Expr(definition.form.head, make_stopping_signature(definition.form.args[1], text), body)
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
    definition.kind === :method && old.thing !== nothing && !is_accepted(old) && !has_known_gap(old) && !haskey(names.tests, old.thing) && !(old.thing in names.starts) || return nothing
    new = convert_definition(names, definition, union(old.forms, Set([STOPPING_STATEMENTS])))
    lines = split(new.text, '\n')
    return is_accepted(new) && !(length(lines) > 1 && startswith(lines[2], string("    ", MISSING_FORM_STOP, "("))) ? new : nothing
end

"""
The signature of a method that only stops: each default value stops with the error `text`, a keyword has no type, and a result type with `Type` in it is `Any`.
No run uses these parts, so Giulia must not refuse the method because of one of them. A type parameter that only such a part used goes away.
"""
function make_stopping_signature(x, text::String)
    head = get_head(x)
    if head === :where
        signature = make_stopping_signature(x.args[1], text); parameters = x.args[2:end]
        is_idle(parameter) = (name = (split_bound(parameter)[1],); mentions_name(x.args[1], name) && !mentions_name(signature, name) && !any(other -> other !== parameter && mentions_name(other, name), parameters))
        kept = filter(!is_idle, parameters)
        return isempty(kept) ? signature : Expr(:where, signature, kept...)
    end
    head === :(::) && get_head(x.args[1]) === :call && return Expr(:(::), make_stopping_signature(x.args[1], text), has_part(names_type_of_types, x.args[2]) ? :Any : x.args[2])
    return head === :call ? Expr(:call, map(argument -> stop_default(argument, text), x.args)...) : x
end

"An argument of a method that only stops, or its keywords, with the default values of `make_stopping_signature`."
function stop_default(x, text::String)
    get_head(x) === :parameters && return Expr(:parameters, map(keyword -> drop_type(stop_default(keyword, text)), x.args)...)
    return get_head(x) === :kw ? Expr(:kw, x.args[1], Expr(:support, "stop_call", text)) : x
end

"A keyword without its type."
drop_type(x) = get_head(x) === :kw ? Expr(:kw, drop_type(x.args[1]), x.args[2]) : get_head(x) === :(::) ? x.args[1] : x

"""
Give the definition `index` a body that stops, and write down the `verdict` about its own body. In a method that the converter refuses,
only the statements without a text stop when this is possible (`write_partial_method`). When Giulia refuses this text, the whole body
only stops. A constant gets the value that Julia computed. The result is `false` when the definition has no such text, or when it stops already.
"""
function stop_method!(answer::GiuliaAnswer, program::ConvertedProgram, index::Int, verdict::GiuliaVerdict)
    stored = STORED_VALUE in program.definitions[index].forms ? nothing : write_stored_value(program, index)
    if stored !== nothing
        program.definitions[index] = stored
        answer.stored_values[index] = [verdict.message]
        return true
    end
    old = program.definitions[index]
    STOPPING_BODY in old.forms && return false
    is_partial = STOPPING_STATEMENTS in old.forms
    stopping = write_partial_method(program, index)
    stopping === nothing && (stopping = write_stopping_method(program, index))
    stopping === nothing && return false
    program.definitions[index] = stopping
    STOPPING_STATEMENTS in stopping.forms ? push!(answer.partial_methods, index) : delete!(answer.partial_methods, index)
    is_partial && return true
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
        append!(restored, found)
        isempty(found) && break
    end
    move_trial_branch!(trial)
    return sort!(restored)
end

"Send the own text of the method `index` alone, also in another form when the answer asks for it. When Giulia refuses it, the method keeps the body that only stops, and the result is `false`."
function restore_accepted_method!(answer::GiuliaAnswer, program::ConvertedProgram, trial::TrialProgram, index::Int)
    stopping = program.definitions[index]
    program.definitions[index] = answer.own_definitions[index]
    slot = compute_slot(stopping); tried = Set{Set{Symbol}}()
    while true
        entries = try_definition!(trial, write_source_form(program.names, program.definitions[index]).text)
        if isempty(entries)
            delete!(answer.stopping_methods, index); delete!(answer.own_definitions, index)
            answer.verdicts[index] = GiuliaVerdict(:accepted, "")
            return true
        end
        messages = [entry["message"] for entry in entries if normalize_slot(get(entry, "slot", slot)) == slot]
        has_other_form = count(message -> write_other_form!(program, index, message, tried), messages) > 0 && is_accepted(program.definitions[index])
        has_other_form || leave_new_form!(program, index, first(entries)["message"]) || break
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

"""
The functions and the constants of the program that no definition of the text gives, because the converter refuses each of their definitions.
A type is not in the result: `find_missing_types` gives another type in its place.
"""
function find_lost_things(program::ConvertedProgram)
    names = program.names
    given = Set(converted.thing for converted in program.definitions if is_accepted(converted))
    is_lost(converted) = converted.definition.kind in (:method, :constant) && converted.thing !== nothing && !(converted.thing in given) &&
        is_own_thing(names, converted.thing) && !haskey(names.tests, converted.thing) && find_meaning(names, converted.thing...).kind !== :type
    return Set{Thing}(converted.thing for converted in program.definitions if is_lost(converted))
end

"""
Stop each definition that needs a function or a constant that no definition of the text gives. Giulia would refuse it in the first answer, and the
program would need one more answer. A start of the program only leaves out the first value of such a constant. A constant that can not have a
text because of this is the next one that is not there, so the search ends when it finds no new one.
"""
function stop_users_of_lost_names!(answer::GiuliaAnswer, program::ConvertedProgram)
    names = program.names
    while true
        lost = setdiff(find_lost_things(program), names.lost_things)
        isempty(lost) && return nothing
        union!(names.lost_things, lost)
        for (index, old) in enumerate(program.definitions)
            is_accepted(old) && !(:replacement in old.forms) && any(need -> need.thing in lost, old.needs) || continue
            # A body that only stops needs such a name in its head, in a default value.
            new = STOPPING_BODY in old.forms ? nothing : convert_definition(names, old.definition, old.forms)
            new === nothing || (program.definitions[index] = new)
            new !== nothing && is_accepted(new) || stop_method!(answer, program, index, make_refused_verdict(program.definitions[index]))
        end
    end
end

"The verdict of the converter about a definition that it refuses: the texts of its reasons."
make_refused_verdict(converted::ConvertedDefinition) = GiuliaVerdict(:refused, join(sort!([get_reason_text(reason) for reason in keys(converted.reasons)]), "; "))

"""
Give each method that a person wrote and that is not in the list `run_methods` a body that only stops. A method that is
written in one of the modules `whole_modules` keeps its own body, and so does a method that another module adds to one of
their functions. The error of a stopping body says that the list does not have the method, so a run that calls it shows
what the list lacks.
"""
function stop_idle_methods!(program::ConvertedProgram, run_methods::Vector{String}, whole_modules::Vector{Module})
    in_list = Set(run_methods)
    for (index, name) in collect_definition_names(program)
        name in in_list && continue
        converted = program.definitions[index]
        is_inside_module(converted.definition.owner, whole_modules) && continue
        converted.thing === nothing || !is_inside_module(first(converted.thing), whole_modules) || continue
        is_foreign_module(program.names.rules, program.definitions[index].definition.owner) && continue
        stopping = write_stopping_method(program, index, :idle)
        stopping === nothing || (program.definitions[index] = stopping)
    end
    return nothing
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
