# The state of the conversion of one definition, the names of the program in Giulia,
# and the text of a type.

"""
What a definition needs from the program. `count` is the count of the values of a call,
`TYPE_ONLY` and `LISTED_TYPE` for a type in a place that makes no value of it, `MADE_TYPE` for the limit of a type that only the run knows, and -1 for
each other use.
"""
struct Need
    thing::Thing
    count::Int
end

"""
The `count` of a need for the definition of a type and nothing more: the type of an argument, of a field and of a result, and the
head of a struct. Such a need does not reach the methods that make a value.
"""
const TYPE_ONLY = -2

"""
The `count` of a need for a type that is a value itself and makes no value of the type: a type in a list of types, and a type that a
method gives for another type. Such a need reaches the methods for this type, such as `get_title(::Type{Box})`.
"""
const LISTED_TYPE = -3

"""
The `count` of a need for the limit of a type that only the run knows, when the method calls this type, such as `type(json)` with the argument
`type::Type{T}` and `T<:Message`. Such a call makes a value of each type below the limit that is a value in the part.
"""
const MADE_TYPE = -4

"What a global name means. `kind` is `:function`, `:type`, `:type_value`, `:constant`, `:global`, `:module` or `:unknown`."
struct Meaning
    kind::Symbol
    thing::Thing
    value::Any
end

"""
The place in the program in Julia that a test of Giulia comes from: the test function, and the
titles of the test sets around the checks, from the outermost one on. A title is `nothing`
when it is no plain text.
"""
struct TestOrigin
    name::Symbol
    titles::Vector{Union{String, Nothing}}
end

"""
What Julia finds for the values of a list from a rule. `element` is their type, or `nothing` when Julia does not know the method of the
rule. With `is_settled` the types in the code are exact, so each run finds the same type. With `is_open_for_any` they are exact but for the
type of the source, and Julia finds no exact type for the values when this source is a `Vector{Any}`. With `needs_item` the rule stands in the
closure of a call such as `map(closure, list)`, and the type of the list gives the type of the argument of the closure.
"""
struct RuleType
    element::Any
    is_settled::Bool
    is_open_for_any::Bool
    needs_item::Bool
end

RuleType(element, is_settled::Bool) = RuleType(element, is_settled, false, false)

"""
The names of the things of one program in Giulia, and what the converter asked Julia before.
`tests` has the place in the program in Julia that each test comes from, and `library` is the
library of Giulia that the program starts with. `stopping` has the functions of the program that
never give a value, and `used_stopping` those of them with a call whose value the program uses.
`property_names` has the fields of its structs that have an own `getproperty`.
`generator_methods` has the method or the constant of each list from a rule, and `rule_types` the types of the
values of those lists that the converter asked for. `foreign_tests` has the tests that can reach a
call of C. `first_values` has the arguments that make the first value of each constant that changes, and `reached_constants`
those constants for each test that can reach one. `starts` has the functions that a run of the part starts with and that are no
tests, such as the start function of a program.
`own_things` has the functions of Julia that are functions of the program in Giulia, because the program has methods of them and Giulia does not have them.
It also has each thing that the program takes from a source file of Julia.
`listed_things` has the types whose values are in the list of a list function, and the types and the functions in a table of names. It says
whether the lists and the tables keep them. A whole program keeps each of them. `text_types` has the types whose `print` only prints the
text of their own `string`.
`left_out_checks` has the checks that a macro refuses code, which the tests in Giulia do not have. `loaded_constants` has the constants of
`computed_constants` whose tables the load of the program fills. `inferred_types` has the answers of [`infer_result_type`](@ref),
`taken_calls` those of [`find_taken_calls`](@ref), and `missing_calls` the texts of [`write_missing_call!`](@ref) with their causes.
`changed_functions` has the functions and the types with a method that Julia does not have: one that the converter added, a replacement of a person, or a declaration of C in another form.
`names` has the name of each thing with a definition, and `late_names` those of the other things of the program that a text named.
"""
struct ProgramNames
    rules::ProgramRules
    names::Dict{Thing, String}
    meanings::Dict{Thing, Meaning}
    own_modules::Dict{Module, Bool}
    tests::Dict{Thing, TestOrigin}
    library::GiuliaLibrary
    stopping::Set{Thing}
    used_stopping::Set{Thing}
    used_functions::Set{Thing}                                          # the functions of the program whose value some code uses
    silent_functions::Set{Thing}                                        # those with a method that gives no value
    property_names::Set{Symbol}
    generator_methods::IdDict{Expr, Definition}
    rule_types::IdDict{Expr, RuleType}
    computed_constants::Set{Thing}
    foreign_tests::Set{Thing}
    first_values::Dict{Thing, Tuple}
    reached_constants::Dict{Thing, Vector{Thing}}
    starts::Set{Thing}
    listed_things::Dict{Thing, Bool}
    text_types::Set{Any}
    own_things::Set{Thing}
    left_out_checks::Vector{LeftOutCheck}
    type_names::Set{Thing}                                              # the constants that are a name for a type, such as `const Cell = Box{Any}`
    source_files::Dict{String, SourceFile}                              # the statements of each file with their comments, for the form of the source
    source_results::Dict{Tuple{String, Int, String}, SourceResult}      # for a statement and a converted text, the text with the form of the source
    refused_forms::Dict{Tuple{String, Int, String}, String}             # for a definition with a form that Giulia refused, the first message
    loaded_constants::Set{Thing}                                        # the constants of `computed_constants` whose tables the load of the program fills
    inferred_types::IdDict{Any, Any}                                    # for the tuple type of a function and its arguments, the type of the result in Julia
    taken_calls::IdDict{Any, Symbol}                                    # for such a tuple type, which of its calls a method of Julia takes
    missing_calls::Dict{String, String}                                 # for the text of a call that no method takes, the cause
    changed_functions::Set{Thing}                                       # those with a method that Julia does not have
    lost_things::Set{Thing}                                             # those that no definition of the text gives, so a text that needs one is refused
    late_names::Dict{Thing, String}                                     # the names of the things without a definition, such as the constructor of `IntBox = Box{<:Int}`
end

ProgramNames(rules::ProgramRules, library = GiuliaLibrary(), tests = Dict{Thing, TestOrigin}()) = ProgramNames(rules, Dict(), Dict(), Dict(), tests, library, Set(), Set(), Set(), Set(), Set(), IdDict(), IdDict(), Set(), Set(), Dict(), Dict(), Set(), Dict(), Set(), Set(), LeftOutCheck[], Set(), Dict(), Dict(), Dict(), Set(), IdDict(), IdDict(), Dict(), Set(), Set(), Dict())

