# The text of one definition for Giulia, with all reasons against it.

"""
The result of the conversion of one definition. `thing` is what it defines, and
`count` is the range of the counts of values that a method takes. `text` is empty when
Giulia has no form for the definition at all. `forms` has the forms that an answer of Giulia
asked for, and `:replacement` when the text is that of a person.
"""
struct ConvertedDefinition
    definition::Definition
    thing::Union{Thing, Nothing}
    counts::UnitRange{Int}
    text::String
    reasons::Dict{Reason, Int}
    needs::Set{Need}
    forms::Set{Symbol}
end

is_accepted(converted::ConvertedDefinition) = isempty(converted.reasons)

"""
The definitions of a program, converted, in the order of a load. `part` is the name of the
part of the program that they are, or `nothing` for the whole program. `replacements` says
what the run found about each replacement of the rules.
"""
struct ConvertedProgram
    names::ProgramNames
    definitions::Vector{ConvertedDefinition}
    failures::Vector{String}
    part::Union{String, Nothing}
    replacements::Vector{ReplacementUse}
end

"Whether the module `owner`, or a module inside of it, has a value with the name `name`."
has_name_inside(owner::Module, name::Symbol) = isdefined(owner, name) || any(names(owner; all = true)) do inner
    value = isdefined(owner, inner) ? getglobal(owner, inner) : nothing
    value isa Module && value !== owner && parentmodule(value) === owner && has_name_inside(value, name)
end

"The largest number of tasks that print a program when the caller gives no number. Each task has its own copy of the names, and 8 tasks were not faster than 4."
const PRINT_TASK_LIMIT = 4

"""
Convert a whole program, or the part `part_name` of its rules: the tests of the part and each
definition that they reach. The program calls the functions of `library`, the library of Giulia.
`task_count` tasks print the definitions, and the texts do not depend on this number. A process
with one thread prints with one task.
"""
function convert_program(rules::ProgramRules, library::GiuliaLibrary, part_name::Union{String, Nothing} = nothing;
                         task_count::Int = min(Threads.nthreads(), PRINT_TASK_LIMIT))
    if part_name !== nothing
        haskey(rules.parts, part_name) || error("the rules have no part ", part_name, "; they have ", join(sort!(collect(keys(rules.parts))), ", "))
        part = rules.parts[part_name]
        is_test(name) = any(package -> has_name_inside(package, name), part.packages)
        all(is_test, part.julia_tests) || error("the program has no test with the name ", join(filter(!is_test, part.julia_tests), ", "))
        rules = add_test_packages(rules, part)
    end
    second = rules.second_julia
    if second === nothing || !serves_packages(second, rules.packages, rules.entries)
        second === nothing || stop_second_julia!(second)
        second = SecondJulia(rules.packages, rules.entries)
        has_package_loop(rules.packages, rules.entries) && launch_second_julia!(second)
    end
    # Julia compiles the rest at the time of this call, and the second Julia loads the packages beside it.
    return Base.invokelatest(convert_program, rules, library, part_name, second; task_count)
end

"Convert the packages of `rules`, which has those of the tests of the part already. The process `second` can load them beside it."
function convert_program(rules::ProgramRules, library::GiuliaLibrary, part_name::Union{String, Nothing}, second::SecondJulia; task_count::Int)
    part = part_name === nothing ? nothing : rules.parts[part_name]
    reader = take_julia_definitions!(write_sessions!(read_program_definitions(rules, second)), library)
    replacements = read_replacements(rules.replacements)
    append!(reader.definitions, make_added_definitions(reader.definitions, replacements))
    add_load_lines!(rules, reader.definitions)
    append!(reader.definitions, make_start_definitions(rules, reader.definitions))
    append!(reader.definitions, make_module_tables(rules, reader.definitions))
    add_union_methods!(ProgramNames(rules, library), reader.definitions)
    add_generated_methods!(rules, reader.definitions)
    append!(reader.definitions, make_method_answers(ProgramNames(rules, library), reader.definitions))
    append!(reader.definitions, make_item_type_methods(ProgramNames(rules, library), reader.definitions))
    append!(reader.definitions, make_read_only_list_methods(reader.definitions))
    definitions, tests, left_out = split_tests(rules, reader.definitions)
    declarations, part_names = take_used_declarations(rules, definitions)
    append!(definitions, declarations)
    append!(definitions, make_library_definitions(rules, definitions))
    names = make_program_names(rules, library, definitions, tests)
    append!(names.left_out_checks, left_out)
    append!(definitions, make_name_answer(names, definitions))
    append!(definitions, make_home_answer(names, definitions))
    find_stopping_functions!(names, definitions)
    collect_property_names!(names)
    union!(names.property_names, part_names)
    collect_generator_methods!(names, reader.definitions)
    replaced, uses = match_replacements(names, definitions, replacements)
    changed = [declarations; [definition for (index, definition) in enumerate(definitions) if definition.macro_name === ADDED || haskey(replaced, index)]]
    union!(names.changed_functions, filter(!isnothing, [find_defined_thing(names, definition) for definition in changed]))
    find_used_functions!(names, definitions, replacements)
    find_computed_constants!(names, definitions, replaced)
    collect_type_names!(names, definitions)
    printed = Int[]
    declared = Set{Thing}()                         # a second line `function name end` declares nothing new
    for (index, definition) in enumerate(definitions)
        if definition.kind === :function_name
            thing = find_defined_thing(names, definition)
            thing in declared && continue
            thing === nothing || push!(declared, thing)
        end
        (is_second_name(names, definition) && !(find_defined_thing(names, definition) in names.type_names) || definition.kind === :macro) && continue
        push!(printed, index)
    end
    converted = convert_definitions!(names, definitions, printed, replaced, task_count)
    union!(names.foreign_tests, find_foreign_tests(names, converted))
    part_name === nothing || union!(names.starts, find_start_functions(names, converted, part.tests))
    merge!(names.reached_constants, find_reached_constants(names, converted))
    for (index, test) in enumerate(converted)
        (test.thing in names.foreign_tests || haskey(names.reached_constants, test.thing)) && !(:replacement in test.forms) || continue
        converted[index] = convert_definition(names, test.definition)
    end
    choose_carriers!(names, [result.definition for result in converted])
    program = ConvertedProgram(names, converted, reader.failures, part_name, uses)
    refuse_known_gaps!(program)
    part_name === nothing || part.run_list === nothing || stop_idle_methods!(program, read_method_list(rules.method_lists[part.run_list]), part.whole_modules)
    chosen = part_name === nothing ? converted : converted[find_test_part(program, part.tests; part.whole_lists)]
    return ConvertedProgram(names, chosen, [reader.failures; find_lost_names(names, converted, chosen)], part_name, uses)
end

"The count of the definitions that a task of the print takes at one time. A definition needs from some microseconds to some seconds."
const PRINTED_AT_ONCE = 64

"""
Convert the definitions at the places `printed` of `definitions`, in this order, with the replacements of `replaced`. `task_count` tasks do it. Each text
depends only on the program, so the result is the same with each count.
"""
function convert_definitions!(names::ProgramNames, definitions::Vector{Definition}, printed::Vector{Int}, replaced, task_count::Int)
    converted = Vector{ConvertedDefinition}(undef, length(printed))
    next = Threads.Atomic{Int}(1)
    function print_some!(names)
        while (first = Threads.atomic_add!(next, PRINTED_AT_ONCE)) <= length(printed)
            for place in first:min(first + PRINTED_AT_ONCE - 1, length(printed))
                index = printed[place]
                result = convert_definition(names, definitions[index])
                converted[place] = haskey(replaced, index) ? use_replacement(names, result, replaced[index]) : result
            end
            yield()                                 # each task gets a part of the definitions, also when Julia has one thread
        end
        return names
    end
    task_count == 1 && (print_some!(names); return converted)
    tasks = [Threads.@spawn(print_some!(own_names)) for own_names in [copy_printed_names(names) for _ in 1:task_count]]
    foreach(task -> join_printed_names!(names, fetch(task)), tasks)
    return converted
end

