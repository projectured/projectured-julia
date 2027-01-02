# The functions whose value the program uses. A method that ends with a loop, with `print` or with an `if` without `else` gives `nothing` in Julia and no
# value in Giulia. When no code uses the value of its function, the text of such a method stays as it is. Else a `return nothing` stands at its end.

"""
How a method ends. `can_be_silent` says whether each path ends with a statement, and no `return` has a value. `ends_bare` says whether a path ends with a
loop, with a print or behind an `if` without `else`. `calls` has the functions of the program whose call is the last statement of a path.
"""
struct MethodEnd
    can_be_silent::Bool
    ends_bare::Bool
    calls::Set{Thing}
end

"What one definition says about the values of functions. `used` has the functions whose value its code uses, and `last` those whose value is the value of the definition itself."
struct ValueUse
    thing::Union{Thing, Nothing}
    ending::MethodEnd
    used::Set{Thing}
    last::Set{Thing}
end

"""
Write down the functions of the program whose value some code uses. A name that does not stand in front of its arguments can go to each place, so it
counts as a use. So does a symbol with the name of a function, and a word in the text of a replacement.
"""
function find_used_functions!(names::ProgramNames, definitions::Vector{Definition}, replacements::Vector{Replacement})
    words = Set{Symbol}(Symbol(found.match) for replacement in replacements for found in eachmatch(r"\w+!?", replacement.text))
    uses = [find_value_use!(words, names, definition) for definition in definitions if definition.kind !== :macro]
    for use in uses
        use.thing !== nothing && use.thing[2] in words && push!(names.used_functions, use.thing)
        union!(names.used_functions, use.used)
    end
    while true
        count = length(names.used_functions)
        find_silent_functions!(names, uses)
        foreach(use -> is_silent_method(names, use.thing, use.ending) || union!(names.used_functions, use.last), uses)
        length(names.used_functions) == count && return nothing
    end
end

"Find the functions with a method that gives no value. A method that ends with the call of such a function is one too, so each new function can lead to another one."
function find_silent_functions!(names::ProgramNames, uses::Vector{ValueUse})
    empty!(names.silent_functions)
    while true
        count = length(names.silent_functions)
        foreach(use -> is_silent_method(names, use.thing, use.ending) && push!(names.silent_functions, use.thing), uses)
        length(names.silent_functions) == count && return nothing
    end
end

"Whether a method of `thing` that ends as `ending` says stays without a value, because no code uses the value."
is_silent_method(names::ProgramNames, thing::Union{Thing, Nothing}, ending::MethodEnd) = ending.can_be_silent && has_unused_value(names, thing) &&
    (ending.ends_bare || !isdisjoint(ending.calls, names.silent_functions))

"""
Whether `thing` is a function of the program whose value no code uses, or `print`, `show` or `showerror`, which never give a value in Giulia. The print of
a part can reach the method itself. When Giulia says that such a method needs a written result type, the method gets the type `Nothing` and a value.
"""
function has_unused_value(names::ProgramNames, thing::Union{Thing, Nothing})
    thing === nothing && return false
    meaning = find_meaning(names, thing...)
    return meaning.value in PRINT_FUNCTIONS || !(thing in names.used_functions) && is_own_thing(names, thing) && meaning.kind === :function
end

function find_value_use!(words::Set{Symbol}, names::ProgramNames, definition::Definition)
    c = Conversion(names, definition.owner)
    form = definition.form
    if !(definition.kind === :method && length(form.args) == 2)
        use = ValueUse(nothing, MethodEnd(false, false, Set()), Set(), Set())
        collect_value_uses!(c, use, words, form, :used)
        return use
    end
    signature, body = form.args
    foreach(name -> c.locals[name] = "", [find_argument_names(signature); find_scope_names(body; is_deep = true).assigned])
    use = ValueUse(find_defined_thing(names, definition), find_method_end(c, signature, body), Set(), Set())
    call = get_signature_call(signature)
    get_head(call) === :call && foreach(part -> collect_value_uses!(c, use, words, part, :used), call.args[2:end])
    # Giulia gives the value of a short function to its caller, so the code of a short function uses the value of its last call.
    collect_value_uses!(c, use, words, body, form.head === :function ? :last : :used)
    return use
end

"""
Write down the functions whose value the code `x` uses. `place` says what happens with the value of `x`: `:used`, `:last` for the last statement of the
method, or `:unused` for another statement. The value behind a `return` is a used one, because Giulia refuses a call without a value there. So is the last
value of a closure, because the converter writes a `return` in front of it. `foreach` does not use the value of a function that it gets by its name, and
`lock` gives this value to its own caller.
"""
function collect_value_uses!(c::Conversion, use::ValueUse, words::Set{Symbol}, x, place::Symbol)
    visit(part, part_place = :used) = collect_value_uses!(c, use, words, part, part_place)
    find_function_place(callee) = has_meaning(c, callee, foreach) ? :unused : has_meaning(c, callee, lock) ? place : :used
    x isa QuoteNode && return collect_words!(words, x.value)
    x isa Union{Symbol, GlobalRef} && return add_value_use!(c, use, x, :used)
    x isa Expr || return nothing
    head, items = x.head, x.args
    if head in (:quote, :inert)
        collect_words!(words, x)
    elseif head === :.
        add_value_use!(c, use, x, :used) || foreach(visit, items)
    elseif head === :call
        add_value_use!(c, use, items[1], place) || visit(items[1])
        has_function = length(items) > 1 && add_value_use!(c, use, items[2], find_function_place(items[1]))
        foreach(visit, items[(has_function ? 3 : 2):end])
    elseif head === :do
        visit(items[1], place)
        visit(items[2])
    elseif head === :block
        foreach(part -> visit(part, part === last(items) ? place : :unused), items)
    elseif head in (:if, :elseif, :&&, :||, :let)
        visit(items[1])
        foreach(part -> visit(part, place), items[2:end])
    elseif head in (:for, :while)
        visit(items[1])
        visit(items[2], :unused)
    elseif head === :try
        foreach(((index, part),) -> visit(part, index == 4 ? :unused : place), enumerate(items))
    elseif head === :return
        foreach(visit, items)
    else
        foreach(visit, items)
    end
    return nothing
