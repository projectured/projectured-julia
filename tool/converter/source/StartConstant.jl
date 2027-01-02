# The constants with a list or a table that the program changes, or with a cell. Nothing can change the value of a
# constant in Giulia, and a read of a cell in a computation writes into the cell. So a constant that the rules name in
# `start_constants` becomes a function without arguments, and a scoped value beside this function holds the value:
#
#     const NAMES_AT_START = ScopedValue{Union{Nothing,NameList}}(nothing)
#
# `NAMES()` gives this value, and computes a new one when there is none. Each test that can reach the constant runs in
# `with(NAMES_AT_START => NAMES()) do`, as for the constants of `ChangingConstant.jl`. The start function of a
# program does the same. Each test starts with a new value, so it does not see what a test before it wrote. A change in
# a run without this `with` changes a value that nothing keeps.

"The name of the scoped value that holds the value of the constant `name`."
get_start_name(name::Symbol) = Symbol(name, "_AT_START")

"""
The constant `name` of `owner`, for `start_constants` of the rules. It gives the module the scoped value, so the
converter finds a value for this name as for each other name.
"""
function make_start_constant(owner::Module, name::Symbol)
    start_name = get_start_name(name)
    type = typeof(getglobal(owner, name))
    type <: Vector && has_only_names(eltype(type)) && (type = Vector{NamedTuple})
    type <: SubArray && (type = Any)                    # the type of a view in Giulia has other parts in its braces
    isdefined(owner, start_name) || Core.eval(owner, Expr(:const, Expr(:(=), start_name, ScopedValue{Union{Nothing, type}}(nothing))))
    return (owner, name)
end

"""
The constants of a package for `start_constants` of the rules: each one whose code makes a new value with the same content as the value of the load, such as an empty
list, a table or a lock. A constant that each computation makes equal, or that has a value of `fixed_types`, is a constant of Giulia and needs no start. The
lines of `__init__` that name the constant count too. A line of `report` says each constant that is left out, because the start would give it another value than the
load: only other code of the package fills it, its code leaves its memory open, or it has a part that is a value of another constant. Giulia then refuses what needs it. A function that `__init__` calls
can also change a constant. The rule sees this only when the content is another one in this process.

A constant with a text for this package in the folder `library` needs no start, because this text is its value in Giulia. `second` is the second Julia of
the conversion, for the loops of the package. Without it, the read has its own.
"""
function make_package_constants(package::Module, entry::String = normpath(pathof(package)); fixed_types::Vector{Type} = Type[], known = [], report::IO = stdout, second = nothing)
    rules = ProgramRules(string(nameof(package)), "/", [package], [entry], dirname; build_macros = [Symbol("@setup_workload"), Symbol("@compile_workload")])
    reader = second === nothing ? read_program_definitions(rules) : read_program_definitions(rules, second; keeps_second = true)
    definitions = reader.definitions
    found = Tuple{Module, Symbol}[]
    file = joinpath(PACKAGE_REPLACEMENT_FOLDER, string(nameof(package), ".gl"))
    written = Set(replacement.definition for replacement in read_replacements(isfile(file) ? [file] : String[]))
    for definition in definitions
        name = find_constant_name(definition)
        (name === nothing || (definition.owner, name) in known || string(join(filter(!=(:Main), fullname(definition.owner)), '.'), '.', name) in written || !Base.invokelatest(isdefined, definition.owner, name)) && continue
        value = Base.invokelatest(getglobal, definition.owner, name); code = find_constant_value(definition.written)
        (is_plain_constant(code) || is_plain_constant(value) || is_plain_tuple(value) || value isa Union{ScopedValue, Type, Function, Module, Enum, SIZED_NUMBERS, Nothing, Symbol}) && continue
        has_same_value_again(definition, value, fixed_types, false) && continue
        lines = find_load_lines(definitions, definition)
        reason = lines === nothing ? "`__init__` changes it with a variable of its own" : isempty(lines) && has_open_memory(code, value) ? "its code leaves the content of its memory open" :
            find_start_fault(add_load_lines(definition, lines), value)
        reason === nothing ? push!(found, make_start_constant(definition.owner, name)) : println(report, "the start can not make the constant ", join(fullname(definition.owner), '.'), '.', name, ": ", reason)
    end
    return found
end

"The name of a constant with one name, such as `const NAMES = …`, or `nothing`."
function find_constant_name(definition::Definition)
    form = definition.kind === :constant ? definition.written.args[1] : nothing
    return get_head(form) === :(=) && form.args[1] isa Symbol ? form.args[1] : nothing
end

"""
Whether `code` makes `value` with memory that it does not fill, such as `Vector{Int}(undef, 3)` and `Ref{Int}()`. Two such values are equal only by chance, so no
comparison can show whether other code of the package filled it.
"""
function has_open_memory(code, value)
    get_head(code) === :call || return false
    is_open = value isa Array ? :undef in code.args && !isempty(value) : value isa Base.RefValue && length(code.args) == 1
    return is_open && isbitstype(eltype(value))
end

"Why a start can not make the value that the constant has after the load of the package, or `nothing`."
function find_start_fault(definition::Definition, value)
    again = try
        Base.invokelatest(Core.eval(definition.owner, Expr(:function, Expr(:tuple), Expr(:block, find_constant_value(definition.written)))))
    catch problem
        return string("its code throws a ", typeof(problem))
    end
    typeof(again) === typeof(value) || return string("its code gives a ", typeof(again), ", and the load a ", typeof(value))
    return has_same_start(again, value, IdDict()) ? nothing : "its code gives another content than the load, or a part of another constant"
