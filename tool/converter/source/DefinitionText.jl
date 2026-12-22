# The text of one definition for Giulia, with all reasons against it.

"""
The result of the conversion of one definition. `thing` is what it defines, and
`count` is the range of the counts of values that a method takes. `text` is empty when
Giulia has no form for the definition at all.
"""
struct ConvertedDefinition
    definition::Definition
    thing::Union{Thing, Nothing}
    counts::UnitRange{Int}
    text::String
    reasons::Dict{Reason, Int}
    needs::Set{Need}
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

"""
Convert a whole program, or the part `part_name` of its rules: the tests of the part and each
definition that they reach. The program calls the functions of `library`, the library of Giulia.
"""
function convert_program(rules::ProgramRules, library::GiuliaLibrary, part_name::Union{String, Nothing} = nothing)
    if part_name !== nothing
        haskey(rules.parts, part_name) || error("the rules have no part ", part_name, "; they have ", join(sort!(collect(keys(rules.parts))), ", "))
        part = rules.parts[part_name]
        rules = add_test_packages(rules, part)
    end
    reader = read_program_definitions(rules)
    definitions, tests = split_tests(rules, reader.definitions)
    names = make_program_names(rules, library, definitions, tests)
    replaced, uses = match_replacements(names, definitions, read_replacements(rules.replacements))
    converted = ConvertedDefinition[]
    declared = Set{Thing}()                         # a second line `function name end` declares nothing new
    for (index, definition) in enumerate(definitions)
        if definition.kind === :function_name
            thing = find_defined_thing(names, definition)
            thing in declared && continue
            thing === nothing || push!(declared, thing)
        end
        (is_second_name(names, definition) || definition.kind === :macro) && continue
        result = convert_definition(names, definition)
        push!(converted, haskey(replaced, index) ? use_replacement(names, result, replaced[index]) : result)
    end
    program = ConvertedProgram(names, converted, reader.failures, part_name, uses)
    part_name === nothing && return program
    return ConvertedProgram(names, converted[find_test_part(program, part.tests)], reader.failures, part_name, uses)
end

"The definition with the text of its replacement. An old replacement is not used, and the definition is refused."
function use_replacement(names::ProgramNames, converted::ConvertedDefinition, use::ReplacementUse)
    if use.state === :old
        reasons = merge(converted.reasons, Dict(Reason(:old_replacement) => 1))
        return ConvertedDefinition(converted.definition, converted.thing, converted.counts, converted.text, reasons, converted.needs)
    end
    text = use.replacement.text
    replaced = ConvertedDefinition(converted.definition, converted.thing, converted.counts, text, Dict{Reason, Int}(), find_named_things(names, text))
    name = get_name(names, converted.thing)
    first(eachsplit(compute_slot(replaced), '(')) == name || error(use.replacement.place, ": the text must define ", name)
    delete!(replaced.needs, Need(converted.thing, -1))
    return replaced
end

function get_signature_call(signature)
    while get_head(signature) in (:where, :(::)) && !isempty(signature.args) && signature.args[1] isa Expr
        signature = signature.args[1]
    end
    return signature
end

"The global name that a definition defines, or `nothing`."
function find_defined_thing(names::ProgramNames, definition::Definition)
    form, kind = definition.form, definition.kind
    c = Conversion(names, definition.owner)
    if kind === :method || kind === :function_name
        call = kind === :method ? get_signature_call(form.args[1]) : form.args[1]
        callee = get_head(call) === :call ? call.args[1] : call
        get_head(callee) === :curly && (callee = callee.args[1])
        meaning = find_global(c, callee)
        return meaning === nothing || meaning.kind === :unknown ? nothing : meaning.thing
    elseif kind === :struct || kind === :abstract_type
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

function convert_definition(names::ProgramNames, definition::Definition, form = definition.form)
    c = Conversion(names, definition.owner)
    thing = find_defined_thing(names, definition)
    counts = 0:0
    kind = definition.kind
    if kind === :method
        counts = write_method!(c, form, thing)
    elseif kind === :struct
        write_struct!(c, form, thing)
    elseif kind === :abstract_type
        write_abstract_type!(c, form, thing)
    elseif kind === :constant
        write_constant!(c, form, thing)
    elseif kind === :function_name
        write_line!(c, string("function ", thing === nothing ? "unknown" : get_name(names, thing), " end"))
    else
        add_reason!(c, :top_level_code)
        write_hidden!(c, form)
    end
    return ConvertedDefinition(definition, thing, counts, join(c.lines, "\n"), c.reasons, c.needs)
