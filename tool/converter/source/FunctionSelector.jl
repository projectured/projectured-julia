# The methods that a call selects by the function in one of its arguments, such as `make_change(::typeof(close_box), box)`.
#
# Giulia has no name for the type of one function. When each method of `make_change` has such a type at the same place, the converter gives
# the method the argument `::Val{:close_box}`, and a call `make_change(close_box, box)` gives the value `Val(:close_box)`. A call that
# has a variable at this place stays as it is. It finds no method in the run, so it ends the run and gives no wrong value.

"The places of the arguments at which each method of a function of the program has the type of one function. The first argument has the place 1."
function find_function_places(names::ProgramNames, thing::Thing)
    return get!(names.function_places, thing) do
        is_own_thing(names, thing) && (meaning = find_meaning(names, thing...)).kind === :function || return Int[]
        lists = [collect(Any, Base.unwrap_unionall(method.sig).parameters)[2:end] for method in Base.invokelatest(methods, meaning.value)]
        isempty(lists) && return Int[]
        return Int[place for place in 1:minimum(length, lists) if all(types -> types[place] isa DataType && is_function_type(types[place]), lists)]
    end
end

"The symbol that stands for the function `thing` in a selector: its name in Giulia."
get_selector_name(names::ProgramNames, thing::Thing) = QuoteNode(Symbol(get_name(names, thing)))

"The form of a method with `::Val{:close_box}` for each argument `::typeof(close_box)` at a place where each method of the function has such a type."
function name_selecting_functions(c::Conversion, form::Expr, thing)
    places = thing === nothing ? Int[] : find_function_places(c.names, thing)
    isempty(places) && return form
    function name_argument(argument)
        get_head(argument) === :(::) && length(argument.args) == 1 || return argument
        type = compute_type(c, argument.args[1])
        type isa DataType && is_function_type(type) || return argument
        return Expr(:(::), Expr(:curly, GlobalRef(Base, :Val), get_selector_name(c.names, (parentmodule(type.instance), nameof(type.instance)))))
    end
    name_arguments(part) = get_head(part) in (:where, :(::)) ? Expr(part.head, name_arguments(part.args[1]), part.args[2:end]...) :
        get_head(part) === :call ? Expr(:call, part.args[1], change_places(name_argument, part.args[2:end], places)...) : part
    return Expr(form.head, name_arguments(form.args[1]), form.args[2:end]...)
end

"""
The arguments of a call of the function `thing` with `Val(:close_box)` for each function `close_box` at a place where each method of `thing`
has the type of one function. The call needs the function as a value, because it stands in its code.
"""
function give_selecting_functions!(c::Conversion, thing::Thing, arguments)
    places = find_function_places(c.names, thing)
    isempty(places) && return arguments
    return change_places(arguments, places) do argument
        meaning = find_global(c, argument)
        meaning !== nothing && meaning.kind === :function || return argument
        is_own_thing(c.names, meaning.thing) && add_need!(c, meaning.thing)
        return Expr(:call, GlobalRef(Base, :Val), get_selector_name(c.names, meaning.thing))
    end
end

"The arguments with the result of `change` for those at `places`. The keywords have no place, and a list `values...` ends the known places."
function change_places(change, arguments, places::Vector{Int})
    changed = Any[]; place = 0
    for argument in arguments
        get_head(argument) in (:parameters, :kw) && (push!(changed, argument); continue)
        place = get_head(argument) === :... ? typemin(Int) : place + 1
        push!(changed, place in places ? change(argument) : argument)
    end
    return changed
end