"""
The names of the program that the code of `chosen` needs and no definition of `converted`
gives, with one place for each. A macro of a library can make such a name. Each definition
that needs it could never run.
"""
function find_lost_names(names::ProgramNames, converted::Vector{ConvertedDefinition}, chosen = converted)
    defined = Set(definition.thing for definition in converted if definition.thing !== nothing)
    foreach(definition -> union!(defined, find_struct_functions(names, definition.definition)), converted)
    places = Dict{Thing, String}()
    for definition in chosen, need in definition.needs
        need.thing in defined || !is_own_thing(names, need.thing) || get!(places, need.thing) do
            string(get_source_path(names.rules, definition.definition.file), ":", definition.definition.line)
        end
    end
    return sort!([string("no definition gives the name ", get_label(thing), ", which ", place, " needs") for (thing, place) in places])
end

"The definition with the text of its replacement. An old replacement is not used, and the definition is refused."
function use_replacement(names::ProgramNames, converted::ConvertedDefinition, use::ReplacementUse)
    if use.state === :old
        reasons = merge(converted.reasons, Dict(Reason(:old_replacement) => 1))
        return ConvertedDefinition(converted.definition, converted.thing, converted.counts, converted.text, reasons, converted.needs, Set([:replacement]))
    end
    owner = converted.definition.owner
    plain = fill_name_tables(names, owner, fill_value_names(owner, fill_program_names(names, owner, use.replacement.text)))
    text = fill_type_names(names, owner, plain)
    needs = find_named_things(names, replace(plain, TYPE_NAMES_MARK => ""))
    listed = setdiff(find_named_things(names, text), needs)                         # the types of a list
    union!(needs, [Need(need.thing, LISTED_TYPE) for need in listed])
    forms = Set(occursin(NAME_TABLE_MARK, use.replacement.text) ? [:replacement, VALUE_LIST] : [:replacement])
    replaced = ConvertedDefinition(converted.definition, converted.thing, something(find_text_counts(text), converted.counts), text, Dict{Reason, Int}(), needs, forms)
    if converted.thing === nothing                 # the call of a value has its type and its arguments in the slot, and no name
        slot = compute_slot(converted)
        compute_slot(replaced) == slot || error(get_place(use.replacement), ": the text must define ", slot)
        return replaced
    end
    name = get_name(names, converted.thing)
    defined = Symbol(first(eachsplit(compute_slot(replaced), ('(', '{'))))          # an operator has a plain name in the table of the names
    (Base.isoperator(defined) ? make_plain_name(defined) : string(defined)) == name || error(get_place(use.replacement), ": the text must define ", name)
    delete!(replaced.needs, Need(converted.thing, -1))
    return replaced
end

"The definition again, for the lists and the tables that `listed_things` in the names of `program` asks for now."
function write_lists_again(program::ConvertedProgram, converted::ConvertedDefinition)
    :replacement in converted.forms || return convert_definition(program.names, converted.definition, converted.forms)
    name = get_definition_name(program.names, converted.definition, converted.thing)
    return use_replacement(program.names, converted, only(use for use in program.replacements if get_replaced_name(use.replacement) == name))
end

"The counts of values that the function in a text of Giulia takes, or `nothing` for another text."
function find_text_counts(text::String)
    head = match(r"^function \w+!?(\(.*)$"m, text)
    head === nothing && return nothing
    found = add_library_method!(LibraryFunction(), head[1])
    return minimum(found.counts):maximum(found.counts)
end

"Whether the code `x` makes a value of a struct in its body, such as `new(size)` and `new{T}(size)`."
is_new_call(x) = get_head(x) === :call && (x.args[1] === :new || get_head(x.args[1]) === :curly && x.args[1].args[1] === :new)

function get_signature_call(signature)
    while get_head(signature) in (:where, :(::)) && !isempty(signature.args) && signature.args[1] isa Expr
        signature = signature.args[1]
    end
    return signature
end

"The type that a method such as `(::Type{Box})(size)` makes. It is the same method as `Box(size)`. Each other callee stays as it is."
function find_constructed_type(callee)
    get_head(callee) === :(::) && length(callee.args) == 1 || return callee
    type = callee.args[1]
    is_type = get_head(type) === :curly && length(type.args) == 2 && type.args[1] in (:Type, GlobalRef(Core, :Type)) && !(get_head(type.args[2]) in (:<:, :>:))
    return is_type ? type.args[2] : callee
end

"The global name that a definition defines, or `nothing`."
function find_defined_thing(names::ProgramNames, definition::Definition)
    form, kind = definition.form, definition.kind
    c = Conversion(names, definition.owner)
    if kind === :method || kind === :function_name
        call = kind === :method ? get_signature_call(form.args[1]) : form.args[1]
        callee = find_constructed_type(get_head(call) === :call ? call.args[1] : call)
        get_head(callee) === :curly && (callee = callee.args[1])
        meaning = find_global(c, callee)
        (meaning === nothing || meaning.kind === :unknown) && return nothing
        thing = something(find_named_type(meaning), meaning.thing)
        return kind === :method ? find_language_method_thing(names, definition, thing) : thing
    elseif makes_type(definition)
        head = kind === :struct ? form.args[2] : form.args[1]
        while get_head(head) in (:<:, :curly); head = head.args[1]; end
        meaning = find_global(c, head)
        return meaning === nothing ? nothing : meaning.thing
    elseif kind === :constant
        name = find_constant_name(form)
        return name === nothing ? nothing : (definition.owner, name)
    end
    return nothing
end

"The functions of the program whose methods stand in the text of a struct, behind a line such as `global reset`."
find_struct_functions(names::ProgramNames, definition::Definition) =
    Thing[find_meaning(names, definition.owner, name).thing for name in list_struct_functions(definition.form)]

"The struct or the abstract type that a second name such as `IntBox = Box{Int}` means, or `nothing` for each other name."
function find_named_type(meaning::Union{Meaning, Nothing})
    meaning === nothing && return nothing
    plain = meaning.kind === :type_value ? Base.unwrap_unionall(meaning.value) : nothing
    return plain isa DataType ? (plain.name.module, plain.name.name) : nothing
end

function find_constant_name(form)
    inner = form.args[1]
    get_head(inner) === :(=) || return nothing
    target = inner.args[1]
    get_head(target) === :(::) && (target = target.args[1])
    get_head(target) === :curly && (target = target.args[1])
    return target isa Symbol ? target : target isa GlobalRef ? target.name : nothing
end

"Whether a constant is only a second name of a type, a function or a module. The converter writes the first name in its place."
function is_second_name(names::ProgramNames, definition::Definition)
    definition.kind === :constant || return false
    name = find_constant_name(definition.form)
    return name !== nothing && find_meaning(names, definition.owner, name).kind in (:type, :type_value, :function, :module)
end

"""
Find the constants that are a name for a type of Giulia, such as `const Cell = Box{Any}` and `const Shelf = Box`. The text of the program keeps such a name. Each
other second name of a type gets the type itself in its place.
"""
function collect_type_names!(names::ProgramNames, definitions::Vector{Definition})
    for definition in definitions
        is_second_name(names, definition) && get_head(definition.form.args[1]) === :(=) && definition.form.args[1].args[1] isa Symbol || continue
        thing = find_defined_thing(names, definition)
        meaning = find_meaning(names, thing...)
        meaning.kind in (:type, :type_value) && meaning.value !== Union{} || continue
        trial = Conversion(names, definition.owner)
        text = write_type_value!(trial, meaning.value)
        has_text = occursin("{", text) || meaning.kind === :type && is_own_thing(names, meaning.thing) && text != get_name(names, thing)
        isempty(trial.reasons) && has_text && push!(names.type_names, thing)
    end
    return nothing
end

"The form of a method without the forms that Giulia does not have and that other statements can replace. The older form has no local function with `items...`, no variable with a written type, and no jump to a last call that throws."
function change_method_forms(names::ProgramNames, definition::Definition, forms::Set{Symbol})
    form = open_quoted_code(names, answer_julia_questions(names, definition.owner, name_own_module(definition.owner, definition.form)))
    form = open_log_lines(names, definition.owner, open_local_modules(names, definition.owner, form))
    form = open_task_store(names, definition, change_rethrows(names, definition.owner, form))
    OLDER_FORMS in forms && (form = convert_typed_variables(names, change_local_signatures(names, form)))
    return OLDER_FORMS in forms ? replace_jumps(names, definition.owner, form) : form
