# A quoted code, such as `:(left + $size)`, is a value of the type `Expr`. Giulia has no quoted code, so the text calls `make_quoted_code`, a support function
# that makes this value from its kind and its parts. A part behind a dollar sign is a value of the method.
#
# This step comes before the text of a method, so the values in a quoted code follow the rules of each other value.

"The code `form` of a method with a call of `make_quoted_code` for each quoted code. A quoted name, such as `:size`, stays."
function open_quoted_code(names::ProgramNames, form)
    return "make_quoted_code" in names.library.support_names ? open_quoted_code(form) : form
end

function open_quoted_code(x)
    x isa QuoteNode && return x.value isa Union{Expr, QuoteNode} ? make_code_value(x.value, nothing) : x
    x isa Expr || return x
    x.head === :quote && return make_code_value(only(x.args), 0)
    # A macro that expands gives the lowered form of a quoted code: a copy of a fixed code, or a call of `_expr` with the parts.
    x.head === :copyast && return open_quoted_code(only(x.args))
    x.head === :inert && return make_code_value(only(x.args), nothing)
    x.head === :call && x.args[1] == GlobalRef(Core, :_expr) && return make_code_call(open_quoted_code(x.args[2]), map(open_quoted_code, x.args[3:end]))
    parts = Any[open_quoted_code(part) for part in x.args]
    return all(place -> parts[place] === x.args[place], eachindex(parts)) ? x : Expr(x.head, parts...)
end

"""
The code that gives the quoted code `code` as a value. `depth` is the number of the quotes around it inside of the first one. A dollar sign takes the
value of the method only at the depth 0. With the depth `nothing`, a dollar sign is a part of the code as each other one.
"""
function make_code_value(code, depth::Union{Int, Nothing})
    code isa Union{Symbol, LineNumberNode} && return QuoteNode(code)
    code isa QuoteNode && return Expr(:support, "QuoteNode", make_code_value(code.value, nothing))
    code isa Expr || return code
    code.head === :$ && depth === 0 && return open_quoted_code(only(code.args))
    inner = depth === nothing ? nothing : code.head === :quote ? depth + 1 : code.head === :$ ? depth - 1 : depth
    return make_code_call(QuoteNode(code.head), Any[make_code_value(part, inner) for part in code.args])
end

make_code_call(kind, parts) = Expr(:support, "make_quoted_code", kind, Expr(:ref, GlobalRef(Core, :Any), parts...))
