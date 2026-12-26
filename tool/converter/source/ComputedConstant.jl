# The constants with a computed value, such as `const BLUE = make_color(0, 0, 255)`. Giulia takes only
# a written value for a constant. So such a constant becomes a function without arguments, when each
# call of it gives the value of the constant.

"""
Write down the constants that become a function without arguments. The places of the definitions
in `replaced` have a text that a person wrote, and stay as they are.
"""
function find_computed_constants!(names::ProgramNames, definitions::Vector{Definition}, replaced)
    for (index, definition) in enumerate(definitions)
        definition.kind === :constant && !haskey(replaced, index) || continue
        thing = find_defined_thing(names, definition)
        thing !== nothing && has_same_value_again(definition, find_meaning(names, thing...).value, names.rules.fixed_types, thing in names.rules.start_constants) && push!(names.computed_constants, thing)
    end
    lost = setdiff(names.rules.start_constants, names.computed_constants)
    isempty(lost) || error("the start can not compute ", join((thing[2] for thing in lost), ", "), ": no such constant has a code that computes a value of the same type once more")
    return nothing
end

"""
Whether each computation of the constant gives `value` and changes nothing else. Julia must prove
that the code has no effect and always gives the same value, before the converter runs it. Then
the value of one more run must be identical with `value`. A value that can change, such as a new
list, is never identical with another one. For a value of `fixed_types`, the rules of the program take the
place of the proof, and the two values must have the same content. For a constant that the start computes, the
rules take its place too, and the two values must have the same type.
"""
function has_same_value_again(definition::Definition, value, fixed_types::Vector{Type}, is_start_constant::Bool)
    code = find_constant_value(definition.written)
    (code === nothing || is_plain_constant(code) || value isa Union{ScopedValue, Type, Function, Module}) && return false
    return try
        compute = Core.eval(definition.owner, Expr(:function, Expr(:tuple), Expr(:block, code)))
        has_fixed_type(fixed_types, value) && return has_same_content(Base.invokelatest(compute), value)
        is_start_constant && return typeof(Base.invokelatest(compute)) === typeof(value)
        effects = Base.invokelatest(Base.infer_effects, compute, ())
        effects.effect_free === 0x00 && effects.consistent === 0x00 && Base.invokelatest(compute) === value
    catch
        false
    end
end

has_fixed_type(fixed_types::Vector{Type}, value) = any(type -> value isa type, fixed_types)

"""
Whether two values have the same types and the same parts, also inside of their tables, lists and structs. A
function that captures values has the same content when it has the same code and captures the same values.
"""
function has_same_content(value, other)
    value === other && return true
    is_same_function = value isa Function && other isa Function && fieldcount(typeof(value)) == fieldcount(typeof(other)) && get_method_code(value) == get_method_code(other)
    typeof(value) === typeof(other) || is_same_function || return false
    value isa Dict && return length(value) == length(other) && all(((key, part),) -> haskey(other, key) && has_same_content(part, other[key]), value)
    value isa Vector && return length(value) == length(other) && all(((part, second),) -> has_same_content(part, second), zip(value, other))
    return isstructtype(typeof(value)) && !ismutabletype(typeof(value)) && all(index -> has_same_content(getfield(value, index), getfield(other, index)), 1:fieldcount(typeof(value)))
end

"The lines of the code of a function, without the numbers that Julia puts into the names of closures and variables."
get_method_code(action::Function) =
    [replace(string(line), r"#+\d*" => "#") for method in Base.invokelatest(methods, action) for line in Base.uncompressed_ast(method).code]

"The code of the value in `const NAME = value`, or `nothing` for another form."
function find_constant_value(form)
    inner = get_head(form) === :const ? form.args[1] : nothing
    return get_head(inner) === :(=) ? inner.args[2] : nothing
end
