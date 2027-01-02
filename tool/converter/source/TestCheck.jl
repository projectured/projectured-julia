# The tests of a program: the macros `@test`, `@test_throws`, `@test_broken`, `@test_skip` and `@testset` of Julia.
#
# In Giulia, a function without an argument whose name starts with `test_` is a test, and it
# gives `true`. So a check that fails throws an error with the text of the check, and a
# function with checks gives `true` at its end. Julia goes on after a check that fails, and
# Giulia does not. The outcome of the test is the same.
#
# A test set that uses no variable of the function around it becomes a test of its own. So
# one form that Giulia does not have refuses one test set, and not the whole function.

const CHECK_MACROS = (Symbol("@test"), Symbol("@test_throws"), Symbol("@test_broken"), Symbol("@test_skip"))
const TEST_SET_MACRO = Symbol("@testset")

is_test_mark(x) = get_head(x) === :call && x.args[1] isa LibraryMacro && (x.args[1].name in CHECK_MACROS || x.args[1].name === TEST_SET_MACRO)
is_test_set(x) = is_test_mark(x) && x.args[1].name === TEST_SET_MACRO
has_checks(x) = x isa Expr && (is_test_mark(x) && !is_test_set(x) || any(has_checks, x.args))

"The count of the checks in the code of a test."
count_checks(x)::Int = !(x isa Expr) ? 0 : is_test_mark(x) && !is_test_set(x) ? 1 : sum(count_checks, x.args; init = 0)

function is_test_function(definition::Definition)
    definition.kind === :method || return false
    call = get_signature_call(definition.form.args[1])
    return get_head(call) === :call && length(call.args) == 1 && call.args[1] isa Symbol && startswith(string(call.args[1]), "test_") &&
        (has_checks(definition.form.args[2]) || has_refused_check(definition.form.args[2]) || is_test_call(definition.form.args[2]))
end

"Whether the code of a function has only calls of other test functions with values, as `test_row() = test_part(\"row\")`, also inside of a test set."
function is_test_call(x)
    statements = get_test_statements(x)
    if length(statements) == 1 && is_test_set(statements[1])
        body = read_test_set(statements[1])[2]
        return body !== nothing && is_test_call(body)
    end
    is_call(part) = get_head(part) === :call && length(part.args) >= 2 && part.args[1] isa Symbol && startswith(string(part.args[1]), "test_")
    return !isempty(statements) && all(is_call, statements)
end

"The title of a test set, and its body. The title is `nothing` when it is no plain text, and the body when the set has options."
function read_test_set(x::Expr)
    is_title(argument) = argument isa String || get_head(argument) === :string
    titles = filter(is_title, x.args[2:end])
    bodies = filter(!is_title, x.args[2:end])
    title = length(titles) == 1 && titles[1] isa String ? titles[1] : nothing
    return title, length(bodies) == 1 && get_head(bodies[1]) in (:block, :for) ? bodies[1] : nothing
end

"The statements of a test set or of its function, without the notes about the lines and the texts that stand alone."
get_test_statements(x) = get_head(x) === :block ? Any[part for part in x.args if !(part isa LineNumberNode || part isa String)] : Any[x]

"""
The definitions with a function of its own for each test set that can have one, the
tests: the place in the program in Julia that each one comes from, and the checks that
the converter leaves out. A test function with no other check gives no definition.
"""
function split_tests(rules::ProgramRules, definitions::Vector{Definition})
    result = Definition[]; tests = Dict{Thing, TestOrigin}(); left_out = LeftOutCheck[]
    for definition in definitions
        is_test = is_test_function(definition)
        definition = leave_out_refused_checks!(left_out, definition)
        is_test ? append!(result, split_test!(tests, rules, definition)) : push!(result, definition)
    end
    return result, tests, left_out
end