"""
The tables of [`ProgramNames`](@ref) that the print of a definition fills. Each one has answers that depend on the program and not on the order of the
questions. So some tasks can print the definitions, each with its own copy of these tables, and [`join_printed_names!`](@ref) puts the copies together.
"""
const PRINTED_TABLES = (:meanings, :own_modules, :rule_types, :first_values, :listed_things, :inferred_types, :taken_calls, :missing_calls, :late_names)

"The names of the program for one task of the print: the same tables, and a copy of each one of [`PRINTED_TABLES`](@ref)."
copy_printed_names(names::ProgramNames) =
    ProgramNames((table in PRINTED_TABLES ? copy(getfield(names, table)) : getfield(names, table) for table in fieldnames(ProgramNames))...)

"Put the answers of the copy `printed` into the tables of `names`."
function join_printed_names!(names::ProgramNames, printed::ProgramNames)
    for table in PRINTED_TABLES
        table === :missing_calls ? mergewith!(min, names.missing_calls, printed.missing_calls) : merge!(getfield(names, table), getfield(printed, table))
    end
    return names
end

"""
The type that the inference of Julia finds for a call of `value` with arguments of the types `types`. A program has the same call at many places, such as
`push!(items, item)` with open types, and no method of it changes while the converter works. So Julia answers each question one time.
"""
function infer_result_type(names::ProgramNames, value, types)
    question = Tuple{Core.Typeof(value), types...}
    haskey(names.inferred_types, question) && return names.inferred_types[question]
    return names.inferred_types[question] = Base.invokelatest(Base.infer_return_type, value, Tuple{types...})
end

"Whether `thing` belongs to the program: a module of the program has it, or it is one of its `own_things`."
is_own_thing(names::ProgramNames, thing::Thing) = is_own_module(names, thing[1]) || thing in names.own_things
is_own_module(names::ProgramNames, owner::Module) = get!(() -> is_own_module(names.rules, owner), names.own_modules, owner)

"""
Whether a global name of the program means a function that the library of Giulia has: a function that `Base`, `Base.Unicode`, `Threads` or one of the packages in
`LIBRARY_PACKAGES` has, or one that `Base.CoreLogging` makes, with the same name. `Base` does not export each of them, as `Base.process_signaled`.
A function of `Core` counts when `Base` has no other one with its name, as `Core.svec`. So `Core.println` is not the function `println`.
"""
function is_library_function(names::ProgramNames, meaning::Meaning)
    name = meaning.thing[2]
    return meaning.kind === :function && haskey(names.library.functions, string(name)) &&
        (any(owner -> isdefined(owner, name) && getglobal(owner, name) === meaning.value, (Base, Base.Docs, Base.Unicode, Threads, LIBRARY_PACKAGES...)) ||
         isdefined(Core, name) && !isdefined(Base, name) && getglobal(Core, name) === meaning.value || is_function_of(meaning.value, Base.CoreLogging, name))
end

"Whether `value` is the function that the module `owner` of Julia makes with this name."
is_function_of(value, owner::Module, name::Symbol) = value isa Function && parentmodule(value) === owner && nameof(value) === name

"""
Whether the function `value` of Julia, with this name, takes methods of a program in Giulia. The
library of Giulia writes its own methods of such a function as `function Base.eachindex(…)`.
"""
takes_own_methods(names::ProgramNames, value, name::Symbol) = value in OWN_METHOD_FUNCTIONS ||
    value isa Function && (Base.isidentifier(name) || Base.isoperator(name)) && isdefined(Base, name) && getglobal(Base, name) === value &&
    any(startswith(string(name, "(")), names.library.operations)

"""
Whether the program gets a function of Julia as a function of its own, such as `parent` with a method for a type of the program.
Neither the language nor the library of Giulia has a thing with this name. As soon as the library has one, the methods go to the function of
the library, or the converter refuses them when it does not know that both functions are the same. So the two never stand side by side.

In Julia, a value of another type goes to a method of Julia. Here the function has no method for it, so its call stops. A function
is no own one when a method of Julia comes before a method of the program for some values: the call would then select another method.
"""
function is_missing_function(names::ProgramNames, meaning::Meaning)
    (; value, thing) = meaning
    meaning.kind === :function && !is_own_module(names, thing[1]) && Base.isidentifier(thing[2]) && !isempty(names.library.names) || return false
    is_known = is_reserved(names, make_plain_name(thing[2])) || value in LANGUAGE_FUNCTIONS || value in FOREIGN_ARGUMENT_FUNCTIONS || haskey(INNER_FUNCTIONS, value) ||
        haskey(FUNCTION_REASONS, thing[2]) || takes_own_methods(names, value, thing[2])
    return !is_known && !has_earlier_method(names, value)
end

"""
Whether a method of Julia of the function `value` comes before a method of the program for some values. A method for the type `Union{}` does not
count. Julia has one beside each question about a type, such as `ndims(::Type{Union{}}, rest...)`, and it only throws.
"""
function has_earlier_method(names::ProgramNames, value::Function)
    all_methods = collect(Base.invokelatest(methods, value))
    own_methods = filter(method -> is_own_module(names, method.module), all_methods)
    others = filter(method -> !(method in own_methods) && !(Type{Union{}} in Base.unwrap_unionall(method.sig).parameters), all_methods)
    return any(Base.morespecific(other.sig, own.sig) && typeintersect(other.sig, own.sig) !== Union{} for own in own_methods, other in others)
end

"Whether the library of Giulia has one type for `value`, a type of Julia with its parameters, such as `Threads.Condition`, which is `GenericCondition{ReentrantLock}`."
is_one_library_type(value) = value isa DataType && !isempty(value.parameters) && haskey(LIBRARY_TYPE_NAMES, value)

"The name of a type of Julia that the library of Giulia has too, with as many type parameters, or `nothing`."
function find_library_type(names::ProgramNames, value)
    is_one_library_type(value) && return haskey(names.library.types, LIBRARY_TYPE_NAMES[value]) ? LIBRARY_TYPE_NAMES[value] : nothing
    plain = Base.unwrap_unionall(value)
    plain isa DataType || return nothing
    is_waiting_call = is_waiting_call_type(plain)
    name = is_waiting_call ? string("Fix", plain.parameters[1]) : get(LIBRARY_TYPE_NAMES, plain.name.wrapper, nothing)
    if name === nothing
        name = is_library_module(parentmodule(plain)) && !is_own_thing(names, (parentmodule(plain), nameof(plain))) || is_test_logger(plain) ? string(nameof(plain)) : ""
    end
    return get(names.library.types, name, -1) == length(plain.parameters) - is_waiting_call ? name : nothing
