# The lines of a statement.
#
# In Julia each statement has a value, and in Giulia an `if`, a `try` and a block have
# none. So each statement gets a goal: `nothing` when nobody uses its value, `:return`
# when the method gives it back, or the text of the place that gets it. The converter
# moves the goal into the branches, which keeps the meaning.

const Goal = Union{Nothing, Symbol, String}

const COMPOUND_OPERATORS = Dict{Symbol, Symbol}(Symbol(operator, "=") => Symbol(operator) for operator in
    ("+", "-", "*", "/", "^", "%", "&", "|", "÷", "⊻", "<<", ">>", ">>>", "\\", "//"))

"Give a value its goal: a `return`, an assignment, or nothing."
function write_goal!(c::Conversion, text::String, goal::Goal)
    goal === nothing || write_line!(c, goal === :return ? string("return ", text) : string(goal, " = ", text))
    return nothing
end

function write_block!(c::Conversion, x, goal::Goal)
    c.depth += 1
    write_statement!(c, x, goal)
    c.depth -= 1
    return nothing
end

"Whether the converter writes `x` as lines, because it has no text as a value."
needs_lines(x) = get_head(x) in (:if, :elseif, :let, :try, :for, :while, :return, :break, :continue, :local, :(=), :global) ||
    haskey(COMPOUND_OPERATORS, get_head(x)) ||
    get_head(x) in (:&&, :||) && needs_lines(x.args[2]) ||
    get_head(x) === :block && (parts = filter(part -> !(part isa LineNumberNode), x.args); length(parts) > 1 || any(needs_lines, parts))

function write_statement!(c::Conversion, x, goal::Goal)
    x isa LineNumberNode && return nothing
    x isa Expr || return goal === nothing ? (write_value!(c, x); nothing) : write_goal!(c, write_value!(c, x), goal)
    is_test_mark(x) && return write_test_mark!(c, x, goal)
    head, items = x.head, x.args
    if head === :function && is_signature(items[1]) || is_short_method(x)
        write_line!(c, string("local_function = ", write_closure!(c, Expr(:function, items...))))
        write_goal!(c, "nothing", goal)
    elseif head === :block
        write_items!(c, items, goal)
    elseif head === :if || head === :elseif
        write_condition!(c, x, goal, "if")
    elseif (head === :&& || head === :||) && (goal === nothing || needs_lines(items[2]) || is_effect(c, items[2]))
        condition = write_value!(c, items[1])
        write_line!(c, string("if ", head === :&& ? condition : string("!", condition)))
        write_block!(c, items[2], goal)
        if goal !== nothing
            write_line!(c, "else")
            c.depth += 1; write_goal!(c, head === :&& ? "false" : "true", goal); c.depth -= 1
        end
        write_line!(c, "end")
    elseif head === :return
        isempty(items) || items[1] === nothing ? write_line!(c, "return nothing") : write_statement!(c, items[1], :return)
    elseif head === :break || head === :continue
        write_line!(c, string(head))
    elseif head === :(=)
        write_assignment!(c, items[1], items[2], goal)
    elseif haskey(COMPOUND_OPERATORS, head)
        is_place = items[1] isa Symbol || is_simple(items[1]) || get_head(items[1]) === :ref && all(is_simple, items[1].args) && !mentions_name(items[1], (:end, :begin))
        is_place || add_reason!(c, :compound_assignment)
        write_assignment!(c, items[1], Expr(:call, COMPOUND_OPERATORS[head], items[1], items[2]), goal)
    elseif head === :for
        write_loop!(c, items[1], items[2])
        write_goal!(c, "nothing", goal)
    elseif head === :while
        write_line!(c, string("while ", write_value!(c, items[1])))
        write_block!(c, items[2], nothing)
        write_line!(c, "end")
        items[1] === true && !has_break(items[2]) || write_goal!(c, "nothing", goal)
    elseif head === :try
        write_try!(c, items, goal)
    elseif head === :let
        write_let!(c, items, goal)
    elseif head === :local
        write_local!(c, items, goal)
    elseif head === :global
        add_reason!(c, :global_state)
        write_line!(c, "global name")
        foreach(item -> item isa Expr && write_statement!(c, item, nothing), items)
        write_goal!(c, "nothing", goal)
    elseif head === :const
        write_statement!(c, items[1], goal)
    elseif startswith(string(head), ".") && endswith(string(head), "=")
        write_value!(c, x)
        write_line!(c, "f.(items)")
        write_goal!(c, "nothing", goal)
    elseif head in (:symbolicgoto, :symboliclabel, :symbolicblock, :struct, :abstract, :macro, :using, :import, :module)
        add_reason!(c, :other_form, head)
        write_line!(c, string("other_form(", ")"))
    else
        write_plain_statement!(c, x, goal)
    end
    return nothing
