# The constants with a computed value, such as `const BLUE = make_color(0, 0, 255)`. A program of Giulia computes
# such a value at its first use, one time in each process, and nothing can change it. So such a constant stays a
# constant when each computation gives the same value. A constant of `start_constants` becomes a function without
# arguments, as `StartConstant.jl` says.

"The numbers whose text in Giulia has the name of their type. A constant with such a number has the value of the load when Julia can not prove that each computation gives it."
const SIZED_NUMBERS = Union{Int8, Int16, Int32, UInt8, UInt16, UInt32, UInt64, Float32}

"""
Write down the constants whose value the program computes. The places of the definitions
in `replaced` have a text that a person wrote, and stay as they are.
"""
function find_computed_constants!(names::ProgramNames, definitions::Vector{Definition}, replaced)
    for (index, definition) in enumerate(definitions)
        definition.kind === :constant && !haskey(replaced, index) || continue
        thing = find_defined_thing(names, definition)
        thing === nothing && continue
        value = find_meaning(names, thing...).value
        # A value of an enumeration needs no proof: its source is the call of `@enum`, and it is a number that nothing changes.
        if value isa Enum || has_same_value_again(definition, value, names.rules.fixed_types, thing in names.rules.start_constants)
            push!(names.computed_constants, thing)
        elseif value isa SIZED_NUMBERS || is_filled_by_load(definition, value, names.rules.fixed_types)
            push!(names.computed_constants, thing); push!(names.loaded_constants, thing)
        end
    end
    lost = setdiff(names.rules.start_constants, names.computed_constants)
    isempty(lost) || error("the start can not compute ", join((thing[2] for thing in lost), ", "), ": no such constant has a code that computes a value of the same type once more")
    return nothing
end

"""
Whether each computation of the constant gives `value` and changes nothing else. Julia must prove
that the code has no effect and always gives the same value, before the converter runs it. Then
the value of one more run must have the same content as `value`. A value that can change, such as a new
list, has no such proof. For a value of `fixed_types`, the rules of the program take the
place of the proof. For a constant that the start computes, the rules take its place too, and the two
values must have the same type. A symbol that `gensym` makes is another one at each load of the packages, so
it has a name of its own in the program: see `make_unique_symbol`. Code that reads a variable of the module has no value again, because
the program has no such variable.
"""
function has_same_value_again(definition::Definition, value, fixed_types::Vector{Type}, is_start_constant::Bool)
    code = find_constant_value(definition.written)
    (code === nothing || is_plain_constant(code) || value isa Union{ScopedValue, Type, Function, Module, AddedConstant}) && return false
    makes_unique_symbol(code, value) && return true
    reads_module_variable(definition.owner, code) && return false
    return try
        compute = Core.eval(definition.owner, Expr(:function, Expr(:tuple), Expr(:block, code)))
        has_fixed_type(fixed_types, value) && return has_same_content(Base.invokelatest(compute), value)
        is_start_constant && return typeof(Base.invokelatest(compute)) === typeof(value)
        effects = Base.invokelatest(Base.infer_effects, compute, ())
        effects.effect_free === 0x00 && effects.consistent === 0x00 && has_same_content(Base.invokelatest(compute), value)
    catch
        false
    end
end

"Whether the code names a variable of the module, which is no constant. Such a variable is there for the load, as in `names = [:one, :two]` above a table that reads it."
reads_module_variable(owner::Module, code) = has_part(part -> part isa Symbol && isdefined(owner, part) && !isconst(owner, part), code)

"""
Whether the constant is a table or a list of `fixed_types` that is not empty and has no such value at a new computation. The code
that runs at the load of the program fills it, as in `const NUMBERS = Dict{String,Int}()` with a call of `add_names!(NUMBERS, …)` below it.
Nothing changes it after the load, so the program has the value of this load as written data ([`make_value_code`](@ref)).
"""
is_filled_by_load(definition::Definition, value, fixed_types::Vector{Type}) = value isa Union{Dict, Vector} && has_fixed_type(fixed_types, value) &&
    !isempty(value) && find_constant_value(definition.written) !== nothing && make_value_code(value) !== nothing

"Whether `code` is a call of `gensym`, whose value is a symbol that no other code has."
makes_unique_symbol(code, value) = value isa Symbol && get_head(code) === :call && code.args[1] in (:gensym, GlobalRef(Base, :gensym))

"The symbol of the constant `thing` in the place of one that `gensym` makes. No code writes such a name."
make_unique_symbol(thing::Thing) = Symbol("##", thing[2], "##", nameof(thing[1]))

function has_fixed_type(fixed_types::Vector{Type}, value)
    for type in fixed_types
        value isa type && return true
    end
    return false
end

"""
Whether two values have the same types and the same parts, also inside of their tables, lists and structs. A
function that captures values has the same content when it has the same code and captures the same values. A
tuple or a pair with a function has another type at each computation, so only their parts count.
"""
function has_same_content(value, other)
    value === other && return true
    value isa Regex && other isa Regex && return value == other
    value isa Tuple && other isa Tuple && return has_same_fields(value, other)
    value isa Pair && other isa Pair && return has_same_content(value.first, other.first) && has_same_content(value.second, other.second)
    is_same_function = value isa Function && other isa Function && fieldcount(typeof(value)) == fieldcount(typeof(other)) && get_method_code(value) == get_method_code(other)
    typeof(value) === typeof(other) || is_same_function || return false
    value isa Dict && return length(value) == length(other) && all(((key, part),) -> haskey(other, key) && has_same_content(part, other[key]), value)
    value isa Vector && return length(value) == length(other) && all(((part, second),) -> has_same_content(part, second), zip(value, other))
    return isstructtype(typeof(value)) && !ismutabletype(typeof(value)) && has_same_fields(value, other)
end

"Whether two tuples or two structs have the same count of parts, and each part has the same content."
function has_same_fields(value, other)
    nfields(value) == nfields(other) || return false
    for place in 1:nfields(value)
        has_same_content(getfield(value, place), getfield(other, place)) || return false
    end
    return true
end

"The lines of the code of a function, without the numbers that Julia puts into the names of closures and variables."
get_method_code(action::Function) =
    [replace(string(line), r"#+\d*" => "#") for method in Base.invokelatest(methods, action) for line in Base.uncompressed_ast(method).code]

"Whether the constant `thing` is a function without arguments in Giulia, because the program changes its value or a cell in it."
is_constant_function(names::ProgramNames, thing::Thing) = thing in names.computed_constants && thing in names.rules.start_constants

"""
The lines of the constant whose value the function with the text `lines` computes. The value of a constant is one
expression, so a computation with more than one line stands in a closure. `compute_value` gets the type of the value
too: without it, Giulia needs the constant for the type of the closure, and the closure for the type of the constant.
Without `needs_type`, a value of one expression says its type itself.
"""
function make_constant_lines(lines::Vector{String}; needs_type::Bool = true)
    name, type = match(r"^function (.+)\(\)(.*)$", first(lines))
    body = lines[2:end-1]
    length(body) == 1 && startswith(only(body), "    return ") || return [string("const ", name, type, " = compute_value(", isempty(type) ? "Any" : chopprefix(type, "::"), ") do"); body; "end"]
    return [string("const ", name, needs_type ? type : "", " = ", replace(chopprefix(only(body), "    return "), "\n    " => "\n"))]
end

"The code of the value in `const NAME = value`, or `nothing` for another form."
function find_constant_value(form)
    inner = get_head(form) === :const ? form.args[1] : nothing
    return get_head(inner) === :(=) ? inner.args[2] : nothing
end