end

"Whether a type is a logger of the package `Test` of Julia. The converter has one in its support files (`LogFunctions.gl`)."
is_test_logger(plain::DataType) = plain <: Base.CoreLogging.AbstractLogger && nameof(find_root_module(parentmodule(plain))) === :Test

"Whether a type is `Base.Fix1` or `Base.Fix2`. Julia writes them as `Fix{1}` and `Fix{2}`, and Giulia has a struct for each."
is_waiting_call_type(plain::DataType) = plain.name.wrapper === Base.Fix && plain.parameters[1] isa Int

"Whether `value` is the type `Channel` of Giulia. It has no type parameter, and takes each value. `Channel{Int}` of Julia throws for a value that is no `Int`."
is_open_channel(names::ProgramNames, value) = value isa Type && value !== Union{} && value <: Channel && get(names.library.types, "Channel", -1) == 0

"Whether the program gives a function of Julia a method that can take values of the types `types`."
has_own_method(names::ProgramNames, value, types) =
    any(method -> is_own_module(names, method.module), Base.invokelatest(methods, value, Tuple{types...}))

"The types of the program with a method of the function `value` of Julia for one value, such as `wait(process::LocalProcess)`."
find_own_method_types(names::ProgramNames, value::Function) = sort!(Any[Base.unwrap_unionall(method.sig).parameters[2] for method in Base.invokelatest(methods, value)
    if is_own_module(names, method.module) && method.sig isa DataType && length(method.sig.parameters) == 2]; by = string)

"""
Whether the program has a method of `getproperty` for the struct `type`. Then `object.name` calls
this method, and `name` can be another word than the name of a field.
"""
has_own_getproperty(names::ProgramNames, type::Type) = isstructtype(Base.unwrap_unionall(type)) && has_own_method(names, getproperty, (type, Symbol))

"Write down the names of the fields that an own `getproperty` of the program can read."
function collect_property_names!(names::ProgramNames)
    for method in Base.invokelatest(methods, getproperty)
        is_own_module(names, method.module) || continue
        type = Base.unwrap_unionall(Base.unwrap_unionall(method.sig).parameters[2])
        type isa DataType && isstructtype(type) && union!(names.property_names, fieldnames(type))
    end
    return nothing
end

"""
One name for Giulia, which takes ASCII letters, digits, `_` and `!` only. A name that a macro made,
such as `#9#value` or `##value#9`, loses its number, which differs from run to run.
"""
function make_plain_name(name::Symbol)
    text = replace(string(name), r"^#\d+#" => "")
    startswith(text, "##") && (text = replace(text[3:end], r"#\d+$" => ""))
    text = join(isascii(c) && (isletter(c) || isdigit(c) || c == '_' || c == '!') ? c : string("_U", string(UInt32(c), base = 16)) for c in text)
    text = replace(text, r"_U23" => "_")
    return isempty(text) || isdigit(text[1]) || all(==('_'), text) ? string("name", text) : text
end

"""
The names of all things that the definitions make. Two things with one name get the name of
their module behind it, then the names of all modules around them, and then a number. So does
a thing with the name of a thing in the library of Giulia, and one with the name of a type parameter
of any definition, because the text of this definition could not name the thing. A thing of a package
outside of the folder of the program gives way, so the program shows its own types with their names in Julia.
"""
function make_program_names(rules::ProgramRules, library::GiuliaLibrary, definitions::Vector{Definition}, tests::Dict{Thing, TestOrigin})
    names = ProgramNames(rules, library, tests)
    # Julia does not know the function of a test set, so its name has a meaning before the first question.
    foreach(((thing, origin),) -> thing[2] === origin.name || (names.meanings[thing] = Meaning(:function, thing, nothing)), tests)
    defined = [find_defined_thing(names, definition) for definition in definitions]
    union!(names.own_things, (thing for (definition, thing) in zip(definitions, defined) if is_taken_file(definition.file) && thing !== nothing))
    union!(names.own_things, filter(thing -> is_missing_function(names, find_meaning(names, thing...)), unique(filter(!isnothing, defined))))
    collect_text_types!(names, definitions)
    things = Thing[]; seen = Set{Thing}(); outer = Set{Thing}()
    for (definition, thing) in zip(definitions, defined)
        thing === nothing || startswith(definition.file, rules.root) || push!(outer, thing)
        for found in (thing, find_struct_functions(names, definition)...)
            found === nothing || found in seen || !is_own_thing(names, found) || (push!(seen, found); push!(things, found))
        end
    end
    foreach(thing -> names.names[thing] = make_plain_name(thing[2]), things)
    parameters = Set{String}()
    foreach(definition -> collect_parameter_names!(parameters, definition.form), definitions)
    for make_ending in (nameof, owner -> join(filter(!=(:Main), fullname(owner)), "_"))
        counts, own_counts = Dict{String, Int}(), Dict{String, Int}()
        for (thing, name) in names.names
            counts[name] = get(counts, name, 0) + 1
            thing in outer || (own_counts[name] = get(own_counts, name, 0) + 1)
        end
        for thing in things
            name = names.names[thing]
            (thing in outer ? counts : own_counts)[name] > 1 || is_reserved(names, name) || has_type_name(names, thing, name) || name in parameters || continue
            names.names[thing] = add_ending(make_plain_name(thing[2]), make_ending(thing[1]))
        end
    end
    # A macro can give a module many things with one name and a number that differs from run to run. They get their place in the order of the load.
    seen = Dict{String, Int}()
    for thing in things
        name = names.names[thing]
        seen[name] = get(seen, name, 0) + 1
        seen[name] == 1 || (names.names[thing] = add_ending(name, seen[name]))
    end
    allunique(values(names.names)) || error("two things of the program get one name in Giulia")
    return names
end

"Add the names of the type parameters in the code `x`: those of a `where`, of a struct, of an abstract type and of a primitive type."
function collect_parameter_names!(found::Set{String}, x)
    x isa Expr && !(x.head in (:quote, :inert)) || return nothing
    head = x.head === :struct ? x.args[2] : x.head in (:abstract, :primitive) ? x.args[1] : nothing
    get_head(head) === :<: && (head = head.args[1])
    bounds = x.head === :where || get_head(head) === :curly ? (x.head === :where ? x : head).args[2:end] : ()
    for bound in bounds
        name = split_bound(bound)[1]
        name isa Symbol && push!(found, make_plain_name(name))
    end
    foreach(part -> collect_parameter_names!(found, part), x.args)
    return nothing
