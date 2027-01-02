# The text of closures and of local functions.

"""
The arguments of a closure or of a method: their text, and the lines that take the parts of an
argument such as `(a, b)`. Giulia has this form only in a closure, for names and for a value of
an exact type. Each other such argument gets a variable first.
"""
function write_argument_parts!(c::Conversion, arguments; is_closure::Bool = false, is_keyword::Bool = false)
    texts = String[]
    _, lines = capture_lines!(c) do
        for argument in arguments
            is_tuple(part) = get_head(part) === :tuple || get_head(part) === :(::) && length(part.args) == 2 && get_head(part.args[1]) === :tuple
            if get_head(argument) in (:kw, :(=)) && is_tuple(argument.args[1])
                # The tuple gets a name, because its default value is a value for the whole tuple.
                named = argument.args[1]; pattern = named.head === :tuple ? named : named.args[1]
                whole = gensym("argument"); c.locals[whole] = make_temporary!(c)
                push!(texts, write_argument!(c, Expr(:kw, named.head === :tuple ? whole : Expr(:(::), whole, named.args[2]), argument.args[2])))
                write_parts!(c, pattern, c.locals[whole])
                continue
            end
            typed = get_head(argument) === :(::) && is_tuple(argument)
            OLDER_FORMS in c.forms && is_closure && !is_keyword && get_head(argument) === :... && add_reason!(c, :variable_arguments)
            is_closure && get_head(argument) in (:kw, :(=)) && !isempty(last(capture_lines!(() -> write_value!(c, argument.args[2]), c))) &&
                add_reason!(c, :closure_form, "a default value with lines of its own")
            if get_head(argument) !== :tuple && !typed
                push!(texts, write_argument!(c, argument))
                continue
            end
            parts = typed ? argument.args[1].args : argument.args
            if is_closure && !typed && !all(part -> part isa Symbol, parts) && keeps_names(c, argument)
                push!(texts, write_names!(c, argument))
                continue
            end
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

"""
What Giulia does not have in a closure: a written result type and type parameters. A default value names no
argument after it, and needs neither lines of its own nor a closure.
"""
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
    positional, keywords = split_closure_arguments(signature)
    arguments = [positional; keywords]
    for (place, argument) in enumerate(arguments)
        get_head(argument) in (:kw, :(=)) || continue
        later = reduce(vcat, map(find_names_of_argument, arguments[place:end]); init = Symbol[])
        mentions_closure(argument.args[2]) && add_reason!(c, :closure_form, "a default value with a closure")
        mentions_name(argument.args[2], later) && add_reason!(c, :closure_form, "a default value with the name of an argument after it")
    end
    return nothing
end

"Whether `x` is a closure or has one in it."
mentions_closure(x) = x isa Expr && !(x.head in (:quote, :inert)) && (is_closure(x) || is_local_function(x) || any(mentions_closure, x.args))

"The arguments of a closure before and behind the `;`. The code of `(a; b = 1) -> a` is a block with the two arguments."
function split_closure_arguments(signature)
    arguments = get_signature_arguments(signature)
    get_head(signature) === :block && return arguments[1:min(end, 1)], arguments[2:end]
    positional = filter(argument -> get_head(argument) !== :parameters, arguments)
    return positional, Any[keyword for argument in arguments if get_head(argument) === :parameters for keyword in argument.args]
end

"The text of the arguments of a closure, and its lines. The variables are its own."
function write_closure_parts!(c::Conversion, signature, body)
    positional, keywords = split_closure_arguments(signature)
    keyword_names = reduce(vcat, map(find_names_of_argument, keywords); init = Symbol[])
    functions, is_silent = c.local_functions, c.is_silent
    # A function inside of the closure is its own, so another closure can have one with the same name. A closure always has a value.
    c.local_functions, c.is_silent = copy(functions), false
    parts = write_in_scope!(c, :closure, body; arguments = find_argument_names(signature), keywords = keyword_names) do
        c.depth += 1
        texts, start = write_argument_parts!(c, positional; is_closure = true)
        named, _ = write_argument_parts!(c, keywords; is_closure = true, is_keyword = true)
        _, lines = capture_lines!(c) do
            named_body = foldl((code, name) -> name_keyword_list!(c, code, name), find_keyword_lists(Any[Expr(:parameters, keywords...)]); init = body)
            write_statement!(c, named_body, :return)
        end
        c.depth -= 1
        # `((a, b)) -> a` has two arguments, and `((a, b),) -> a` has one.
        is_one_tuple = isempty(named) && length(texts) == 1 && startswith(texts[1], '(') && endswith(texts[1], ')')
        return string("(", join(texts, ", "), isempty(named) ? "" : "; ", join(named, ", "), is_one_tuple ? ",)" : ")"), [start; lines]
    end
    c.local_functions, c.is_silent = functions, is_silent
    return parts