function split_test!(tests::Dict{Thing, TestOrigin}, rules::ProgramRules, definition::Definition)
    name = get_signature_call(definition.form.args[1]).args[1]
    statements = get_test_statements(definition.form.args[2])
    titles = Union{String, Nothing}[]
    while length(statements) == 1 && is_test_set(statements[1]) && get_head(read_test_set(statements[1])[2]) === :block
        title, body = read_test_set(statements[1])
        push!(titles, title)
        statements = get_test_statements(body)
    end
    found = Tuple{Symbol, TestOrigin, Vector{Any}}[]
    names = Set{Symbol}()
    function make_name(title)
        words = strip(replace(title, r"[^A-Za-z0-9]+" => "_"), '_')
        plain = string(name, "_", words)
        is_free(text) = !(Symbol(text) in names) && !Base.invokelatest(isdefined, definition.owner, Symbol(text))
        made = is_free(plain) ? plain : first(string(plain, "_", number) for number in Iterators.countfrom(2) if is_free(string(plain, "_", number)))
        push!(names, Symbol(made))
        return Symbol(made)
    end
    take_test_sets!(found, make_name, rules, name, TestOrigin(name, titles), statements)
    made = Definition[]
    for (made_name, origin, parts) in found
        any(part -> has_checks(part) || is_test_call(part), parts) || continue
        tests[(definition.owner, made_name)] = origin
        form = Expr(:function, Expr(:call, made_name), Expr(:block, parts...))
        push!(made, Definition(:method, definition.owner, definition.file, definition.line, form, form, definition.macro_name))
    end
    return made
end

"Put the statements of a test into `found` under `name`, and each test set that can stand alone under a name of its own."
function take_test_sets!(found, make_name, rules::ProgramRules, name::Symbol, origin::TestOrigin, statements)
    kept = Any[]
    push!(found, (name, origin, kept))
    own = find_variables(Expr(:block, filter(!is_test_set, statements)...))
    has_effect = false                                      # whether a statement can have changed something outside of the function
    for statement in statements
        if is_test_set(statement) && !has_effect
            title, body = read_test_set(statement)
            if title !== nothing && get_head(body) === :block && isdisjoint(find_names(body), own)
                take_test_sets!(found, make_name, rules, make_name(title), TestOrigin(origin.name, [origin.titles; title]), get_test_statements(body))
                continue
            end
        end
        has_effect = has_effect || has_outside_effect(statement, own)
        push!(kept, statement)
    end
    return nothing
end

"The variables that some code makes, also those of its closures."
find_variables(x) = Set{Symbol}(find_scope_names(x; is_deep = true).assigned)

find_names(x) = x isa Symbol ? Set((x,)) : x isa Expr ? union!(Set{Symbol}(), map(find_names, x.args)...) : Set{Symbol}()

"""
Whether a statement between the checks can change something that is no variable of the
function, such as a setting. A test set behind such a statement stays in the function.
"""
function has_outside_effect(statement, own::Set{Symbol})
    is_test_mark(statement) && return false
    is_variable = get_head(statement) === :(=) && statement.args[1] isa Symbol
    code = is_variable ? statement.args[2] : statement
    is_change(name) = endswith(string(name), "!") && name !== :!
    return isdisjoint(find_names(code), own) && (!is_variable || any(is_change, find_names(code)))
end

# ── the text of a check ─────────────────────────────────────────────────────

function write_test_mark!(c::Conversion, x::Expr, goal::Goal)
    name = x.args[1].name
    is_test_set(x) ? write_test_set!(c, x) : name === Symbol("@test") ? write_check!(c, x) : name === Symbol("@test_throws") ? write_throw_check!(c, x) :
        name === Symbol("@test_broken") && write_broken_check!(c, x)            # `@test_skip` runs nothing
    return write_goal!(c, "nothing", goal)
end

"""
`@test_broken code` is right when the value is not `true` or the code throws. A check that is `true` is an error, as in Julia: the mark must go.
A call that only throws gives no value in Giulia, so it is a statement of its own.
"""
function write_broken_check!(c::Conversion, x::Expr)
    length(x.args) == 2 || add_reason!(c, :other_form, "a check with an option")
    has_passed, exception = make_temporary!(c), make_variable!(c)
    write_line!(c, string(has_passed, " = false"))
    write_line!(c, "try")
    write_in_scope!(c, :block, x.args[2]) do
        ends_path(c, x.args[2]) ? write_statement!(c, x.args[2], nothing) : write_line!(c, string(has_passed, " = ", write_value!(c, x.args[2]), " === true"))
    end
    write_line!(c, string("catch ", c.locals[exception]))
    write_line!(c, "end")
    write_line!(c, string("if ", has_passed))
    write_check_error!(c, x.args[2]; problem = "this check is marked as broken and passes")
    return nothing
end