end

"A name with an ending that makes it different from another one. A `!` stays the last letter."
add_ending(name::String, ending) = endswith(name, '!') ? string(chop(name), "_", ending, "!") : string(name, "_", ending)

"The names that no function of a program has in Giulia: the types of `Base`, because such a function would change the type in Julia, and the two functions that each module of Julia has."
const JULIA_TYPE_NAMES = Set{String}([(string(name) for name in Base.names(Base) if isdefined(Base, name) && getglobal(Base, name) isa Type)..., "eval", "include"])

"Whether `thing` is a function of the program with a name of [`JULIA_TYPE_NAMES`](@ref). A program can have one, because `Base` does not export each of these types."
has_type_name(names::ProgramNames, thing::Thing, name::String) = name in JULIA_TYPE_NAMES && find_meaning(names, thing...).kind === :function

"Whether the language or the library of Giulia has a thing with this name."
is_reserved(names::ProgramNames, name::String) = name in RESERVED_NAMES || name in LANGUAGE_FUNCTION_NAMES || name in names.library.names

"""
The name of `thing` in Giulia. A thing of the program without a definition, such as a type that a macro of a library made, has the name of its module at the
end. So its name depends on no other thing, and it is the same in each order of the definitions.
"""
function get_name(names::ProgramNames, thing::Thing)
    haskey(names.names, thing) && return names.names[thing]
    name = make_plain_name(thing[2])
    return is_own_thing(names, thing) ? get!(() -> add_ending(name, nameof(thing[1])), names.late_names, thing) : name
end

"The thing of the program with this name in Giulia, or `nothing`."
find_named_thing(names::ProgramNames, name::AbstractString) = @something(findfirst(==(name), names.names), findfirst(==(name), names.late_names), Some(nothing))

"Keep the name of the function `name` that the converter adds to the program after the names of its definitions, so that the print can ask whether the program has it."
function add_function_name!(names::ProgramNames, name::Symbol)
    text = make_plain_name(name)
    is_taken = is_reserved(names, text) || text in values(names.names)
    names.names[(OpenTypeModule, name)] = is_taken ? add_ending(text, nameof(OpenTypeModule)) : text
    return nothing
end

function find_meaning(names::ProgramNames, owner::Module, name::Symbol)
    return get!(names.meanings, (owner, name)) do
        Base.invokelatest(isdefined, owner, name) || return Meaning(:unknown, (owner, name), nothing)
        value = Base.invokelatest(getglobal, owner, name)
        value isa Module && return Meaning(:module, (value, nameof(value)), value)
        # The module of a session is newer than the converter, so each question about its names needs the newest state.
        holder = something(Base.invokelatest(Base.binding_module, owner, name), owner)
        if value isa Function
            thing = (parentmodule(value), nameof(value))
            Base.invokelatest(isdefined, thing...) && Base.invokelatest(getglobal, thing...) === value && return Meaning(:function, thing, value)
        elseif value isa Type
            plain = Base.unwrap_unionall(value)
            plain isa DataType && plain.name.wrapper === value && return Meaning(:type, (plain.name.module, plain.name.name), value)
            return Meaning(:type_value, (holder, name), value)
        end
        return Meaning(Base.invokelatest(isconst, owner, name) ? :constant : :global, (holder, name), value)
    end
end

"The conversion of one definition: its text for Giulia, the reasons against it, and what it needs."
mutable struct Conversion
    names::ProgramNames
    owner::Module
    code::Any                                   # the code of the whole definition
    locals::Dict{Symbol, String}
    type_variables::Dict{Symbol, TypeVar}       # the type parameters of the definition
    typed_arguments::Dict{Symbol, String}       # the text that gives a type parameter as a value
    tuple_arguments::Set{Symbol}                # the arguments that have an exact tuple type in the text
    argument_types::Dict{Symbol, Any}           # the written types of the arguments of the method
    reasons::Dict{Reason, Int}
    needs::Set{Need}
    lines::Vector{String}
    depth::Int
    temporary_count::Int
    variable_kinds::Dict{String, Symbol}        # where the variable with each name lives
    shared_names::Set{Symbol}                   # the variables that a closure assigns
    module_names::Set{String}                   # the names that the code reads from a module, as `reverse` in `Base.reverse(items)`
    late_names::IdDict{Expr, Vector{Symbol}}    # for a statement, the variables that a closure in it gives their first value
    long_choices::Base.IdSet{Expr}              # each `test ? a : b` that needs lines of its own
    local_functions::Set{String}
    hiding_names::Set{String}                   # the variables with the name of a function of the language, such as `length`
    forms::Set{Symbol}                          # the forms that an answer of Giulia asks for
    field_count::Int                            # the count of the fields that a `new` gives values
    can_leave_fields::Bool                      # whether a `new` can leave the last fields without a value
    is_silent::Bool                             # whether the method has no value, because no code uses it
end

Conversion(names::ProgramNames, owner::Module, forms = Set{Symbol}(); code = nothing) =
    Conversion(names, owner, code, Dict{Symbol, String}(), Dict{Symbol, TypeVar}(), Dict{Symbol, String}(), Set{Symbol}(), Dict{Symbol, Any}(), Dict{Reason, Int}(), Set{Need}(), String[], 0, 0,
        Dict{String, Symbol}(), Set{Symbol}(), find_module_names(owner, code), IdDict{Expr, Vector{Symbol}}(), Base.IdSet{Expr}(), Set{String}(), Set{String}(), forms, 0, false, false)

"""
The names that the code of the module `owner` reads from a module, without those of the keywords of the method, and the names of the module that
an inner scope of the method hides with a variable, as in `first(items); let first = 1; end`. A variable with such a name gets another one, because
Giulia has no module in front of a name, and a variable of an inner scope there has its name in the whole method.
"""
function find_module_names(owner::Module, code)
    # The module can stand behind another one, as in `Base.Threads`. A field of a value has a value in front of it.
    find_module(x) = x isa Module ? x : x isa Symbol ? find_inner_module(owner, x) :
        get_head(x) === :. && length(x.args) == 2 && x.args[2] isa QuoteNode && x.args[2].value isa Symbol ? find_inner_module(find_module(x.args[1]), x.args[2].value) : nothing
    names, keywords = find_hidden_names(owner, code), Set{String}()
    function visit(x)
        # A macro and a local name of a module, as in `Dates = Chart.Dates; Dates.day(date)`, give the name with its module.
        x isa GlobalRef && push!(names, string(x.name))
        x isa Expr || return nothing
        x.head === :. && length(x.args) == 2 && x.args[2] isa QuoteNode && find_module(x.args[1]) !== nothing && push!(names, string(x.args[2].value))
        foreach(visit, x.args)
    end
    visit(code)
    isempty(names) && return names
    signature = get_head(code) in (:function, :(=)) ? get_signature_call(code.args[1]) : nothing
    get_head(signature) === :call && length(signature.args) > 1 && get_head(signature.args[2]) === :parameters && union!(keywords, map(string, find_names_of_argument(signature.args[2])))
    return setdiff!(names, keywords)
