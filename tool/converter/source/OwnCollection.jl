# The method of `collect` for each collection of a program.
#
# A program can define `iterate` for a struct of its own, and Julia then has `collect` for it.
# The `collect` of Giulia takes only the collections of its library. So the converter writes
# one method for each struct with a method of `iterate`:
#
#     function collect(items::Crowd)
#         return collect(eltype(typeof(items)), items)
#     end
#
# As in Julia, `eltype` gives the type of the values, and it is `Any` for a struct without a
# method of `eltype`.

"The types of Julia whose `collect` is not that of a plain collection."
const OTHER_COLLECTIONS = Union{AbstractArray, AbstractDict, AbstractSet, AbstractString, Function}

"Whether a loop can go through a value of `type`, and Julia puts these values into a plain list."
function is_own_collection(rules::ProgramRules, type)
    type isa Type && !(type <: OTHER_COLLECTIONS) && hasmethod(iterate, Tuple{type}) || return false
    Base.IteratorSize(type) isa Base.HasShape && return false
    return is_own_module(rules, which(iterate, Tuple{type}).module) && which(collect, Tuple{type}).module === Base
end

function make_collect_method(definition::Definition, name::Symbol)
    call = Expr(:call, GlobalRef(Base, :collect), Expr(:(::), :items, GlobalRef(definition.owner, name)))
    type = Expr(:call, GlobalRef(Base, :eltype), Expr(:call, GlobalRef(Core, :typeof), :items))
    form = Expr(:function, call, Expr(:block, Expr(:return, Expr(:call, GlobalRef(Base, :collect), type, :items))))
    return Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED)
end

"The methods of `collect`, one for each struct of the program that a loop can go through."
function make_collect_methods(rules::ProgramRules, definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :struct || continue
        name = find_struct_name(definition.form)
        name isa Symbol && isdefined(definition.owner, name) && is_own_collection(rules, getglobal(definition.owner, name)) || continue
        push!(made, make_collect_method(definition, name))
    end
    return made
end