"""
The code of a check with its options as keywords of the call, as in `@test a ≈ b atol = 0.1`. Julia gives them to the call too. `nothing` stands for
options without a call.
"""
function add_check_options(x::Expr)
    code, options = x.args[2], x.args[3:end]
    isempty(options) && return code
    get_head(code) === :call && all(option -> get_head(option) === :(=), options) || return nothing
    return Expr(:call, code.args[1], Expr(:parameters, (Expr(:kw, option.args...) for option in options)...), code.args[2:end]...)
end

function write_check!(c::Conversion, x::Expr)
    code = add_check_options(x)
    code === nothing && (add_reason!(c, :other_form, "a check with an option"); code = x.args[2])
    write_line!(c, string("if !", write_value!(c, get_head(code) === :comparison ? store_parts!(c, code) : code)))
    write_check_error!(c, x.args[2])
    return nothing
end

"""
A chain of comparisons with a variable for each part. `@test a == b == follow!(a)` of Julia runs each part before the first comparison, and a
chain outside of a check stops at the first comparison that is `false`. The difference counts only when a part behind the second one is a call.
"""
function store_parts!(c::Conversion, chain::Expr)
    parts = copy(chain.args)
    any(place -> !is_simple(parts[place]), 5:2:length(parts)) || return chain
    for place in 1:2:length(parts)
        parts[place] isa Expr || continue
        name = make_variable!(c)
        write_statement!(c, Expr(:(=), name, parts[place]), nothing)
        parts[place] = name
    end
    return Expr(:comparison, parts...)
end

"The code with each macro of a library as the person wrote it."
function restore_macro_calls(x)
    x isa Expr || return x
    parts = Any[restore_macro_calls(part) for part in x.args]
    is_mark = x.head === :call && parts[1] isa LibraryMacro
    return is_mark ? Expr(:macrocall, parts[1].name, nothing, parts[2:end]...) : Expr(x.head, parts...)
end

"The code `x` as a text in one line."
get_code_text(x) = replace(sprint(print, restore_macro_calls(remove_lines(x))), r"##?(\w+)#\d+" => s"\1", r"\s+" => " ")

"The error of a check that is not right, and the end of its `if`."
function write_check_error!(c::Conversion, x; problem::String = "this check failed")
    text = get_code_text(x)
    text = length(text) > 100 ? string(first(text, 100), "...") : text
    c.depth += 1
    write_line!(c, string("error(", write_text!(c, string(problem, ": ", text)), ")"))
    c.depth -= 1
    write_line!(c, "end")
    return nothing
end

"""
`@test_throws Type code` runs the code in a `try`, and asks the exception for its type. `@test_throws Type(values...) code` also compares each
field of the exception, as Julia does. `@test_throws "words" code` asks whether the text of the exception has these words, and a regular
expression in the place of the words asks for a match. A local variable there holds the words.
"""
function write_throw_check!(c::Conversion, x::Expr)
    has_words = length(x.args) == 3 && (x.args[2] isa String || is_pattern(x.args[2]) || haskey(c.locals, x.args[2]))
    made_type = length(x.args) == 3 ? find_exception_type(c, x.args[2]) : nothing
    if length(x.args) != 3 || !has_words && made_type === nothing && !is_type_name(c, x.args[2])
        add_reason!(c, :other_form, "a check of an exception with something else than its type, its value or a text")
        foreach(part -> write_hidden!(c, part), x.args[2:end])
        return nothing
    end
    is_right, exception = make_temporary!(c), make_variable!(c)
    # Giulia refuses a call without a method before the run, so the values get an open type.
    is_index_write = get_head(x.args[3]) === :(=) && get_head(x.args[3].args[1]) === :ref
    is_open = !has_words && has_support(c, "open_value") && any(type -> has_meaning(c, x.args[2], type), is_index_write ? (MethodError, TypeError, Exception) : (MethodError, TypeError))
    # A call that lacks a keyword gets its keywords from an open value then, in the form that the answer of Giulia asks for.
    lacks_keyword = !has_words && :counted_call in c.forms && has_support(c, "open_value") && has_meaning(c, x.args[2], UndefKeywordError)
    code = is_open ? open_call_values(c, x.args[3]) : lacks_keyword ? open_call_keywords(x.args[3]) : x.args[3]
    write_line!(c, string(is_right, " = false"))
    write_line!(c, "try")
    write_in_scope!(() -> write_block!(c, code, nothing), c, :block, code)
    write_line!(c, string("catch ", c.locals[exception]))
    c.depth += 1
    if has_words
        test = Expr(:call, GlobalRef(Base, :occursin), x.args[2], Expr(:call, GlobalRef(Base, :sprint), GlobalRef(Base, :showerror), exception))
    elseif made_type === nothing
        test = Expr(:call, GlobalRef(Core, :isa), exception, x.args[2])
    else
        expected = make_variable!(c)
        write_line!(c, string(c.locals[expected], " = ", write_value!(c, x.args[2])))
        read_field(value, name) = Expr(:., value, QuoteNode(name))
        test = foldl((left, name) -> Expr(:&&, left, Expr(:call, GlobalRef(Base, :isequal), read_field(expected, name), read_field(exception, name))),
            fieldnames(made_type); init = Expr(:call, GlobalRef(Core, :isa), exception, made_type))
    end
    write_line!(c, string(is_right, " = ", write_value!(c, test)))
    c.depth -= 1
    write_line!(c, "end")
    write_line!(c, string("if !", is_right))
    write_check_error!(c, x.args[3])
    return nothing
