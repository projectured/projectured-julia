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
        thing !== nothing && has_same_value_again(definition, find_meaning(names, thing...).value) && push!(names.computed_constants, thing)
    end
    return nothing
end

"""
Whether each computation of the constant gives `value` and changes nothing else. Julia must prove
that the code has no effect and always gives the same value, before the converter runs it. Then
the value of one more run must be identical with `value`. A value that can change, such as a new
list, is never identical with another one.
"""
function has_same_value_again(definition::Definition, value)
    code = find_constant_value(definition.written)
    (code === nothing || is_plain_constant(code) || value isa Union{ScopedValue, Type, Function, Module}) && return false
    return try
        compute = Core.eval(definition.owner, Expr(:function, Expr(:tuple), Expr(:block, code)))
        effects = Base.invokelatest(Base.infer_effects, compute, ())
        effects.effect_free === 0x00 && effects.consistent === 0x00 && Base.invokelatest(compute) === value
    catch
        false
    end
end

"The code of the value in `const NAME = value`, or `nothing` for another form."
function find_constant_value(form)
    inner = get_head(form) === :const ? form.args[1] : nothing
    return get_head(inner) === :(=) ? inner.args[2] : nothing
end
