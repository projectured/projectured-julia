"A program that runs code which it makes itself, and code that reads the names of a module."
module EvaluationProgram

export SampleShapes

module SampleShapes
    export count_corners, SampleCorner
    struct SampleCorner
        x::Int
    end
    count_corners(items) = length(items)
    const corner_limit = 3
end

"The values of the statements of a code. Each statement sees the names that the statements before it gave to the module."
function run_statements(scratch::Module, statements...)
    values = Any[]
    for statement in statements
        push!(values, Core.eval(scratch, statement))
    end
    return values
end

make_scratch_module() = Module(:Scratch)

"The value of a name of the module, or `nothing`."
find_scratch_value(scratch::Module, name::Symbol) = Base.invokelatest(isdefined, scratch, name) ? Base.invokelatest(getfield, scratch, name) : nothing

function make_shape_module()
    scratch = Module(:Scratch)
    Core.eval(scratch, :(const Shapes = $SampleShapes))
    Core.eval(scratch, :(const number = Base.MathConstants.e))
    return scratch
end

"The code of a formula with the value of an input, as an editor writes it: the input is a local name of a `let`."
make_formula_code(name::Symbol, value, body) = Expr(:let, Expr(:block, Expr(Symbol("="), name, QuoteNode(value))), body)

"The count of the codes that Giulia compiled since the start of the process. Julia does not count them, so it gives 0."
count_compiled_codes() = 0

end # module