end

"""
Convert a definition. `forms` has the forms that an answer of Giulia asks for, such as `:by_index`. When only the older forms give a text without a reason,
because the library of Giulia lacks a function such as `foldl`, the definition gets them.
"""
function convert_definition(names::ProgramNames, definition::Definition, forms = Set{Symbol}())
    converted = write_definition(names, definition, forms)
    (is_accepted(converted) || OLDER_FORMS in forms || !(definition.kind in (:method, :constant))) && return converted
    older = write_definition(names, definition, union(forms, [OLDER_FORMS]))
    return is_accepted(older) ? older : converted
end

function write_definition(names::ProgramNames, definition::Definition, forms)
    form = definition.kind === :method ? change_method_forms(names, definition, forms) : definition.form
    c = Conversion(names, definition.owner, forms; code = form)
    thing = find_defined_thing(names, definition)
    counts = 0:0
    kind = definition.kind
    if kind === :method
        has_part(is_new_call, form) && add_reason!(c, :other_form, "`new` in a function that is no constructor")
        counts = write_method!(c, form, thing)
    elseif kind === :struct
        write_struct!(c, form, thing)
    elseif kind === :abstract_type
        write_abstract_type!(c, form, thing)
    elseif kind === :primitive_type
        write_primitive_type!(c, form, thing)
    elseif kind === :constant
        write_constant!(c, form, thing)
    elseif kind === :function_name
        write_line!(c, string("function ", thing === nothing ? "unknown" : get_name(names, thing), " end"))
    else
        add_reason!(c, :top_level_code)
        write_hidden!(c, form)
    end
    if has_hidden_call(c) && !(OTHER_NAMES in forms)
        other = write_definition(names, definition, union(forms, [OTHER_NAMES]))
        return ConvertedDefinition(definition, thing, other.counts, other.text, other.reasons, other.needs, forms)
    end
    return ConvertedDefinition(definition, thing, counts, join(c.lines, "\n"), c.reasons, c.needs, forms)
end

"""
Write down the functions of the program that never give a value, because each method ends with
a throw. A call of such a function has no value in Giulia, as a `throw` has none. When the program
uses the value of such a call, the methods of the function get the result type `Any`.
"""
function find_stopping_functions!(names::ProgramNames, definitions::Vector{Definition})
    bodies = Dict{Thing, Vector{Pair{Conversion, Any}}}(); users = Pair{Conversion, Any}[]
    for definition in definitions
        definition.kind === :method && length(definition.form.args) == 2 || continue
        c = Conversion(names, definition.owner)
        body = definition.form.args[2]
        foreach(name -> c.locals[name] = "", [find_argument_names(definition.form.args[1]); find_scope_names(body; is_deep = true).assigned])
        push!(users, c => body)
        thing = find_defined_thing(names, definition)
        (thing === nothing || !is_own_thing(names, thing) || find_meaning(names, thing...).kind !== :function) && continue
        push!(get!(bodies, thing, Pair{Conversion, Any}[]), c => body)
    end
    while true
        count = length(names.stopping)
        for (thing, found) in bodies
            all(((c, body),) -> ends_with_throw(c, body) && !has_return(body), found) && push!(names.stopping, thing)
        end
        length(names.stopping) == count && break
    end
    foreach(((c, body),) -> collect_used_stops!(c, body), users)
    return nothing
end

"""
Write down each function of `stopping` whose call stands in the code `x` at a place that uses its value, such as `mark = stop()`
and `add(stop())`. A call as a statement, as a branch or behind `return` is the end of its path, and nothing uses its value.
"""
function collect_used_stops!(c::Conversion, x, is_used::Bool = false)
    x isa Expr && !(x.head in (:quote, :inert)) || return nothing
    if is_used && is_throw(c, x)
        thing = find_global(c, x.args[1]).thing
        thing in c.names.stopping && push!(c.names.used_stopping, thing)
    end
    is_check = x.head === :call && x.args[1] isa LibraryMacro && x.args[1].name === Symbol("@test_throws")
    has_paths = is_check || is_local_function(x) || x.head in (:block, :return, :let, :for, :while, :try, :->)
    has_condition = x.head in (:if, :elseif, :&&, :||)
    foreach(((place, part),) -> collect_used_stops!(c, part, has_condition ? place == 1 : !has_paths), enumerate(x.args))
    return nothing
end

function ends_with_throw(c::Conversion, x)
    get_head(x) in (:if, :elseif) && return length(x.args) == 3 && ends_with_throw(c, x.args[2]) && ends_with_throw(c, x.args[3])
    get_head(x) === :block || return is_throw(c, x)
    parts = filter(part -> !(part isa LineNumberNode), x.args)
    return !isempty(parts) && ends_with_throw(c, parts[end])
end

has_return(x) = x isa Expr && !is_closure(x) && !is_local_function(x) && !(x.head in (:quote, :inert)) && (x.head === :return || any(has_return, x.args))

# ── a method ────────────────────────────────────────────────────────────────

"""
Write down the type parameters that a signature or the head of a struct names, and give their
texts, such as `T<:Item`. A limit can name a type parameter before it. `widen_limit` gives the limit that the text gets.
"""
function write_type_parameters!(c::Conversion, bounds; widen_limit = identity)
    return map(bounds) do bound
        name, lower, upper = split_bound(bound)
        name isa Symbol || (add_reason!(c, :type_parameter); return "T")
        limits = map((lower, upper)) do limit
            limit === nothing && return nothing
            value = compute_type(c, limit)
            value isa Union{Type, TypeVar} && return value
            add_reason!(c, :type_as_value)
            return nothing
        end
        limits[1] === nothing || add_reason!(c, :type_parameter)                 # Giulia has no limit from below
        text = limits[2] === nothing ? "" : string("<:", write_type_value!(c, widen_limit(limits[2])))
        c.type_variables[name] = TypeVar(name, something(limits[1], Union{}), something(limits[2], Any))
        return string(make_plain_name(name), text == "<:Any" ? "" : text)
    end
end

"The name of a type parameter, and the code of its limits: `T`, `T<:Upper`, `T>:Lower` or `Lower<:T<:Upper`."
function split_bound(bound)
    get_head(bound) === :<: && return bound.args[1], nothing, bound.args[2]
    get_head(bound) === :>: && return bound.args[1], bound.args[2], nothing
    get_head(bound) === :comparison && return bound.args[3], bound.args[1], bound.args[5]
    return bound, nothing, nothing
end

"A type that stands for each value of the type parameter with the number `N` in a question to the inference. No code of a program knows it."
struct AnyParameter{N} end

"""
The signature of a method with a name for each type parameter that an argument of an own type leaves open, when
the type of the result depends on it: `read(box::Box)` becomes `read(box::Box{T}) where {T}`. Both
are the same method in Julia, which compiles it for each type of the box. Giulia compiles the first
one for all boxes together, so its result has an open type there. When the result has the type of
the parameter itself, the signature has it as the result type: `read(box::Box{T})::T where {T}`.
Giulia needs a written type when `T` is the type of a closure of the method that calls this one.
"""
function name_open_parameters(c::Conversion, form::Expr, thing)
    signature = form.args[1]
    (thing === nothing || get_head(signature) !== :call || find_meaning(c.names, thing...).kind !== :function) && return signature
    types = Any[]; exact_types = Any[]; names = Symbol[]
    arguments = map(signature.args[2:end]) do argument
        type = get_head(argument) === :(::) ? compute_type(c, argument.args[end]) : get_head(argument) in (:parameters, :kw, :...) ? nothing : Any
        push!(types, type); push!(exact_types, type)
        is_open_own_type(c, type) || return argument
        own_names = [find_free_name(variable.name, form, names) for variable in find_own_variables(type)]
        exact_types[end] = type{(AnyParameter{length(names) + index} for index in eachindex(own_names))...}
        append!(names, own_names)
        return Expr(:(::), argument.args[1:end-1]..., Expr(:curly, argument.args[end], own_names...))
    end
    (isempty(names) || !all(type -> type isa Type, types)) && return signature
    value = find_meaning(c.names, thing...).value
    exact = infer_result_type(c.names, value, exact_types)
    (isconcretetype(exact) && exact !== infer_result_type(c.names, value, types)) || return signature
    call = Expr(:call, signature.args[1], arguments...)
    return Expr(:where, exact <: AnyParameter ? Expr(:(::), call, names[exact.parameters[1]]) : call, names...)