end

# ── the variables ───────────────────────────────────────────────────────────

"Give each variable of a method its name, also the variables of the closures inside."
function collect_locals!(c::Conversion, x)
    x isa Expr || return nothing
    head, items = x.head, x.args
    head in (:quote, :inert, :copyast) && return nothing
    if head === :(=) || haskey(COMPOUND_OPERATORS, head)
        is_signature(items[1]) ? collect_function!(c, items[1]) : collect_target!(c, items[1])
    elseif head === :-> || head === :function
        collect_function!(c, items[1])
    elseif head === :local
        foreach(item -> collect_target!(c, get_head(item) === :(=) ? item.args[1] : item), items)
    elseif head === :try
        items[2] isa Symbol && get_local_name!(c, items[2])
    elseif head === :let
        foreach(item -> item isa Symbol && get_local_name!(c, item), get_head(items[1]) === :block ? items[1].args : (items[1],))
    end
    foreach(item -> collect_locals!(c, item), items)
    return nothing
end

function collect_target!(c::Conversion, target)
    target isa Symbol && return (get_local_name!(c, target); nothing)
    get_head(target) in (:(::), :...) && return collect_target!(c, target.args[1])
    get_head(target) in (:tuple, :parameters) && return foreach(part -> collect_target!(c, get_head(part) in (:kw, :(=)) ? part.args[1] : part), target.args)
    return nothing
end

function collect_function!(c::Conversion, signature)
    while get_head(signature) in (:where, :(::)) && signature.args[1] isa Expr
        get_head(signature) === :where && collect_type_variables!(c, signature)
        signature = signature.args[1]
    end
    if get_head(signature) === :call
        signature.args[1] isa Symbol && get_local_name!(c, signature.args[1])
        foreach(argument -> collect_argument!(c, argument), signature.args[2:end])
    elseif get_head(signature) in (:tuple, :block)
        foreach(argument -> collect_argument!(c, argument), signature.args)
    else
        collect_argument!(c, signature)
    end
    return nothing
end

function collect_argument!(c::Conversion, argument)
    argument isa Symbol && return (get_local_name!(c, argument); nothing)
    head = get_head(argument)
    head in (:kw, :...) && return collect_argument!(c, argument.args[1])
    head === :(=) && return collect_argument!(c, argument.args[1])
    head === :(::) && return length(argument.args) == 2 ? collect_argument!(c, argument.args[1]) : nothing
    head in (:parameters, :tuple) && return foreach(part -> collect_argument!(c, part), argument.args)
    return nothing
end

"Find the arguments with an open type that the body neither tests nor changes, also those of the closures inside."
function collect_open_names!(c::Conversion, arguments, body)
    closed = Set{Symbol}()
    visit(x) = x isa Expr && begin
        if x.head === :(=) && x.args[1] isa Symbol || haskey(COMPOUND_OPERATORS, x.head) && x.args[1] isa Symbol
            push!(closed, x.args[1])
        elseif x.head === :call && x.args[1] in (:isa, :(===), :(!==), :isnothing, :typeof, :(==), :!) || x.head in (:comparison, :for, :generator, :tuple)
            foreach(part -> part isa Symbol && push!(closed, part), x.args)
        end
        x.head === :-> && add_arguments(get_head(x.args[1]) === :tuple ? x.args[1].args : x.args[1:1])
        foreach(visit, x.args)
    end
    function add_arguments(parts)
        for part in parts
            get_head(part) === :parameters && (add_arguments(part.args); continue)
            get_head(part) === :kw && (part = part.args[1])
            part isa Symbol ? push!(c.open_names, part) :
            get_head(part) === :(::) && length(part.args) == 2 && part.args[1] isa Symbol && is_open_type(c, part.args[2]) && push!(c.open_names, part.args[1])
        end
    end
    add_arguments(arguments)
    visit(body)
    setdiff!(c.open_names, closed)
    return nothing
end

"Collect the variables of the default values, such as that of a list from a rule."
function collect_defaults!(c::Conversion, argument)
    get_head(argument) === :parameters && return foreach(part -> collect_defaults!(c, part), argument.args)
    get_head(argument) === :kw && collect_locals!(c, argument.args[2])
    return nothing
end

function collect_type_variables!(c::Conversion, signature)
    for bound in signature.args[2:end]
        name = bound isa Symbol ? bound : get_head(bound) in (:<:, :>:) ? bound.args[1] : get_head(bound) === :comparison ? bound.args[3] : nothing
        name isa Symbol && push!(c.type_variables, name)
    end