end

"""
Whether the new value `value` has the same content as `other`, which the load made, and no part of it can change together with another value of the program.
`seen` has the pairs that the question is open for, because a value can hold itself.
"""
function has_same_start(value, other, seen::IdDict)
    value isa Union{Regex, AbstractString} && return typeof(value) === typeof(other) && value == other
    value === other && return !ismutable(value) || value isa Union{Symbol, Module, Type, Core.TypeName}
    haskey(seen, value) && return seen[value] === other
    typeof(value) === typeof(other) || return false
    value isa Union{ReentrantLock, Threads.SpinLock} && return !islocked(value) && !islocked(other)          # a lock has room without a meaning between its parts
    ismutable(value) && (seen[value] = other)
    has_same_parts(parts, others) = length(parts) == length(others) && all(((part, second),) -> has_same_start(part, second, seen), zip(parts, others))
    value isa AbstractDict && return length(value) == length(other) && all(((key, part),) -> haskey(other, key) && has_same_start(part, other[key], seen), pairs(value))
    value isa AbstractSet && return value == other
    value isa Array && return size(value) == size(other) && all(eachindex(value)) do place
        isassigned(value, place) == isassigned(other, place) && (!isassigned(value, place) || has_same_start(value[place], other[place], seen))
    end
    value isa Tuple && return has_same_parts(value, other)
    return fieldcount(typeof(value)) > 0 && all(1:fieldcount(typeof(value))) do index
        isdefined(value, index) == isdefined(other, index) && (!isdefined(value, index) || has_same_start(getfield(value, index), getfield(other, index), seen))
    end
end

"""
The lines of the function `__init__` beside the constant that name it, such as `NAME[] = value`. The load of a package runs this function, and a program of Giulia
does not. The result is `nothing` when such a line needs a variable of the function or ends it, because the line then has no meaning outside.
"""
function find_load_lines(definitions::Vector{Definition}, constant::Definition)
    name = find_constant_name(constant)
    for definition in definitions
        definition.owner === constant.owner && definition.kind === :method && get_head(definition.form) in (:function, :(=)) && definition.form.args[1] == :(__init__()) || continue
        body = definition.form.args[2]
        lines = filter(line -> line isa Expr, get_head(body) === :block ? body.args : Any[body])
        writes_another(line) = line.head === :(=) && get_head(line.args[1]) === :ref && line.args[1].args[1] !== name
        taken = filter(line -> mentions_name(line, (name,)) && !writes_another(line), lines)
        variables = Symbol[line.args[1] for line in lines if line.head === :(=) && line.args[1] isa Symbol]
        return any(line -> mentions_name(line, variables) || has_part(part -> get_head(part) === :return, line), taken) ? nothing : taken
    end
    return Expr[]
end

"The constant whose code also runs the lines `lines` of the load, with its value in the place of its name."
function add_load_lines(definition::Definition, lines)
    isempty(lines) && return definition
    name = find_constant_name(definition)
    give_value(part) = part === name ? :value_of_load : part isa Expr ? Expr(part.head, map(give_value, part.args)...) : part
    add_lines(form) = Expr(:const, Expr(:(=), name, Expr(:block, :(value_of_load = $(form.args[1].args[2])), map(give_value, lines)..., :value_of_load)))
    return Definition(definition.kind, definition.owner, definition.file, definition.line, add_lines(definition.written), add_lines(definition.form), definition.macro_name)
end

"Give each constant of `start_constants` the lines of `__init__` that name it, because no program of Giulia runs this function."
function add_load_lines!(rules::ProgramRules, definitions::Vector{Definition})
    isempty(rules.start_constants) && return nothing
    for (index, definition) in enumerate(definitions)
        name = find_constant_name(definition)
        name !== nothing && (definition.owner, name) in rules.start_constants && (definitions[index] = add_load_lines(definition, something(find_load_lines(definitions, definition), [])))
    end
    return nothing
end

"Whether `type` says only the names of the parts of a tuple, as `NamedTuple{(:a, :b)}`. Giulia has no text for such a type."
has_only_names(type) = type <: NamedTuple && !isa(type, DataType)

"The definitions of the scoped values, one for each constant that the rules name."
function make_start_definitions(rules::ProgramRules, definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :constant && get_head(definition.form.args[1]) === :(=) || continue
        name = definition.form.args[1].args[1]
        name isa Symbol && (definition.owner, name) in rules.start_constants || continue
        form = Expr(:const, Expr(:(=), get_start_name(name), nothing))
        push!(made, Definition(:constant, definition.owner, definition.file, definition.line, form, form, ADDED))
    end
    return made
end

"The code `value` of a constant. For a constant that the start computes, the code reads the scoped value first."
function add_start_read(names::ProgramNames, thing::Thing, value)
    thing in names.rules.start_constants || return value
    return Expr(:block, :(value_at_start = $(get_start_name(thing[2]))[]), :(value_at_start === nothing || return value_at_start), value)
end

"The scoped values of the constants that the start computes, each with its constant."
list_start_values(names::ProgramNames) = Dict{Thing, Thing}((thing[1], get_start_name(thing[2])) => thing for thing in names.rules.start_constants)
