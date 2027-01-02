# The lines of a statement.
#
# In Julia each statement has a value. So each statement gets a goal: `nothing` when nobody uses its value, `:return` when the
# method gives it back, `:value` when it is the last statement of a block that stands in the place of a value, or the text of the
# place that gets it. The converter moves the goal into the branches, which keeps the meaning.

const Goal = Union{Nothing, Symbol, String}

const COMPOUND_OPERATORS = Dict{Symbol, Symbol}(Symbol(operator, "=") => Symbol(operator) for operator in
    ("+", "-", "*", "/", "^", "%", "&", "|", "÷", "⊻", "<<", ">>", ">>>", "\\", "//"))

"Give a value its goal: a `return`, an assignment, or nothing."
function write_goal!(c::Conversion, text::String, goal::Goal)
    result = goal === :return ? findfirst(form -> occursin(RESULT_FORM, form), map(string, collect(c.forms))) : nothing
    result === nothing || (text = string("(", text, "::", match(RESULT_FORM, map(string, collect(c.forms))[result])[1], ")"))
    goal === nothing || write_line!(c, goal === :value ? text : goal === :return ? string("return ", text) : string(goal, " = ", goal in c.open_goals ? string("open_value(", text, ")") : text))
    return nothing
end

"""
Write the lines of `x`, which give the variable `name` its first value. When a later value has
another type, as in `items = is_open ? Any[] : Int[]`, each of the lines gives an open type.
"""
function write_first_value!(c::Conversion, x, name::String)
    is_open = open_name!(c, name) || mixes_tuple_and_list(c, x) && has_support(c, "open_value")
    is_open && push!(c.open_goals, name)
    write_statement!(c, x, name)
    is_open && delete!(c.open_goals, name)
    return nothing
end

"""
Whether the conditional `x` gives a tuple in one branch and a list in another one, and the method has a type parameter. Giulia can check such a method
only at a call in the run, so no message asks for the open type of the variable.
"""
function mixes_tuple_and_list(c::Conversion, x)
    isempty(c.type_variables) && return false
    kinds = list_branch_kinds(c, x)
    return :tuple in kinds && :list in kinds
end

"The kinds of the values that the branches of `x` give: `:tuple`, `:list` or `:other`. A name is a list when the condition asks for it."
function list_branch_kinds(c::Conversion, x, lists = Symbol[])
    if get_head(x) in (:if, :elseif) && length(x.args) == 3
        test = x.args[1]
        is_test = get_head(test) === :call && length(test.args) == 3 && has_meaning(c, test.args[1], isa) && test.args[2] isa Symbol && is_type_name(c, test.args[3])
        tested = is_test && compute_type(c, test.args[3]) <: AbstractVector ? [test.args[2]] : Symbol[]
        return [list_branch_kinds(c, x.args[2], tested); list_branch_kinds(c, x.args[3])]
    end
    get_head(x) === :block && !isempty(x.args) && return list_branch_kinds(c, x.args[end], lists)
    is_list = x in lists || get_head(x) in (:vect, :comprehension, :typed_comprehension) || get_head(x) === :call && has_meaning(c, x.args[1], collect)
    return [get_head(x) === :tuple ? :tuple : is_list ? :list : :other]
end

"Whether the next value of the variable needs an open type, because Giulia refused the definition without it. This is true for the first value only."
needs_open_type(c::Conversion, name::String) = make_open_form(name) in c.forms && !(name in c.opened_names) && has_support(c, "open_value")

"Whether the variable needs an open type now. The next value of it does not need one then."
function open_name!(c::Conversion, name::String)
    needs_open_type(c, name) || return false
    push!(c.opened_names, name)
    return true
end

"The tuple `value` for the variables of the tuple `target`, where the first value of a variable has an open type when a message of Giulia asks for it."
function open_first_parts!(c::Conversion, target, value)
    get_head(value) === :tuple && length(value.args) == length(target.args) || return value
    any(part -> get_head(part) in (:..., :parameters, :(=)), value.args) && return value
    needs_open(place) = place isa Symbol && make_open_form(get(c.locals, place, "")) in c.forms && open_name!(c, c.locals[place])
    return Expr(:tuple, (needs_open(place) ? Expr(:support, "open_value", part) : part for (place, part) in zip(target.args, value.args))...)
end

function write_block!(c::Conversion, x, goal::Goal)
    c.depth += 1
    write_statement!(c, x, goal)
    c.depth -= 1
    return nothing
end

"Whether `x` is a statement that has a value, such as an `if`, a block or an assignment. The function [`write_block_text!`](@ref) gives its text in the place of a value."
needs_lines(x) = get_head(x) in (:if, :elseif, :let, :try, :for, :while, :return, :break, :continue, :symbolicgoto, :local, :(=), :global) ||
    haskey(COMPOUND_OPERATORS, get_head(x)) ||
    get_head(x) in (:&&, :||) && needs_lines(x.args[2]) ||
    get_head(x) === :block && (parts = filter(part -> !(part isa LineNumberNode), x.args); length(parts) > 1 || any(needs_lines, parts)) ||
    is_local_function(x)