end

"Whether `type` is a type of the program with each type parameter open and without a limit."
function is_open_own_type(c::Conversion, type)
    type isa UnionAll || return false
    plain = Base.unwrap_unionall(type)
    return plain isa DataType && plain.name.wrapper === type && isstructtype(plain) && is_own_thing(c.names, (plain.name.module, plain.name.name)) &&
        all(variable -> variable.ub === Any, find_own_variables(type))
end

"The name `name`, or this name with a number when the code `x` or the list `names` has it."
function find_free_name(name::Symbol, x, names)
    is_free(name) = !(name in names) && !mentions_name(x, (name,))
    is_free(name) && return name
    return first(Iterators.filter(is_free, (Symbol(name, number) for number in Iterators.countfrom(2))))
end

"The signature with a name for each argument that has a default value and no name, as in `f(::Int = 0)`. Giulia takes such an argument only with a name."
function name_default_arguments(signature, form::Expr)
    names = Symbol[]
    arguments = map(signature.args) do argument
        named = get_head(argument) === :kw ? argument.args[1] : nothing
        is_typed = get_head(named) === :(::)
        (is_typed ? is_unnamed(named) : named isa Symbol && is_unused_name(named)) || return argument
        push!(names, find_free_name(:unused, form, names))
        return Expr(:kw, is_typed ? Expr(:(::), last(names), named.args[end]) : last(names), argument.args[2])
    end
    return Expr(signature.head, arguments...)
end

"""
The head of a method with a name for each argument `::T` whose type `T` is `Type{D}` with a type
parameter `D`, and these names. The body then can use the argument in the place of `D`.
"""
function name_type_arguments(c::Conversion, signature, form::Expr)
    names = Symbol[]
    arguments = map(signature.args) do argument
        get_head(argument) === :(::) && is_unnamed(argument) && find_parameter_of_type(c, argument) !== nothing || return argument
        push!(names, find_free_name(:type, form, names))
        return Expr(:(::), last(names), argument.args[end])
    end
    return Expr(signature.head, arguments...), names
end

"The type parameter `D` of an argument with the type `Type{D}`, or `nothing`."
function find_parameter_of_type(c::Conversion, argument)
    type = argument.args[end]
    get_head(type) === :curly && length(type.args) == 2 && haskey(c.type_variables, type.args[2]) && compute_type(c, type.args[1]) === Type || return nothing
    return type.args[2]
end

"Whether a method takes only types and gives a type, as `find_frame_type(::Type{Box}) = Frame` does. Such a method makes no value of the type that it gives."
function gives_type_for_types(c::Conversion, signature, body)
    arguments = signature.args[2:end]
    is_type_argument(argument) = get_head(argument) === :(::) && get_head(argument.args[end]) === :curly && compute_type(c, argument.args[end].args[1]) === Type
    !isempty(arguments) && all(is_type_argument, arguments) || return false
    lines = get_head(body) === :block ? filter(line -> !(line isa LineNumberNode), body.args) : Any[body]
    length(lines) == 1 || return false
    given = get_head(lines[1]) === :return ? lines[1].args[1] : lines[1]
    return given isa Union{Symbol, GlobalRef, Type} || get_head(given) in (:curly, :.)
end

"""
The types of the program below which the method can make each value, because its code calls a type parameter or an argument such as
`type::Type{T}` and `type::Type{<:Message}`. A type without a limit in the program gives none, because then each type would have a value.
"""
function find_made_limits(c::Conversion, signature, body)
    limits = Dict{Symbol, Any}(name => variable.ub for (name, variable) in c.type_variables)
    for argument in signature.args[2:end]
        get_head(argument) === :kw && (argument = argument.args[1])
        get_head(argument) === :(::) && length(argument.args) == 2 && argument.args[1] isa Symbol || continue
        type = argument.args[2]
        get_head(type) === :curly && length(type.args) == 2 && compute_type(c, type.args[1]) === Type || continue
        inside = type.args[2]
        limit = get_head(inside) === :<: && length(inside.args) == 1 ? compute_type(c, inside.args[1]) : inside isa Symbol ? get(limits, inside, nothing) : nothing
        limit === nothing || (limits[argument.args[1]] = limit)
    end
    called = filter(name -> has_part(x -> get_head(x) === :call && x.args[1] === name, body), collect(keys(limits)))
    plain = [Base.unwrap_unionall(limits[name]) for name in called]
    things = unique((type.name.module, type.name.name) for type in plain if type isa DataType)
    return filter(thing -> is_own_thing(c.names, thing), things)
end

"""
The form of a method with a type parameter `D` for each argument `T::Type` whose type the body gives to a list, as in `T[]`. Giulia must know
the type of a list before the run. The argument `T::Type{D}` takes the same types, and `D[]` is the list.
"""
function name_list_types(c::Conversion, form::Expr)
    length(form.args) == 2 || return form
    head, body = form.args
    makes_list(part, name) = get_head(part) === :ref && part.args[1] === name
    names = Pair{Symbol, Symbol}[]
    function name_argument(argument)
        get_head(argument) === :(::) && length(argument.args) == 2 && argument.args[1] isa Symbol && compute_type(c, argument.args[2]) === Type || return argument
        name = argument.args[1]
        has_part(part -> makes_list(part, name), body) && !(name in find_scope_names(body; is_deep = true).assigned) || return argument
        push!(names, name => find_free_name(Symbol(name, "_value"), form, map(last, names)))
        return Expr(:(::), name, Expr(:curly, argument.args[2], last(last(names))))
    end
    name_arguments(part) = get_head(part) in (:where, :(::)) ? Expr(part.head, name_arguments(part.args[1]), part.args[2:end]...) :
        get_head(part) === :call ? Expr(:call, map(name_argument, part.args)...) : part
    head = name_arguments(head)
    isempty(names) && return form
    write_lists(part) = !(part isa Expr) ? part :
        Expr(part.head, (index == 1 && part.head === :ref ? get(Dict(names), item, write_lists(item)) : write_lists(item) for (index, item) in enumerate(part.args))...)
    return Expr(form.head, Expr(:where, head, map(last, names)...), write_lists(body))
end

"Whether the body of a method starts with the mark that no caller copies its code, as Julia writes `@noinline` into a body."
has_mark_for_no_copy(body) = get_head(body) === :block && !isempty(body.args) && body.args[1] == Expr(:meta, :noinline)