end

"""
The code of `Returns(value)` for a closure such as `(_...) -> value`, which gives the same value for each count of arguments, or `nothing`
for another closure. The older form has no closure with a list of arguments. The value is a literal, or a variable that has its last value at the place
of the closure: the method assigns it at one place, with no `local`, and not behind the closure.
"""
function make_returns_call(c::Conversion, x::Expr)
    arguments = get_signature_arguments(x.args[1])
    is_list = length(arguments) == 1 && get_head(arguments[1]) === :... && arguments[1].args[1] isa Symbol
    values = is_list ? filter(part -> !(part isa LineNumberNode), get_head(x.args[2]) === :block ? x.args[2].args : Any[x.args[2]]) : Any[]
    length(values) == 1 && has_support(c, "Returns") || return nothing
    value = values[1]
    if value isa Symbol && haskey(c.locals, value)
        names = ScopeNames(true, Symbol[], Set{Symbol}())
        visit_scope!(names, c.code)
        is_fixed = value !== arguments[1].args[1] && count(==(value), names.assigned) == 1 && !(value in names.declared) && !(make_early_form(c.locals[value]) in c.forms)
    else
        is_fixed = value isa Union{Number, String, Bool, Nothing, QuoteNode} || value === :nothing
    end
    return is_fixed ? Expr(:call, GlobalRef(Base, :Returns), value) : nothing
end

"""
The code of a closure such as `(parts...) -> value`, which takes any number of arguments, or `nothing` for another closure. The older form has no closure with
a list of arguments. In Julia, `parts` is a tuple. So a closure with this tuple as its one argument does the work, and a support value gives it the tuple.
"""
function make_gathered_closure(c::Conversion, x::Expr)
    arguments = get_head(x.args[1]) in (:tuple, :...) ? get_signature_arguments(x.args[1]) : Any[]
    is_list = length(arguments) == 1 && get_head(arguments[1]) === :... && arguments[1].args[1] isa Symbol
    is_list && has_support(c, "ArgumentGatherer") || return nothing
    return Expr(:support, "ArgumentGatherer", Expr(x.head, Expr(:tuple, arguments[1].args[1]), x.args[2]))
end

"""
The signature of a closure with the argument `T::Type` in the place of `::Type{T}` and `where {T}`, because Giulia has no type parameter in a closure.
The code of the closure uses `T` in the same way. When a type parameter has a limit, or when another argument names it, the signature stays the same.
"""
function write_out_type_parameters(c::Conversion, signature)
    get_head(signature) === :where && get_head(signature.args[1]) in (:call, :tuple) && all(part -> part isa Symbol, signature.args[2:end]) || return signature
    names = Symbol[signature.args[2:end]...]
    gives_type(argument) = get_head(argument) === :(::) && length(argument.args) == 1 && get_head(argument.args[1]) === :curly && length(argument.args[1].args) == 2 &&
        argument.args[1].args[2] in names && has_meaning(c, argument.args[1].args[1], Type)
    arguments = signature.args[1].args
    found = Symbol[argument.args[1].args[2] for argument in arguments if gives_type(argument)]
    sort(found) == sort(names) && !any(argument -> !gives_type(argument) && mentions_name(argument, names), arguments) || return signature
    return Expr(signature.args[1].head, (gives_type(argument) ? Expr(:(::), argument.args[1].args[2], argument.args[1].args[1]) : argument for argument in arguments)...)
end