"The change `list[place] = value` of a call `setindex!(list, value, place)` whose value nothing uses, or the same code. Giulia has no call of `setindex!`."
function write_index_change(c::Conversion, x::Expr)
    x.head === :call && length(x.args) >= 4 && has_meaning(c, x.args[1], setindex!) || return x
    all(is_simple, x.args[3:end]) && return Expr(:(=), Expr(:ref, x.args[2], x.args[4:end]...), x.args[3])
    any(argument -> get_head(argument) in (:..., :parameters, :kw), x.args[2:end]) && return x
    # A call computes the list first, then the value and the places. An assignment has another order.
    names = [gensym("part") for _ in x.args[2:end]]
    bindings = [Expr(:(=), name, argument) for (name, argument) in zip(names, x.args[2:end])]
    return Expr(:let, Expr(:block, bindings...), Expr(:block, Expr(:(=), Expr(:ref, names[1], names[3:end]...), names[2])))
end

"Whether `x` is the last value of a method of `setindex!`. Only assignments call such a method in Giulia, and they do not use its value."
function is_last_index_change(c::Conversion, x::Expr)
    get_head(c.code) in (:function, :(=)) && is_signature(c.code.args[1]) && has_meaning(c, get_signature_call(c.code.args[1]).args[1], setindex!) || return false
    body = c.code.args[2]
    while get_head(body) === :block && !isempty(body.args); body = body.args[end]; end
    return body === x
end

"Whether `x` is a `test ? a : b` of the source. An `if` has a block of lines for each branch."
is_conditional(x) = get_head(x) === :if && length(x.args) == 3 && all(part -> !(get_head(part) in (:block, :elseif)) || !any(line -> line isa LineNumberNode, part.args), x.args[2:3])

"The text of the conditional `x`, or `nothing` when a value of it needs lines of its own."
function write_conditional!(c::Conversion, x::Expr)
    (OLDER_FORMS in c.forms || x in c.long_choices) && return nothing
    reasons, count = copy(c.reasons), c.temporary_count
    text, lines = capture_lines!(() -> write_value!(c, x), c)
    isempty(lines) && !occursin('\n', text) && return text
    merge!(empty!(c.reasons), reasons)
    c.temporary_count = count
    push!(c.long_choices, x)
    return nothing
end

"Whether a method can give the value of a change of the place `target`, as in `return box.size = 3`. A result with a type of its own has a line of its own."
function can_return_change(c::Conversion, target)
    is_place = target isa Symbol ? !is_unused_name(target) : get_head(target) in (:ref, :.) || keeps_written_type(c, target)
    return is_place && !(OLDER_FORMS in c.forms) && !any(form -> occursin(RESULT_FORM, string(form)), c.forms)
end

"Write the assignment `x` to a variable, to a field or to an element as the value of the method."
function write_returned_change!(c::Conversion, x::Expr)
    write_statement!(c, x, nothing)
    c.lines[end] = replace(c.lines[end], r"^ *" => s"\0return ")
    return nothing
end

function write_statement!(c::Conversion, x, goal::Goal)
    x isa LineNumberNode && return nothing
    x = choose_system_part(c, x)
    goal === :return && (x = make_whole_text(c, x, "the result"))
    x isa Expr || return goal === nothing ? (write_value!(c, x); nothing) : write_goal!(c, write_value!(c, x), goal)
    is_test_mark(x) && return write_test_mark!(c, x, goal)
    OLDER_FORMS in c.forms && (x = join_type_tests(c, x))
    if goal === :return && is_last_index_change(c, x) && (changed = write_index_change(c, x)) !== x
        write_statement!(c, changed, nothing)
        return write_line!(c, "return nothing")
    end
    goal === nothing && (x = write_address_copy(c, write_index_change(c, x)))
    head, items = x.head, x.args
    if is_local_function(x)
        write_local_function!(c, x)
        goal === nothing || write_goal!(c, write_value!(c, get_signature_call(items[1]).args[1]), goal)
    elseif head === :block
        write_items!(c, items, goal)
    elseif head === :if || head === :elseif
        text = goal in (:return, :value) && is_conditional(x) ? write_conditional!(c, x) : nothing
        text === nothing || return write_goal!(c, text, goal)
        write_branches!(c, x, goal, "if")
        write_line!(c, "end")
    elseif (head === :&& || head === :||) && goal === :return && !(OLDER_FORMS in c.forms) && is_throw(c, items[2])
        write_statement!(c, x, nothing)
        write_goal!(c, head === :&& ? "false" : "true", goal)
    elseif (head === :&& || head === :||) && (goal === nothing || OLDER_FORMS in c.forms && needs_lines(items[2]) || goal !== :value && is_effect(c, items[2]) || :open_call in c.forms)
        condition = write_value!(c, items[1])
        write_line!(c, string("if ", head === :&& ? condition : string("!", condition)))
        write_block!(c, items[2], goal)
        if goal !== nothing
            write_line!(c, "else")
            c.depth += 1; write_goal!(c, head === :&& ? "false" : "true", goal); c.depth -= 1
        end
        write_line!(c, "end")
    elseif head === :return
        isempty(items) || items[1] === nothing ? write_line!(c, c.is_silent ? "return" : "return nothing") : write_statement!(c, items[1], :return)
    elseif head === :break || head === :continue
        write_line!(c, string(head))
    elseif head === :(=)
        is_place(target) = !(target isa Symbol) && !is_signature(target)
        targets, value = split_chain(x)
        has_chain = length(targets) > 1 && any(is_place, targets) && (OLDER_FORMS in c.forms || goal isa String || goal === :return)
        goal === :return && length(targets) == 1 && can_return_change(c, items[1]) && return write_returned_change!(c, x)
        # As the last statement of a block, an assignment is the value.
        goal === :value && !(items[1] isa Symbol && is_unused_name(items[1])) && (goal = nothing)
        has_chain ? write_chain!(c, targets, value, goal) : write_assignment!(c, items[1], items[2], goal)
    elseif haskey(COMPOUND_OPERATORS, head)
        goal === :return && can_return_change(c, items[1]) && return write_returned_change!(c, x)
        goal === :value && (goal = nothing)
        count, line_count = c.temporary_count, length(c.lines)
        place = make_simple_place!(c, items[1])
        write_assignment!(c, place, Expr(:call, COMPOUND_OPERATORS[head], place, items[2]), goal)
        update = goal === nothing && place !== items[1] && !(OLDER_FORMS in c.forms) ? join_update(c.lines[line_count+1:end], head) : nothing
        if update !== nothing
            c.temporary_count = count
            resize!(c.lines, line_count); write_line!(c, update)
        end
    elseif head === :for
        write_loop!(c, items[1], items[2])
        write_goal!(c, "nothing", goal)
    elseif head === :while
        write_while!(c, items[1], items[2])
        items[1] === true && !has_break(items[2]) || write_goal!(c, "nothing", goal)
    elseif head === :try
        goal isa String ? write_try_value!(c, x, goal) : write_try!(c, items, goal)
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
    elseif startswith(string(head), ".") && endswith(string(head), "=") && (text = write_dotted_change!(c, head, items...)) !== nothing
        check_changed_place!(c, items[1])
        write_line!(c, text)
        write_goal!(c, items[1] isa Symbol ? write_value!(c, items[1]) : "nothing", goal)
    elseif startswith(string(head), ".") && endswith(string(head), "=") && make_point_assignment(c, head, items...) !== nothing
        check_changed_place!(c, items[1])
        write_line!(c, write_value!(c, make_point_assignment(c, head, items...)))
        write_goal!(c, items[1] isa Symbol ? write_value!(c, items[1]) : "nothing", goal)
    elseif startswith(string(head), ".") && endswith(string(head), "=")
        check_changed_place!(c, items[1])
        write_value!(c, x)
        write_line!(c, "f.(items)")
        write_goal!(c, "nothing", goal)
    elseif head === :symbolicgoto && !(OLDER_FORMS in c.forms)
        write_line!(c, string("@goto ", make_plain_name(items[1])))
    elseif head === :symboliclabel && !(OLDER_FORMS in c.forms)
        write_line!(c, string("@label ", make_plain_name(items[1])))
        write_goal!(c, "nothing", goal)
    elseif head in (:symbolicgoto, :symboliclabel, :symbolicblock, :struct, :abstract, :macro, :using, :import, :module)
        add_reason!(c, :other_form, head)
        write_line!(c, string("other_form(", ")"))
    else
        write_plain_statement!(c, x, goal)
    end
    return nothing
