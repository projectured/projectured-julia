# The state of the conversion of one definition, the names of the program in Giulia,
# and the text of a type.

"""
A thing of the program or of a library: the module that defines it and its name there.
Two modules that import one function give the same thing.
"""
const Thing = Tuple{Module, Symbol}

"""
What a definition needs from the program. `count` is the count of the values of a call,
and -1 for each other use.
"""
struct Need
    thing::Thing
    count::Int
end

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
The names of the things of one program in Giulia, and what the converter asked Julia before.
`tests` has the place in the program in Julia that each test comes from, and `library` is the
library of Giulia that the program starts with. `stopping` has the functions of the program that
never give a value.
"""
struct ProgramNames
    rules::ProgramRules
    names::Dict{Thing, String}
    meanings::Dict{Thing, Meaning}
    own_modules::Dict{Module, Bool}
    tests::Dict{Thing, TestOrigin}
    library::GiuliaLibrary
    stopping::Set{Thing}
end

ProgramNames(rules::ProgramRules, library = GiuliaLibrary(), tests = Dict{Thing, TestOrigin}()) = ProgramNames(rules, Dict(), Dict(), Dict(), tests, library, Set())

is_own_thing(names::ProgramNames, thing::Thing) = is_own_module(names, thing[1])
is_own_module(names::ProgramNames, owner::Module) = get!(() -> is_own_module(names.rules, owner), names.own_modules, owner)

"Whether a global name of the program means a function that the library of Giulia has: a function that `Base` exports, with the same name."
function is_library_function(names::ProgramNames, meaning::Meaning)
    name = meaning.thing[2]
    return meaning.kind === :function && haskey(names.library.functions, string(name)) && Base.isexported(Base, name) && getglobal(Base, name) === meaning.value
end

"Whether the program gives a function of Julia a method that can take values of the types `types`."
has_own_method(names::ProgramNames, value::Function, types) =
    any(method -> is_own_module(names, method.module), Base.invokelatest(methods, value, Tuple{types...}))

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
a thing with the name of a thing in the library of Giulia.
"""
function make_program_names(rules::ProgramRules, library::GiuliaLibrary, definitions::Vector{Definition}, tests::Dict{Thing, TestOrigin})
    names = ProgramNames(rules, library, tests)
    # Julia does not know the function of a test set, so its name has a meaning before the first question.
    foreach(((thing, origin),) -> thing[2] === origin.name || (names.meanings[thing] = Meaning(:function, thing, nothing)), tests)
    things = Thing[]; seen = Set{Thing}()
    for definition in definitions
        thing = find_defined_thing(names, definition)
        thing === nothing || thing in seen || !is_own_thing(names, thing) || (push!(seen, thing); push!(things, thing))
    end
    foreach(thing -> names.names[thing] = make_plain_name(thing[2]), things)
    for make_ending in (nameof, owner -> join(filter(!=(:Main), fullname(owner)), "_"))
        counts = Dict{String, Int}()
        foreach(name -> counts[name] = get(counts, name, 0) + 1, values(names.names))
        for thing in things
            name = names.names[thing]
            counts[name] > 1 || is_reserved(names, name) || continue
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

"A name with an ending that makes it different from another one. A `!` stays the last letter."
add_ending(name::String, ending) = endswith(name, '!') ? string(chop(name), "_", ending, "!") : string(name, "_", ending)

"Whether the language or the library of Giulia has a thing with this name."
is_reserved(names::ProgramNames, name::String) = name in RESERVED_NAMES || name in names.library.names

function get_name(names::ProgramNames, thing::Thing)
    haskey(names.names, thing) && return names.names[thing]
    name = make_plain_name(thing[2])
    is_own_thing(names, thing) || return name
    # A type that a macro of a library made, such as `@enum`, has no definition. An abstract type stands for it, so its name is one of the program too.
    (is_reserved(names, name) || name in values(names.names)) && (name = add_ending(name, nameof(thing[1])))
    return names.names[thing] = name
end

function find_meaning(names::ProgramNames, owner::Module, name::Symbol)
    return get!(names.meanings, (owner, name)) do
        Base.invokelatest(isdefined, owner, name) || return Meaning(:unknown, (owner, name), nothing)
        value = Base.invokelatest(getglobal, owner, name)
        value isa Module && return Meaning(:module, (value, nameof(value)), value)
        if value isa Function
            thing = (parentmodule(value), nameof(value))
            Base.invokelatest(isdefined, thing...) && Base.invokelatest(getglobal, thing...) === value && return Meaning(:function, thing, value)
        elseif value isa Type
            plain = Base.unwrap_unionall(value)
            plain isa DataType && plain.name.wrapper === value && return Meaning(:type, (plain.name.module, plain.name.name), value)
            return Meaning(:type_value, (owner, name), value)
        end
        holder = something(Base.binding_module(owner, name), owner)
        return Meaning(isconst(owner, name) ? :constant : :global, (holder, name), value)
    end
