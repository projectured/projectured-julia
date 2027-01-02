# The jumps of `@goto` in the older form, for a Giulia without `@goto` and `@label`. A jump to the end of a method becomes the
# statements that stand there. An example is
#
#     size < 0 && @goto invalid
#     ...
#     return size
#     @label invalid
#     stop_reading(text, place)
#
# where `stop_reading` always throws. The jump becomes `return stop_reading(text, place)`. A label
# that no jump names does nothing, so the older form leaves it out.

is_jump(x, name::Symbol) = get_head(x) === :symbolicgoto && x.args[1] === name

"""
The form of a method without its jumps to a last part that always throws. `form` stays as it is when it has another kind of jump,
and then the method keeps its reason.

- The label stands in the body of the method itself, and no other label and no jump follows it.
- The last statement is a call that never gives a value, as `find_stopping_functions!` knows it.
- Each name in the last part means the same thing at the jump, and no jump stands in a `try`, which would catch the exception.
"""
function replace_jumps(names::ProgramNames, owner::Module, form::Expr)
    form = drop_unused_labels(form)
    length(form.args) == 2 && get_head(form.args[2]) === :block && has_part(x -> get_head(x) === :symbolicgoto, form.args[2]) || return form
    statements = form.args[2].args
    place = findlast(part -> get_head(part) === :symboliclabel, statements)
    place === nothing && return form
    label = statements[place].args[1]
    last_part = filter(part -> !(part isa LineNumberNode), statements[place+1:end])
    c = Conversion(names, owner)
    arguments = find_argument_names(form.args[1])
    foreach(name -> c.locals[name] = "", [arguments; find_scope_names(form.args[2]; is_deep = true).assigned])
    isempty(last_part) || has_part(x -> get_head(x) in (:symbolicgoto, :symboliclabel), Expr(:block, last_part...)) && return form
    !isempty(last_part) && ends_with_throw(c, last(last_part)) && keeps_names(arguments, form.args[2], last_part) || return form
    body = replace_jump(names, Expr(:block, statements[1:place-1]...), label, make_last_return(last_part))
    has_part(x -> is_jump(x, label), body) && return form
    ends_each_path(body) || append!(body.args, last_part)
    return Expr(form.head, form.args[1], body)
end

"The form of a method without the labels that no jump names. A label at the end of a block stays, because the value of the block is then `nothing`."
function drop_unused_labels(form::Expr)
    has_part(part -> get_head(part) === :symboliclabel, form) || return form
    is_unused(part) = get_head(part) === :symboliclabel && !has_part(x -> is_jump(x, part.args[1]), form)
    function drop_labels(x)
        x isa Expr && !(x.head in (:quote, :inert)) || return x
        parts = x.head === :block ? [part for (place, part) in enumerate(x.args) if place == length(x.args) || !is_unused(part)] : x.args
        return Expr(x.head, Any[drop_labels(part) for part in parts]...)
    end
    return drop_labels(form)
end

"The statements of the last part, with a `return` before the call that throws."
make_last_return(last_part) = length(last_part) == 1 ? Expr(:return, last_part[1]) : Expr(:block, last_part[1:end-1]..., Expr(:return, last_part[end]))

"The code `x` with `part` in the place of each jump to `label`. A jump in a `try` stays."
function replace_jump(names::ProgramNames, x, label::Symbol, part::Expr)
    is_jump(x, label) && return part
    x isa Expr && !(x.head in (:quote, :inert, :try)) || return x
    return map_code(inner -> replace_jump(names, inner, label, part), names, x)
end

"""
Whether each name in `last_part` means the same thing in the whole body. A name can mean another one inside a loop, a `let` or a closure when
such a part has a variable of its own with this name.
"""
function keeps_names(arguments::Vector{Symbol}, body, last_part)
    used = Set{Symbol}()
    collect_outside_names!(used, Expr(:block, last_part...), Symbol[])
    own = [arguments; find_scope_names(body).assigned]
    inner = setdiff(find_scope_names(body; is_deep = true).assigned, own)
    return isdisjoint(used, inner) && isdisjoint(used, find_new_names(body))
end

"The variables that the loops and the `let` in the code `x` make, also those with a name of the code around."
function find_new_names(x, found = Set{Symbol}())
    x isa Expr && !(x.head in (:quote, :inert)) || return found
    if x.head === :for
        foreach(part -> union!(found, find_target_names(part.args[1])), get_loop_parts(x.args[1]))
        union!(found, find_scope_names(x.args[2]).declared)
    elseif x.head === :let
        foreach(part -> union!(found, find_target_names(get_head(part) === :(=) ? part.args[1] : part)), get_let_parts(x.args[1]))
        union!(found, find_scope_names(x.args[2]).declared)
    elseif x.head === :while
        union!(found, find_scope_names(x.args[2]).declared)
    end
    foreach(part -> find_new_names(part, found), x.args)
    return found
end

"Whether no path goes behind the code `x`: each one ends with a `return` or in a loop without an end."
function ends_each_path(x)
    x isa Expr || return false
    x.head === :return && return true
    x.head in (:if, :elseif) && return length(x.args) == 3 && ends_each_path(x.args[2]) && ends_each_path(x.args[3])
    x.head === :while && return x.args[1] === true && !has_break(x.args[2])
    x.head === :block || return false
    parts = filter(part -> !(part isa LineNumberNode), x.args)
    return !isempty(parts) && ends_each_path(last(parts))
end