"Write a method, and give the counts of values that it takes."
function write_method!(c::Conversion, form::Expr, thing)
    form = name_list_types(c, form)
    signature = name_open_parameters(c, Expr(:function, name_foreign_arguments(c, form), form.args[2:end]...), thing)
    result_type = nothing; parameters = String[]
    set_field_count!(c, thing)
    while get_head(signature) in (:where, :(::))
        if signature.head === :where
            append!(parameters, name_types_only!(() -> write_type_parameters!(c, signature.args[2:end]), c))
        else
            length(signature.args) == 2 && signature.args[1] isa Expr || break
            result_type = signature.args[2]
        end
        signature = signature.args[1]
    end
    if get_head(signature) !== :call
        add_reason!(c, :other_form, "a function without a name")
        return 0:0
    end
    body = length(form.args) == 2 ? form.args[2] : nothing
    stays_alone = has_mark_for_no_copy(body)
    stays_alone && (body = Expr(:block, body.args[2:end]...))
    callee = signature.args[1] = find_constructed_type(signature.args[1])
    body = find_listed_body(c, thing, signature, body)
    signature, body = count_forwarded_arguments(c, signature, body, thing)
    signature, type_names = name_type_arguments(c, name_default_arguments(signature, form), form)
    signature = leave_out_missing_types(c, signature, thing)
    body = leave_out_missing_tests(c, answer_name_questions(c, signature, body, thing))
    names = find_argument_names(signature)
    get_head(callee) === :(::) && append!(names, find_names_of_argument(callee))
    c.shared_names = find_shared_names(form)
    empty!(c.variable_kinds); empty!(c.local_functions)
    keywords = reduce(vcat, map(find_names_of_argument, last(split_closure_arguments(signature))); init = Symbol[])
    return write_in_scope!(c, :method, body; arguments = names, keywords) do
        has_no_value = !(WIDE_RESULT in c.forms) && result_type === nothing && is_silent_method(c.names, thing, find_method_end(c, signature, body))
        # A method that needs a written result type and whose value no code uses gives `nothing`. So a call at its end can have no value, as in the other form.
        gives_nothing = has_no_value && :result_type in c.forms
        gives_nothing && (body = Expr(:block, (get_head(body) === :block ? body.args : [body])..., nothing))
        c.is_silent = has_no_value && !gives_nothing && !(OLDER_FORMS in c.forms)
        name = takes_format(c, thing, signature) ? "show_in_format" : write_method_name!(c, callee, thing)
        (arguments, counts), start = capture_lines!(() -> write_signature!(c, signature.args[2:end]), c)
        result = name_types_only!(() -> gives_nothing ? "::Nothing" : result_type === nothing ? write_missing_result!(c, thing, signature, body) : string("::", write_type!(c, result_type)), c)
        write_line!(c, string(stays_alone ? "@noinline " : "", "function ", name, "(", arguments, ")", result, isempty(parameters) ? "" : string(" where {", join(parameters, ", "), "}")))
        head_place = length(c.lines)
        is_test = thing !== nothing && haskey(c.names.tests, thing)
        is_test && thing in c.names.foreign_tests && write_line!(c, "    declares(outside_effect)")
        append!(c.lines, indent_lines(start))
        c.depth += 1
        foreach(name -> body = name_keyword_list!(c, body, name), find_keyword_lists(signature.args[2:end]))
        c.depth -= 1
        foreach(name -> haskey(c.locals, name) && push!(c.forms, make_early_form(c.locals[name])), find_reused_names(body))
        write_early_names!(c)
        merge!(empty!(c.typed_arguments), find_typed_arguments(c, signature, body))
        write_body() = write_test_scope!(() -> write_block!(c, body, c.is_silent ? nothing : :return), c, thing)
        foreach(limit -> add_need!(c, limit, MADE_TYPE), find_made_limits(c, signature, body))
        is_test || (gives_type_for_types(c, signature, body) ? name_types_only!(write_body, c, LISTED_TYPE) : write_body())
        is_test && write_test_scope!(c, thing) do
            write_block!(c, make_test_returns(body), nothing)
            write_line!(c, "    return true")
        end
        write_line!(c, "end")
        # A name that the method does not use stays out of its text.
        for name in type_names
            is_used = any(line -> occursin(Regex(string("\\b", name, "\\b")), line), c.lines[head_place+1:end])
            is_used || (c.lines[head_place] = replace(c.lines[head_place], string(name, "::Type{") => "::Type{"))
        end
        return counts
    end
end

"""
The signature and the body of a method that gives its `items...` and `options...` only to the same
function of the language, as in `Base.length(x::Box, items...; options...) = length(x.parts, items...; options...)`.
They get the count of arguments that this function takes in Giulia, and no keywords, because it
has none in both languages. Each other method stays as it is.
"""
function count_forwarded_arguments(c::Conversion, signature, body, thing)
    value = thing === nothing ? nothing : find_meaning(c.names, thing...).value
    arguments = filter(part -> get_head(part) !== :parameters, signature.args[2:end])
    !isempty(arguments) && get_head(arguments[end]) === :... && arguments[end].args[1] isa Symbol && haskey(LANGUAGE_COUNTS, value) || return signature, body
    list = arguments[end]; keywords = find_keyword_lists(signature.args[2:end])
    is_options(part) = get_head(part) === :parameters && all(keyword -> get_head(keyword) === :... && keyword.args[1] in keywords, part.args)
    all(part -> get_head(part) !== :parameters || is_options(part), signature.args) || return signature, body
    count = LANGUAGE_COUNTS[value] - length(arguments) + 1
    names = Any[]
    LANGUAGE_COUNTS[value] == 0 ? push!(names, list) : foreach(_ -> push!(names, find_free_name(:argument, Expr(:block, signature, body), names)), 1:count)
    function replace_list(x)
        x isa Expr && !(x.head in (:quote, :inert)) || return x
        is_forwarded = x.head === :call && has_meaning(c, x.args[1], value) && last(x.args) == list && all(part -> get_head(part) !== :parameters || is_options(part), x.args)
        is_forwarded || return Expr(x.head, map(replace_list, x.args)...)
        return Expr(:call, map(replace_list, filter(part -> !is_options(part), x.args[1:end-1]))..., names...)
    end
    new_body = replace_list(body)
    left = LANGUAGE_COUNTS[value] == 0 ? keywords : [list.args[1]; keywords]
    mentions_name(new_body, left) && return signature, body
    return Expr(:call, signature.args[1], arguments[1:end-1]..., names...), new_body
end

"""
Give each variable with the form of [`make_early_form`](@ref) a value at the start of the method. In Julia, a closure can name
a variable that gets its value later, such as a local function behind it. Giulia needs a value at the place of the closure.
"""
function write_early_names!(c::Conversion)
    has_support(c, "open_value") || return nothing
    for form in sort!(collect(c.forms); by = string)
        name = match(EARLY_FORM, string(form))
        name === nothing || write_line!(c, string("    ", name[1], " = open_value(nothing)"))
    end
    return nothing
end

"The names of the keywords such as `options...`, which take each other keyword of a call."
find_keyword_lists(arguments) = Symbol[argument.args[1] for part in arguments if get_head(part) === :parameters
    for argument in part.args if get_head(argument) === :... && argument.args[1] isa Symbol]

"""
A keyword such as `options...` stands only behind a `;` in Giulia. For each other use, and in the older form
for a use in a closure, the method or the closure that has it starts with a tuple with names that has the keywords. A loop over `options`
in Julia gives pairs, and one over a tuple with names gives values. So a loop, or a call that gets
`options` as one value, takes a value of the support type `KeywordPairs`, which gives the pairs.
When the method also gives `options...` to a call, this call has a name of its own for them. In the older form, it is the name of the tuple with names.
The result is the body with this name.
"""
function name_keyword_list!(c::Conversion, body, name::Symbol)
    is_direct(x) = get_head(x) === :parameters && Expr(:..., name) in x.args
    reads_one(x) = get_head(x) === :ref && x.args[1] === name || get_head(x) === :call && length(x.args) > 1 && x.args[2] === name &&
        any(value -> has_meaning(c, x.args[1], value), (haskey, get, keys, isempty, length, getindex))
    function find_use(x, is_hidden::Bool)
        x === name && return :other
        x isa Expr && !(x.head in (:quote, :inert)) || return :none
        is_hidden |= is_closure(x) || is_comprehension(x) || x.head === :try
        is_list = is_direct(x)
        parts = is_list ? filter(!=(Expr(:..., name)), x.args) : reads_one(x) ? filter(part -> part !== name, x.args) : x.args
        uses = Set{Symbol}(find_use(part, is_hidden) for part in parts)
        is_list && push!(uses, is_hidden && OLDER_FORMS in c.forms ? :tuple : :direct)
        length(parts) < length(x.args) && !is_list && push!(uses, :tuple)
        return :other in uses ? :other : :tuple in uses ? :tuple : :direct in uses ? :direct : :none
    end
    use = find_use(body, false)
    has_pairs = use === :other && has_support(c, "list_keywords")
    use === :other && !has_pairs && add_reason!(c, :keyword_splat)
    use === :tuple || has_pairs || return body
    text = string("(; ", c.locals[name], "...)")
    if (has_pairs || !(OLDER_FORMS in c.forms)) && has_part(is_direct, body)
        tuple_name = find_free_name(name, body, (name,))
        if OLDER_FORMS in c.forms
            c.locals[tuple_name] = make_temporary!(c)
            write_line!(c, string(c.locals[tuple_name], " = ", text))
            text = c.locals[tuple_name]
        else
            c.locals[tuple_name] = c.locals[name]
        end
        body = replace_keyword_list(body, name, tuple_name)
    end
    c.locals[name] = make_temporary!(c)
    write_line!(c, string(c.locals[name], " = ", has_pairs ? string("list_keywords(", text, ")") : text))
    return body