end

"""
A call as a statement, or a value that the method gives back. A call that throws gives no value. Giulia does not know that a function of the
program always throws, so its call as the last statement gets a `return`. In the older form, an `error` behind it ends the path.
"""
function write_plain_statement!(c::Conversion, x::Expr, goal::Goal)
    goal === nothing && STOPPING_STATEMENTS in c.forms && return write_statement_or_stop!(c, x)
    return write_plain_text!(c, x, goal)
end

"""
Write the statement `x`, whose value nobody reads. When the converter has no text for a part of it, the statement becomes a stop with the
name of the method and the reasons in its error, and the conversion goes back to its state before the statement.
"""
function write_statement_or_stop!(c::Conversion, x::Expr)
    kept = [name => copy(getfield(c, name)) for name in fieldnames(Conversion) if getfield(c, name) isa Union{AbstractDict, AbstractSet, Vector}]
    old_reasons = copy(c.reasons); depth, temporary_count, field_count = c.depth, c.temporary_count, c.field_count
    write_plain_text!(c, x, nothing)
    c.reasons == old_reasons && return nothing
    reasons = join(sort!([get_reason_text(reason) for (reason, count) in c.reasons if count != get(old_reasons, reason, 0)]), "; ")
    # The callers hold the lists and the tables, so each one gets its old content back.
    for (name, old) in kept
        items = empty!(getfield(c, name))
        old isa Vector ? append!(items, old) : old isa AbstractSet ? union!(items, old) : merge!(items, old)
    end
    c.depth, c.temporary_count, c.field_count = depth, temporary_count, field_count
    name = string(join(filter(!=(:Main), fullname(c.owner)), "."), ".", print_plain(get_signature_call(c.code.args[1]).args[1]))
    return write_line!(c, write_value!(c, Expr(:support, MISSING_FORM_STOP, string(STOP_CAUSES.refused, "a statement of ", name, " (", reasons, ")"))))
end