end

"The conversion of one definition: its text for Giulia, the reasons against it, and what it needs."
mutable struct Conversion
    names::ProgramNames
    owner::Module
    locals::Dict{Symbol, String}
    type_variables::Set{Symbol}
    reasons::Dict{Reason, Int}
    needs::Set{Need}
    lines::Vector{String}
    depth::Int
    temporary_count::Int
    variable_kinds::Dict{String, Symbol}        # where the variable with each name lives
    shared_names::Set{Symbol}                   # the variables that a closure assigns
    local_functions::Set{String}
    forms::Set{Symbol}                          # the forms that an answer of Giulia asks for
end

Conversion(names::ProgramNames, owner::Module, forms = Set{Symbol}()) =
    Conversion(names, owner, Dict(), Set(), Dict(), Set(), String[], 0, 0, Dict(), Set(), Set(), forms)

add_reason!(c::Conversion, kind::Symbol, detail = "") =
    (reason = Reason(kind, string(detail)); c.reasons[reason] = get(c.reasons, reason, 0) + 1; nothing)
add_need!(c::Conversion, thing::Thing, count::Int = -1) = (push!(c.needs, Need(thing, count)); nothing)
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
    x isa Symbol && return haskey(c.locals, x) || x in c.type_variables ? nothing : find_meaning(c.names, c.owner, x)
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

mentions_name(x, names) = x isa Symbol ? x in names : x isa Expr && any(part -> mentions_name(part, names), x.args)

"The text of a type that the code names."
function write_type!(c::Conversion, x)
    if mentions_name(x, c.type_variables)
        add_reason!(c, :type_parameter)
        write_type_parts!(c, x)
        return "TypeParameter"
    end
    if mentions_name(x, keys(c.locals)) && !(x isa Expr && x.head === :.)
        add_reason!(c, :type_as_value)
        return "TypeValue"
    end
    value = try
        Base.invokelatest(Core.eval, c.owner, x)
    catch
        add_reason!(c, :type_as_value)
        return "TypeValue"
    end
    return write_type_value!(c, value)
end

function write_type_parts!(c::Conversion, x)
    get_head(x) in (:curly, :<:, :>:, :where) || return x isa Symbol && !(x in c.type_variables) || get_head(x) === :. ? (write_type!(c, x); nothing) : nothing
    foreach(part -> write_type_parts!(c, part), x.args)
end

function write_type_value!(c::Conversion, value)
    haskey(GIULIA_TYPES, value) && return GIULIA_TYPES[value]
    if value isa Union
        value === Union{} && (add_reason!(c, :library_type, "Union{}"); return "Never")
        return string("Union{", join([write_type_value!(c, part) for part in Base.uniontypes(value)], ","), "}")
    end
    value isa Core.TypeofVararg && (add_reason!(c, :variable_arguments); return "Vararg")
    value isa TypeVar && (add_reason!(c, :type_parameter); return "TypeParameter")
    value isa Type || (add_reason!(c, :other_form, "a value in the place of a type"); return "NoType")
    plain = Base.unwrap_unionall(value)
    inside = find_type_inside(plain)
    if inside !== nothing
        add_reason!(c, :type_as_argument)
        add_parameter_needs!(c, inside)
        return "Type{TypeParameter}"
    end
    (value <: Tuple || value <: NamedTuple) && return write_tuple_type!(c, value)
    plain isa DataType || (add_reason!(c, :type_parameter); return "TypeParameter")
    if value isa DataType && value <: Vector && value !== Union{}
        return string("Vector{", write_type_value!(c, eltype(value)), "}")
    end
    thing = (plain.name.module, plain.name.name)
    if value isa DataType && value <: Function && find_meaning(c.names, thing...).kind !== :type
        add_reason!(c, :function_as_value)                                # the type of one function has no name
        return "Function"
    end
    is_plain = plain.name.wrapper === value
    if is_own_thing(c.names, thing)
        add_need!(c, thing)
        is_plain && return get_name(c.names, thing)
        add_reason!(c, :type_parameter)
        return string(get_name(c.names, thing), "{TypeParameter}")
    end
    add_reason!(c, get(TYPE_REASONS, thing[2], :library_type), get_label(thing))
    is_plain || for parameter in plain.parameters
        parameter isa Type && add_parameter_needs!(c, parameter)
    end
    return string(make_plain_name(thing[2]), is_plain ? "" : "{TypeParameter}")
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
    plain isa DataType || return nothing
    thing = (plain.name.module, plain.name.name)
    is_own_thing(c.names, thing) && add_need!(c, thing)
    return nothing
end