end

"The code `x` with `new_name...` in place of `name...` behind each `;`. A part without it stays the same object, because the converter keeps facts about it."
function replace_keyword_list(x, name::Symbol, new_name::Symbol)
    x isa Expr && !(x.head in (:quote, :inert)) || return x
    parts = Any[x.head === :parameters && part == Expr(:..., name) ? Expr(:..., new_name) : replace_keyword_list(part, name, new_name) for part in x.args]
    return all(place -> parts[place] === x.args[place], eachindex(parts)) ? x : Expr(x.head, parts...)
end

"""
The type parameters that the method can compute from an argument, with the text for it. In
`f(a::T, b::T) where {T}`, `T` is always `typeof(a)`. In `f(a::T, items::Vector{T})` it can be a
type above it. In `f(type::Type{T})`, `T` is always `type`. Giulia does not take `T` as a value
where only the run knows it, and it takes these texts.
"""
function find_typed_arguments(c::Conversion, signature, body)
    arguments = signature.args[2:end]
    is_plain(argument, name) = get_head(argument) === :(::) && length(argument.args) == 2 && argument.args[1] isa Symbol && argument.args[2] === name
    changed = find_scope_names(body; is_deep = true).assigned
    found = Dict{Symbol, String}()
    is_free(argument) = !(argument.args[1] in changed) && haskey(c.locals, argument.args[1])
    for name in keys(c.type_variables)
        types = filter(argument -> get_head(argument) === :(::) && !is_unnamed(argument) && argument.args[1] isa Symbol && find_parameter_of_type(c, argument) === name && is_free(argument), arguments)
        if !isempty(types)
            found[name] = c.locals[types[1].args[1]]
            continue
        end
        users = filter(argument -> mentions_name(argument, (name,)), arguments)
        !isempty(users) && all(user -> is_plain(user, name), users) && !mentions_name(signature.args[1], (name,)) || continue
        user = findfirst(is_free, users)
        user === nothing || (found[name] = string("typeof(", c.locals[users[user].args[1]], ")"))
    end
    return found
end

"The operations of the language whose methods always give a value of one type, with this type in Giulia. Julia does not find it when a part has an open type."
const FIXED_RESULTS = Dict{Any, String}((==) => "Bool", isequal => "Bool", hash => "UInt64")

"""
The result type of a method that needs a written one in Giulia, because it calls itself. It is
the type that Julia finds for all values of the arguments, or `Any` when Giulia does not have it.
A constructor whose code ends with `Box{T}(…)` or `new{T}(…)` has the type `Box{T}`. Another constructor of a struct with types in braces gets the struct without them.
In the older form, a method of a print has it at once, because the print of a part can reach the method itself.
A method of an operation of `FIXED_RESULTS` has the type of this table.
A function whose methods all throw gives no value in Giulia, so a caller that uses its value needs the type `Any`. In the older form,
each method that always throws has this type. A method that only stops and gives a type
in Julia has `Any` too, because Giulia has no call of a value with the type `Type`. So has a method that gives a type or another value.
"""
function write_missing_result!(c::Conversion, thing, signature, body)
    is_print = thing !== nothing && find_meaning(c.names, thing...).value in PRINT_FUNCTIONS
    is_own_function = thing !== nothing && is_own_thing(c.names, thing) && find_meaning(c.names, thing...).kind === :function
    is_own_function && (OLDER_FORMS in c.forms && !(thing in c.names.stopping) || thing in c.names.used_stopping) && !(STOPPING_BODY in c.forms) && ends_with_throw(c, body) && !has_return(body) && return "::Any"
    has_log(c.names) && thing !== nothing && haskey(LOGGER_RESULTS, find_meaning(c.names, thing...).value) && return string("::", LOGGER_RESULTS[find_meaning(c.names, thing...).value])
    WIDE_RESULT in c.forms && return "::Any"
    :result_type in c.forms || is_print && OLDER_FORMS in c.forms || return ""
    thing !== nothing && haskey(FIXED_RESULTS, find_meaning(c.names, thing...).value) && return string("::", FIXED_RESULTS[find_meaning(c.names, thing...).value])
    arguments = signature.args[2:end]
    has_keywords = any(argument -> get_head(argument) === :parameters, arguments)
    value = thing === nothing ? nothing : find_meaning(c.names, thing...).value
    made_type = value isa Type ? find_made_type(c, value, body) : nothing
    made_type === nothing || return string("::", made_type)
    (thing === nothing || has_keywords) && return "::Any"
    types = map(arguments) do argument
        argument = get_head(argument) === :kw ? argument.args[1] : argument
        get_head(argument) === :... ? Vararg{Any} : get_head(argument) === :(::) ? something(compute_type(c, argument.args[end]), Any) : Any
    end
    # An own name such as `const OpenBox = Box{Any}` also names a type with its braces, and its methods belong to this type and not to `Box`.
    callee = get_head(signature.args[1]) === :curly || value isa Type && signature.args[1] isa Symbol ? compute_type(c, signature.args[1]) : nothing
    callee === value && (callee = nothing)
    all_values = foldr(UnionAll, collect(values(c.type_variables)); init = callee === nothing ? Tuple{types...} : Tuple{Type{callee}, types...})
    # In `Box{T}(size)`, the type `T` of the result comes from the call, so Julia gets the whole signature.
    type = callee === nothing ? Base.invokelatest(Base.infer_return_type, value, all_values) :
        Union{map(last, Base.invokelatest(Base.code_typed_by_type, all_values; optimize = false))...}
    STOPPING_BODY in c.forms && type <: Type && return "::Any"
    type isa Union && any(member -> member <: Type, Base.uniontypes(type)) && return "::Any"
    trial = Conversion(c.names, c.owner)
    text = type === Union{} ? "Any" : write_type_value!(trial, type)
    if !isempty(trial.reasons)
        return value isa Type && type <: value ? string("::", write_type_value!(c, value)) : "::Any"
    end
    union!(c.needs, trial.needs)
    return string("::", text)
end

"The text of the type `Box{T}` for a constructor of `Box` whose code ends with `Box{T}(…)` or `new{T}(…)`, or `nothing`. Each name in the braces is a type parameter of the method."
function find_made_type(c::Conversion, type::Type, body)
    while get_head(body) in (:block, :return) && !isempty(body.args)
        any(has_return, body.args[1:end-1]) && return nothing
        body = last(body.args)
    end
    get_head(body) === :call && get_head(body.args[1]) === :curly || return nothing
    name, parameters = body.args[1].args[1], body.args[1].args[2:end]
    all(parameter -> parameter isa Symbol && haskey(c.type_variables, parameter), parameters) || return nothing
    meaning = name === :new ? nothing : find_global(c, name)
    name === :new || meaning !== nothing && meaning.value === type || return nothing
    return string(write_type_value!(c, type), "{", join((write_type!(c, parameter) for parameter in parameters), ", "), "}")
end

"The count of the fields that a `new` in a method of the type `thing` gives values, and whether it can leave the last ones without a value."
function set_field_count!(c::Conversion, thing)
    thing === nothing && return nothing
    value = find_meaning(c.names, thing...).value
    # A tuple has no fixed count of parts, also one with names.
    value isa Type && !(value <: Union{Tuple, NamedTuple}) && isstructtype(Base.unwrap_unionall(value)) && !isabstracttype(value) && (c.field_count = fieldcount(Base.unwrap_unionall(value)); c.can_leave_fields = ismutabletype(Base.unwrap_unionall(value)))
    return nothing
end

"Whether a method is a `show(io, format, value)`. The `show` of Giulia has no argument for a format, so a support function has these methods."
function takes_format(c::Conversion, thing, signature::Expr)
    is_place(argument) = !(get_head(argument) in (:parameters, :kw, :...))
    return thing == (Base, :show) && has_support(c, "show_in_format") && count(is_place, signature.args[2:end]) == 3