end

"Whether the code is a regular expression, such as `r\"^no m.rker\"`."
is_pattern(x) = get_head(x) === :call && x.args[1] isa LibraryMacro && x.args[1].name === Symbol("@r_str")

"The type of the exception that the code `Type(values...)` makes, or `nothing` for other code."
function find_exception_type(c::Conversion, x)
    meaning = get_head(x) === :call ? find_global(c, x.args[1]) : nothing
    type = meaning === nothing ? nothing : meaning.value
    return type isa DataType && isconcretetype(type) && type <: Exception ? type : nothing
end

"The call `f(value; open_value((size = 2,))...)` for `f(value; size = 2)`, so only the run knows the names of its keywords. Another code stays as it is."
function open_call_keywords(x)
    get_head(x) === :call || return x
    keywords = Any[]
    for argument in x.args[2:end]
        head = get_head(argument)
        head === :kw && push!(keywords, argument)
        head === :parameters && append!(keywords, [part isa Symbol ? Expr(:kw, part, part) : part for part in argument.args])
    end
    all(keyword -> get_head(keyword) === :kw, keywords) || return x
    values = filter(argument -> !(get_head(argument) in (:kw, :parameters)), x.args[2:end])
    named = Expr(:tuple, Expr(:parameters, keywords...))
    return Expr(:call, x.args[1], Expr(:parameters, Expr(:..., Expr(:support, "open_value", named))), values...)
end

"""
The code of a check that a call throws a `MethodError` or a `TypeError`, with an open type for each value of the call and for each value that an
index reads or writes. The name of a function or of a type stays as it is.
"""
function open_call_values(c::Conversion, x)
    opened = open_index_targets(c, x)
    get_head(opened) === :call || return opened
    function open_part(part)
        head = get_head(part)
        head === :parameters && return Expr(:parameters, map(open_part, part.args)...)
        head === :kw && return Expr(:kw, part.args[1], open_part(part.args[2]))
        meaning = find_global(c, part)
        return head in (:..., :support) || names_type(c, part) || meaning !== nothing && meaning.value isa Function ? part : Expr(:support, "open_value", part)
    end
    return Expr(:call, opened.args[1], map(open_part, opened.args[2:end])...)
end

"The code with an open type for each value that an index reads or writes. A list with its type, as `String[]`, is no index."
function open_index_targets(c::Conversion, x)
    x isa Expr || return x
    parts = Any[open_index_targets(c, part) for part in x.args]
    x.head === :ref && !names_type(c, x.args[1]) && (parts[1] = Expr(:support, "open_value", parts[1]))
    return Expr(x.head, parts...)
end

"""
The body of a test with `return true` for each `return` of the test itself. A test of Giulia gives a `Bool`, and a test of Julia that
ends early passes. The code without a `return` stays the same object, because the converter finds a list from a rule by its code.
"""
function make_test_returns(x)
    has_return(x) || return x
    x.head === :return || return Expr(x.head, map(make_test_returns, x.args)...)
    return isempty(x.args) || x.args[1] === nothing ? Expr(:return, true) : Expr(:block, x.args[1], Expr(:return, true))
end

"A test set that stays in its function. Its variables are its own in Julia, as those of a `let`."
function write_test_set!(c::Conversion, x::Expr)
    _, body = read_test_set(x)
    if body === nothing
        add_reason!(c, :other_form, "a test set with options")
        foreach(part -> write_hidden!(c, part), x.args[2:end])
        return nothing
    end
    return write_in_scope!(() -> write_statement!(c, body, nothing), c, :let, body)
end
