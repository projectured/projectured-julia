# The variables of a method, with the scopes of Julia.
#
# In Julia, a closure, a `let`, the body of a loop and each part of a `try` have variables of
# their own. An assignment there changes a variable of the code around it when that code has
# one with this name, and else it makes a new one. A `let` whose values need lines of their own
# goes away in Giulia, and a variable that a closure assigns is that of the method when the
# method gives this name a value anywhere. So two variables of Julia with one name can need two
# names in Giulia.

"""
The variables that some code makes in its own scope, in the order of the text. `declared` has
those of a `local`, which are new also when the code around has a variable with this name.
With `is_deep`, `assigned` also has the variables of all scopes inside, with the arguments of
the closures.
"""
struct ScopeNames
    is_deep::Bool
    assigned::Vector{Symbol}
    declared::Set{Symbol}
end

function find_scope_names(x; is_deep::Bool = false)
    names = ScopeNames(is_deep, Symbol[], Set{Symbol}())
    visit_scope!(names, x)
    unique!(names.assigned)
    return names
end

"The names that the code `x` gives a value first and then a local function. In Julia, one variable has both."
function find_reused_names(x)
    assigned, reused = Symbol[], Symbol[]
    function visit(part)
        part isa Expr && !(part.head in (:quote, :inert, :copyast)) && !is_closure(part) || return nothing
        if is_local_function(part)
            name = get_signature_call(part.args[1]).args[1]
            name isa Symbol && name in assigned && push!(reused, name)
            return nothing
        end
        foreach(visit, part.args)
        (part.head === :(=) || haskey(COMPOUND_OPERATORS, part.head)) && append!(assigned, find_target_names(part.args[1]))
        return nothing
    end
    visit(x)
    return unique!(reused)
end

is_closure(x) = get_head(x) === :-> || get_head(x) === :function && !is_signature(x.args[1])
is_local_function(x) = get_head(x) === :function && length(x.args) == 2 && is_signature(x.args[1]) || is_short_method(x)
is_comprehension(x) = get_head(x) in (:comprehension, :typed_comprehension, :generator, :flatten, :filter)

function visit_scope!(names::ScopeNames, x)
    x isa Expr || return nothing
    head, items = x.head, x.args
    visit_inside!(parts...) = names.is_deep && foreach(part -> visit_scope!(names, part), parts)
    if head in (:quote, :inert, :copyast)
        nothing
    elseif is_local_function(x)
        name = get_signature_call(items[1]).args[1]
        name isa Symbol && push!(names.assigned, name)
        names.is_deep && append!(names.assigned, find_argument_names(items[1]))
        visit_inside!(items[2])
    elseif is_closure(x)
        names.is_deep && append!(names.assigned, find_argument_names(items[1]))
        visit_inside!(items[2:end]...)
    elseif head === :(=) || haskey(COMPOUND_OPERATORS, head)
        append!(names.assigned, find_target_names(items[1]))
        foreach(item -> visit_scope!(names, item), items)
    elseif head === :tuple || head === :parameters
        # The `=` in a tuple gives a part its name, and assigns nothing.
        foreach(item -> visit_scope!(names, get_head(item) === :(=) ? item.args[2] : item), items)
    elseif head === :local
        for item in items
            found = find_target_names(get_head(item) === :(=) ? item.args[1] : item)
            append!(names.assigned, found)
            union!(names.declared, found)
            get_head(item) === :(=) && visit_scope!(names, item.args[2])
        end
    elseif head === :for
        for part in get_loop_parts(items[1])
            names.is_deep && append!(names.assigned, find_target_names(part.args[1]))
            visit_scope!(names, part.args[2])
        end
        visit_inside!(items[2])
    elseif head === :while
        visit_scope!(names, items[1])
        visit_inside!(items[2])
    elseif head === :try
        names.is_deep && items[2] isa Symbol && push!(names.assigned, items[2])
        visit_inside!(items...)
    elseif head === :let
        names.is_deep && append!(names.assigned, filter(item -> item isa Symbol, get_let_parts(items[1])))
        visit_inside!(items...)
    elseif is_comprehension(x) || is_test_set(x) || is_test_mark(x) && items[1].name === Symbol("@test_throws") || head === :call && items[1] isa LibraryMacro && items[1].name === LOG_CHECK_MACRO
        visit_inside!(items...)
    else
        foreach(item -> visit_scope!(names, item), items)
    end
    return nothing
end

get_loop_parts(iteration) = get_head(iteration) === :block ? filter(part -> !(part isa LineNumberNode), iteration.args) : Any[iteration]
get_let_parts(bindings) = get_head(bindings) === :block ? filter(part -> !(part isa LineNumberNode), bindings.args) : Any[bindings]

"The variables that the left side of an assignment names."
function find_target_names(target)
    target isa Symbol && return Symbol[target]
    get_head(target) in (:(::), :...) && return find_target_names(target.args[1])
    get_head(target) in (:tuple, :parameters) || return Symbol[]
    return reduce(vcat, (find_target_names(get_head(part) in (:kw, :(=)) ? part.args[1] : part) for part in target.args); init = Symbol[])
