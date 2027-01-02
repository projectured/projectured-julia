# The local variables with a written type, in the older form. `place::Int = find_place(text)` converts each value that the
# variable gets, also at a later line. For a Giulia without this form, the text converts each of these values:
#
#     place::Int = find_place(text)     place = convert(Int, find_place(text))::Int
#     place += 1                        place = convert(Int, place + 1)::Int

"The code uses the value of an assignment to a variable with a written type. Julia gives the value before the conversion there, so the method keeps its reason."
struct UsedAssignmentException <: Exception end

"""
The form of a method in which each assignment to a variable with a written type converts its value. `form` stays as it is, with its reason,

- when the variable is an argument, or belongs to a loop, a `let` or a closure,
- when an inner block such as a `try` has the variable, and the code around this block has the same name,
- when a variable has two written types, or a type that names a variable of the method,
- when the code uses the value of such an assignment.
"""
function convert_typed_variables(names::ProgramNames, form)
    length(form.args) == 2 || return form
    types = collect_written_types!(Dict{Symbol, Set{Any}}(), form.args[2])
    isempty(types) && return form
    arguments, own = find_argument_names(form.args[1]), find_scope_names(form.args[2]).assigned
    inner = find_new_names(form.args[2])
    for (name, codes) in types
        name in own || belongs_to_block(form.args[2], name) || return form
        !(name in arguments) && !(name in inner) && length(codes) == 1 && !mentions_name(only(codes), own) || return form
    end
    written = Dict{Symbol, Any}(name => only(codes) for (name, codes) in types)
    return try
        Expr(form.head, form.args[1], convert_assignments(names, form.args[2], written, true))
    catch exception
        exception isa UsedAssignmentException || rethrow()
        form
    end
end

"""
Whether one block inside the code `x`, such as the one of a `try`, has the variable `name`. The block has a `local` line with this name, no closure has an argument
or a line of this kind, and no code outside of the block has the name. So each use of the name means this variable.
"""
function belongs_to_block(x, name::Symbol)
    blocks = Expr[]
    find_blocks!(blocks, x, name)
    return length(blocks) == 1 && count_name(only(blocks), name) == count_name(x, name) && !has_part(part -> is_closure(part) && name in find_argument_names(part.args[1]), x)
end

"Add the blocks in the code `x` that have a `local` line for the variable `name`. A block with two of these lines comes two times."
function find_blocks!(blocks::Vector{Expr}, x, name::Symbol)
    x isa Expr && !(x.head in (:quote, :inert)) || return blocks
    is_own_line(part) = get_head(part) === :local && any(item -> name in find_target_names(get_head(item) === :(=) ? item.args[1] : item), part.args)
    x.head === :block && append!(blocks, fill(x, count(is_own_line, x.args)))
    foreach(part -> find_blocks!(blocks, part, name), x.args)
    return blocks
end

"Add the written types of the variables that the assignments and the `local` lines in the code `x` name."
function collect_written_types!(types::Dict{Symbol, Set{Any}}, x)
    x isa Expr && !(x.head in (:quote, :inert)) || return types
    if x.head === :(=) && !is_local_function(x)
        add_written_types!(types, x.args[1])
    elseif x.head === :local
        foreach(item -> add_written_types!(types, get_head(item) === :(=) ? item.args[1] : item), x.args)
    end
    foreach(part -> collect_written_types!(types, part), x.args)
    return types
end

function add_written_types!(types::Dict{Symbol, Set{Any}}, target)
    get_head(target) === :tuple && foreach(part -> add_written_types!(types, part), target.args)
    is_typed_name(target) && push!(get!(Set{Any}, types, target.args[1]), target.args[2])
    return nothing
end

is_typed_name(target) = get_head(target) === :(::) && length(target.args) == 2 && target.args[1] isa Symbol

"""
The code `x`, in which each assignment to a variable of `types` converts its value. `is_used` says whether the code around it uses the
value of `x`.
"""
function convert_assignments(names::ProgramNames, x, types::Dict{Symbol, Any}, is_used::Bool)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    visit(part, is_used = true) = convert_assignments(names, part, types, is_used)
    visit_last(parts) = Any[visit(part, is_used && place == length(parts)) for (place, part) in enumerate(parts)]
    if x.head === :block
        return Expr(:block, visit_last(x.args)...)
    elseif x.head in (:if, :elseif, :&&, :||)
        return Expr(x.head, visit(x.args[1]), Any[visit(part, is_used) for part in x.args[2:end]]...)
    elseif x.head in (:for, :while)
        return Expr(x.head, visit(x.args[1]), visit(x.args[2], false))
    elseif x.head === :try
        return Expr(:try, Any[visit(part, is_used) for part in x.args]...)
    elseif x.head === :let
        return Expr(:let, visit(x.args[1]), visit(x.args[2], is_used))
    elseif x.head === :local
        plain = Any[find_target_names(get_head(item) === :(=) ? item.args[1] : item) for item in x.args]
        return Expr(:block, Expr(:local, reduce(vcat, plain)...), Any[visit(item, false) for item in x.args if get_head(item) === :(=)]...)
    elseif haskey(COMPOUND_OPERATORS, x.head) && x.args[1] isa Symbol && haskey(types, x.args[1])
        return visit(Expr(:(=), x.args[1], Expr(:call, COMPOUND_OPERATORS[x.head], x.args...)), is_used)
    elseif x.head === :(=) && !is_local_function(x) && any(name -> haskey(types, name), find_target_names(x.args[1]))
        is_used && throw(UsedAssignmentException())
        return convert_assignment(x.args[1], visit(x.args[2]), types)
    end
    return map_code(visit, names, x)
end

"The assignment of `value` to `target`, with a conversion for each variable of `types`. In `name, place = value`, such a variable gets its value from a new one."
function convert_assignment(target, value, types::Dict{Symbol, Any})
    plain = is_typed_name(target) ? target.args[1] : target
    plain isa Symbol && return Expr(:(=), plain, write_conversion(value, types[plain]))
    get_head(target) === :tuple || throw(UsedAssignmentException())
    behind = Expr[]
    parts = map(target.args) do part
        name = is_typed_name(part) ? part.args[1] : part
        name isa Symbol && haskey(types, name) || return part
        new = gensym(string("new_", name))
        push!(behind, Expr(:(=), name, write_conversion(new, types[name])))
        return new
    end
    return Expr(:block, Expr(:(=), Expr(:tuple, parts...), value), behind...)
end

write_conversion(value, type) = Expr(:(::), Expr(:call, GlobalRef(Base, :convert), type, value), type)