end

# ── a method ────────────────────────────────────────────────────────────────

"Write a method, and give the counts of values that it takes."
function write_method!(c::Conversion, form::Expr, thing)
    signature = form.args[1]
    result_type = nothing; variables = ""
    while get_head(signature) in (:where, :(::))
        if signature.head === :where
            add_reason!(c, :type_parameter)
            variables = " where {TypeParameter}"
            collect_type_variables!(c, signature)
            foreach(bound -> write_bound!(c, bound), signature.args[2:end])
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
    foreach(argument -> collect_argument!(c, argument), signature.args[2:end])
    get_head(signature.args[1]) === :(::) && collect_argument!(c, signature.args[1])
    length(form.args) == 2 && collect_open_names!(c, signature.args[2:end], form.args[2])
    foreach(argument -> collect_defaults!(c, argument), signature.args[2:end])
    length(form.args) == 2 && collect_locals!(c, form.args[2])
    name = write_method_name!(c, signature.args[1], thing)
    arguments, counts = write_signature!(c, signature.args[2:end])
    has_open_keywords(c, signature.args[2:end]) && add_reason!(c, :open_keywords)
    result = result_type === nothing ? "" : string("::", write_type!(c, result_type))
    write_line!(c, string("function ", name, "(", arguments, ")", result, variables))
    is_test = thing !== nothing && haskey(c.names.tests, thing)
    write_block!(c, length(form.args) == 2 ? form.args[2] : nothing, is_test ? nothing : :return)
    is_test && write_line!(c, "    return true")
    write_line!(c, "end")
    return counts
end

"""
Whether a signature has a keyword with a default value, and also an argument with an open
type. Giulia makes a method for the default values, and this method calls the written one
with keywords.
"""
function has_open_keywords(c::Conversion, arguments)
    any(argument -> get_head(argument) === :parameters && any(keyword -> get_head(keyword) === :kw, argument.args), arguments) || return false
    return any(arguments) do argument
        get_head(argument) === :kw && (argument = argument.args[1])
        argument isa Symbol || get_head(argument) === :(::) && is_open_type(c, argument.args[end])
    end
end

function write_bound!(c::Conversion, bound)
    get_head(bound) in (:<:, :>:) && write_type!(c, bound.args[2])
    return nothing
end

function write_method_name!(c::Conversion, callee, thing)
    if get_head(callee) === :(::)
        add_reason!(c, :method_of_value)
        return string("(object::", write_type!(c, callee.args[end]), ")")
    end
    get_head(callee) === :curly && add_reason!(c, :type_parameter)
    if thing === nothing
        add_reason!(c, :other_form, "a method of an unknown function")
        return "unknown_function"
    end
    if !is_own_thing(c.names, thing)
        meaning = find_meaning(c.names, thing...)
        is_library_function(c.names, meaning) && return get_name(c.names, thing)
        value = meaning.value
        kind = value in LANGUAGE_FUNCTIONS ? :method_of_language : get(FUNCTION_REASONS, thing[2], :nothing) === :field_by_name ? :field_by_name : :method_of_library
        add_reason!(c, kind, get_label(thing))
        return string("Base.", make_plain_name(thing[2]))
    end
    find_meaning(c.names, thing...).kind === :type && isabstracttype(find_meaning(c.names, thing...).value) && add_reason!(c, :method_of_abstract_type)
    return get_name(c.names, thing)
end

"The text of the arguments, and the counts of values that a call can give."
function write_signature!(c::Conversion, arguments)
    positional = String[]; named = String[]
    least, most = 0, 0
    for argument in arguments
        if get_head(argument) === :parameters
            foreach(keyword -> push!(named, write_argument!(c, keyword)), argument.args)
        else
            push!(positional, write_argument!(c, argument))
            get_head(argument) === :... ? (most = 1000) : (most += 1)
            get_head(argument) in (:kw, :...) || (least += 1)
        end
    end
    text = isempty(named) ? join(positional, ", ") : string(join(positional, ", "), "; ", join(named, ", "))
    return text, least:max(least, most)
end

"The reasons of the arguments of a closure."
function write_signature_parts!(c::Conversion, signature)
    while get_head(signature) in (:where, :(::)) && signature.args[1] isa Expr
        signature.head === :where ? add_reason!(c, :type_parameter) : write_type!(c, signature.args[2])
        signature = signature.args[1]
    end
    arguments = get_head(signature) === :call ? signature.args[2:end] : get_head(signature) in (:tuple, :block) ? signature.args : Any[signature]
    write_signature!(c, filter(argument -> !(argument isa LineNumberNode), arguments))
    return nothing