end

"The module with the name `name` in the module `owner`, or `nothing`."
function find_inner_module(owner::Union{Module, Nothing}, name::Symbol)
    owner !== nothing && Base.invokelatest(isdefined, owner, name) || return nothing
    value = Base.invokelatest(getglobal, owner, name)
    return value isa Module ? value : nothing
end

add_reason!(c::Conversion, kind::Symbol, detail = "") =
    (reason = Reason(kind, string(detail)); c.reasons[reason] = get(c.reasons, reason, 0) + 1; nothing)

"Write down that the text needs `thing`. A thing that no definition of the program gives is a reason against the text."
function add_need!(c::Conversion, thing::Thing, count::Int = -1)
    push!(c.needs, Need(thing, count))
    thing in c.names.lost_things && add_reason!(c, :lost_name, get_name(c.names, thing))
    return nothing
end

"Whether the text of a type has an open part, as in `Heap{<:Any,Forward}`. Giulia has no value for such a type yet."
has_open_part(text::String) = occursin("<:", text)

"Run `write`, which writes types in a place that makes no value of them. Their needs get `count`. A function such as `f` in `typeof(f)` keeps its need."
function name_types_only!(write, c::Conversion, count::Int = TYPE_ONLY)
    needs = copy(c.needs)
    empty!(c.needs)
    result = write()
    is_type(thing) = find_meaning(c.names, thing...).kind in (:type, :type_value)
    union!(needs, [need.count == -1 && is_type(need.thing) ? Need(need.thing, count) : need for need in c.needs])
    union!(empty!(c.needs), needs)
    return result
end

write_line!(c::Conversion, text) = (push!(c.lines, string("    "^c.depth, text)); nothing)
make_temporary!(c::Conversion) = string("temporary_", c.temporary_count += 1)

"A new variable for code that the converter makes."
make_variable!(c::Conversion) = (name = gensym("temporary"); c.locals[name] = make_temporary!(c); name)

"The name of a thing of a library in the report. A thing of `Base` or `Core` has no module in front."
get_label(thing::Thing) = find_root_module(thing[1]) in (Base, Core) ? string(thing[2]) : string(thing[1], ".", thing[2])

"""
What the global name in `x` means, or `nothing` when `x` is no global name. `x` is a
name, a `GlobalRef`, or a path such as `Base.length`.
"""
function find_global(c::Conversion, x)
    x isa GlobalRef && return find_meaning(c.names, x.mod, x.name)
    x isa Symbol && return haskey(c.locals, x) || haskey(c.type_variables, x) ? nothing : find_meaning(c.names, c.owner, x)
    if get_head(x) === :. && length(x.args) == 2 && x.args[2] isa QuoteNode && x.args[2].value isa Symbol
        holder = x.args[1] isa Module ? Meaning(:module, (x.args[1], nameof(x.args[1])), x.args[1]) : find_global(c, x.args[1])
        holder !== nothing && holder.kind === :module && return find_meaning(c.names, holder.value, x.args[2].value)
    end
    x isa Function && return find_meaning(c.names, parentmodule(x), nameof(x))
    if x isa Type
        plain = Base.unwrap_unionall(x)
        return plain isa DataType && plain.name.wrapper === x ? Meaning(:type, (plain.name.module, plain.name.name), x) : Meaning(:type_value, (Main, :Type), x)
    end
    return nothing
end

"Whether the code `x` in a method of `owner` names the function `value`."
is_function_named(names::ProgramNames, owner::Module, x, value::Function) = get_macro_name(x) === nameof(value) && has_meaning(Conversion(names, owner), x, value)

"Whether `test` is true for a piece of code or for a part of it."
has_part(test, x) = test(x) || x isa Expr && any(part -> has_part(test, part), x.args)

mentions_name(x, names) = x isa Symbol ? x in names : x isa Expr && any(part -> mentions_name(part, names), x.args)

"The count of the places of the name `name` in the code `x`."
count_name(x, name::Symbol) = x === name ? 1 : x isa Expr ? sum(part -> count_name(part, name), x.args; init = 0) : 0

"The text of a type that the code names."
function write_type!(c::Conversion, x)
    named = write_named_type!(c, x)
    named === nothing || return named
    value = mentions_name(x, keys(c.locals)) && !(x isa Expr && x.head === :.) ? nothing : compute_type(c, x)
    value === nothing || return write_type_value!(c, value)
    open_type = write_open_type!(c, x)
    open_type === nothing || return open_type
    add_reason!(c, :type_as_value)
    return "TypeValue"
end

"""
The text of the type `x` with the names that the source has for a type, such as `Vector{Cell}` for `const Cell = Box{Any}`, and with the parts of a union in the
order of the source. It is `nothing` for each other type, and for one that Giulia has in another way.
"""
function write_named_type!(c::Conversion, x)
    OLDER_FORMS in c.forms && return nothing
    named = write_type_name!(c, x)
    named === nothing || return named
    get_head(x) === :curly && has_kept_name(c, x) || return nothing
    is_open_address(c, x) && return "Ptr{Cvoid}"
    head, parts = x.args[1], x.args[2:end]
    type = compute_type(c, x)
    is_tuple = has_meaning(c, head, NTuple) && length(parts) == 2 && parts[1] isa Int && type isa DataType
    is_tuple && return string("NTuple{", parts[1], ",", write_type!(c, parts[2]), "}")
    type isa Type && all(part -> part isa Symbol || part isa GlobalRef || get_head(part) in (:curly, :., :<:), parts) || return nothing
    if has_meaning(c, head, Union)
        type isa Union && !any(part -> has_missing_reason(c, part), Base.uniontypes(type)) || return nothing
        return string("Union{", join((write_type!(c, part) for part in parts), ","), "}")
    end
    has_meaning(c, head, Type) && return length(parts) == 1 ? string("Type{", get_head(parts[1]) === :<: ? "<:" : "", write_type!(c, get_head(parts[1]) === :<: ? only(parts[1].args) : parts[1]), "}") : nothing
    name = find_type_name(c, head)
    is_plain = name === nothing && find_head_name(c, type) !== nothing && (has_meaning(c, head, Vector) || has_meaning(c, head, AbstractVector) ? 1 : count_needed_parameters(type)) == length(parts)
    name === nothing && !is_plain && !(type <: Tuple) && return nothing
    name === nothing || add_need!(c, name)
    head_text = name !== nothing ? get_name(c.names, name) : type <: Tuple ? "Tuple" : find_head_name(c, type)
    texts = [get_head(part) === :<: ? string("<:", write_type!(c, only(part.args))) : write_type!(c, part) for part in parts]
    return string(head_text, "{", join(texts, ","), "}")