end

"The arguments of a method or of a closure, also those with a default value and the parts of a tuple."
function find_argument_names(signature)
    return reduce(vcat, map(find_names_of_argument, get_signature_arguments(signature)); init = Symbol[])
end

function get_signature_arguments(signature)
    while get_head(signature) === :where || get_head(signature) === :(::) && get_head(signature.args[1]) in (:call, :tuple, :where)
        signature = signature.args[1]
    end
    arguments = get_head(signature) === :call ? signature.args[2:end] : get_head(signature) in (:tuple, :block) ? signature.args : Any[signature]
    return filter(argument -> !(argument isa LineNumberNode), arguments)
end

function find_names_of_argument(argument)
    argument isa Symbol && return Symbol[argument]
    head = get_head(argument)
    head in (:kw, :(=), :...) && return find_names_of_argument(argument.args[1])
    head === :(::) && return length(argument.args) == 2 ? find_names_of_argument(argument.args[1]) : Symbol[]
    head in (:parameters, :tuple) && return reduce(vcat, map(find_names_of_argument, argument.args); init = Symbol[])
    return Symbol[]
end

"""
The names of things of the module `owner` that the code of a method uses, while a scope inside of the method has a variable with the same name.
"""
function find_hidden_names(owner::Module, code)
    get_head(code) in (:function, :(=)) && length(code.args) == 2 && is_signature(code.args[1]) || return Set{String}()
    own = [find_argument_names(code.args[1]); find_scope_names(code.args[2]).assigned]
    inner = setdiff(find_scope_names(code.args[2]; is_deep = true).assigned, own)
    filter!(name -> Base.invokelatest(isdefined, owner, name), inner)
    isempty(inner) && return Set{String}()
    used = Set{Symbol}()
    collect_outside_names!(used, code.args[2], Set(own))
    return Set{String}(string(name) for name in inner if name in used)
end

"Add the names in the code `x` that are no variable there. `inside` has the variables of the code around it."
function collect_outside_names!(used, x, inside)
    x isa Symbol && !(x in inside) && push!(used, x)
    x isa Expr && !(x.head in (:quote, :inert, :copyast)) || return nothing
    head, items = x.head, x.args
    visit(part) = collect_outside_names!(used, part, inside)
    visit_scope(part, names = Symbol[]) = collect_outside_names!(used, part, union(inside, names, find_scope_names(part).assigned))
    if is_closure(x) || is_local_function(x)
        visit_scope(items[end], find_argument_names(items[1]))
    elseif head === :for
        parts = get_loop_parts(items[1])
        foreach(part -> visit(part.args[2]), parts)
        visit_scope(items[2], reduce(vcat, (find_target_names(part.args[1]) for part in parts); init = Symbol[]))
    elseif head === :let
        parts = get_let_parts(items[1])
        foreach(part -> get_head(part) === :(=) && visit(part.args[2]), parts)
        visit_scope(items[2], reduce(vcat, (find_target_names(get_head(part) === :(=) ? part.args[1] : part) for part in parts); init = Symbol[]))
    elseif head === :try
        foreach(part -> visit_scope(part, items[2] isa Symbol ? [items[2]] : Symbol[]), items)
    elseif head === :generator
        parts = filter(part -> get_head(part) === :(=), items[2:end])
        foreach(part -> visit(part.args[2]), parts)
        visit_scope(items[1], reduce(vcat, (find_target_names(part.args[1]) for part in parts); init = Symbol[]))
    elseif head === :while || is_test_set(x)
        foreach(visit_scope, items)
    elseif head === :. || head === :kw
        visit(items[head === :. ? 1 : 2])
    elseif head === :tuple || head === :parameters
        foreach(item -> visit(get_head(item) in (:(=), :kw) ? item.args[2] : item), items)
    else
        foreach(visit, items)
    end
    return nothing
end

"""
Give a variable of Julia its name in Giulia. `kind` says where the variable lives:

- `:method`: an argument, or a variable of the method itself.
- `:let`: a variable of a `let` that goes away, so no other variable can have its name.
- `:block`: a variable of the body of a loop or of a part of a `try`. Two such bodies can use one name.
- `:closure`: a variable that a closure makes. Two closures can use one name.
- `:argument`: an argument of a closure, or a variable of a `let`. It hides each other variable with its name, as in Julia.
- `:keyword`: a keyword of a method or of a closure. A call names it, so it has the name that `make_keyword_name` gives.
"""
function add_variable!(c::Conversion, name::Symbol, kind::Symbol)
    kind === :keyword && return c.locals[name] = make_keyword_name(name, ())
    plain = make_plain_name(name)
    can_share = kind in (:block, :closure)
    function is_free(text)
        (text in RESERVED_NAMES && !can_hide(c, text) || text in c.module_names) && return false
        any(((other, taken),) -> taken == text && (other !== name || kind !== :argument), c.locals) && return false
        kind === :argument && return true
        return can_share ? get(c.variable_kinds, text, kind) === kind : !haskey(c.variable_kinds, text)
    end
    text = is_free(plain) ? plain : first(string(plain, "_", number) for number in Iterators.countfrom(2) if is_free(string(plain, "_", number)))
    text in FUNCTION_WORDS && push!(c.hiding_names, text)
    if kind !== :argument
        c.variable_kinds[text] = kind
        # The variable that this one hides has its value again after the scope, so its name stays taken.
        haskey(c.locals, name) && (c.locals[gensym(name)] = c.locals[name])
    end
    return c.locals[name] = text