end

function write_argument!(c::Conversion, argument)::String
    argument isa Symbol && return all(==('_'), string(argument)) ? "::Any" : get_local_name!(c, argument)
    head = get_head(argument)
    if head === :kw || head === :(=)
        return string(write_argument!(c, argument.args[1]), " = ", write_value!(c, argument.args[2]))
    elseif head === :...
        add_reason!(c, :variable_arguments)
        return string(write_argument!(c, argument.args[1]), "...")
    elseif head === :(::)
        type = write_type!(c, argument.args[end])
        return length(argument.args) == 1 || all(==('_'), string(argument.args[1])) ? string("::", type) : string(write_argument!(c, argument.args[1]), "::", type)
    elseif head === :tuple
        add_reason!(c, :destructuring)
        return "(first, second)"
    end
    add_reason!(c, :other_form, "an argument")
    return "argument"
end

# ── the types and the constants ─────────────────────────────────────────────

function write_type_head!(c::Conversion, head, thing)
    supertype = ""; variables = ""
    if get_head(head) === :<:
        supertype_form = head.args[2]
        head = head.args[1]
        get_head(head) === :curly && collect_type_variables!(c, head)
        supertype = string(" <: ", write_supertype!(c, supertype_form))
    end
    if get_head(head) === :curly
        collect_type_variables!(c, head)
        add_reason!(c, :type_parameter)
        variables = "{TypeParameter}"
        foreach(bound -> write_bound!(c, bound), head.args[2:end])
    end
    return string(thing === nothing ? "Unknown" : get_name(c.names, thing), variables, supertype)
end

function write_supertype!(c::Conversion, form)
    mentions_name(form, c.type_variables) && return write_type!(c, form)
    value = Base.invokelatest(Core.eval, c.owner, form)
    plain = Base.unwrap_unionall(value)
    thing = (plain.name.module, plain.name.name)
    value === Any || haskey(GIULIA_TYPES, value) || is_own_thing(c.names, thing) || add_reason!(c, :library_supertype, get_label(thing))
    is_own_thing(c.names, thing) && return write_type_value!(c, value)
    return get(GIULIA_TYPES, value, make_plain_name(thing[2]))
end

function write_abstract_type!(c::Conversion, form::Expr, thing)
    write_line!(c, string("abstract type ", write_type_head!(c, form.args[1], thing), " end"))
end

function write_struct!(c::Conversion, form::Expr, thing)
    write_line!(c, string(form.args[1] ? "mutable struct " : "struct ", write_type_head!(c, form.args[2], thing)))
    c.depth += 1
    inner = Any[]
    collect_field(field) = get_head(field) === :block ? foreach(collect_field, field.args) :
        field isa LineNumberNode || field isa String ? nothing :
        get_head(field) === :function || is_short_method(field) ? (push!(inner, field); nothing) : write_field!(c, field)
    foreach(collect_field, form.args[3].args)
    for method in inner
        merge!(empty!(c.locals))
        write_method!(c, method, thing)
    end
    c.depth -= 1
    write_line!(c, "end")
end

function write_field!(c::Conversion, field)
    while get_head(field) in (:const, :atomic); field = field.args[1]; end
    field isa Symbol && return write_line!(c, string(make_plain_name(field), "::Any"))
    get_head(field) === :(::) && return write_line!(c, string(make_plain_name(field.args[1]), "::", write_type!(c, field.args[2])))
    if get_head(field) === :call && field.args[1] isa LibraryMacro
        add_reason!(c, get(MACRO_REASONS, field.args[1].name, :library_macro), field.args[1].name)
        return write_field!(c, field.args[end])
    end
    add_reason!(c, :other_form, "a field")
    return nothing
end

function write_constant!(c::Conversion, form::Expr, thing)
    inner = form.args[1]
    value = get_head(inner) === :(=) ? inner.args[2] : nothing
    if thing !== nothing && value isa Union{Bool, Int64, String}
        write_line!(c, string("const ", get_name(c.names, thing), " = ", write_literal!(c, value)))
    else
        add_reason!(c, :computed_constant)
        collect_locals!(c, value)
        text = needs_lines(value) ? (write_hidden!(c, value); "0 + 1") : write_value!(c, value)
        write_line!(c, string("const ", thing === nothing ? "UNKNOWN" : get_name(c.names, thing), " = ", value isa Union{Bool, Int64, String} ? "0 + 1" : text))
    end
    return nothing
end