end

"Whether the code `x` is `Ptr{Cvoid}`. Giulia has the name `Cvoid` only there."
is_open_address(c::Conversion, x) = get_head(x) === :curly && length(x.args) == 2 && has_meaning(c, x.args[1], Ptr) &&
    (x.args[2] === :Cvoid || x.args[2] isa GlobalRef && x.args[2].name === :Cvoid) && has_meaning(c, x.args[2], Cvoid)

"Whether the code `x` of a type has a name for a type in it, a union, whose parts have the order of the source, or a tuple such as `NTuple{4,Int}`."
has_kept_name(c::Conversion, x) = is_open_address(c, x) || find_type_name(c, x) !== nothing || find_second_name(c, x) !== nothing || get_head(x) in (:curly, :<:) && (has_meaning(c, x.args[1], Union) || has_meaning(c, x.args[1], NTuple) || any(part -> has_kept_name(c, part), x.args))

"The constant of the program that the code `x` names, when it is a name for a type, or `nothing`."
function find_type_name(c::Conversion, x)
    meaning = OLDER_FORMS in c.forms ? nothing : find_global(c, x)
    meaning !== nothing && meaning.kind in (:type, :type_value) || return nothing
    if get_head(x) === :.
        owner, name = x.args[1] isa Module ? x.args[1] : find_global(c, x.args[1]).value, x.args[2].value
    else
        owner, name = x isa Symbol ? (c.owner, x) : x isa GlobalRef ? (x.mod, x.name) : return nothing
    end
    thing = (something(Base.invokelatest(Base.binding_module, owner, name), owner), name)
    return thing in c.names.type_names ? thing : nothing
end

"The second names of Julia for a type, most of them from C, which are words of Giulia too."
const SECOND_TYPE_NAMES = Set([:UInt, :Cint, :Cuint, :Cshort, :Cushort, :Clong, :Culong, :Clonglong, :Culonglong, :Cchar, :Cuchar, :Csize_t, :Cssize_t, :Cfloat, :Cdouble])

"The second name of Julia for a type, such as `Cint` and `UInt`, when the code `x` has it, or `nothing`."
function find_second_name(c::Conversion, x)
    name = x isa GlobalRef ? x.name : x
    name isa Symbol && !(OLDER_FORMS in c.forms) && name in SECOND_TYPE_NAMES || return nothing
    meaning = find_global(c, x)
    return meaning !== nothing && meaning.value === getfield(Base, name) ? string(name) : nothing
end

"The text of the code `x` when it is a name for a type in the program or a second name of Julia, or `nothing`."
function write_type_name!(c::Conversion, x)
    second = find_second_name(c, x)
    second === nothing || return second
    thing = find_type_name(c, x)
    thing === nothing && return nothing
    add_need!(c, thing)
    return get_name(c.names, thing)
end

"The name in Giulia of the type `type` without its braces, for a type of the program, a list and a type of the library, or `nothing` for another type."
function find_head_name(c::Conversion, type)
    plain = Base.unwrap_unionall(type)
    plain isa DataType && !(plain <: Union{Tuple, NamedTuple, Type, Val, MIME, Function}) && !has_other_dimensions(plain) || return nothing
    list_name, thing = find_list_name(plain), (plain.name.module, plain.name.name)
    list_name === nothing || return list_name
    find_library_type(c.names, type) === nothing || return find_library_type(c.names, type)
    is_own_thing(c.names, thing) || return nothing
    add_need!(c, thing)
    return get_name(c.names, thing)
end

"""
The type that the code `x` names, or `nothing` when Julia can not compute it. A
type parameter stands for its type variable in the value.
"""
function compute_type(c::Conversion, x)
    # A type parameter is no type yet, and `eltype(T)` gives `Any` for it.
    has_part(part -> get_head(part) === :call && mentions_name(part, keys(c.type_variables)), x) && return nothing
    bindings = Any[]
    for (name, variable) in c.type_variables
        mentions_name(x, (name,)) && push!(bindings, Expr(:(=), name, variable))
    end
    code = isempty(bindings) ? x : Expr(:let, Expr(:block, bindings...), x)
    return try
        Base.invokelatest(Core.eval, c.owner, code)
    catch
        nothing
    end
end

