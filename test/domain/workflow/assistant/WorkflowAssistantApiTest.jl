using ProjecturedKernel: ReferenceModule
using ProjecturedKernel.EditorModule: make_editor, run_frame!
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ToolModule: ToolSet, declare_api!, execute_julia_code!, search_api
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.UndoModule: UndoBuffer, UndoBufferToAnyProjection, UndoOperation
using ProjecturedWorkflow: WorkflowModule
using ProjecturedWorkflow.WorkflowModule: WorkflowDecision

# The names of the workflow domain that the assistant is offered, each by the mark
# `For the assistant.` in its docstring. `add_element!` is the outline module's.
const OFFERED_WORKFLOW_NAMES = (
    :WorkflowDocument, :WorkflowStep, :WorkflowDecision, :WorkflowOption, :WorkflowEntry, :WorkflowJournal,
    :start_workflow!, :record_workflow_decision!, :choose_workflow_option!, :reject_workflow_option!,
    :add_workflow_entry!, :add_workflow_step!, :change_workflow_state!,
    :collect_workflow_entries, :WorkflowList, :get_session_workflow_list,
    :get_workflow_states, :get_next_workflow_state, :get_workflow_node_title, :get_workflow_node_children,
)

"""
    test_workflow_assistant_api()

The workflow domain offers its documents and its verbs to the model of an
assistant. Code that a model writes, run as `execute_julia_code` runs it, records
a decision as the assistant, and an undo of the history that holds the workflow
takes it back as one step.
"""
function test_workflow_assistant_api()
    @testset "WorkflowAssistantApi" begin
        entries = [e for e in ProjecturedKernel.ToolModule.collect_marked_api() if e.module_ === WorkflowModule]

        @testset "the domain offers its documents and its verbs" begin
            @test length(entries) == 1
            offered = ProjecturedKernel.ToolModule.get_api_entry_names(only(entries))
            @test Set(offered) == Set(OFFERED_WORKFLOW_NAMES)
            @test all(name -> isdefined(WorkflowModule, name), offered)
            set = declare_api!(ToolSet(), entries)
            @test occursin("record_workflow_decision!", search_api(set, "record_workflow_decision!"))
            @test occursin("add_workflow_entry!", search_api(set, "add_workflow_entry!"))
        end

        @testset "code of a model records a decision, and an undo takes it back" begin
            workflow = make_workflow_document_example()
            buffer = UndoBuffer(workflow)
            projection = NaturalToGraphics(; measure = FixedMeasure(10, 18, 6, 0),
                                           extra = Pair{Type,Any}[UndoBuffer => UndoBufferToAnyProjection()])
            editor = make_editor(buffer, projection; backend = HeadlessBackend())
            run_frame!(editor)
            set = declare_api!(ToolSet(), vcat(entries,
                Any[ReferenceModule => (:ReferencedDocument, :EmptyReference)]))
            answer = execute_julia_code!(set, editor, """
                workflow_1 = ReferencedDocument(editor.document, EmptyReference()).content
                tools_1 = workflow_1.children[4]
                decision_1 = record_workflow_decision!(tools_1, "Tools or verbs",
                    ["tools in the tool set", "verbs of the API"]; chosen = 2,
                    reason = "a domain offers its verbs with get_assistant_api_declaration")
                reject_workflow_option!(decision_1, 1; reason = "no domain can add a tool")
                nothing
                """)
            @test answer == "Done."
            tools = workflow.children[4]
            @test length(tools.children) == 1
            decision = tools.children[1]
            @test decision isa WorkflowDecision
            @test decision.journal[1].author === :assistant
            @test [option.state for option in decision.options] == [:rejected, :chosen]
            @test decision.options[1].journal[end].author === :assistant
            @test length(buffer.undo_entries) == 2
            evaluate_operation(editor, UndoOperation(buffer))
            @test decision.options[1].state === :open
            evaluate_operation(editor, UndoOperation(buffer))
            @test length(tools.children) == 0
        end
    end
end
