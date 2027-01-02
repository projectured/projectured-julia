module ChangeTest
using Test
using ..ChangeProgram

list_names_of_now() = Base.invokelatest(ChangeProgram.list_shape_names)
measure_now(name) = Base.invokelatest(ChangeProgram.measure_shape, name, 5)

# The first question for a name computes the names of the module, and each change must reach the next question.
function test_changes_of_a_module()
    @test list_names_of_now() == [:measure_box] && measure_now(:measure_box) == 10 && measure_now(:measure_area) === nothing
    version = ChangeProgram.replace_function!()
    @test list_names_of_now() == [:measure_box] && measure_now(:measure_box) == 15
    ChangeProgram.add_function!()
    @test list_names_of_now() == [:measure_area, :measure_box] && measure_now(:measure_area) == 25 && measure_now(:measure_box) == 15
    ChangeProgram.take_function_back!(version)
    @test measure_now(:measure_area) === nothing && measure_now(:measure_box) == 15
end
end