end

function write_method_name!(c::Conversion, callee, thing)
    if get_head(callee) === :(::)
        value = length(callee.args) == 2 && !is_unused_name(callee.args[1]) ? c.locals[callee.args[1]] : ""
        return string("(", value, "::", write_type!(c, callee.args[end]), ")")
    end
    if thing === nothing
        add_reason!(c, :other_form, "a method of an unknown function")
        return "unknown_function"
    end
    if !is_own_thing(c.names, thing)
        meaning = find_meaning(c.names, thing...)
        # The library of Giulia asks an abstract type about a collection, as in `IteratorSize(::Type{<:Lexer})`, and a program answers with a method.
        library_type = meaning.value isa Type && isabstracttype(meaning.value) ? find_library_type(c.names, meaning.value) : nothing
        library_type === nothing || return library_type
        # A method of a function that the language calls itself, such as `vcat`, has the name `Base.vcat`, as in the library.
        is_library_function(c.names, meaning) && return string(string(thing[2]) in c.names.library.language_names ? "Base." : "", get_name(c.names, thing))
        value = meaning.value
        value === Base.unsafe_convert && has_support(c, "convert_to_address") && return "convert_to_address"
        value isa Type && value in OWN_METHOD_FUNCTIONS && return string("Base.", write_type_value!(c, value))
        takes_own_methods(c.names, value, thing[2]) && return string("Base.", Base.isoperator(thing[2]) ? string(":(", thing[2], ")") : thing[2])
        kind = value in LANGUAGE_FUNCTIONS ? :method_of_language : get(FUNCTION_REASONS, thing[2], :nothing) === :field_by_name ? :field_by_name : :method_of_library
        add_reason!(c, kind, get_label(thing))
        return string("Base.", make_plain_name(thing[2]))
    end
    meaning = get_head(callee) === :curly ? nothing : find_global(c, callee)
    type = get_head(callee) === :curly ? compute_type(c, callee) : find_named_type(meaning) !== nothing ? meaning.value : find_meaning(c.names, thing...).value
    name = find_constructor_name(c.names, type)
    name === nothing || return name
    type isa Type && isabstracttype(type) && get_head(callee) === :curly && add_reason!(c, :method_of_abstract_type)
    (get_head(callee) === :curly || find_named_type(meaning) !== nothing) && return write_called_type!(c, type)
    return get_name(c.names, thing)
end

"The text of the arguments, and the counts of values that a call can give."
function write_signature!(c::Conversion, arguments)
    positional = String[]; named = String[]
    least, most = 0, 0
    for argument in arguments
        if get_head(argument) === :parameters
            # Giulia has `::Any...` only for the values before the keywords.
            has_no_name(keyword) = get_head(keyword) === :... && is_unused_name(keyword.args[1])
            foreach(keyword -> push!(named, has_no_name(keyword) ? string(make_temporary!(c), "...") : write_argument!(c, keyword)), argument.args)
        else
            texts, lines = write_argument_parts!(c, (argument,))
            append!(positional, texts)
            append!(c.lines, lines)
            is_list = get_head(argument) === :... || get_head(argument) === :(::) && compute_type(c, argument.args[end]) isa Core.TypeofVararg
            is_list ? (most = 1000) : (most += 1)
            is_list || get_head(argument) === :kw || (least += 1)
        end
    end
    text = isempty(named) ? join(positional, ", ") : string(join(positional, ", "), "; ", join(named, ", "))
    return text, least:max(least, most)
end

"Whether an argument with a type has no name, as `::Int` and `_::Int`."
is_unnamed(argument::Expr) = length(argument.args) == 1 || is_unused_name(argument.args[1])

function write_argument!(c::Conversion, argument)::String
    if argument isa Symbol
        delete!(c.argument_types, argument)         # a struct can have two constructors with this name
        return is_unused_name(argument) ? "_" : c.locals[argument]
    end
    head = get_head(argument)
    if head === :kw || head === :(=)
        named, value = argument.args[1], argument.args[2]
        text = write_argument!(c, named)
        # A function without a written result type gives a value of an open type, and a written type tests it as the call in Julia does.
        get_head(named) === :(::) && make_default_form(get(c.locals, named.args[1], "")) in c.forms && (value = Expr(:(::), value, named.args[end]))
        return string(text, " = ", write_default!(c, value))
    elseif head === :...
        text = string(write_argument!(c, argument.args[1]), "...")
        filter!(((name, _),) -> !mentions_name(argument, (name,)), c.argument_types)        # the variable has a tuple
        return text
    elseif head === :(::)
        type = name_types_only!(() -> write_type!(c, argument.args[end]), c)
        is_unnamed(argument) && return string("::", type)
        name = argument.args[1]
        is_tuple_text = startswith(type, r"N?Tuple\{") || find_type_name(c, argument.args[2]) !== nothing
        is_tuple_text && name isa Symbol && is_exact_tuple(compute_type(c, argument.args[2])) && push!(c.tuple_arguments, name)
        text = string(write_argument!(c, name), "::", type)
        name isa Symbol && (c.argument_types[name] = something(compute_type(c, argument.args[end]), Any))
        return text
    end
    add_reason!(c, :other_form, "an argument")
    return "argument"
end

"A default value. It has no place for lines in front of it, so a value that needs some is that of a closure."
function write_default!(c::Conversion, x)
    text, lines = capture_lines!(() -> write_value!(c, x), c)
    isempty(lines) && return text
    has_jump_out(x) && add_reason!(c, :jump_in_value)
    return string("(", write_closure!(c, Expr(:function, Expr(:tuple), Expr(:block, x))), ")()")
end

# ── the types and the constants ─────────────────────────────────────────────

function write_type_head!(c::Conversion, head, thing)
    supertype = ""; variables = ""
    if get_head(head) === :<:
        supertype_form = head.args[2]
        head = head.args[1]
        get_head(head) === :curly && (variables = write_head_parameters!(c, head))
        supertype = string(" <: ", write_supertype!(c, supertype_form))
    elseif get_head(head) === :curly
        variables = write_head_parameters!(c, head)
    end
    return string(thing === nothing ? "Unknown" : get_name(c.names, thing), variables, supertype)
end

write_head_parameters!(c::Conversion, head) = string("{", join(write_type_parameters!(c, head.args[2:end]; widen_limit = limit -> widen_open_union(c, limit)), ", "), "}")

"""
The limit `Union{Tuple,AbstractVector}` for `Union{Tuple{Vararg{K}}, AbstractVector{K}}` in the head of a struct. Giulia can not say which of two
constructors takes fewer types when two parts of a union in the head name a type parameter. A value with other types in its lists than `K` then gives
no error. Each other limit stays as it is.
"""
function widen_open_union(c::Conversion, limit)
    limit isa Union && count(Base.has_free_typevars, Base.uniontypes(limit)) > 1 || return limit
    return split_open_union(foldr(UnionAll, [variable for variable in values(c.type_variables) if Base.has_typevar(limit, variable)]; init = limit))
end

function write_supertype!(c::Conversion, form)
    value = compute_type(c, form)
    plain = Base.unwrap_unionall(value)
    thing = (plain.name.module, plain.name.name)
    find_list_name(plain) === nothing && !has_other_dimensions(plain) && (haskey(GIULIA_TYPES, value) || find_library_type(c.names, value) === nothing) || return write_type_value!(c, value)
    value === Any || haskey(GIULIA_TYPES, value) || is_own_thing(c.names, thing) || add_reason!(c, :library_supertype, get_label(thing))
    is_own_thing(c.names, thing) && return write_type_value!(c, value)
    return get(GIULIA_TYPES, value, make_plain_name(thing[2]))
end

function write_abstract_type!(c::Conversion, form::Expr, thing)
    write_line!(c, string("abstract type ", name_types_only!(() -> write_type_head!(c, form.args[1], thing), c), " end"))
end

"""
Whether a constructor in a struct belongs to a type with a limit in its braces, such as `Pairs{K, <:Tuple}() where {K} = …`. Only a call with the
same limit reaches it. Giulia does not have such a call, so the call keeps its reason, and the struct stands without this constructor.
"""
function is_open_constructor(method::Expr)
    signature = method.args[1]
    while get_head(signature) in (:where, :(::))
        signature = signature.args[1]
    end
    callee = signature.args[1]
    return get_head(callee) === :curly && any(part -> get_head(part) === :<: && length(part.args) == 1, callee.args)