"The text of `write_plain_statement!`, with all reasons against it."
function write_plain_text!(c::Conversion, x::Expr, goal::Goal)
    if ends_path(c, x)
        is_known = find_global(c, x.args[1]).value in (throw, error, rethrow)
        needs_stop = !is_known && (OLDER_FORMS in c.forms || :stopping_call in c.forms || !(goal in (nothing, :return)))
        write_line!(c, is_known || needs_stop || goal === nothing ? write_value!(c, x) : string("return ", write_value!(c, x)))
        needs_stop && write_line!(c, "error(\"a call that never gives a value gave one\")")
        return nothing
    end
    x.head === :support && x.args[1] == MISSING_FORM_STOP && return write_line!(c, write_value!(c, x))
    if goal === nothing && x.head === :call && length(x.args) == 3 && is_push(c, x)
        check_changed_place!(c, x.args[2])
        return write_line!(c, string("push!(", write_arguments!(c, name_item_types(c, x.args[2:end])), ")"))
    end
    text = write_value!(c, x)
    goal === nothing || return write_goal!(c, text, goal)
    # A call with a line of its own before the text can give a name or a field: a `push!` gives its list, and `unsafe_store!` its address. Nothing uses this value here.
    (occursin(r"^\w+$", text) || x.head === :call && (occursin(r"^[\w.]+$", text) || is_push(c, x) && !startswith(text, r"push(_pair)?!\("))) && return nothing
    # A line with only `(kind == other)` is no statement in Giulia, because nothing uses its value.
    is_operation = x.head === :call && (x.args[1] isa Union{Symbol, GlobalRef}) && Base.isoperator(x.args[1] isa GlobalRef ? x.args[1].name : x.args[1])
    is_call = x.head === :do || x.head === :call && !endswith(text, ']') && !is_operation
    # A read such as `box[]` can run a method of the program, so Giulia takes it as a statement. A read of a place, such as `list[1]`, is none.
    is_read = x.head === :ref && length(x.args) == 1 && endswith(text, "[]") && !(OLDER_FORMS in c.forms)
    write_line!(c, is_call || is_read ? text : string(make_temporary!(c), " = ", text))
    return nothing
end

"Whether the call `x` ends the path: it throws, or a message of Giulia says that it gives no value."
ends_path(c::Conversion, x) = is_throw(c, x) || :stopping_call in c.forms && never_returns(c, x)

is_throw(c::Conversion, x) = get_head(x) === :call &&
    (meaning = find_global(c, x.args[1]); meaning !== nothing && (meaning.value in (throw, error, rethrow) || meaning.thing in c.names.stopping))

"""
The type that the inference of Julia finds for a call, or `nothing` when it does not know the method. It is `Union{}` for a call that never gives a value.
The type of an argument is known when it is a literal or a call of a type, and it is `Any` else.
"""
function infer_call_type(c::Conversion, x)
    get_head(x) === :call && !any(argument -> get_head(argument) in (:parameters, :kw, :...), x.args) || return nothing
    meaning = find_global(c, x.args[1])
    meaning !== nothing && meaning.value isa Union{Function, Type} || return nothing
    types = map(x.args[2:end]) do argument
        argument isa Union{Number, String, Char, Nothing} && return typeof(argument)
        called = get_head(argument) === :call ? find_global(c, argument.args[1]) : nothing
        return called !== nothing && called.value isa Type ? called.value : Any
    end
    # A function with a replacement can have other arguments in Giulia, and then the call has no method in Julia.
    isempty(Base.invokelatest(methods, meaning.value, Tuple{types...})) && return nothing
    return infer_result_type(c.names, meaning.value, types)
end

"Whether the inference of Julia knows that a call never gives a value. Another method of the function can give one."
never_returns(c::Conversion, x) = infer_call_type(c, x) === Union{}

is_push(c::Conversion, x) = (meaning = find_global(c, x.args[1]); meaning !== nothing && meaning.value === push!)

"Whether `x` is a call for its effect, whose value is no `Bool`, also behind conditions. Giulia takes another value behind `||` when only the run knows its type."
function is_effect(c::Conversion, x)
    get_head(x) in (:&&, :||) && return is_effect(c, x.args[2])
    get_head(x) === :call || return false
    name = x.args[1]; has_mark = name isa Symbol && endswith(string(name), "!") && name !== :!
    is_throw(c, x) && return true
    has_mark && !(OLDER_FORMS in c.forms) || return has_mark
    type = infer_call_type(c, x)
    return type === nothing || typeintersect(type, Bool) === Union{}
end

function write_items!(c::Conversion, items, goal::Goal)
    parts = join_local_methods(c, filter(part -> !(part isa LineNumberNode), items))
    isempty(parts) && return write_goal!(c, "nothing", goal)
    is_over = false                                         # the parts after a jump never run, until a part has a label
    for (index, part) in enumerate(parts)
        is_over = is_over && !(has_part(x -> get_head(x) === :symboliclabel, part) && !(OLDER_FORMS in c.forms))
        is_over && continue
        foreach(name -> write_line!(c, string(c.locals[name], " = nothing")), get(c.late_names, part, ()))
        write_statement!(c, part, index == length(parts) ? goal : nothing)
        is_over = is_jump(part) || ends_each_path(part) || is_throw(c, part)
    end
    return nothing
end

"""
The branches of an `if`, without its `end`. The lines that the condition of an `elseif` needs
stand in an `else`, because they run only when no branch before it does. `own_names` has the
variables that each branch has for itself, as [`find_branch_names`](@ref) gives them.
"""
function write_branches!(c::Conversion, x::Expr, goal::Goal, word::String, own_names = find_branch_names(c, x))
    condition, lines = capture_lines!(() -> write_value!(c, x.args[1]), c)
    if word == "elseif" && !isempty(lines)
        write_line!(c, "else")
        append!(c.lines, indent_lines(lines))
        c.depth += 1
        write_line!(c, string("if ", condition))
        write_other_branches!(c, x, goal, own_names)
        write_line!(c, "end")
        c.depth -= 1
        return nothing
    end
    append!(c.lines, lines)
    write_line!(c, string(word, " ", condition))
    return write_other_branches!(c, x, goal, own_names)
end

