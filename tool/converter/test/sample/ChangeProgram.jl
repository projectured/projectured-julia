"A program that changes the functions of a module while it runs."
module ChangeProgram

module Shapes
export measure_box
measure_box(width::Int) = 2 * width
end

"The exported names of `Shapes`."
list_shape_names() = [name for name in names(Shapes) if name !== :Shapes]

"The value that the function `name` of `Shapes` gives for `width`, or `nothing` when the module has no such name."
measure_shape(name::Symbol, width::Int) = isdefined(Shapes, name) ? Base.invokelatest(getglobal(Shapes, name), width) : nothing

"Give `Shapes` another function `measure_box`. The result is the number of the new version of the program, and Julia has no such number."
function replace_function!()
    Core.eval(Shapes, :(measure_box(width::Int) = 3 * width))
    return 0
end

"Give `Shapes` one more function with an exported name."
function add_function!()
    Core.eval(Shapes, Expr(:toplevel, :(measure_area(width::Int) = width * width), :(export measure_area)))
    return 0
end

"Take the function of `add_function!` away. Giulia goes back to the program `version`."
function take_function_back!(version::Int)
    Base.delete_binding(Shapes, :measure_area)
    return version
end

end # module
