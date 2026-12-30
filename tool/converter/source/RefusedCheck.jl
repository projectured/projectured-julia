# The checks that a macro of the program refuses wrong code, such as `@test_throws "a level needs a number" @eval @level high "text"`.
#
# In Giulia, the macros run before the conversion, so the program has no macro that can refuse.
# The converter runs the macro itself. When the macro throws as the check says, the converter
# leaves out this check, and the report names it. Each other check stays: also one whose macro
# takes the code, and one whose macro throws with another text or another type.

"Stands in the place of a check that the converter leaves out. `macro_name` is the macro that refuses the code, and `expected` is the exception that the check expects."
struct RefusedCheck
    macro_name::Symbol
    expected::String
end

"A check that the converter left out, with the function and the test sets that it stands in."
struct LeftOutCheck
    test::Thing
    titles::Vector{Union{String, Nothing}}
    check::RefusedCheck
end

is_refused_check(x) = get_head(x) === :call && x.args[1] isa RefusedCheck
has_refused_check(x) = x isa Expr && (is_refused_check(x) || any(has_refused_check, x.args))

is_macro_call(x, name::Symbol) = get_head(x) === :macrocall && get_macro_name(x.args[1]) === name
get_macro_arguments(x::Expr) = filter(part -> !(part isa Union{LineNumberNode, Nothing}), x.args[2:end])
has_throw_check(x) = x isa Expr && (is_macro_call(x, Symbol("@test_throws")) || any(has_throw_check, x.args))

"""
The form of the source with a [`RefusedCheck`](@ref) in the place of each check whose macro refuses the code as the check says. A local
variable goes away when it only holds the code for such a check.
"""
function mark_refused_checks(rules::ProgramRules, owner::Module, form)
    has_throw_check(form) || return form
    codes = find_code_variables(form)
    used = Set{Symbol}()
    function mark(x)
        x isa Expr && x.head !== :quote || return x
        is_macro_call(x, Symbol("@test_throws")) || return Expr(x.head, map(mark, x.args)...)
        arguments = get_macro_arguments(x)
        call = length(arguments) == 2 ? find_expanded_code(arguments[2], codes) : nothing
        is_refused = get_head(call) === :macrocall && !has_interpolation(call) && is_own_macro(rules, owner, call.args[1]) &&
            throws_as_expected(owner, arguments[1], call, is_macro_call(arguments[2], Symbol("@eval")))
        is_refused || return x
        variable = get_head(arguments[2]) === :call ? arguments[2].args[end] : nothing
        variable isa Symbol && push!(used, variable)
        return Expr(:call, RefusedCheck(get_macro_name(call.args[1]), string(arguments[1])))
    end
    marked = mark(form)
    left = filter(name -> count_name(marked, name) == 1, used)
    return isempty(left) ? marked : remove_assignments(marked, left)
end

"The macro call that the code of a check gives to its macro: that of `@eval`, `@macroexpand` or `macroexpand(module, code)`, or `nothing`."
function find_expanded_code(x, codes::Dict{Symbol, Any})
    if is_macro_call(x, Symbol("@eval")) || is_macro_call(x, Symbol("@macroexpand"))
        arguments = get_macro_arguments(x)
        return length(arguments) == 1 ? arguments[1] : nothing
    end
    is_expansion = get_head(x) === :call && length(x.args) == 3 && x.args[1] === :macroexpand && is_macro_call(x.args[2], Symbol("@__MODULE__"))
    is_expansion || return nothing
    return x.args[3] isa Symbol ? get(codes, x.args[3], nothing) : get_quoted_code(x.args[3])
end

"The one form in `:(form)` or `quote form end`, or `nothing`."
function get_quoted_code(x)
    get_head(x) === :quote || return nothing
    statements = get_head(x.args[1]) === :block ? filter(part -> !(part isa LineNumberNode), x.args[1].args) : Any[x.args[1]]
    return length(statements) == 1 ? statements[1] : nothing
end

"The code in each variable that gets one value in the form, such as `wrong = :(@level high low)`."
function find_code_variables(form)
    codes, counts = Dict{Symbol, Any}(), Dict{Symbol, Int}()
    function visit(x)
        x isa Expr && x.head !== :quote || return nothing
        if x.head === :(=) && x.args[1] isa Symbol
            name = x.args[1]
            counts[name] = get(counts, name, 0) + 1
            code = get_quoted_code(x.args[2])
            code === nothing || (codes[name] = code)
        end
        foreach(visit, x.args)
        return nothing
    end
    visit(form)
    return filter(((name, _),) -> counts[name] == 1, codes)
end

"""
Whether the macro of `call` throws the exception that the check expects: one with the text `expected`, or one of the type `expected`. An
`@eval` puts a `LoadError` around the exception of the macro. The macro only makes code here, and nothing runs this code.
"""
function throws_as_expected(owner::Module, expected, call::Expr, is_evaluated::Bool)
    exception = try
        Base.invokelatest(macroexpand, owner, call)
        return false
    catch exception
        exception
    end
    value = try
        Base.invokelatest(Core.eval, owner, expected)
    catch
        return false
    end
    value isa Union{AbstractString, Regex} && return occursin(value, Base.invokelatest(sprint, showerror, exception))
    return value isa Type && (exception isa value || is_evaluated && !(exception isa LoadError) && LoadError("", 0, exception) isa value)
end

"How often the code names `name`."
count_name(x, name::Symbol)::Int = x === name ? 1 : x isa Expr ? sum(part -> count_name(part, name), x.args; init = 0) : 0

"The form without the assignments to the variables `names`."
remove_assignments(x, names) = !(x isa Expr) || x.head === :quote ? x :
    Expr(x.head, Any[remove_assignments(part, names) for part in x.args if !(get_head(part) === :(=) && part.args[1] in names)]...)

"The definition without the checks that the converter leaves out, which go into `left_out`."
function leave_out_refused_checks!(left_out::Vector{LeftOutCheck}, definition::Definition)
    definition.kind === :method && has_refused_check(definition.form) || return definition
    test = (definition.owner, Symbol(get_signature_call(definition.form.args[1]).args[1]))
    form = take_refused_checks!(left_out, test, definition.form)
    return Definition(definition.kind, definition.owner, definition.file, definition.line, definition.written, form, definition.macro_name)
end

"The form without the marks of the checks that the converter leaves out. `left_out` gets each of them with its place in the test `test`."
function take_refused_checks!(left_out::Vector{LeftOutCheck}, test::Thing, x, titles = Union{String, Nothing}[])
    has_refused_check(x) || return x
    inner = is_test_set(x) ? Union{String, Nothing}[titles; read_test_set(x)[1]] : titles
    parts = Any[]
    for part in x.args
        is_refused_check(part) || (push!(parts, take_refused_checks!(left_out, test, part, inner)); continue)
        push!(left_out, LeftOutCheck(test, inner, part.args[1]))
        x.head === :block || push!(parts, nothing)
    end
    return Expr(x.head, parts...)
end

"""
The count of the left-out checks that belong to the test of Giulia with the `titles`. `paths` has the titles of each test that comes from the
same function `test`. The check of an inner test set with a test of its own belongs to that test.
"""
function count_left_out_checks(left_out::Vector{LeftOutCheck}, test::Thing, titles, paths)
    is_start(path, other) = length(path) <= length(other) && isequal(path, other[1:length(path)])
    return count(left_out) do check
        check.test == test || return false
        owners = filter(path -> is_start(path, check.titles), collect(paths))
        return !isempty(owners) && isequal(argmax(length, owners), titles)
    end
end