function write_other_branches!(c::Conversion, x::Expr, goal::Goal, own_names::Dict{Symbol, Bool})
    write_branch!(c, x.args[2], goal, own_names)
    length(x.args) == 3 && get_head(x.args[3]) === :elseif && return write_branches!(c, x.args[3], goal, "elseif", own_names)
    length(x.args) == 3 || !(goal in (nothing, :value)) || return nothing
    write_line!(c, "else")
    write_branch!(c, length(x.args) == 3 ? x.args[3] : nothing, goal, own_names)
    return nothing
end

"Write one branch. A variable of `own_names` keeps its name in the first branch that has it, and gets another one in each later branch."
function write_branch!(c::Conversion, x, goal::Goal, own_names::Dict{Symbol, Bool})
    before = c.locals
    c.locals = copy(before)
    for name in sort!(filter(name -> mentions_name(x, (name,)), collect(keys(own_names))))
        own_names[name] && add_variable!(c, name, :let)
        own_names[name] = true
    end
    write_block!(c, x, goal)
    c.locals = before
    return nothing
end

"""
The variables that can have another name in each branch of the `if` statement `x`: only the branches name them, and
each such branch gives them a value without a closure. The converter makes use of it for a variable with
the form of [`make_branch_form`](@ref), so `dest` is `dest_2` in the second branch, and each of the two has
an exact type. The value of an entry says whether a branch has the name already.
"""
function find_branch_names(c::Conversion, x::Expr)
    isempty(c.forms) && return Dict{Symbol, Bool}()
    branches = get_branches(x)
    names = unique!(reduce(vcat, (find_scope_names(branch).assigned for branch in branches)))
    return Dict{Symbol, Bool}(name => false for name in names if haskey(c.locals, name) && make_branch_form(c.locals[name]) in c.forms &&
        has_own_branches(c, branches, name))
end

function has_own_branches(c::Conversion, branches::Vector{Any}, name::Symbol)
    users = filter(branch -> mentions_name(branch, (name,)), branches)
    return length(users) > 1 && all(branch -> name in find_scope_names(branch).assigned && !has_closure_write(branch, name), users) &&
        sum(branch -> count_name(branch, name), users) == count_name(c.code, name)
end

"The code of each branch of an `if`, also of those behind an `elseif`."
get_branches(x::Expr) = length(x.args) < 3 ? Any[x.args[2]] : Any[x.args[2]; get_head(x.args[3]) === :elseif ? get_branches(x.args[3]) : Any[x.args[3]]]

"A condition that needs lines runs them before each pass, so the loop leaves with a `break`."
function write_while!(c::Conversion, condition, body)
    text, lines = capture_lines!(() -> write_value!(c, condition), c)
    write_line!(c, string("while ", isempty(lines) ? text : "true"))
    if !isempty(lines)
        append!(c.lines, indent_lines(lines))
        append!(c.lines, indent_lines(string.("    "^c.depth, ("if !" * text, "    break", "end"))))
    end
    write_in_scope!(() -> write_block!(c, body, nothing), c, :block, body)
    write_line!(c, "end")
    return nothing
end

"The left sides of `a = b = value`, and the value."
function split_chain(x::Expr)
    targets, value = Any[x.args[1]], x.args[2]
    while get_head(value) === :(=) && !is_local_function(value)
        push!(targets, value.args[1])
        value = value.args[2]
    end
    return targets, value
end

"Julia computes the value of `a = list[1] = value` first, and then it sets the places from right to left."
function write_chain!(c::Conversion, targets, value, goal::Goal)
    name = make_variable!(c)
    write_assignment!(c, name, value, nothing)
    foreach(target -> write_assignment!(c, target, name, nothing), reverse(targets))
    return write_goal!(c, c.locals[name], goal)
end

function write_assignment!(c::Conversion, target, value, goal::Goal)
    if target isa Symbol
        is_unused_name(target) && return write_statement!(c, value, goal)
        name = write_target_name!(c, target)
        value = make_whole_text(c, value, name)
        needs_open_goal = OLDER_FORMS in c.forms || needs_open_type(c, name) || mixes_tuple_and_list(c, value) && has_support(c, "open_value")
        if needs_open_goal && needs_lines(value) && !is_local_function(value)
            write_first_value!(c, value, name)
        else
            open_name!(c, name) && (value = Expr(:support, "open_value", value))
            write_line!(c, string(name, " = ", write_value!(c, value)))
        end
        return write_goal!(c, name, goal)
    end
    is_atomic = get_head(target) === :atomic
    is_atomic && (target = target.args[1])
    head = get_head(target)
    if keeps_written_type(c, target) && goal === nothing
        name = write_target_name!(c, target.args[1])
        write_line!(c, string(name, "::", write_type!(c, target.args[2]), " = ", write_value!(c, make_whole_text(c, value, name))))
        return nothing
    elseif head === :(::) && length(target.args) == 2
        add_reason!(c, :type_assertion)
        write_type!(c, target.args[2])
        return write_assignment!(c, target.args[1], value, goal)
    elseif head === :curly || is_signature(target)
        add_reason!(c, :other_form, "a type with parameters as a local name")
        return write_goal!(c, "nothing", goal)
    elseif head === :tuple || head === :parameters
        text = write_value!(c, open_first_parts!(c, target, write_out_rule(target, value)))
        goal === nothing || is_simple(value) || (text = keep_value!(c, text))
        write_parts!(c, target, text)
        return write_goal!(c, text, goal)
    end
    check_changed_place!(c, target)
    value = make_whole_text(c, value, head === :. ? "a field" : "the element")
    head === :ref && (value = name_item_type(c, value))
    if head === :ref && :open_tuple_place in c.forms && has_support(c, "open_value")
        # Only the run knows the list, and Giulia selects no `setindex!` in the run by the types of the parts of a tuple.
        open_tuple(item) = get_head(item) === :tuple ? Expr(:support, "open_value", item) : item
        value, target = open_tuple(value), Expr(:ref, target.args[1], map(open_tuple, target.args[2:end])...)
    end
    head === :. && length(target.args) == 2 && target.args[2] isa QuoteNode && target.args[2].value isa Symbol && (value = name_field_tuple(c, target.args[2].value, value))
    # The goal and the place use the value, so it gets a variable when it is no simple one.
    write_part!(item) = (text = write_value!(c, item); item === value && goal !== nothing && !is_simple(value) ? keep_value!(c, text) : text)
    if head === :. && length(target.args) == 2 && target.args[2] isa QuoteNode && target.args[2].value isa Symbol && find_global(c, target) === nothing
        target.args[2].value in c.names.property_names && add_need!(c, (Base, :setproperty!), 3)
        # Julia computes the object of a field first, and then the value.
        object, text = write_in_order!(write_part!, c, Any[target.args[1], value])
        place = string(object, ".", make_plain_name(target.args[2].value))
    else
        # For an element, Julia computes the value first, and then the list and the index.
        text, place = write_in_order!(write_part!, c, Any[value, target])
    end
    write_line!(c, string(is_atomic ? "@atomic " : "", place, " = ", text))
    return write_goal!(c, text, goal)