function write_type_value!(c::Conversion, value)
    haskey(GIULIA_TYPES, value) && return GIULIA_TYPES[value]
    is_address_type(value) && return write_address_type!(c, value)
    is_foreign_enumeration(value) && return GIULIA_TYPES[get_number_type(value)]
    is_open_channel(c.names, value) && return "Channel"
    library_name = find_library_type(c.names, value)
    library_name === nothing || !isempty(Base.unwrap_unionall(value).parameters) && !is_one_library_type(value) || return library_name
    value === Union{} && return "Union{}"                          # it lies below each type, so it stands before the other tests
    if value isa Union
        kept = any(part -> has_missing_reason(c, part), Base.uniontypes(value)) ? value : leave_out_missing_types(c, value)
        kept isa Union || return write_type_value!(c, kept)
        return string("Union{", join([write_type_value!(c, part) for part in Base.uniontypes(kept)], ","), "}")
    end
    value === NoValue && return "Never"
    if value isa Core.TypeofVararg
        parts = [isdefined(value, part) ? write_type_part!(c, getfield(value, part), TypeVar[]) : nothing for part in (:T, :N)]
        return parts[1] === nothing ? "Vararg" : string("Vararg{", join(filter(!isnothing, parts), ","), "}")
    end
    value isa TypeVar && return write_type_variable!(c, value)
    value isa Type || (add_reason!(c, :other_form, "a value in the place of a type"); return "NoType")
    plain = Base.unwrap_unionall(value)
    inside = find_type_inside(plain)
    if inside !== nothing
        return string("Type{", write_type_part!(c, inside, find_own_variables(value)), "}")
    end
    (value <: Tuple || value <: NamedTuple) && return write_tuple_type!(c, value)
    plain isa DataType && plain.name.wrapper in (Val, MIME) && return write_selector_type!(c, only(plain.parameters), find_own_variables(value))
    plain isa Union && return write_type_value!(c, split_open_union(value))
    is_closure_type(plain) && return "Function"
    thing = (plain.name.module, plain.name.name)
    if value isa DataType && value <: Function && (is_function_type(value) || find_meaning(c.names, thing...).kind !== :type)
        named = is_function_type(value) ? (parentmodule(value.instance), nameof(value.instance)) : nothing
        named === nothing && (add_reason!(c, :function_type); return string("typeof(", make_plain_name(thing[2]), ")"))
        is_own_thing(c.names, named) || return string("typeof(", get(GIULIA_FUNCTIONS, value.instance, Base.isoperator(named[2]) ? string(named[2]) : make_plain_name(named[2])), ")")
        add_need!(c, named)
        return string("typeof(", get_name(c.names, named), ")")
    end
    if plain.name.wrapper === Array && plain.parameters[2] === 2 && has_matrix_form(c)
        part = write_type_part!(c, plain.parameters[1], find_own_variables(value))
        return part == "<:Any" ? "Matrix" : string("Matrix{", part, "}")
    end
    # An own type of the program can stand below an array type with another number of dimensions than a list has.
    if has_other_dimensions(plain)
        part, dimensions = write_type_part!(c, plain.parameters[1], find_own_variables(value)), plain.parameters[2]
        is_matrix = dimensions == 2 && !(OLDER_FORMS in c.forms)
        return is_matrix ? string("AbstractMatrix", part == "<:Any" ? "" : string("{", part, "}")) : string("AbstractArray{", part, ",", dimensions, "}")
    end
    is_plain = plain.name.wrapper === value
    list_name = find_list_name(plain, find_own_variables(value))
    if is_own_thing(c.names, thing) && value isa UnionAll
        value = leave_out_declared_limits(value)
        plain = Base.unwrap_unionall(value)
    end
    if list_name !== nothing || library_name !== nothing || is_own_thing(c.names, thing)
        list_name === nothing && library_name === nothing && add_need!(c, thing)
        name = list_name !== nothing ? list_name : something(library_name, get_name(c.names, thing))
        is_plain && return name
        own = find_own_variables(value)
        needed = plain.parameters[(is_waiting_call_type(plain) ? 2 : 1):(list_name !== nothing ? 1 : count_needed_parameters(value))]
        parts = [write_type_part!(c, part, own) for part in needed]
        return isempty(parts) || parts == ["<:Any"] ? name : string(name, "{", join(parts, ","), "}")
    end
    add_reason!(c, get(TYPE_REASONS, thing[2], :library_type), describe_library_type(plain, thing))
    is_plain || for parameter in plain.parameters
        parameter isa Type && add_parameter_needs!(c, parameter)
    end
    return string(make_plain_name(thing[2]), is_plain ? "" : "{Any}")
end

"""
The name in Giulia of a type of lists, or `nothing` for another type and for one with more dimensions than one. `own` has the type variables that the
type itself has in front. The type `AbstractArray{T}` has the count of its dimensions there, so it takes a list with one dimension too, and `Array{T}` also.
"""
function find_list_name(plain::DataType, own = TypeVar[])
    wrapper = plain.name.wrapper
    wrapper === Array || wrapper === AbstractArray || return nothing
    dimensions = plain.parameters[2]
    dimensions === 1 && return wrapper === Array ? "Vector" : "AbstractVector"
    return dimensions in own ? (wrapper === Array ? "Array" : "AbstractArray") : nothing
end

"The name of a type of Julia in a reason. A type of lists keeps its reason only for its dimensions, so the reason names them."
function describe_library_type(plain::DataType, thing::Thing)
    plain.name.wrapper in (Array, AbstractArray) || return get_label(thing)
    dimensions = plain.parameters[2]
    return string(get_label(thing), dimensions isa Int ? string(" with ", dimensions, " dimensions") : " with a type parameter for the count of its dimensions")
end

"Whether the text can have a matrix, such as `Matrix{Cell}(undef, 0, 0)`. The library of Giulia has the group with the matrices when it joins rows."
has_matrix_form(c::Conversion) = !(OLDER_FORMS in c.forms) && "_join_rows" in c.names.library.language_names

"Whether a type is an abstract array with a fixed number of dimensions that is not 1, as `AbstractArray{T,0}` and `AbstractMatrix{T}`."
has_other_dimensions(plain::DataType) = plain.name.wrapper === AbstractArray && plain.parameters[2] isa Int && plain.parameters[2] !== 1

"Whether a type is the type of one function, such as `typeof(sum)`. Julia gives it a name with a `#`."
is_function_type(type::DataType) = type <: Function && Base.issingletontype(type) && type.name.name === Symbol("#", nameof(type.instance))

"The type variables that the type itself has in front, as `T` in `Vector{T} where T`."
find_own_variables(value) = (found = TypeVar[]; while value isa UnionAll; push!(found, value.var); value = value.body; end; found)

"""
The count of the types in braces that the text of a type needs. Those behind them have only the
limits of the declaration: `Slot{Int,<:Item}` is `Slot{Int}` when it says `struct Slot{K,V<:Item}`.
"""
function count_needed_parameters(value)
    plain = Base.unwrap_unionall(value)
    wrapper = plain.name.wrapper; own = find_own_variables(value); count = length(plain.parameters)
    # Only a type variable that `value` has in front can come from the declaration, so the text needs each other type and all types before it.
    first_count = count
    while first_count > 0 && plain.parameters[first_count] isa TypeVar && plain.parameters[first_count] in own
        first_count -= 1
    end
    for needed in first_count:count-1
        foldr(UnionAll, own; init = needed == 0 ? wrapper : wrapper{plain.parameters[1:needed]...}) == value && return needed
    end
    return count
end

"""
The union `value` whose parts share a type variable, with parts that stand alone. `Union{Nothing, Box{T}} where T` has the same values as
`Union{Nothing, Box}`, and `Union{Nothing, <:Item}` those of `Union{Nothing, Item}`. `Tuple{Vararg{T}} where T` takes only tuples whose values have one type. In `Union{Tuple{Vararg{T}}, Vector{T}} where T`
it takes each tuple, and Julia says that this union is equal to `Union{Tuple, Vector}`.
"""
function split_open_union(value::UnionAll)
    # No closure takes `value` here. Its type would name the value, and Julia can then use an equal union that has another type variable.
    parts = Any[]; wide = Any[]
    for part in Base.uniontypes(Base.unwrap_unionall(value))
        push!(parts, Base.rewrap_unionall(part, value))
        push!(wide, last(parts) isa Type && last(parts) <: Tuple ? Tuple : last(parts))      # a type parameter of the method is no type yet
    end
    return Union{wide...} == value ? Union{wide...} : Union{parts...}