end

"The sizes of a primitive type in Giulia, in bits. A number of the language has the same size, and `reinterpret` changes one into the other."
const PRIMITIVE_SIZES = (8, 16, 32, 64)

function write_primitive_type!(c::Conversion, form::Expr, thing)
    form.args[2] in PRIMITIVE_SIZES || add_reason!(c, :other_form, string("a primitive type with ", form.args[2], " bits"))
    write_line!(c, string("primitive type ", name_types_only!(() -> write_type_head!(c, form.args[1], thing), c), " ", form.args[2], " end"))
end

function write_struct!(c::Conversion, form::Expr, thing)
    write_line!(c, string(form.args[1] ? "mutable struct " : "struct ", name_types_only!(() -> write_type_head!(c, form.args[2], thing), c)))
    c.depth += 1
    inner = Any[]
    collect_field(field) = get_head(field) === :block ? foreach(collect_field, field.args) :
        field isa LineNumberNode || field isa String ? nothing :
        get_head(field) === :global ? (push!(inner, field); nothing) :
        get_head(field) === :function || is_short_method(field) ? (is_open_constructor(field) || push!(inner, field); nothing) : write_field!(c, field)
    foreach(collect_field, form.args[3].args)
    functions = list_struct_functions(form)
    for part in inner
        method = get_head(part) === :global ? part.args[1] : part
        name = find_method_name(method)
        owner = name in functions ? find_meaning(c.names, c.owner, name).thing : thing
        get_head(part) === :global && write_line!(c, string("global ", get_name(c.names, owner)))
        method isa Symbol && continue
        set_field_count!(c, thing)                 # `new` in a function of the program makes a value of this struct too
        write_method!(c, Expr(method.head, name_missing_arguments(c, method.args[1]), method.args[2:end]...), owner)
    end
    c.depth -= 1
    write_line!(c, "end")
end

function write_field!(c::Conversion, field)
    get_head(field) === :const && return write_field!(c, field.args[1])
    if get_head(field) === :atomic
        _, lines = capture_lines!(() -> write_field!(c, field.args[1]), c)
        return foreach(line -> write_line!(c, string("@atomic ", strip(line))), lines)
    end
    field isa Symbol && return write_line!(c, string(make_plain_name(field), "::Any"))
    # Giulia has no limit for a type in a field, as in `Type{<:Theme}`. So the field takes each type.
    drop_limit(x) = !(x isa Expr) ? x : get_head(x) === :curly && length(x.args) == 2 && get_head(x.args[2]) === :<: && length(x.args[2].args) == 1 && has_meaning(c, x.args[1], Type) ? x.args[1] :
        Expr(x.head, map(drop_limit, x.args)...)
    get_head(field) === :(::) && return write_line!(c, string(make_plain_name(field.args[1]), "::", name_types_only!(() -> write_type!(c, name_field_type(c, drop_limit(field.args[2]))), c)))
    if get_head(field) === :call && field.args[1] isa LibraryMacro
        add_reason!(c, get(MACRO_REASONS, field.args[1].name, :library_macro), field.args[1].name)
        return write_field!(c, field.args[end])
    end
    add_reason!(c, :other_form, "a field")
    return nothing
end

"Whether a constant of Giulia can have the written value `value`. A character without a sign needs a call, also in a text, and a constant takes no call."
is_plain_constant(value) = value isa Union{Bool, Int64, Float64} || value isa String && !('\0' in value) || value isa Char && has_sign(value)

function write_constant!(c::Conversion, form::Expr, thing)
    value = find_constant_value(form)
    thing in c.names.type_names && return write_line!(c, string("const ", get_name(c.names, thing), " = ", name_types_only!(() -> write_type!(c, value), c)))
    known = choose_known_branch(c, value)
    known !== value && is_plain_constant(known) && return write_line!(c, string("const ", get_name(c.names, thing), " = ", write_literal!(c, known)))
    if thing !== nothing && find_meaning(c.names, thing...).value isa AddedConstant
        write_line!(c, string("const ", get_name(c.names, thing), " = ", write_value!(c, value)))
    elseif thing in c.names.computed_constants
        value = STORED_VALUE in c.forms || thing in c.names.loaded_constants ? make_value_code(find_meaning(c.names, thing...).value) : value
        makes_unique_symbol(value, find_meaning(c.names, thing...).value) && (value = QuoteNode(make_unique_symbol(thing)))
        value === nothing && add_reason!(c, :computed_constant)
        value = add_start_read(c.names, thing, value)
        # The code can call a function whose result has an open type in Giulia. The value has an exact type, so the result gets it.
        type = typeof(find_meaning(c.names, thing...).value)
        EXACT_VALUE in c.forms && (value = Expr(:(::), value, type))
        call = Expr(:call, thing[2])
        form = Expr(:function, can_name_types(c.names, Tuple{type}) ? Expr(:(::), call, type) : call, value)
        is_constant_function(c.names, thing) && return write_method!(c, form, thing)
        _, lines = capture_lines!(() -> write_method!(c, form, thing), c)
        append!(c.lines, make_constant_lines(lines; needs_type = !names_type_of_constant(c, value, type)))
    elseif thing !== nothing && find_meaning(c.names, thing...).value isa ScopedValue
        write_scoped_value!(c, find_meaning(c.names, thing...).value, get_name(c.names, thing))
    elseif thing !== nothing && is_changing_constant(c.names, thing)
        define_changing_constant!(c, form, thing)
    elseif thing !== nothing && is_plain_constant(value)
        write_line!(c, string("const ", get_name(c.names, thing), " = ", write_literal!(c, value)))
    elseif thing !== nothing && is_plain_constant(find_meaning(c.names, thing...).value)
        # Another run of the computation can give another value, such as a preference or a folder. The program has the value of this load of the packages.
        write_line!(c, string("const ", get_name(c.names, thing), " = ", write_literal!(c, find_meaning(c.names, thing...).value)))
    elseif thing !== nothing && is_plain_tuple(find_meaning(c.names, thing...).value)
        # So does a tuple whose computation has no proof, such as the names of a table in their order.
        write_line!(c, string("const ", get_name(c.names, thing), " = ", write_value!(c, make_value_code(find_meaning(c.names, thing...).value))))
    else
        add_reason!(c, :computed_constant)
        text, lines = capture_lines!(() -> write_in_scope!(() -> write_value!(c, value), c, :method, value), c)
        isempty(lines) || (text = "0 + 1")
        write_line!(c, string("const ", thing === nothing ? "UNKNOWN" : get_name(c.names, thing), " = ", is_plain_constant(value) ? "0 + 1" : text))
    end
    return nothing
end

"Whether the code `value` of a constant with the type `type` is a call of this type, so that a reader and Giulia know the type of the constant without its name."
function names_type_of_constant(c::Conversion, value, type::Type)
    OLDER_FORMS in c.forms && return false
    get_head(value) === :call && value.args[1] isa LibraryMacro && return type === Regex                      # `r"…"`
    called = get_head(value) === :call ? find_global(c, value.args[1]) : nothing
    return called !== nothing && called.value === type && isconcretetype(type)
end

"Whether `value` is a tuple with plain values, with symbols, and with other such tuples. Nothing can change it."
is_plain_tuple(value) = value isa Union{Tuple, NamedTuple} && all(part -> part isa Union{Symbol, Nothing} || is_plain_constant(part) || is_plain_tuple(part), values(value))

"A scoped value with its type and its first value, which is a plain value in Giulia."
function write_scoped_value!(c::Conversion, value::ScopedValue, name::String)
    first_value = value[]
    is_plain = first_value isa Union{Number, Bool, Char, Symbol, String, Nothing}
    is_plain || add_reason!(c, :computed_constant)
    type = write_type_value!(c, typeof(value).parameters[1])
    return write_line!(c, string("const ", name, " = ScopedValue{", type, "}(", is_plain ? write_value!(c, wrap_literal(first_value)) : "nothing", ")"))
end
