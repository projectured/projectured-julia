# The methods that `test_assistant_api` adds, for the keys of the test.
function _delete_assistant_api_test_methods()
    for key in (:assistant_api_test_a, :assistant_api_test_b)
        foreach(Base.delete_method, methods(get_assistant_api_declaration, Tuple{Val{key}}))
        foreach(Base.delete_method, methods(get_assistant_api_description, Tuple{Val{key}}))
    end
end

"""
    test_assistant_api()

A package offers names to the model of an assistant with a method of
`get_assistant_api_declaration`, and `get_registered_assistant_api` answers every entry once, in
the order of the keys, whether one package or two offer it.
"""
function test_assistant_api()
    @testset "a loaded package offers names to the assistant" begin
        offered = Module(:AssistantApiFixture)
        before = length(get_registered_assistant_api())
        try
            @eval AssistantModule.get_assistant_api_declaration(::Val{:assistant_api_test_a}) =
                $offered => (:first_name,)
            @eval AssistantModule.get_assistant_api_declaration(::Val{:assistant_api_test_b}) =
                [$offered => (:first_name,), $offered]
            entries = Base.invokelatest(get_registered_assistant_api)
            @test length(entries) == before + 2
            @test entries[end - 1] == ApiEntry(offered, (:first_name,))
            @test entries[end] == ApiEntry(offered, nothing)
            # The answer is a new vector: a caller that changes it changes no table.
            push!(entries, ApiEntry(Base, nothing))
            @test length(Base.invokelatest(get_registered_assistant_api)) == before + 2
        finally
            _delete_assistant_api_test_methods()
        end
        @test length(get_registered_assistant_api()) == before
    end

    @testset "a loaded package tells the model about its names" begin
        sentence = "A toy is made with `toy_shape`."
        before = length(get_registered_assistant_api())
        try
            @eval AssistantModule.get_assistant_api_description(::Val{:assistant_api_test_a}) = $sentence
            @eval AssistantModule.get_assistant_api_description(::Val{:assistant_api_test_b}) = $sentence
            @test length(get_registered_assistant_api()) == before
            described = Base.invokelatest(describe_registered_assistant_api)
            @test count(sentence, described) == 1
        finally
            _delete_assistant_api_test_methods()
        end
        @test !occursin(sentence, describe_registered_assistant_api())
    end
end