end

"""
The type `value` of the program without a limit in its braces that another type of the braces only repeats. With `struct Pairs{K,L<:AbstractVector{K}}`,
the type `Pairs{K,<:Vector{K}} where K` is `Pairs{K,<:Vector}`, because the struct has no value whose list has another type of items. A limit
stays when the declaration of the struct does not give it back. The last limits that say no more than the declaration stay too, because
the text of the type does not have them.
"""
function leave_out_declared_limits(value::UnionAll)
    plain = Base.unwrap_unionall(value)
    variables = find_own_variables(value); declared = Base.unwrap_unionall(plain.name.wrapper).parameters
    old_parts = plain.parameters; parts = collect(Any, old_parts); has_later = false
    # Julia can not compare a type such as `Dict{K}` with a type variable, so the question for `TypeVar` stands first.
    for place in reverse(eachindex(parts))
        part = parts[place]
        others = part isa TypeVar && part in variables ? [other for other in eachindex(parts) if old_parts[other] isa TypeVar && old_parts[other] in variables && Base.has_typevar(part.ub, old_parts[other])] : Int[]
        # A stand-in for a type of the braces has no limit, so it can not take the place of a type that has one.
        if isempty(others) || !all(other -> old_parts[other].ub === Any && declared[other].ub === Any, others)
            has_later |= !(part isa TypeVar && part.ub == declared[place].ub)
            continue
        end
        fill_in(limit, names) = foldl((type, other) -> Base.has_typevar(type, names[other]) ? UnionAll(names[other], type){AnyParameter{other}} : type, others; init = limit)
        limit, given = fill_in(declared[place].ub, declared), fill_in(part.ub, old_parts)
        wide = limit == given ? Any : foldl((type, other) -> UnionAll(old_parts[other], type), others; init = part.ub)
        has_later |= limit != given
        has_later && typeintersect(wide, limit) == given || continue
        parts[place] = TypeVar(part.name, wide)
        variables[findfirst(==(part), variables)] = parts[place]
    end
    return all(place -> parts[place] === old_parts[place], eachindex(parts)) ? value : foldr(UnionAll, variables; init = plain.name.wrapper{parts...})
end

"Whether the braces of a type of the program have a limit, as in `Box{<:Item,Int}`, and not only types."
function has_open_braces(value::Type)
    value isa UnionAll || return false
    own = find_own_variables(value)
    # A part can be a value of a package, whose `==` takes no type variable.
    return any(part -> any(variable -> variable === part, own), Base.unwrap_unionall(value).parameters[1:count_needed_parameters(value)])
end

"""
The name of the function that stands for the constructor of the type `value`, or `nothing` when the
constructor has the name of its type. In Giulia, a method can not have a limit in its braces, and the program must have a constant with this type.
"""
function find_constructor_name(names::ProgramNames, value)
    plain = value isa Type ? Base.unwrap_unionall(value) : nothing
    plain isa DataType && is_own_thing(names, (plain.name.module, plain.name.name)) && !isabstracttype(plain) && has_open_braces(value) || return nothing
    owner = plain.name.module
    is_constant(found) = Base.invokelatest(isdefined, owner, found) && isconst(owner, found) && Base.invokelatest(getglobal, owner, found) === value
    found = filter!(is_constant, Base.invokelatest(Base.names, owner; all = true))
    return isempty(found) ? nothing : get_name(names, (owner, Symbol("make_", first(sort!(found)))))
end

"A type before the arguments of a call or of a method. Giulia takes no limit in its braces there."
function write_called_type!(c::Conversion, value)
    value isa Type || (add_reason!(c, :type_as_value); return "TypeValue")
    plain = Base.unwrap_unionall(value)
    plain isa DataType && is_own_thing(c.names, (plain.name.module, plain.name.name)) && has_open_braces(value) && add_reason!(c, :type_parameter)
    return write_type_value!(c, value)
end

"A type in braces. A type variable of the type itself is a limit there, such as `<:Item`."
function write_type_part!(c::Conversion, part, own::Vector{TypeVar})
    if part isa TypeVar && part in own
        part.lb === Union{} || add_reason!(c, :type_parameter)
        return string("<:", write_type_value!(c, part.ub))
    end
    part isa Union{Type, TypeVar} || return (add_reason!(c, :value_parameter); "Any")
    # A variable of the type itself stands deeper, as in `Vector{Box{T}} where T`.
    part isa Type && any(variable -> Base.has_typevar(part, variable), own) && add_reason!(c, :type_parameter)
    return write_type_value!(c, part)
end

"""
The type `Val{part}` of an argument, where `part` is a symbol, a number, a `Bool` or a type parameter of the method. A `MIME{part}` gets
this text too, because Giulia has no other type with a value in its braces.
"""
function write_selector_type!(c::Conversion, part, own::Vector{TypeVar})
    part in own && return "Val"
    part isa TypeVar && return string("Val{", write_type_variable!(c, part), "}")
    part isa Union{Symbol, Int, Bool} || (add_reason!(c, :value_parameter); return "Val")
    return string("Val{", write_value!(c, part isa Symbol ? QuoteNode(part) : part), "}")
end

"The name of a type parameter of the definition."
function write_type_variable!(c::Conversion, variable::TypeVar)
    name = findfirst(==(variable), c.type_variables)
    name === nothing || return make_plain_name(name)
    add_reason!(c, :type_parameter)
    return "Any"
end

"""
The `T` of a type `Type{T}`, which can be a variable, or `nothing` for each other type. Since
Julia 1.14, such a type is no `DataType`, and it has `T` as a field.
"""
function find_type_inside(type)
    plain = Base.unwrap_unionall(type)
    plain isa DataType && return plain.name.wrapper === Type ? plain.parameters[1] : nothing
    return plain isa Type && !(plain isa Union) && hasproperty(plain, :T) ? plain.T : nothing
end

function add_parameter_needs!(c::Conversion, value)
    value isa TypeVar && return add_parameter_needs!(c, value.ub)
    plain = Base.unwrap_unionall(value)
    inside = find_type_inside(plain)
    inside === nothing || return add_parameter_needs!(c, inside)
    plain isa Union && return foreach(part -> add_parameter_needs!(c, part), Base.uniontypes(plain))
    plain isa DataType && !is_foreign_enumeration(plain) || return nothing
    thing = (plain.name.module, plain.name.name)
    is_own_thing(c.names, thing) && add_need!(c, thing)
    return nothing
end
