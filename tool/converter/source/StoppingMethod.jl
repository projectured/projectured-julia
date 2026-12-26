# The methods that only stop. Giulia checks a program before it runs, so one definition that is not there
# blocks each test that can reach it, also when no run of the test calls it. For a run of a program, each
# such method can get a body that stops with an error, and the error names the method. A constant gets the
# value that Julia computed. The report still counts the method as refused.

"The form of a method whose body only stops, because Giulia does not take its own body."
const STOPPING_BODY = :stopping_body

"The definition `index` with a body that only stops, or `nothing` when it is no method, a test, or a method whose head Giulia does not take."
function write_stopping_method(program::ConvertedProgram, index::Int)
    names = program.names; old = program.definitions[index]; definition = old.definition
    definition.kind === :method && old.thing !== nothing && !(STOPPING_BODY in old.forms) && !haskey(names.tests, old.thing) || return nothing
    text = string("the program has no text for ", get_definition_name(names, definition, old.thing))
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

"Give each method that the converter refuses a body that only stops, and each such constant the value that Julia computed."
function stop_unconverted_methods!(answer::GiuliaAnswer, program::ConvertedProgram)
    for (index, converted) in enumerate(program.definitions)
        is_accepted(converted) || stop_method!(answer, program, index, GiuliaVerdict(:refused, join(sort!([get_reason_text(reason) for reason in keys(converted.reasons)]), "; ")))
    end
    return nothing
end

"""
Give each method that stops its own text again, for the report about a program with such methods. A method with a form
of `STOPPING_FORMS` stops at a call, so its verdict is a refusal too, with the message that asked for this form.
"""
function restore_own_texts!(answer::GiuliaAnswer, program::ConvertedProgram)
    foreach(((index, own),) -> program.definitions[index] = own, answer.own_definitions)
    for (index, converted) in enumerate(program.definitions)
        any(in(converted.forms), STOPPING_FORMS) || continue
        program.definitions[index] = convert_definition(program.names, converted.definition, setdiff(converted.forms, STOPPING_FORMS))
        answer.verdicts[index] = GiuliaVerdict(:refused, "a call needs a function, value gives Type")
    end
    return nothing
end

"""
The definitions of `wrong` that need another one of `wrong`, also through other definitions, when this one does not
need them. A call of a method with an error has no complete type, so the error of the caller can go away with it.
"""
function find_waiting_callers(program::ConvertedProgram, sent, wrong)
    users = Dict(index => find_blocked(program, sent, [index]; with_library = true) for index in wrong)
    return Set{Int}(index for index in wrong if any(other -> index in users[other] && !(other in users[index]), wrong))
end
