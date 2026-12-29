# Writes the test files of a package as a module with functions, because the converter takes a test only as a function without arguments. The
# statements of a test set that belong together become one function. So one check that needs a missing feature stops one function, and not the whole set.

"Write the test files `paths` of a package as the module `name` into the file `target`, and give the names of its test functions. A later file can use the types of an earlier one."
function write_test_module(target::String, name::String, paths::Vector{String})
    functions = Symbol[]
    open(target, "w") do io
        println(io, "module ", name)
        for path in paths, form in Meta.parseall(read(path, String); filename = path).args
            is_test_set(form) ? write_test_functions!(io, functions, first(splitext(basename(path))), get_test_statements(form)) : println(io, remove_lines(form))
        end
        println(io, "end")
    end
    return functions
end

is_macro_call(x, name) = x isa Expr && x.head === :macrocall && x.args[1] === Symbol(name)
is_test_set(x) = is_macro_call(x, "@testset") && x.args[end] isa Expr && x.args[end].head === :block
has_check(x) = x isa Expr && (any(name -> is_macro_call(x, name), ("@test", "@test_throws", "@test_broken")) || any(has_check, x.args))
remove_lines(x) = x isa Expr ? Expr(x.head, Any[x.head === :macrocall && part isa LineNumberNode ? nothing : remove_lines(part) for part in x.args if x.head === :macrocall || !(part isa LineNumberNode)]...) : x

const DEFINITION_MACROS = ("@omit_null", "@omit_empty", "@choosetype", "@defaults", "@tags", "@noarg", "@kwarg", "@nonstruct", "@enum")

"Whether a statement of a test set defines a type or a method of a module. A function can not have it, so it stands in front of the functions."
function is_definition(x)
    x isa Expr || return false
    x.head in (:struct, :abstract) && return true
    x.head === :macrocall && return string(x.args[1] isa Symbol ? x.args[1] : x.args[1].args[end].value) in DEFINITION_MACROS
    call = x.head in (:(=), :function) ? x.args[1] : nothing
    while call isa Expr && call.head in (:where, :(::))
        call = call.args[1]
    end
    return call isa Expr && call.head === :call && call.args[1] isa Expr && call.args[1].head === :.
end

"The statements of a test set, each with its line."
function get_test_statements(set::Expr)
    statements = Tuple{Int,Any}[]
    line = 0
    for part in set.args[end].args
        part isa LineNumberNode ? (line = part.line) : push!(statements, (line, part))
    end
    return statements
end

"Write one function for each group of `statements`. A new group begins at a place where no later statement needs a variable from before it."
function write_test_functions!(io::IO, functions::Vector{Symbol}, stem::String, statements)
    foreach(((_, statement),) -> is_definition(statement) && println(io, remove_lines(statement)), statements)
    statements = filter(((_, statement),) -> !is_definition(statement), statements)
    own = Set{Symbol}()
    foreach(((_, statement),) -> is_test_set(statement) || collect_assigned!(own, statement), statements)
    # A test set inside of this one gives its own variables a value first, also when they have the names of outer ones.
    get_outer(set) = setdiff(own, collect_assigned!(Set{Symbol}(), set))
    is_alone(statement) = is_test_set(statement) && isempty(collect_used!(Set{Symbol}(), statement, get_outer(statement)))
    foreach(((_, statement),) -> is_alone(statement) && write_test_functions!(io, functions, stem, get_test_statements(statement)), statements)
    statements = filter(((_, statement),) -> !is_alone(statement), statements)
    needed = Set{Symbol}()
    group = Tuple{Int,Any}[]
    groups = [group]
    for (line, statement) in reverse(statements)
        pushfirst!(group, (line, statement))
        setdiff!(needed, get_plain_targets(statement))
        outer = is_test_set(statement) ? get_outer(statement) : own
        collect_used!(needed, statement isa Expr && statement.head === :(=) ? statement.args[2] : statement, outer)
        if isempty(needed)
            group = Tuple{Int,Any}[]
            pushfirst!(groups, group)
        end
    end
    for group in groups
        any(((_, statement),) -> has_check(statement), group) || continue
        push!(functions, Symbol("test_", stem, "_", first(first(group))))
        println(io, Expr(:function, Expr(:call, last(functions)), Expr(:block, Any[remove_lines(statement) for (_, statement) in group]..., nothing)))
    end
    return nothing
end

"The variables that a statement gives a new value, when it does nothing else."
get_plain_targets(x) = !(x isa Expr && x.head === :(=)) ? Symbol[] : x.args[1] isa Symbol ? Symbol[x.args[1]] : x.args[1].head === :tuple ? Symbol[part for part in x.args[1].args if part isa Symbol] : Symbol[]

"Add the names that the code `x` gives a value or a method. The variable of a loop and the name of a field in `(a = 1, b = 2)` are no such names."
function collect_assigned!(names::Set{Symbol}, x)
    x isa Expr || return names
    if x.head in (:(=), :function) && x.args[1] isa Expr && x.args[1].head === :call
        x.args[1].args[1] isa Symbol && push!(names, x.args[1].args[1])
    elseif x.head === :(=)
        union!(names, get_plain_targets(x))
    end
    is_other_place = x.head in (:for, :generator, :let, :tuple)
    for part in x.args
        parts = is_other_place && part isa Expr && part.head === :block && part === x.args[1] ? part.args : (part,)
        foreach(inner -> collect_assigned!(names, is_other_place && inner isa Expr && inner.head === :(=) ? inner.args[2] : inner), parts)
    end
    return names
end

"Add the names of `own` that the code `x` has, without the arguments of a function in it."
function collect_used!(names::Set{Symbol}, x, own::Set{Symbol})
    x isa Symbol && x in own && push!(names, x)
    x isa Expr || return names
    if x.head === :->
        arguments = x.args[1] isa Symbol ? Any[x.args[1]] : x.args[1].args
        return collect_used!(names, x.args[2], setdiff(own, arguments))
    end
    foreach(part -> collect_used!(names, part, own), x.args)
    return names
end
