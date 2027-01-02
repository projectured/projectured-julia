# The functions in the body of a struct that do not make its values.
#
# Julia lets the body of a struct define each function, and only a function with the name of the struct is a constructor:
#
#     struct Lamp{D}
#         parts::D
#         check_parts(D) = D <: AbstractDict || throw(ArgumentError("no parts"))
#         Lamp{D}(parts) where {D} = (check_parts(D); new{D}(parts))
#     end
#
# Giulia takes only fields and constructors there, so each other function stands outside. A function with a plain name such as `check_parts` belongs to
# the body in Julia, and no code outside sees it. So it gets the name of the struct behind its own name: `check_parts_Lamp`. A method of a function that
# exists, such as `Base.length(lamp::Lamp) = 1`, keeps its name. A function that a line such as `global reset` names stays in the body, also in Giulia.

"The definition of a struct without the functions that are no constructors, and a definition for each of these functions. Another definition stays alone."
function take_struct_functions(definition::Definition)
    definition.kind === :struct || return [definition]
    form = definition.form
    name = get_struct_name(form.args[2])
    taken = Pair{Int, Expr}[]
    body = take_functions!(taken, [name; list_struct_functions(form)], form.args[3], Ref(definition.line))
    isempty(taken) && return [definition]
    make(kind, line, written, form) = Definition(kind, definition.owner, definition.file, line, written, form, definition.macro_name)
    names = Dict{Symbol, Symbol}()
    for (_, method) in taken
        callee = get_signature_call(method.args[1]).args[1]
        callee isa Symbol && (names[callee] = Symbol(callee, "_", name))
    end
    methods = [make(:method, line, method, rename_functions(names, method)) for (line, method) in taken]
    for method in methods       # Julia answers questions about a function of the program only when its module has it
        get_signature_call(method.form.args[1]).args[1] in values(names) && Core.eval(definition.owner, method.form)
    end
    return [make(:struct, definition.line, definition.written, Expr(:struct, form.args[1], form.args[2], rename_functions(names, body))); methods]
end

"The name of the struct in the head of its declaration."
function get_struct_name(head)
    while get_head(head) in (:<:, :curly)
        head = head.args[1]
    end
    return head
end

"The body of a struct without the functions that have no name of `kept`. They go into `taken`, each with its line."
function take_functions!(taken::Vector{Pair{Int, Expr}}, kept::Vector{Symbol}, body::Expr, line::Ref{Int})
    parts = Any[]
    for part in body.args
        part isa LineNumberNode && (line[] = part.line)
        if get_head(part) === :block
            push!(parts, take_functions!(taken, kept, part, line))
        elseif (is_short_method(part) || get_head(part) === :function && is_signature(part.args[1])) && !any(name -> has_function_name(name, part), kept)
            push!(taken, line[] => part)
        else
            push!(parts, part)
        end
    end
    return Expr(body.head, parts...)
end

"Whether a method in the body of a struct has the name `name`, such as the constructor `Lamp{D}(parts) where {D}` of the struct `Lamp`."
function has_function_name(name::Symbol, method::Expr)
    type = find_constructed_type(get_signature_call(method.args[1]).args[1])
    while get_head(type) in (:where, :curly)
        type = type.args[1]
    end
    return type === name || type isa GlobalRef && type.name === name
end

"The code `x` with the new names of functions. The name of a field and the name of a keyword stay."
function rename_functions(names::Dict{Symbol, Symbol}, x)
    x isa Symbol && return get(names, x, x)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    first_part = x.head === :kw ? 2 : 1
    return Expr(x.head, x.args[1:first_part-1]..., (rename_functions(names, part) for part in x.args[first_part:end])...)
end
