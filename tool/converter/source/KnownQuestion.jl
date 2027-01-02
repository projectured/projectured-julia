# The questions whether Julia has a name. A package asks `isdefined(Base, :name)` when its code must run with many versions of Julia, and it has other code for a
# version without this name. Giulia answers such a question at the conversion, and only the code for this answer stays in the program.
#
# A constant such as `const LIMIT = isdefined(Base, :limit) ? Base.limit : 16` gets this answer too, when a plain value stays.
#
# A comparison of `VERSION` with a written version, such as `VERSION >= v"1.11"`, gets the answer of the Julia that runs the converter. A condition outside of a
# method has this answer too, so the program has the same version in each place.

"""
The answer of Giulia when `x` is `isdefined(Base, :name)`, or the same for a module inside of `Base` or `Core`, and `nothing` for other code. Giulia has the name
when its library has it. A name that only the converter knows counts as a missing one, because the program has code for a Julia without the name.
"""
function answer_julia_question(c::Conversion, x)::Union{Nothing, Bool}
    get_head(x) === :call && length(x.args) == 3 || return nothing
    question = find_global(c, x.args[1])
    question !== nothing && question.value in (<, >, <=, >=, ==, !=) && return compare_julia_version(c, question.value, x.args[2], x.args[3])
    x.args[3] isa QuoteNode && x.args[3].value isa Symbol || return nothing
    owner = find_global(c, x.args[2])
    question !== nothing && question.value === isdefined && owner !== nothing && owner.value isa Module || return nothing
    find_root_module(owner.value) in (Base, Core) || return nothing
    return string(x.args[3].value) in c.names.library.names
end

"The answer of a comparison of `VERSION` with a written version, or `nothing` for other code."
function compare_julia_version(c::Conversion, compare, left, right)::Union{Nothing, Bool}
    versions = (find_version(c, left), find_version(c, right))
    any(isnothing, versions) && return nothing
    return is_julia_version(c, left) || is_julia_version(c, right) ? compare(versions...) : nothing
end

is_julia_version(c::Conversion, x) = (meaning = x isa Union{Symbol, GlobalRef, Expr} ? find_global(c, x) : nothing; meaning !== nothing && meaning.value === VERSION)

"The version that `VERSION` or a text such as `v\"1.11\"` stands for, or `nothing`."
function find_version(c::Conversion, x)
    is_julia_version(c, x) && return VERSION
    return x isa VersionNumber ? x : nothing
end

"The form of a method with the answer in the place of each question whether Julia has a name, and with only the branch that the answer takes."
function answer_julia_questions(names::ProgramNames, owner::Module, form)
    get_head(form) in (:function, :(=)) && length(form.args) == 2 || return form
    c = Conversion(names, owner)
    foreach(name -> c.locals[name] = "", [find_argument_names(form.args[1]); find_scope_names(form.args[2]; is_deep = true).assigned])
    return Expr(form.head, form.args[1], choose_known_branch(c, form.args[2]))
end

function choose_known_branch(c::Conversion, x)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    answer = answer_julia_question(c, x)
    answer === nothing || return answer
    changed = map_code(part -> choose_known_branch(c, part), c.names, x)
    # The condition is a plain value only behind an answer, so the code of the program with a written `true` stays as it is.
    changed === x && return x
    is_answer(place) = (old = get_condition(x.args[place]); new = get_condition(changed.args[place]); new isa Bool && !(old isa Bool))
    if x.head in (:if, :elseif) && is_answer(1)
        get_condition(changed.args[1]) && return changed.args[2]
        return length(changed.args) == 3 ? changed.args[3] : Expr(:block)
    elseif x.head in (:&&, :||) && is_answer(1)
        return changed.args[1] === (x.head === :&&) ? changed.args[2] : changed.args[1]
    elseif x.head === :call && x.args[1] === :! && length(x.args) == 2 && is_answer(2)
        return !changed.args[2]
    end
    return changed
end

"The condition of a branch without the notes about its lines."
get_condition(x) = get_head(x) === :block ? (parts = get_statements(x); length(parts) == 1 ? parts[1] : x) : x