end

"The name of a variable that gets a value. A global variable has a reason."
write_target_name!(c::Conversion, name::Symbol) = haskey(c.locals, name) ? c.locals[name] : write_global_target!(c, name)

"Whether `x` is a simple value, or a sum such as `index + 1`, which can run two times."
is_simple_index(c::Conversion, x) = is_simple(x) || get_head(x) === :call && all(is_simple, x.args[2:end]) &&
    (meaning = find_global(c, x.args[1]); meaning !== nothing && meaning.value in (+, -, *, length))

"The left side of `+=`, whose parts run one time in Julia. Each part that is no simple value gets a variable."
function make_simple_place!(c::Conversion, place)
    get_head(place) in (:ref, :.) && !is_simple(place) || return place
    parts = place.head === :. ? 1 : length(place.args)
    values = map(place.args[1:parts]) do part
        is_simple_index(c, part) && return part
        name = make_variable!(c)
        write_statement!(c, Expr(:(=), name, part), nothing)
        return name
    end
    return Expr(place.head, values..., place.args[parts+1:end]...)
end

"""
The text `place += value` for the lines of an update whose place has a part that is no simple value. Giulia runs each part of the place one time, as
Julia does. The result is `nothing` when a line has more than the value of a variable, or when Giulia writes and reads the place in two ways.
"""
function join_update(lines::Vector{String}, operator::Symbol)
    any(line -> !occursin(" = ", line), lines) && return nothing
    place, value = String.(split(strip(lines[end]), " = "; limit = 2))
    start = string("(", place, " ", COMPOUND_OPERATORS[operator], " ")
    startswith(value, start) || return nothing
    for line in reverse(lines[1:end-1])
        name, text = String.(split(strip(line), " = "; limit = 2))
        parts = get_parts(parse_source(text))
        occursin(r"^temporary_\d+$", name) && length(parts) == 1 || return nothing
        place = replace(place, Regex(string("\\(", name, "\\)|\\b", name, "\\b")) => Returns(needs_brackets(parts[1]) ? string("(", text, ")") : text))
    end
    return occursin("temporary_", place) ? nothing : string(place, " ", operator, " ", chop(chopprefix(value, start)))
end

function write_global_target!(c::Conversion, target::Symbol)
    add_reason!(c, :global_state)
    return make_plain_name(target)
end

"""
Write a loop. In Julia, a `break` in `for a in x, b in y` ends the loops over both lists. In Giulia, these are loops of their own, so
a variable says that the inner loop met a `break`, and the loop around it then ends too.
"""
function write_loop!(c::Conversion, iteration, body)
    parts = get_loop_parts(iteration)
    if length(parts) == 1 || !has_break(body)
        write_loop_part!(c, parts, body)
        return nothing
    end
    is_ended = make_variable!(c)
    write_statement!(c, Expr(:(=), is_ended, false), nothing)
    write_loop_part!(c, parts, mark_breaks(c.names, body, is_ended); is_ended)
    return nothing
end

"The body of a loop that gives the variable `is_ended` the value `true` before each `break` of this loop."
function mark_breaks(names::ProgramNames, x, is_ended::Symbol)
    x isa Expr && !(x.head in (:for, :while, :->, :function, :quote, :inert)) || return x
    x.head === :break && return Expr(:block, Expr(:(=), is_ended, true), x)
    return map_code(part -> mark_breaks(names, part, is_ended), names, x)
end

