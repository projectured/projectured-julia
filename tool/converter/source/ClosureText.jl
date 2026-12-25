# The text of closures and of local functions.

"""
The arguments of a closure or of a method: their text, and the lines that take the parts of an
argument such as `(a, b)`. Giulia has this form only in a closure, for names and for a value of
an exact type. Each other such argument gets a variable first.
"""
function write_argument_parts!(c::Conversion, arguments; is_closure::Bool = false)
    texts = String[]
    _, lines = capture_lines!(c) do
        for argument in arguments
            typed = get_head(argument) === :(::) && length(argument.args) == 2 && get_head(argument.args[1]) === :tuple
            is_closure && get_head(argument) === :... && add_reason!(c, :variable_arguments)
            if get_head(argument) !== :tuple && !typed
                push!(texts, write_argument!(c, argument))
                continue
            end
            parts = typed ? argument.args[1].args : argument.args
            if is_closure && !(:by_index in c.forms) && all(part -> part isa Symbol, parts)
                names = join((is_unused_name(part) ? "_" : c.locals[part] for part in parts), ", ")
                push!(texts, string("(", names, length(parts) == 1 ? ",)" : ")", typed ? string("::", write_type!(c, argument.args[2])) : ""))
                continue
            end
            temporary = make_temporary!(c)
            push!(texts, typed ? string(temporary, "::", write_type!(c, argument.args[2])) : temporary)
            write_parts!(c, typed ? argument.args[1] : argument, temporary)
        end
    end
    return texts, lines
end

"What Giulia does not have in a closure: a default value, a keyword, a written result type and type parameters."
function check_closure_form!(c::Conversion, signature, is_local::Bool)
    while get_head(signature) === :where || get_head(signature) === :(::) && get_head(signature.args[1]) in (:call, :tuple, :where)
        if signature.head === :where
            add_reason!(c, :type_parameter)
            write_type_parameters!(c, signature.args[2:end])
        elseif !is_local
            write_type!(c, signature.args[2])
            add_reason!(c, :closure_form, "a written result type")
        end
        signature = signature.args[1]
    end
    arguments = get_signature_arguments(signature)
    any(argument -> get_head(argument) === :parameters || get_head(signature) === :block, arguments) && add_reason!(c, :closure_form, "a keyword")
    any(argument -> get_head(argument) in (:kw, :(=)), arguments) && add_reason!(c, :closure_form, "a default value")
    return nothing
end

"The arguments and the lines of a closure, whose variables are its own."
function write_closure_parts!(c::Conversion, signature, body)
    arguments = [part for argument in get_signature_arguments(signature) for part in (get_head(argument) === :parameters ? argument.args : (argument,))]
    return write_in_scope!(c, :closure, body; arguments = find_argument_names(signature)) do
        c.depth += 1
        texts, start = write_argument_parts!(c, arguments; is_closure = true)
        _, lines = capture_lines!(() -> write_statement!(c, body, :return), c)
        c.depth -= 1
        return texts, [start; lines]
    end
end

function write_closure!(c::Conversion, x::Expr)
    signature = x.args[1]
    check_closure_form!(c, signature, false)
    texts, lines = write_closure_parts!(c, signature, x.args[2])
    # `((a, b)) -> a` has two arguments, and `((a, b),) -> a` has one.
    ending = length(texts) == 1 && startswith(texts[1], '(') && endswith(texts[1], ')') ? ",)" : ")"
    return write_closure_text(c, string("(", join(texts, ", "), ending), lines)
end

"The text of a closure: `x -> value` for one `return`, and a `function` for more lines."
function write_closure_text(c::Conversion, arguments::String, lines::Vector{String})
    start = string("    "^(c.depth + 1), "return ")
    length(lines) == 1 && startswith(lines[1], start) && return string("(", arguments, " -> ", chopprefix(lines[1], start), ")")
    return string("function ", arguments, "\n", join(lines, "\n"), "\n", "    "^c.depth, "end")
end

"A function inside a method is a closure with a name. It has one method in Giulia."
function write_local_function!(c::Conversion, x::Expr)
    signature = x.args[1]
    check_closure_form!(c, signature, true)
    name = get_signature_call(signature).args[1]
    name isa Symbol || return add_reason!(c, :closure_form, "a method of a value")
    text = write_target_name!(c, name)
    text in c.local_functions && add_reason!(c, :closure_form, "more than one method")
    push!(c.local_functions, text)
    texts, lines = write_closure_parts!(c, signature, x.args[2])
    while get_head(signature) === :where; signature = signature.args[1]; end
    result = get_head(signature) === :(::) ? string("::", write_type!(c, signature.args[2])) : ""
    write_line!(c, string("function ", text, "(", join(texts, ", "), ")", result))
    append!(c.lines, lines)
    write_line!(c, "end")
    return nothing
end