end

"A call as a statement, or a value that the method gives back. A call that throws gives no value."
function write_plain_statement!(c::Conversion, x::Expr, goal::Goal)
    is_throw(c, x) && return write_line!(c, write_value!(c, x))
    if x.head === :call && goal !== nothing && is_push(c, x)
        list = write_value!(c, x.args[2])
        if !(x.args[2] isa Symbol)
            temporary = make_temporary!(c)
            write_line!(c, string(temporary, " = ", list))
            list = temporary
        end
        write_line!(c, string("push!(", join([list; write_values!(c, x.args[3:end])], ", "), ")"))
        return write_goal!(c, list, goal)
    end
    text = write_value!(c, x)
    goal === nothing || return write_goal!(c, text, goal)
    x.head in (:call, :do) || is_simple(x) || (text = string(make_temporary!(c), " = ", text))
    is_simple(x) || write_line!(c, text)
    return nothing
end

is_throw(c::Conversion, x) = get_head(x) === :call &&
    (meaning = find_global(c, x.args[1]); meaning !== nothing && meaning.value in (throw, error, rethrow))

is_push(c::Conversion, x) = (meaning = find_global(c, x.args[1]); meaning !== nothing && meaning.value === push!)

"Whether `x` is a call for its effect, whose value is no `Bool`."
is_effect(c::Conversion, x) = get_head(x) === :call && (name = x.args[1]; name isa Symbol && endswith(string(name), "!") && name !== :! || is_throw(c, x))

function write_items!(c::Conversion, items, goal::Goal)
    parts = filter(part -> !(part isa LineNumberNode), items)
    isempty(parts) && return write_goal!(c, "nothing", goal)
    for (index, part) in enumerate(parts)
        write_statement!(c, part, index == length(parts) ? goal : nothing)
        get_head(part) in (:return, :break, :continue) || is_throw(c, part) || continue
        break                                               # the parts after a jump never run
    end
    return nothing
end

function write_condition!(c::Conversion, x::Expr, goal::Goal, word::String)
    condition = x.args[1]
    get_head(condition) === :block && (condition = last(condition.args))
    write_line!(c, string(word, " ", write_value!(c, condition)))
    write_block!(c, x.args[2], goal)
    if length(x.args) == 3 && get_head(x.args[3]) === :elseif
        return write_condition!(c, x.args[3], goal, "elseif")
    elseif length(x.args) == 3
        write_line!(c, "else")
        write_block!(c, x.args[3], goal)
    elseif goal !== nothing
        write_line!(c, "else")
        c.depth += 1; write_goal!(c, "nothing", goal); c.depth -= 1
    end
    write_line!(c, "end")
    return nothing
end