"""
The loop over the first list of `parts`, with the loops over the others inside. `outer` has the
variables of the loops around the last one. In `for a in x, b in y`, Julia gives `a` its value
again for each `b`, so a body that assigns `a` gets a copy of it. `is_ended` is the variable of a
`break` that ends all these loops, or `nothing`.
"""
function write_loop_part!(c::Conversion, parts, body; outer = Symbol[], is_ended::Union{Symbol, Nothing} = nothing)
    if isempty(parts)
        changed = intersect(outer, find_scope_names(body; is_deep = true).assigned)
        values = [write_target_name!(c, name) for name in changed]
        return write_in_scope!(c, :block, body; arguments = changed) do
            foreach((name, value) -> write_line!(c, string(c.locals[name], " = ", value)), changed, values)
            write_statement!(c, body, nothing)
        end
    end
    target, values = parts[1].args
    text = write_iterated!(c, values)
    # The variable of the loop hides another one with its name, as in Julia.
    write_in_scope!(c, OLDER_FORMS in c.forms ? :block : :argument; arguments = find_target_names(target)) do
        inner = Pair{String, Expr}[]
        if get_head(target) === :tuple && !(:by_index in c.forms) && (all(part -> part isa Symbol, target.args) || keeps_names(c, target))
            names = [write_part_target!(c, inner, part) for part in target.args]
            name = string("(", join(names, ", "), length(names) == 1 ? ",)" : ")")
        elseif get_head(target) === :tuple
            push!(inner, make_temporary!(c) => target)
            name = first(only(inner))
        else
            is_unused = target isa Symbol && is_unused_name(target)
            name = !is_unused ? write_part_target!(c, inner, target) : OLDER_FORMS in c.forms ? make_temporary!(c) : "_"
        end
        write_line!(c, string("for ", name, " in ", text))
        c.depth += 1
        foreach(((temporary, part),) -> write_parts!(c, part, temporary), inner)
        names = filter(name -> !is_unused_name(name), find_target_names(target))
        write_loop_part!(c, parts[2:end], body; outer = length(parts) == 1 ? setdiff(outer, names) : union(outer, names), is_ended)
        is_ended === nothing || length(parts) == 1 || write_statement!(c, Expr(:if, is_ended, Expr(:break)), nothing)
        c.depth -= 1
        write_line!(c, "end")
    end
    return nothing
end

has_break(x) = x isa Expr && (x.head === :break || !(x.head in (:for, :while, :->, :function)) && any(has_break, x.args))

function write_try!(c::Conversion, items, goal::Goal)
    write_part_block!(part, part_goal; arguments = Symbol[]) =
        write_in_scope!(() -> write_block!(c, part, part_goal), c, :block, part; arguments)
    write_line!(c, "try")
    # Giulia refuses an index without a method before the run, and the `catch` can wait for its `MethodError`.
    # The `catch` of an executable would take the stop of a statement without a text, and the run would go on. So no statement stops alone in front of a `catch`.
    can_stop = items[3] !== false && STOPPING_STATEMENTS in c.forms
    can_stop && delete!(c.forms, STOPPING_STATEMENTS)
    write_part_block!(:open_call in c.forms && has_support(c, "open_value") ? open_index_targets(c, items[1]) : items[1], goal)
    can_stop && push!(c.forms, STOPPING_STATEMENTS)
    if items[3] !== false && items[2] isa Symbol && !is_unused_name(items[2])
        write_in_scope!(c, :block, items[3]; arguments = [items[2]]) do
            write_line!(c, string("catch ", write_value!(c, items[2])))
            write_block!(c, items[3], goal)
        end
    elseif items[3] !== false
        write_line!(c, "catch")
        write_part_block!(items[3], goal)
    end
    if length(items) >= 4 && items[4] !== false
        write_line!(c, "finally")
        write_part_block!(items[4], nothing)
    end
    length(items) >= 5 && (add_reason!(c, :other_form, "the `else` of a `try`"); write_hidden!(c, items[5]))
    write_line!(c, "end")
    return nothing
end

"""
The code `x` of a method of `owner` with the forms of `rethrow` that Giulia has. `rethrow(problem)` is `rethrow()` when `caught`, the variable of the
`catch` around it, is this `problem`. For another exception it is `throw(problem)`, and the record of its calls then starts at this place. A closure
can run after the end of the `catch`, so it does not see the variable.
"""
function change_rethrows(names::ProgramNames, owner::Module, x, caught::Union{Symbol, Nothing} = nothing)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    change(part, caught = nothing) = change_rethrows(names, owner, part, caught)
    if x.head === :call && length(x.args) == 2 && is_function_named(names, owner, x.args[1], rethrow) && !(get_head(x.args[2]) in (:parameters, :kw, :...))
        return x.args[2] === caught ? Expr(:call, x.args[1]) : Expr(:call, GlobalRef(Core, :throw), change(x.args[2]))
    elseif x.head === :try && x.args[2] isa Symbol
        is_kept = !(x.args[2] in find_scope_names(x.args[3]; is_deep = true).assigned)
        return Expr(:try, change(x.args[1]), x.args[2], change(x.args[3], is_kept ? x.args[2] : nothing), map(change, x.args[4:end])...)
    end
    caught = is_closure(x) || is_local_function(x) || is_comprehension(x) || x.head === :try ? nothing : caught
    parts = Any[change(part, caught) for part in x.args]
    return all(place -> parts[place] === x.args[place], eachindex(parts)) ? x : Expr(x.head, parts...)
end