function write_closure!(c::Conversion, x::Expr)
    length(x.args) == 2 || (add_reason!(c, :other_form, "a function without a method"); return "nothing")
    other = OLDER_FORMS in c.forms ? @something(make_returns_call(c, x), make_gathered_closure(c, x), Some(nothing)) : nothing
    other === nothing || return write_value!(c, other)
    signature = write_out_type_parameters(c, x.args[1])
    check_closure_form!(c, signature, false)
    return write_closure_text(c, write_closure_parts!(c, signature, x.args[2])...)
end

"The text of a closure: `x -> value` for one `return`, and a `function` for more lines. Behind a `->`, a block of lines needs a `return` of its own."
function write_closure_text(c::Conversion, arguments::String, lines::Vector{String})
    start = string("    "^(c.depth + 1), "return ")
    length(lines) == 1 && startswith(lines[1], start) && !occursin(r"^\(?(?:let|if|try|begin)\b", chopprefix(lines[1], start)) && return string("(", arguments, " -> ", chopprefix(lines[1], start), ")")
    return string("function ", arguments, "\n", join(lines, "\n"), "\n", "    "^c.depth, "end")
end

"""
The text of the task that a `Threads.@spawn` starts, with the macro and the pool of the source, or `nothing` for other code. The value of the task is the body of a
closure, so a block has the `return` of a closure.
"""
function write_spawned_task!(c::Conversion, x)
    starts_task(x) && x.args[2].args[1] == SPAWNED_TASK || return nothing
    closure = x.args[2].args[2]
    pool..., value = closure.args[2].args
    text = write_closure!(c, Expr(:->, closure.args[1], Expr(:block, value)))
    start = string("Threads.@spawn ", (string(":", name.value, " ") for name in pool)...)
    startswith(text, "(() -> ") && return string("(", start, text[8:end])
    startswith(text, "function ()\n") && return string("(", start, "begin", chopprefix(text, "function ()"), ")")
    return string("schedule(Task(", text, "))")
end

"""
The statements `items` with one function in the place of the methods of each local function, because Giulia gives a local
function one method. The function selects the code by the types of its values, as Julia does. When two methods have no order,
the statements stay the same.
"""
function join_local_methods(c::Conversion, items)
    items = pass_traces(c, split_local_methods(c, items))
    names = [is_local_function(item) ? get_signature_call(item.args[1]).args[1] : nothing for item in items]
    repeated = unique(name for name in names if name isa Symbol && count(isequal(name), names) > 1)
    for name in repeated
        joined = join_methods(c, name, items[findall(isequal(name), names)])
        joined === nothing && continue
        first_place = findfirst(isequal(name), names)
        items = [place == first_place ? joined : item for (place, item) in enumerate(items) if place == first_place || names[place] != name]
        names = [is_local_function(item) ? get_signature_call(item.args[1]).args[1] : nothing for item in items]
    end
    return items
end

"""
The statements `items` with one local function for each count of values, such as `press(box, key)` and `press(key)`. The function of the first
count keeps the name. Each use of the name must be a call that shows its count of values. Otherwise the statements stay the same.
"""
function split_local_methods(c::Conversion, items)
    get_name(item) = is_local_function(item) ? get_signature_call(item.args[1]).args[1] : nothing
    for name in unique(name for name in map(get_name, items) if name isa Symbol)
        counts = unique(find_value_counts(get_signature_call(item.args[1])) for item in items if get_name(item) === name)
        length(counts) > 1 && !(nothing in counts) && all(isdisjoint(counts[i], counts[j]) for i in eachindex(counts) for j in 1:(i - 1)) || continue
        all(item -> has_only_calls(item, name, counts), items) || continue
        names = [place == 1 ? name : gensym(name) for place in eachindex(counts)]
        foreach(other -> add_variable!(c, other, :block), names[2:end])
        items = Any[rename_calls(item, name, counts, names) for item in items]
    end
    return items
end

