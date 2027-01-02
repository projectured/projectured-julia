# The questions of a method about names that have one answer before the run.
#
# `@isdefined(name)` asks whether a name has a value. A macro for messages asks in the same way for the function that its call stands in:
# `@isdefined(var"#self#") ? nameof(var"#self#") : nothing`. Giulia has none of the two questions.

"The name that Julia gives to the function of a method in the code of this method."
const OWN_FUNCTION = Symbol("#self#")

"""
The body of a method of `thing` with the answers to these questions, and without the branches that an answer leaves out. A question about a variable of
the method stays, because the variable can get its value later. A closure is a function of its own, so its question for its name stays too.

Julia gives a method with keywords a name with a number, such as `#send#12`. The answer here is the name in the text of the program.
"""
function answer_name_questions(c::Conversion, signature, body, thing)
    has_part(part -> get_head(part) === :isdefined, body) || return body
    variables = [find_argument_names(signature); find_scope_names(body; is_deep = true).assigned]
    has_own_function = thing !== nothing && get_head(signature.args[1]) !== :(::)
    is_known(name) = name isa Symbol && !(name in variables) && Base.invokelatest(isdefined, c.owner, name)
    function answer(x, is_inside)
        x isa Expr && !(x.head in (:quote, :inert)) || return x
        if x.head === :isdefined
            return x.args[1] === OWN_FUNCTION ? has_own_function && !is_inside || x : is_known(x.args[1]) || x
        elseif x.head === :call && length(x.args) == 2 && x.args[2] === OWN_FUNCTION && has_own_function && !is_inside && has_meaning(c, x.args[1], nameof)
            value = find_meaning(c.names, thing...).value
            return QuoteNode(value isa Union{Function, Type} ? nameof(value) : thing[2])
        end
        is_inside = is_inside || is_closure(x) || is_local_function(x) || is_comprehension(x)
        return take_known_branches(c, x, Any[answer(part, is_inside) for part in x.args])
    end
    return answer(body, false)
end