"""
A `try` that gives a variable its value. In Giulia, a variable that gets its first value inside
a `try` has none after it. So the `try` stands in a closure, which gives the value back.
A jump out of the `try` gives a mark of `JUMP_MARKS` back, and the method makes the jump when it gets the mark.
"""
function write_try_value!(c::Conversion, x::Expr, goal::String)
    jumps = filter(jump -> has_jump_out(x, (jump,)), [:return, :break, :continue])
    if !all(jump -> has_support(c, JUMP_MARKS[jump]), jumps) || has_part(part -> get_head(part) === :symbolicgoto, x)
        add_reason!(c, :try_in_value)
        return write_try!(c, x.args, goal)
    end
    call = string(keep_value!(c, write_closure!(c, Expr(:function, Expr(:tuple), Expr(:block, mark_jumps(x))))), "()")
    isempty(jumps) && return write_line!(c, string(goal, " = ", call))
    value = keep_value!(c, call)
    for jump in jumps
        write_line!(c, string("if ", value, " isa ", JUMP_MARKS[jump]))
        write_line!(c, jump === :return ? string("    return ", value, ".value") : string("    ", jump))
        write_line!(c, "end")
    end
    return write_line!(c, string(goal, " = ", value))
end

"The type of the value that a closure gives back for a jump out of its code. That of a `return` holds the value of the method."
const JUMP_MARKS = Dict(:return => "ReturnedValue", :break => "LoopBreak", :continue => "LoopContinue")

"Whether `x` is code with jumps of its own: no closure, no function and no quoted code."
has_own_jumps(x) = x isa Expr && !is_closure(x) && !is_local_function(x) && !(x.head in (:quote, :inert))

"Whether `x` has a jump out of it, of the kinds in `heads`. The jump of a loop inside stays there, and so does the `return` of a closure."
function has_jump_out(x, heads = (:return, :break, :continue), is_loop::Bool = false)
    has_own_jumps(x) || return false
    x.head in heads && (x.head === :return || !is_loop) && return true
    return any(part -> has_jump_out(part, heads, is_loop || x.head in (:for, :while)), x.args)
end

"The code `x`, in which each jump out of it gives a mark of `JUMP_MARKS`. A `break` and a `continue` of a loop inside stay."
function mark_jumps(x, is_loop::Bool = false)
    has_own_jumps(x) || return x
    x.head in (:break, :continue) && return is_loop ? x : Expr(:return, Expr(:support, JUMP_MARKS[x.head]))
    parts = map(part -> mark_jumps(part, is_loop || x.head in (:for, :while)), x.args)
    return x.head === :return ? Expr(:return, Expr(:support, JUMP_MARKS[:return], isempty(parts) ? nothing : only(parts))) : Expr(x.head, parts...)
end

"""
The variables of a `let` are new ones, and each value can read the variables before it. They hide each other variable with their name, as the arguments of
a closure do. When a value needs a line of its own, the `let` goes away, and its variables have names that no other variable has.
"""
function write_let!(c::Conversion, items, goal::Goal)
    before, count = c.locals, c.temporary_count
    function write_heads!(kind)
        c.locals, c.temporary_count = copy(before), count
        return [last(capture_lines!(() -> write_let_part!(c, part, kind), c)) for part in get_let_parts(items[1])]
    end
    heads = OLDER_FORMS in c.forms ? Vector{String}[] : write_heads!(:argument)
    is_kept = !(OLDER_FORMS in c.forms) && all(lines -> length(lines) == 1, heads)
    is_kept || (heads = write_heads!(:let))
    if is_kept
        write_line!(c, strip(string("let ", join((chopprefix(only(lines), "    "^c.depth) for lines in heads), ", "))))
        c.depth += 1
    else
        foreach(lines -> append!(c.lines, lines), heads)
    end
    write_in_scope!(() -> write_statement!(c, items[2], goal), c, is_kept ? :block : :let, items[2])
    is_kept && (c.depth -= 1; write_line!(c, "end"))
    c.locals = before
    return nothing
end

"Write the lines of one variable of a `let`, with the kind of [`add_variable!`](@ref)."
function write_let_part!(c::Conversion, part, kind::Symbol)
    if part isa Symbol
        add_variable!(c, part, kind)
        return nothing
    elseif is_local_function(part)
        add_variable!(c, get_signature_call(part.args[1]).args[1], kind)
        return write_local_function!(c, part)
    end
    target, value = part.args
    # The value can be a block with variables of its own.
    add_scope_variables!(c, value, kind === :let ? :let : :block)
    text = write_value!(c, value)
    foreach(name -> add_variable!(c, name, kind), find_target_names(target))
    keeps_written_type(c, target) && return (write_line!(c, string(c.locals[target.args[1]], "::", write_type!(c, target.args[2]), " = ", text)); nothing)
    get_head(target) === :(::) && (add_reason!(c, :type_assertion); target = target.args[1])
    target isa Symbol ? write_line!(c, string(c.locals[target], " = ", text)) : write_parts!(c, target, text)
    return nothing
end

"""
Whether the text of the assignment to `target` keeps its written type, as `place::Int = find_place(text)` does. Giulia converts each value of
the variable, as Julia does. The older form writes the conversions itself, in `convert_typed_variables`.
"""
keeps_written_type(c::Conversion, target) = !(OLDER_FORMS in c.forms) && is_typed_name(target)

function write_local!(c::Conversion, items, goal::Goal)
    for item in items
        if keeps_written_type(c, item)
            write_line!(c, string("local ", write_target_name!(c, item.args[1]), "::", write_type!(c, item.args[2])))
        elseif get_head(item) === :(::)
            add_reason!(c, :type_assertion)
            write_type!(c, item.args[2])
        elseif item isa Expr
            write_statement!(c, item, nothing)
        elseif has_part(==(Expr(:isdefined, item)), c.code)
            write_line!(c, string("local ", write_target_name!(c, item)))      # a loop behind the line can give the variable its value
        end
    end
    return write_goal!(c, "nothing", goal)
end