end

"Whether a variable can have the name of a function of the language, as `length` in `length = 3`. No call finds the function then."
can_hide(c::Conversion, text::String) = text in FUNCTION_WORDS && isdisjoint((OLDER_FORMS, OTHER_NAMES), c.forms)

"Whether a call in the text needs a function of the language that a variable of the definition hides."
has_hidden_call(c::Conversion) = any(name -> any(line -> occursin(Regex(string("(?<![\\w.])", name, "\\(")), line), c.lines), c.hiding_names)

"Whether a name has only the letter `_`. Julia gives such a variable no value."
is_unused_name(name) = all(==('_'), string(name))

"""
Call `write` with the variables of a scope: the names of `arguments`, and those that the code
`parts` makes in its own scope. After it, the names mean what they did before. `keywords` has the
names of `arguments` that a call names.
"""
function write_in_scope!(write, c::Conversion, kind::Symbol, parts...; arguments = Symbol[], keywords = Symbol[])
    before = c.locals
    c.locals = copy(before)
    foreach(name -> is_unused_name(name) || add_variable!(c, name, name in keywords ? :keyword : kind === :closure ? :argument : kind), unique(arguments))
    foreach(part -> add_scope_variables!(c, part, kind; arguments), parts)
    result = write()
    c.locals = before
    return result
end

"Add the variables that the code `x` makes in the scope of this place. A name of `arguments` and a variable of the code around it stay."
function add_scope_variables!(c::Conversion, x, kind::Symbol; arguments = Symbol[])
    names = find_scope_names(x)
    for name in names.assigned
        (name in arguments || is_unused_name(name)) && continue
        name in names.declared || !haskey(c.locals, name) || continue
        add_variable!(c, name, kind)
        name in c.shared_names && note_late_name!(c, x, name)
    end
    return nothing
end

"""
Keep the statement of the scope `x` in which a closure gives the variable `name` its first value.
In `first, last = f(() -> first = 1)`, the variable is that of the scope. Giulia needs a value
before the closure, so the text gets the line `first = nothing` there. A read before the first value
gives `nothing` then, and an error in Julia.
"""
function note_late_name!(c::Conversion, x, name::Symbol)
    is_statement(part) = !(part isa LineNumberNode) && !(get_head(part) === :local && all(item -> item isa Symbol, part.args))
    statements = get_head(x) === :block ? filter(is_statement, x.args) : Any[]
    for statement in statements
        has_closure_write(statement, name) && (push!(get!(Vector{Symbol}, c.late_names, statement), name); return nothing)
        name in find_scope_names(statement).assigned && return nothing
    end
    return nothing
end

"Whether a closure in `x` gives a value to the variable `name` of the code around it, and not to one of its own with this name."
function has_closure_write(x, name::Symbol; is_inside::Bool = false)
    x isa Expr || return false
    head, items = x.head, x.args
    visit(part; is_inside = is_inside) = has_closure_write(part, name; is_inside)
    if head in (:quote, :inert, :copyast)
        return false
    elseif is_closure(x) || is_local_function(x)
        is_own = name in find_argument_names(items[1]) || name in find_scope_names(items[end]).declared
        return !is_own && visit(items[end]; is_inside = true)
    elseif head === :for
        parts = get_loop_parts(items[1])
        return any(part -> visit(part.args[2]), parts) || !any(part -> name in find_target_names(part.args[1]), parts) && visit(items[2])
    elseif head === :generator
        parts = filter(part -> get_head(part) === :(=), items[2:end])
        return any(part -> visit(part.args[2]), parts) || !any(part -> name in find_target_names(part.args[1]), parts) && visit(items[1])
    elseif head === :tuple || head === :parameters
        return any(item -> visit(get_head(item) === :(=) ? item.args[2] : item), items)
    elseif head === :let
        is_own = any(part -> part === name || get_head(part) === :(=) && name in find_target_names(part.args[1]), get_let_parts(items[1]))
        return visit(items[1]; is_inside = false) || !is_own && visit(items[2])
    end
    is_write = head === :(=) || haskey(COMPOUND_OPERATORS, head)
    return is_inside && is_write && name in find_target_names(items[1]) || any(visit, items)
end

"The variables that some closure in `x` assigns. A call of the closure can change them."
function find_shared_names(x)
    found = Set{Symbol}()
    visit(part) = part isa Expr && !(part.head in (:quote, :inert)) &&
        (is_closure(part) || is_local_function(part) ? union!(found, find_scope_names(part.args[end]; is_deep = true).assigned) : foreach(visit, part.args))
    visit(x)
    return found
end