function write_assignment!(c::Conversion, target, value, goal::Goal)
    if target isa Symbol
        gives_try(value) && add_reason!(c, :try_in_value)
        name = haskey(c.locals, target) ? c.locals[target] : write_global_target!(c, target)
        needs_lines(value) ? write_statement!(c, value, name) : write_line!(c, string(name, " = ", write_value!(c, value)))
        return write_goal!(c, name, goal)
    end
    head = get_head(target)
    if head === :(::) && length(target.args) == 2
        add_reason!(c, :type_assertion)
        write_type!(c, target.args[2])
        return write_assignment!(c, target.args[1], value, goal)
    elseif head === :tuple || head === :parameters
        add_reason!(c, :destructuring)
        write_target_parts!(c, target)
        text = write_part!(c, value)
        write_line!(c, string("(first, second) = ", text))
        return write_goal!(c, "first", goal)
    elseif head === :curly || is_signature(target)
        add_reason!(c, :other_form, "a type with parameters as a local name")
        return write_goal!(c, "nothing", goal)
    end
    text = write_part!(c, value)
    if goal !== nothing && !is_simple(value)
        temporary = make_temporary!(c)
        write_line!(c, string(temporary, " = ", text))
        text = temporary
    end
    write_line!(c, string(write_value!(c, target), " = ", text))
    return write_goal!(c, text, goal)
end

"""
Whether a part of `x` that gives the value is a `try`. A variable that gets its first
value inside a `try` has none after it, so the converter can not move the assignment.
"""
gives_try(x) = get_head(x) === :try || get_head(x) in (:if, :elseif) && any(gives_try, x.args[2:end]) ||
    get_head(x) in (:block, :let) && !isempty(x.args) && gives_try(last(x.args))

"The text of a value. A value that needs lines gets a variable of its own first."
function write_part!(c::Conversion, value)
    needs_lines(value) || return write_value!(c, value)
    gives_try(value) && add_reason!(c, :try_in_value)
    temporary = make_temporary!(c)
    write_statement!(c, value, temporary)
    return temporary
end

function write_global_target!(c::Conversion, target::Symbol)
    add_reason!(c, :global_state)
    return make_plain_name(target)
end

write_target_parts!(c::Conversion, target) = target isa Expr && foreach(target.args) do part
    get_head(part) in (:ref, :.) ? write_value!(c, part) : write_target_parts!(c, part)
end

function write_loop!(c::Conversion, iteration, body)
    parts = get_head(iteration) === :block ? filter(part -> !(part isa LineNumberNode), iteration.args) : Any[iteration]
    length(parts) > 1 && has_break(body) && add_reason!(c, :break_of_two_loops)
    for part in parts
        variable, values = part.args[1], part.args[2]
        if get_head(variable) === :tuple
            add_reason!(c, :destructuring)
            variable = "(first, second)"
        elseif get_head(variable) === :(::)
            add_reason!(c, :type_assertion)
            variable = write_value!(c, variable.args[1])
        else
            variable = variable === :_ ? make_temporary!(c) : write_value!(c, variable)
        end
        write_line!(c, string("for ", variable, " in ", write_iterated!(c, values)))
        c.depth += 1
    end
    write_statement!(c, body, nothing)
    for _ in parts
        c.depth -= 1
        write_line!(c, "end")
    end
    return nothing
end

has_break(x) = x isa Expr && (x.head === :break || !(x.head in (:for, :while, :->, :function)) && any(has_break, x.args))

function write_try!(c::Conversion, items, goal::Goal)
    write_line!(c, "try")
    write_block!(c, items[1], goal)
    if items[3] !== false
        write_line!(c, items[2] isa Symbol ? string("catch ", write_value!(c, items[2])) : "catch")
        write_block!(c, items[3], goal)
    end
    if length(items) >= 4 && items[4] !== false
        write_line!(c, "finally")
        write_block!(c, items[4], nothing)
    end
    length(items) >= 5 && (add_reason!(c, :other_form, "the `else` of a `try`"); write_hidden!(c, items[5]))
    write_line!(c, "end")
    return nothing
end

function write_let!(c::Conversion, items, goal::Goal)
    add_reason!(c, :let_block)
    for part in (get_head(items[1]) === :block ? items[1].args : (items[1],))
        get_head(part) === :(=) && write_statement!(c, part, nothing)
    end
    return write_statement!(c, items[2], goal)
end

function write_local!(c::Conversion, items, goal::Goal)
    for item in items
        if get_head(item) === :(::)
            add_reason!(c, :type_assertion)
            write_type!(c, item.args[2])
        elseif item isa Expr
            write_statement!(c, item, nothing)
        end
    end
    return write_goal!(c, "nothing", goal)
end