end

"Write down a use of the function that `x` names. The result is `false` when it names no function of the program."
function add_value_use!(c::Conversion, use::ValueUse, x, place::Symbol)
    meaning = find_global(c, x)
    meaning !== nothing && meaning.kind === :function && is_own_thing(c.names, meaning.thing) || return false
    place === :unused || push!(place === :last ? use.last : use.used, meaning.thing)
    return true
end

"Add each symbol of the code `x`, which stands there as a value."
function collect_words!(words::Set{Symbol}, x)
    x isa Symbol && push!(words, x)
    x isa QuoteNode && collect_words!(words, x.value)
    x isa Expr && foreach(part -> collect_words!(words, part), x.args)
    return nothing
end

"How a method with this signature and this body ends. A written result type, and a `return` with a value, say that the method has a value."
function find_method_end(c::Conversion, signature, body)
    calls = Set{Thing}()
    can_be_silent = !has_result_type(signature) && !has_value_return(body) && ends_with_statement(c, body)
    return MethodEnd(can_be_silent, can_be_silent && ends_without_value!(c, calls, body), calls)
end

has_result_type(signature) = get_head(signature) === :where ? has_result_type(signature.args[1]) : get_head(signature) === :(::) && length(signature.args) == 2 && get_head(signature.args[1]) === :call

"The function of the program that the call `x` names, or `nothing`."
function find_called_function(c::Conversion, x)
    meaning = get_head(x) === :call ? find_global(c, x.args[1]) : nothing
    return meaning !== nothing && meaning.kind === :function && is_own_thing(c.names, meaning.thing) ? meaning.thing : nothing
end

"Whether a `return` of the method itself has a value, or stands in a `try`."
function has_value_return(x)
    x isa Expr && !is_closure(x) && !is_local_function(x) && !(x.head in (:quote, :inert)) || return false
    x.head === :try && return has_return(x)
    x.head === :return || return any(has_value_return, x.args)
    return !(isempty(x.args) || x.args[1] === nothing)
end

"Whether `test` is true for the last statement of a block. It is true for an empty block."
test_last_statement(test, block::Expr) = (place = findlast(part -> !(part isa LineNumberNode), block.args); place === nothing || test(block.args[place]))

"Whether each path of `x` ends with a statement that can stand alone, such as a call, a loop or an assignment."
function ends_with_statement(c::Conversion, x)
    x isa Expr || return false
    x.head === :block && return test_last_statement(part -> ends_with_statement(c, part), x)
    x.head in (:if, :elseif) && return all(part -> ends_with_statement(c, part), x.args[2:end])
    x.head in (:&&, :||, :let) && return ends_with_statement(c, x.args[2])
    x.head === :try && return all(part -> !(part isa Expr) || ends_with_statement(c, part), x.args[[1; 3:min(3, end)]])
    x.head === :call && return !(x.args[1] isa Symbol && Base.isoperator(x.args[1])) && !(x.args[1] isa LibraryMacro)
    return x.head in (:for, :while, :do, :return) || x.head === :(=) && !is_local_function(x) || haskey(COMPOUND_OPERATORS, x.head)
end

"Whether a path of `x` ends without a value in Giulia, where Julia gives `nothing`. `calls` gets each function of the program whose call ends a path."
function ends_without_value!(c::Conversion, calls::Set{Thing}, x)
    x isa Expr || return false
    ends_bare(part) = ends_without_value!(c, calls, part)
    x.head === :block && return test_last_statement(ends_bare, x)
    x.head in (:if, :elseif) && return any([length(x.args) == 2; map(ends_bare, x.args[2:end])])
    x.head in (:&&, :||, :let) && return ends_bare(x.args[2])
    x.head === :try && return any(map(part -> part isa Expr && ends_bare(part), x.args[[1; 3:min(3, end)]]))
    x.head === :call || return x.head in (:for, :while)
    called = find_called_function(c, x)
    called === nothing || push!(calls, called)
    meaning = find_global(c, x.args[1])
    return meaning !== nothing && meaning.value in SILENT_FUNCTIONS
end

"""
Give each function whose value a refused definition uses a `return nothing` where its methods have none. The result has the refused definitions with such a
message.
"""
function add_missing_values!(program::ConvertedProgram, refused, messages)
    names, callers = program.names, Int[]
    for index in refused, message in messages[index]
        found = match(NO_VALUE_MESSAGE, message)
        found === nothing && continue
        things = [thing for (thing, name) in names.names if name == found[1] && has_unused_value(names, thing)]
        isempty(things) && continue
        union!(names.used_functions, things)
        push!(callers, index)
        for (place, old) in enumerate(program.definitions)
            old.thing in things && old.definition.kind === :method && !(:replacement in old.forms) && !(STOPPING_BODY in old.forms) || continue
            program.definitions[place] = convert_definition(names, old.definition, old.forms)
        end
    end
    return callers
end
