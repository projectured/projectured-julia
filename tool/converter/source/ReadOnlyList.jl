# The lists of the program that no code changes, such as a list that computes its items.

"""
The added methods `setindex!(list::X, value, place::Int)`, one for each list type `X` of the program that no method of the program changes. Each one throws
a `CanonicalIndexError`, as the method of Julia for each `AbstractArray` does. Giulia has no such method.
"""
function make_read_only_list_methods(definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :struct || continue
        name = find_struct_name(definition.form)
        name isa Symbol && Base.invokelatest(isdefined, definition.owner, name) || continue
        type = Base.invokelatest(getglobal, definition.owner, name)
        type isa Type && type <: AbstractVector && is_changed_only_by_base(type) || continue
        call = Expr(:call, GlobalRef(Base, :setindex!), Expr(:(::), :list, name), :value, Expr(:(::), :place, GlobalRef(Core, :Int)))
        exception = Expr(:call, GlobalRef(Base, :CanonicalIndexError), "setindex!", Expr(:call, GlobalRef(Core, :typeof), :list))
        form = Expr(:function, call, Expr(:block, Expr(:call, GlobalRef(Core, :throw), exception)))
        push!(made, Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED))
    end
    return made
end

"Whether each method of `setindex!` that a list of the type `type` can select belongs to `Base`."
is_changed_only_by_base(type::Type) = all(method -> method.module === Base, Base.invokelatest(methods, setindex!, Tuple{type, Any, Vararg{Any}}))

function find_struct_name(form::Expr)
    head = form.args[2]
    while get_head(head) in (:<:, :curly)
        head = head.args[1]
    end
    return head isa GlobalRef ? head.name : head
end
