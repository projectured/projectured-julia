# The methods whose code Julia makes for each type:
#
#     @generated function get_field_names(::Type{T}) where {T}
#         names = Expr(:tuple)
#         for place in 1:fieldcount(T)
#             push!(names.args, String(fieldname(T, place)))
#         end
#         return names
#     end
#
# Giulia runs no code while it compiles, so it has no such method. But the code for one type is plain code. The converter asks
# Julia for the code of each type, and adds a method for this type:
#
#     get_field_names(::Type{Options}) = ("depth", "has_lines")
#
# The types are those of `generated_types` in the rules. A method such as `transform!(context::Union{ShortContext,LongContext})` names
# them itself, and it needs no rule.
#
# The method of the program stays for each other type, and it stops there with its name, because a code for another type is wrong.
# A type with a method of its own gets none, because Julia does not take the method with `@generated` for it. When no type of the
# rules fits, the method keeps its reason.
#
# A method whose body is `if @generated … else … end` has both forms, and Julia demands that they do the same. So the part behind
# the `else` is the code for each other type.
#
# The code that makes the code can read one type: a type parameter of the method, or the type of an argument, which has the name of the
# argument there. A method that reads two of them keeps its reason.

"The macro call `@generated` in the code `x`, which has the code of a method as its only argument when the whole method is in it."
is_generated_mark(x) = get_head(x) === :macrocall && get_macro_name(x.args[1]) === Symbol("@generated")

"The only statement in the body of the method `definition` when `@generated` marks it, or `nothing`."
function find_generated_statement(definition::Definition)
    form = definition.written
    definition.kind === :method && form isa Expr && length(form.args) == 2 || return nothing
    statements = get_statements(form.args[2])
    length(statements) == 1 || return nothing
    return is_generated_mark(statements[1]) || get_head(statements[1]) === :if && is_generated_mark(statements[1].args[1]) ? statements[1] : nothing
end

"Whether the code `x` reads the name `name` when it runs. The code that it only makes, in a `quote`, does not run."
function reads_name(x, name::Symbol, depth::Int = 0)
    x === name && return depth == 0
    x isa Expr && x.head !== :inert || return false
    inner = x.head === :quote ? depth + 1 : x.head === :$ ? depth - 1 : depth
    return any(part -> reads_name(part, name, inner), x.args)
end

"The name of an argument of a signature, such as `size` of `size::Int = 1`, or `nothing` for one without a name."
get_argument_name(x) = x isa Symbol ? x : get_head(x) in (:kw, :..., :(::)) && length(x.args) + (x.head !== :(::)) >= 2 ? get_argument_name(x.args[1]) : nothing

"""
The name whose type the code `generator` reads, and the code of the types that it can have: a type parameter of `signature` with its limit, or an argument with
its type. It is `nothing` when the code reads two of them, or an argument whose place has no such type.
"""
function find_generated_type(signature, generator)
    call = get_signature_call(signature)
    get_head(call) === :call && get_head(call.args[1]) !== :(::) || return nothing
    arguments = mapreduce(x -> get_head(x) === :parameters ? x.args : Any[x], vcat, call.args[2:end]; init = Any[])
    named = Any[[split_bound(bound)[1] => split_bound(bound)[3] for bound in collect_bounds(signature)]; [get_argument_name(argument) => argument for argument in arguments]]
    read = filter(((name, _),) -> name !== nothing && reads_name(generator, name), named)
    length(read) == 1 || return nothing
    name, source = only(read)
    any(argument -> argument === source, arguments) || return (name, something(source, :Any), false)
    return source isa Symbol ? (name, :Any, true) : get_head(source) === :(::) ? (name, source.args[2], true) : nothing
end

"The types that get a code: those of a union of exact types, which the method names itself, and else those of the rules."
function list_generated_types(rules::ProgramRules, owner::Module, limit)
    type = try
        Base.invokelatest(Core.eval, owner, limit)
    catch
        Any                                        # the limit has another type parameter
    end
    return type isa Union && all(isconcretetype, Base.uniontypes(type)) ? Base.uniontypes(type) : rules.generated_types
end

"The signature `x` with the type `code` for the argument `name`."
function fill_argument_type(x, name::Symbol, code)
    get_head(x) in (:where, :(::)) && is_signature(x) && return Expr(x.head, fill_argument_type(x.args[1], name, code), x.args[2:end]...)
    return Expr(:call, Any[argument !== x.args[1] && get_argument_name(argument) === name ? Expr(:(::), name, code) : argument for argument in x.args]...)
end

"The code `x` with the code of a type in the place of each type that is a value in it."
name_type_values(x) = x isa Type ? make_type_code(x) : x isa Expr ? Expr(x.head, map(name_type_values, x.args)...) : x

"Whether Julia calls the method `definition` for the arguments of `signature`, and not another method of the same function."
function takes_signature(definition::Definition, signature)
    whole = compute_signature_type(definition)
    signature !== Any && whole !== Any && signature <: whole || return false
    method = try
        asked = Base.invokelatest(Core.eval, definition.owner, get_signature_call(definition.form.args[1]).args[1])
        Base.invokelatest(which, asked, signature)
    catch
        return false
    end
    return Base.rewrap_unionall(Tuple{Base.unwrap_unionall(method.sig).parameters[2:end]...}, method.sig) == whole
end

"Add the method for each type of `generated_types` to `definitions`, and let each method with such a code stop for the other types."
function add_generated_methods!(rules::ProgramRules, definitions::Vector{Definition})
    made = Definition[]
    for (place, definition) in enumerate(definitions)
        statement = find_generated_statement(definition)
        statement === nothing && continue
        owner, signature = definition.owner, definition.form.args[1]
        make_method(head, body, macro_name) = Definition(:method, owner, definition.file, definition.line, macro_name === ADDED ? Expr(:function, head, body) : definition.written,
            Expr(:function, head, body), macro_name)
        generator = statement.head === :if ? statement.args[2] : statement.args[end]
        found = find_generated_type(signature, generator)
        count = length(made)
        if found !== nothing
            name, limit, is_argument = found
            compute = Base.invokelatest(Core.eval, owner, Expr(:function, Expr(:tuple, name), Expr(:block, generator)))
            for type in list_generated_types(rules, owner, limit)
                head = is_argument ? fill_argument_type(signature, name, make_type_code(type)) : fill_variable(signature, name, make_type_code(type))
                takes_signature(definition, compute_signature_type(make_method(head, Expr(:block), ADDED))) || continue
                body = name_type_values(expand_macros(rules, owner, Expr(:block, Base.invokelatest(compute, type))))
                push!(made, make_method(head, is_argument ? body : fill_variable(body, name, make_type_code(type)), ADDED))
            end
        end
        if statement.head === :if && length(statement.args) == 3
            definitions[place] = make_method(signature, expand_macros(rules, owner, Expr(:block, statement.args[3])), definition.macro_name)
        elseif length(made) > count
            message = string("neither the method nor `generated_types` in the rules of the program names this type, so there is no code for it in ", nameof(owner), '.', get_signature_call(signature).args[1])
            definitions[place] = make_method(signature, Expr(:block, Expr(:call, GlobalRef(Base, :error), message)), definition.macro_name)
        end
    end
    return append!(definitions, made)
end