"""
The statements `items` where each local function that calls `catch_backtrace()` outside of a `catch` block gets the trace as its last argument. Giulia
has this call only in the block, so each call of the function there gives the trace. The function must have plain arguments, and each use of its name
must be a call.
"""
function pass_traces(c::Conversion, items)
    done = Symbol[]
    is_ready(item) = is_local_function(item) && get_head(item.args[1]) === :call && item.args[1].args[1] isa Symbol && !(item.args[1].args[1] in done) &&
        reads_trace(c, item.args[2]) && all(argument -> argument isa Symbol || get_head(argument) === :(::), item.args[1].args[2:end])
    while (place = findfirst(is_ready, items)) !== nothing
        name = push!(done, items[place].args[1].args[1])[end]
        all(item -> has_only_calls(item, name, [find_value_counts(items[place].args[1])]), items) || continue
        items = Any[add_trace(item, name) for item in items]
        trace = gensym("trace")
        signature, body = items[place].args
        items[place] = Expr(items[place].head, Expr(:call, signature.args[1:end-1]..., trace), replace_trace(c, body, trace))
    end
    return items
end

is_trace_call(c::Conversion, x) = get_head(x) === :call && length(x.args) == 1 && has_meaning(c, x.args[1], catch_backtrace)

"The parts of `x` that run in the same function and outside of a `catch` block of `x`."
function find_open_parts(x)
    is_closed = !(x isa Expr) || x.head in (:quote, :inert) || is_closure(x) || is_local_function(x)
    return is_closed ? Int[] : filter(place -> x.head !== :try || place != 3, eachindex(x.args))
end

"Whether the code `x` calls `catch_backtrace()` outside of a `catch` block of its own."
reads_trace(c::Conversion, x) = is_trace_call(c, x) || any(place -> reads_trace(c, x.args[place]), find_open_parts(x))

"The code `x` with the variable `trace` in the place of these calls."
function replace_trace(c::Conversion, x, trace::Symbol)
    is_trace_call(c, x) && return trace
    places = find_open_parts(x)
    return isempty(places) ? x : Expr(x.head, (place in places ? replace_trace(c, part, trace) : part for (place, part) in enumerate(x.args))...)
end

"The code `x` with the trace as one more value of each call of the local function `name`."
function add_trace(x, name::Symbol)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    parts = Any[add_trace(part, name) for part in x.args]
    x.head === :call && x.args[1] === name && push!(parts, Expr(:call, GlobalRef(Base, :catch_backtrace)))
    return Expr(x.head, parts...)
end

"The smallest and the largest count of values without a name in the call or the head `x`, as a range, or `nothing` when an argument is a list with `...`."
function find_value_counts(x::Expr)
    values = filter(argument -> get_head(argument) !== :parameters, x.args[2:end])
    any(argument -> get_head(argument) === :..., values) && return nothing
    return count(argument -> get_head(argument) !== :kw, values):length(values)
end

"Whether the code `x` uses the local function `name` only in calls with one of the `counts` of values."
function has_only_calls(x, name::Symbol, counts)
    x isa Expr && !(x.head in (:quote, :inert)) || return x !== name
    is_call = x.head === :call && x.args[1] === name
    is_call && (given = find_value_counts(x); given === nothing || !any(range -> last(given) in range, counts)) && return false
    return all(part -> has_only_calls(part, name, counts), is_call ? x.args[2:end] : x.args)
end

"The code `x` with one of `names` for each call of the local function `name`, by the count of its values."
function rename_calls(x, name::Symbol, counts, names)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    parts = Any[rename_calls(part, name, counts, names) for part in x.args]
    x.head === :call && x.args[1] === name && (parts[1] = names[findfirst(range -> last(find_value_counts(x)) in range, counts)])
    return Expr(x.head, parts...)
end

