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

"""
The definition `index` with a body that only stops, or `nothing` when it is no method, a test, a function that starts the
program, or a method whose head Giulia does not take. The error has the text `cause` and then the name of the method.
"""
function write_stopping_method(program::ConvertedProgram, index::Int, cause::String = "the program has no text for ")
    names = program.names; old = program.definitions[index]; definition = old.definition
    definition.kind === :method && old.thing !== nothing && !(STOPPING_BODY in old.forms) && !haskey(names.tests, old.thing) && !(old.thing in names.starts) || return nothing
    text = string(cause, get_definition_name(names, definition, old.thing))
    body = Expr(:block, Expr(:call, GlobalRef(Base, :error), text))
    form = Expr(definition.form.head, definition.form.args[1], body)
    new = convert_definition(names, Definition(definition.kind, definition.owner, definition.file, definition.line, definition.written, form, definition.macro_name), Set([:result_type, STOPPING_BODY]))
    is_accepted(new) || return nothing
    return ConvertedDefinition(definition, new.thing, new.counts, new.text, new.reasons, new.needs, new.forms)
end

"""
Give the definition `index` a body that only stops, and write down the `verdict` about its own body. A constant
gets the value that Julia computed. The result is `false` when the definition has no such text.
"""
function stop_method!(answer::GiuliaAnswer, program::ConvertedProgram, index::Int, verdict::GiuliaVerdict)
    stored = STORED_VALUE in program.definitions[index].forms ? nothing : write_stored_value(program, index)
    if stored !== nothing
        program.definitions[index] = stored
        answer.stored_values[index] = [verdict.message]
        return true
    end
    stopping = write_stopping_method(program, index)
    stopping === nothing && return false
    answer.own_definitions[index] = program.definitions[index]
    program.definitions[index] = stopping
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

"Give each method that the converter refuses a body that only stops, each such constant the value that Julia computed, and each function without a method one that stops."
function stop_unconverted_methods!(answer::GiuliaAnswer, program::ConvertedProgram)
    stop_empty_functions!(answer, program)
    for (index, converted) in enumerate(program.definitions)
        is_accepted(converted) || stop_method!(answer, program, index, GiuliaVerdict(:refused, join(sort!([get_reason_text(reason) for reason in keys(converted.reasons)]), "; ")))
    end
    return nothing
end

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
        stopping = write_stopping_method(program, index, "the list of the methods that run does not have ")
        stopping === nothing || (program.definitions[index] = stopping)
    end
    return nothing
end

"Whether `owner` is one of `modules`, or a module inside of one."
is_inside_module(owner::Module, modules::Vector{Module}) =
    owner in modules || parentmodule(owner) !== owner && is_inside_module(parentmodule(owner), modules)

"""
Give each function that has no method in the program one that takes each call and stops, as a call of it throws a
`MethodError` in Julia. Giulia refuses a call of a function without a method before the run.
"""
function stop_empty_functions!(answer::GiuliaAnswer, program::ConvertedProgram)
    names = program.names
    with_methods = Set(converted.thing for converted in program.definitions if converted.definition.kind !== :function_name)
    for (index, converted) in enumerate(program.definitions)
        converted.definition.kind === :function_name && converted.thing !== nothing && !(converted.thing in with_methods) || continue
        name = get_name(names, converted.thing)
        text = string("function ", name, "(values...)::Any\n    error(\"no method of ", name, " is in the program\")\nend")
        answer.own_definitions[index] = converted
        program.definitions[index] = ConvertedDefinition(converted.definition, converted.thing, 0:typemax(Int), text, converted.reasons, converted.needs, union(converted.forms, (STOPPING_BODY,)))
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
