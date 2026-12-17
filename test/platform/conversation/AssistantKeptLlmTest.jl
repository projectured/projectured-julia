# An assistant keeps the model backend that a turn made, and makes another one
# after a change of a setting that the backend was made from.

# A backend of the kind `:kept_llm_probe`: it holds the settings that it was made
# from, and answers each turn with its model. `make_llm` makes one for each call,
# as the method of an adapter does.
struct KeptLlmProbe <: Llm
    model::String
    api_key::String
    context::Int
end

ProjecturedKernel.LlmModule.make_llm(::Val{:kept_llm_probe}; model, api_key, context) =
    KeptLlmProbe(model, api_key, context)
ProjecturedKernel.LlmModule.stream_turn(llm::KeptLlmProbe, request::LlmRequest; on_event::Function) =
    stream_turn(FakeLlm("the model " * llm.model), request; on_event)

function test_assistant_kept_llm()
    @testset "an assistant keeps its model backend between its turns" begin
        a = Assistant(; backend = :kept_llm_probe, model = "one", api_key = "key")
        editor = Editor(a, IdentityProjection(); backend = HeadlessBackend(), devices = Device[],
                        parts = Any[TaskFeedStore(), TaskGroupList(), AssistantList(), MessageLog()],
                        tools = register_default_tools!(ToolSet()))
        function ask(text)
            count = length(a.conversation.turns)
            a.input.value = text
            evaluate_operation(editor, SubmitProseOperation(a))
            @test timedwait(() -> length(a.conversation.turns) == count + 2 && a.status === :idle, 30.0;
                            pollint = 0.05) === :ok
            AssistantModule._text_to_string(last(collect(last(a.conversation.turns).parts)).content)
        end
        @test a.kept_llm === nothing
        @test occursin("the model one", ask("First."))
        kept = a.kept_llm
        @test kept.llm == KeptLlmProbe("one", "key", 0)

        # The next turn uses the same backend.
        ask("Second.")
        @test a.kept_llm === kept

        # A change of a setting makes another one.
        for (field, value) in ((:model, "two"), (:api_key, "other"), (:context, 4096))
            before = a.kept_llm
            setproperty!(a, field, value)
            ask("A turn with another $field.")
            @test a.kept_llm !== before
            @test getfield(a.kept_llm.llm, field) == value
        end
        @test occursin("the model two", ask("Last."))

        # A duplicate makes a backend of its own, and a file keeps none.
        @test copy_document(DuplicatePolicy(), a).kept_llm === nothing
        @test !occursin("kept_llm =", print_pred_text(a))
    end
end # test_assistant_kept_llm