"One local function for `methods`, which have plain arguments of the same count, or `nothing` for other methods."
function join_methods(c::Conversion, name::Symbol, methods)
    rows = map(methods) do method
        get_head(method.args[1]) === :call || return nothing
        arguments = get_signature_arguments(method.args[1])
        all(argument -> argument isa Symbol || get_head(argument) === :(::) && all(part -> part isa Symbol || part === argument.args[end], argument.args), arguments) || return nothing
        names = [argument isa Symbol ? argument : length(argument.args) == 2 ? argument.args[1] : :_ for argument in arguments]
        types = Any[argument isa Symbol ? Any : compute_type(c, argument.args[end]) for argument in arguments]
        return all(type -> type isa Type, types) ? (; names, forms = Any[argument isa Symbol ? nothing : argument.args[end] for argument in arguments], types = Tuple{types...}, body = method.args[2]) : nothing
    end
    any(isnothing, rows) && return nothing
    allequal(length(row.names) for row in rows) || return nothing
    has_order(a, b) = typeintersect(a.types, b.types) === Union{} || Base.morespecific(a.types, b.types) || Base.morespecific(b.types, a.types)
    all(has_order(rows[i], rows[j]) for i in eachindex(rows) for j in 1:(i - 1)) || return nothing
    values = [gensym("value") for _ in rows[1].names]
    # The support function throws, and the `error` around it ends the path for Giulia.
    selection = Expr(:call, GlobalRef(Base, :error), Expr(:call, GlobalRef(Base, :string), Expr(:support, "throw_method_error")))
    ordered = eltype(rows)[]
    while !isempty(rows)
        place = findfirst(row -> !any(other -> other !== row && Base.morespecific(other.types, row.types), rows), rows)
        push!(ordered, popat!(rows, place))
    end
    for row in reverse(ordered)
        tests = [Expr(:call, GlobalRef(Core, :isa), value, form) for (value, form, type) in zip(values, row.forms, row.types.parameters) if type !== Any]
        bindings = [Expr(:(=), own, type === Any ? value : Expr(:(::), value, form)) for (own, value, form, type) in zip(row.names, values, row.forms, row.types.parameters) if !is_unused_name(own)]
        code = Expr(:let, Expr(:block, bindings...), Expr(:block, row.body))
        selection = isempty(tests) ? code : Expr(:if, foldr((left, right) -> Expr(:&&, left, right), tests), Expr(:block, code), Expr(:block, selection))
    end
    return Expr(:function, Expr(:call, name, values...), Expr(:block, selection))
end

"""
The head `signature` with a call in the place of each default value that names a variable around the function by the name of an argument, such as
`size = size + 1`. Giulia has no such default value, so a closure in front of the function computes it when a call needs it.
"""
function move_own_defaults!(c::Conversion, signature)
    positional, keywords = split_closure_arguments(signature)
    arguments = [positional; keywords]
    find_names(parts) = reduce(vcat, map(find_names_of_argument, parts); init = Symbol[])
    calls = IdDict{Any, Any}()
    for (place, argument) in enumerate(arguments)
        get_head(argument) in (:kw, :(=)) || continue
        value = argument.args[2]
        mentions_name(value, find_names(arguments[place:end])) && !mentions_name(value, find_names(arguments[1:place-1])) || continue
        variable = make_variable!(c)
        write_statement!(c, Expr(:(=), variable, Expr(:->, Expr(:tuple), value)), nothing)
        calls[argument] = Expr(argument.head, argument.args[1], Expr(:call, variable))
    end
    replace_defaults(part) = haskey(calls, part) ? calls[part] : part isa Expr ? Expr(part.head, map(replace_defaults, part.args)...) : part
    return isempty(calls) ? signature : replace_defaults(signature)
end

"""
A function inside a method is a closure with a name. It has one method in Giulia. One that calls itself needs a result type.
When a closure names it before this place, the function gets another name, and the variable takes it here.
"""
function write_local_function!(c::Conversion, x::Expr)
    signature = move_own_defaults!(c, write_out_type_parameters(c, x.args[1]))
    check_closure_form!(c, signature, true)
    name = get_signature_call(signature).args[1]
    name isa Symbol || return add_reason!(c, :closure_form, "a method of a value")
    text = write_target_name!(c, name)
    text in c.local_functions && add_reason!(c, :closure_form, "more than one method")
    push!(c.local_functions, text)
    arguments, lines = write_closure_parts!(c, signature, x.args[2])
    while get_head(signature) === :where; signature = signature.args[1]; end
    result = get_head(signature) === :(::) ? string("::", write_type!(c, signature.args[2])) : mentions_name(x.args[2], (name,)) ? "::Any" : ""
    is_early = make_early_form(text) in c.forms
    is_early && (variable = text; text = make_temporary!(c))
    write_line!(c, string("function ", text, arguments, result))
    append!(c.lines, lines)
    write_line!(c, "end")
    is_early && write_line!(c, string(variable, " = ", text))
    return nothing
end
