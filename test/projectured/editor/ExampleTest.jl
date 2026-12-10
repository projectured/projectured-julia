using ProjecturedExample: examples
using ProjecturedKernelExample: Example
using ProjecturedKernelTest: select_by_name, test_printer, test_reader, test_repl
using ProjecturedPlatformTest: test_position_navigation, test_typein

function test_example(example::Example)
@testset "Examples" begin
    test_printer(example)
    test_reader(example)
    test_repl(example)
    test_position_navigation(example)
    test_typein(example)
end
end

function test_examples(; only = nothing, skip = nothing)
    @testset "Examples" begin
        for example in select_by_name(examples; only, skip)
            @testset "$(example.name)" begin
                test_example(example)
            end
        end
    end
end
