using ProjecturedFormula.FormulaModule: ComputeFormulasOperation, FormulaEnvironment,
    FormulaFormula, get_formula_value, resolve
using ProjecturedJulia.JuliaModule: parse_julia
using ProjecturedKernel: ReferenceModule
using ProjecturedKernel.DocumentModule: get_document
using ProjecturedKernel.EditorModule: make_editor, run_frame!
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ReferenceModule: EmptyReference, ReferencedDocument,
    evaluate_reference, get_reference
using ProjecturedKernel.ToolModule: ToolSet, declare_api!, execute_julia_code!, search_api
using ProjecturedMarkdown.MarkdownModule: MarkdownRoot, parse_markdown
using ProjecturedMath.MathModule: MathDocument, parse_math
using ProjecturedPlatform.ConversationModule: ConversationConversation, ConversationPart,
    ConversationTurn
using ProjecturedPlatform.NaturalModule: NaturalToGraphics, print_natural_text
using ProjecturedPlatform.OutlineModule: add_element!
using ProjecturedPlatform.PrimitiveModule: PrimitiveString
using ProjecturedPlatform.SerializationModule: parse_pred_text, print_pred_text
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.UndoModule: UndoBuffer, UndoBufferToAnyProjection, UndoOperation
using ProjecturedResearch: ResearchModule
using ProjecturedResearch.ResearchModule: RESEARCH_CONVERSATION_FILE_NAME,
    ResearchExpectation, ResearchHypothesis, ResearchQuestion, ResearchResult,
    ResearchStudy, add_study_formula!, add_study_prose!, add_study_section!,
    check_predictions!, collect_study_items, describe_study, embed_in_study!,
    get_expectation_bounds, load_study_folder, make_add_research_item_operation,
    make_research_item, save_study_folder!

# The names of the research domain that the assistant is offered, each by the mark
# `For the assistant.` in its docstring. `add_element!` is the outline module's.
const OFFERED_RESEARCH_NAMES = (
    :ResearchStudy, :ResearchQuestion, :ResearchSource, :ResearchHypothesis, :ResearchExperiment,
    :ResearchAnalysis, :ResearchResult, :ResearchEvidence, :ResearchDecision, :ResearchAnswer,
    :ResearchExpectation, :ResearchMap, :StudyItems,
    :start_study!, :add_question!, :add_source!, :add_hypothesis!, :add_experiment!, :add_analysis!,
    :add_result!, :add_evidence!, :add_answer!, :record_decision!, :check_predictions!,
    :add_study_section!, :add_study_prose!, :embed_in_study!, :add_study_formula!,
    :describe_study, :find_study_item, :save_study_folder!, :load_study_folder,
    :ResearchDocument, :collect_study_items, :collect_research_links, :get_research_item_text,
    :get_research_kind, :has_research_status, :describe_research_expectation, :describe_research_link,
    :ResearchItem, :ResearchDecisionDraft,
)

# A study of one question that holds a note as its element.
function _make_api_element_study()
    study = ResearchStudy(title = PrimitiveString("Notes"), author = :person, time = "2026-10-22T07:00:00Z")
    question = make_research_item(study, ResearchQuestion; time = "2026-10-22T07:01:00Z",
                                  statement = "Which capacity?")
    push!(question.elements, PrimitiveString("a note on the run"))
    push!(study.questions, question)
    study
end

"""
    test_research_assistant_api()

The research domain offers its documents and its verbs to the model of an
assistant. Code that a model writes, run as `execute_julia_code` runs it, adds
items and a decision as the assistant, and an undo of the history that holds the
study takes each back. The check of the predictions adds evidence, the verbs of
the report grow the report, a formula goes to the sheet of the closed form, and
`describe_study` says what the study holds.
"""
function test_research_assistant_api()
    @testset "ResearchAssistantApi" begin
        entries = [e for e in ProjecturedKernel.ToolModule.collect_marked_api() if e.module_ === ResearchModule]

        @testset "the domain offers its documents and its verbs" begin
            @test length(entries) == 1
            offered = ProjecturedKernel.ToolModule.get_api_entry_names(only(entries))
            @test Set(offered) == Set(OFFERED_RESEARCH_NAMES)
            @test all(name -> isdefined(ResearchModule, name), offered)
            set = declare_api!(ToolSet(), entries)
            @test occursin("record_decision!", search_api(set, "record_decision!"))
            @test occursin("add_hypothesis!", search_api(set, "add_hypothesis!"))
        end

        @testset "code of a model adds items and a decision as the assistant, and undo takes them back" begin
            study = ResearchStudy(title = PrimitiveString("Buffer"), time = "2026-10-22T07:00:00Z")
            buffer = UndoBuffer(study)
            projection = NaturalToGraphics(; measure = FixedMeasure(10, 18, 6, 0),
                                           extra = Pair{Type,Any}[UndoBuffer => UndoBufferToAnyProjection()])
            editor = make_editor(buffer, projection; backend = HeadlessBackend())
            run_frame!(editor)
            set = declare_api!(ToolSet(), vcat(entries,
                Any[ReferenceModule => (:ReferencedDocument, :EmptyReference)]))
            answer = execute_julia_code!(set, editor, """
                study_1 = ReferencedDocument(editor.document, EmptyReference()).content
                add_question!(study_1, "Which queue capacity is enough?"; purpose = "the capacity that ships")
                hypothesis_1 = add_hypothesis!(study_1, "Thirteen."; question = "Q1")
                add_evidence!(study_1, "At K = 13 the drop rate is 0.91 %."; supports = [hypothesis_1])
                record_decision!(study_1, "Thirteen is enough."; accepts = ["H1", "E1"], basis = ["E1"])
                nothing
                """)
            @test answer == "Done."
            @test [item.id for item in collect_study_items(study)] == ["Q1", "H1", "E1", "D1"]
            @test all(item.author === :assistant for item in collect_study_items(study))
            @test study.evidence[1].supports[1] === study.hypotheses[1]
            @test study.hypotheses[1].status === :accepted
            @test length(buffer.undo_entries) == 4
            evaluate_operation(editor, UndoOperation(buffer))
            @test study.hypotheses[1].status === :open
            @test length(study.decisions) == 0
            evaluate_operation(editor, UndoOperation(buffer))
            @test length(study.evidence) == 0
        end

        @testset "a formula that the code of a model adds is an edit of the history" begin
            study = make_research_study_document_example()
            buffer = UndoBuffer(study)
            projection = NaturalToGraphics(; measure = FixedMeasure(10, 18, 6, 0),
                                           extra = Pair{Type,Any}[UndoBuffer => UndoBufferToAnyProjection()])
            editor = make_editor(buffer, projection; backend = HeadlessBackend())
            run_frame!(editor)
            set = declare_api!(ToolSet(), vcat(entries,
                Any[ReferenceModule => (:ReferencedDocument, :EmptyReference)]))
            sheet = study.analyses[1].method
            count = length(sheet.formulas)
            @test execute_julia_code!(set, editor, """
                add_study_formula!(ReferencedDocument(editor.document, EmptyReference()).content, "twice", "2 * rho")
                nothing
                """) == "Done."
            @test length(sheet.formulas) == count + 1
            evaluate_operation(editor, UndoOperation(buffer))
            @test length(sheet.formulas) == count
        end

        @testset "a check of the predictions adds evidence for and against" begin
            study = make_research_study_document_example()
            hypothesis = study.hypotheses[1]
            strict = make_research_item(study, ResearchHypothesis; time = "2026-10-22T09:00:00Z",
                statement = "A capacity of 13 keeps the drop rate under 0.1 %.",
                prediction = ResearchExpectation(result_selection = PrimitiveString("drop rate at K = 13"),
                                                 upper = 0.001))
            evaluate_operation(nothing, make_add_research_item_operation(study, strict))
            read(selection) = [0.009, 0.009]
            added = check_predictions!(study, read; editor = nothing)
            @test length(added) == 2
            @test added[1].supports[1] === hypothesis
            @test isempty(added[1].opposes)
            @test added[2].opposes[1] === strict
            @test added[1].author === :assistant
            @test occursin("read 2 values with the mean 0.009;", added[1].statement.value)
            again = check_predictions!(study, read; editor = nothing)
            @test [item.id for item in study.evidence] == ["E1", "E2", "E3", "E4", "E5"]
            @test isempty(check_predictions!(ResearchStudy(), read; editor = nothing))
            broken = make_research_item(study, ResearchHypothesis; statement = "No tolerance.",
                prediction = ResearchExpectation(result_selection = PrimitiveString("x"), reference = resolve(study.analyses[1].method, "rho")))
            evaluate_operation(nothing, make_add_research_item_operation(study, broken))
            before = length(study.evidence)
            @test_throws ArgumentError check_predictions!(study, read; editor = nothing)
            @test length(study.evidence) == before
        end

        @testset "a check of a result holds the result and names a labelled value outside" begin
            study = ResearchStudy()
            result = make_research_item(study, ResearchResult; title = PrimitiveString("The summary"),
                                        content = PrimitiveString("the summary of the sweep"))
            evaluate_operation(nothing, make_add_research_item_operation(study, result))
            by_item = make_research_item(study, ResearchHypothesis; statement = "The peak is near 0.18.",
                prediction = ResearchExpectation(result_selection = result, lower = 0.17, upper = 0.19))
            by_id = make_research_item(study, ResearchHypothesis; statement = "Every mean is under 0.19.",
                prediction = ResearchExpectation(result_selection = result.id, upper = 0.19))
            evaluate_operation(nothing, make_add_research_item_operation(study, by_item))
            evaluate_operation(nothing, make_add_research_item_operation(study, by_id))
            seen = Any[]
            read(selection) = (push!(seen, selection); ["G = 0.5" => 0.184, "G = 2" => 0.2])
            added = check_predictions!(study, read; editor = nothing)
            # Both read the content of the result, and hold the result.
            @test all(selection -> selection === result.content, seen)
            @test all(evidence -> only(evidence.basis) === result, added)
            @test all(evidence -> evidence.opposes[1] isa ResearchHypothesis, added)
            @test occursin("Outside: G = 2: 0.2.", added[1].statement.value)
            # A string that names no result is a selection like any other.
            plain = make_research_item(study, ResearchHypothesis; statement = "A plain one.",
                prediction = ResearchExpectation(result_selection = "drop rate", upper = 1.0))
            evaluate_operation(nothing, make_add_research_item_operation(study, plain))
            empty!(seen)
            check_predictions!(study, selection -> (push!(seen, selection); [0.5]); editor = nothing)
            @test "drop rate" in seen
        end

        @testset "the bounds of an expectation follow its reference" begin
            study = make_research_study_document_example()
            sheet = study.analyses[1].method
            p_block = resolve(sheet, "P_block")
            evaluate_operation(nothing, ComputeFormulasOperation(sheet, FormulaFormula[sheet.formulas...]))
            expectation = ResearchExpectation(reference = p_block, tolerance = 0.1)
            lower, upper = get_expectation_bounds(expectation)
            value = get_formula_value(p_block)
            @test value ≈ 0.2 * 0.8^14 / (1 - 0.8^15)
            @test lower ≈ 0.9 * value && upper ≈ 1.1 * value
            negative = FormulaEnvironment([FormulaFormula("m", parse_julia("-2"))])
            evaluate_operation(nothing, ComputeFormulasOperation(negative, FormulaFormula[negative.formulas...]))
            lower, upper = get_expectation_bounds(ResearchExpectation(reference = resolve(negative, "m"), tolerance = 0.1))
            @test lower ≈ -2.2 && upper ≈ -1.8
        end

        @testset "the verbs of the report grow the report, and an item in it is the item" begin
            study = make_research_study_document_example()
            heading = add_study_section!(study, "The model", "A source feeds a queue."; editor = nothing)
            @test study.report isa MarkdownRoot
            @test occursin("The model", print_natural_text(heading))
            add_study_prose!(study, "The load is 0.8."; editor = nothing)
            embed_in_study!(study, study.evidence[1]; editor = nothing)
            @test length(study.report.elements) == 4
            @test study.report.elements[4] === study.evidence[1]
        end

        @testset "given the study as a part, the verbs of the report answer parts" begin
            study = make_research_study_document_example()
            part = ReferencedDocument(study, EmptyReference())
            heading = add_study_section!(part, "The model", "A source feeds a queue."; editor = nothing)
            @test heading isa ReferencedDocument
            @test get_document(heading) === study.report.elements[1]
            @test evaluate_reference(study, get_reference(heading)) === study.report.elements[1]
            embedded = embed_in_study!(part, study.evidence[1]; editor = nothing)
            @test embedded isa ReferencedDocument && get_document(embedded) === study.evidence[1]
        end

        @testset "a formula goes to the sheet of the closed form" begin
            study = make_research_study_document_example()
            formula = add_study_formula!(study, "twice", "2 * rho"; editor = nothing)
            @test study.analyses[1].method.formulas[end] === formula
            @test get_formula_value(formula) ≈ 1.6
            empty_study = ResearchStudy()
            add_study_formula!(empty_study, "one", "1"; editor = nothing)
            @test length(empty_study.analyses) == 1
            @test empty_study.analyses[1].title.value == "Closed form"
            @test empty_study.analyses[1].author === :assistant
        end

        @testset "describe_study says what the study holds" begin
            text = string(describe_study(make_research_study_document_example()))
            @test startswith(text, "The buffer of the access router\n")
            @test occursin("H1 [accepted] A queue capacity of 13 is enough. (addresses Q1", text)
            @test occursin("— assistant, 2026-10-22T07:31:00Z", text)
            @test occursin("\nD2 A queue capacity of 13 is enough. (accepts H1", text)
            # An element is named by its kind and its first line.
            study = _make_api_element_study()
            @test occursin("\n  element: ", string(describe_study(study)))
            @test occursin("a note on the run", string(describe_study(study)))
        end

        @testset "code of a model adds an element to an item, and undo takes it back" begin
            study = _make_api_element_study()
            item = study.questions[1]
            count = length(item.elements)
            add_element!(item, PrimitiveString("one more"); editor = nothing)
            @test length(item.elements) == count + 1
            @test item.elements[end].value == "one more"
            @test any(entry -> :add_element! in ProjecturedKernel.ToolModule.get_api_entry_names(entry),
                      ProjecturedKernel.ToolModule.collect_marked_api())
        end

        @testset "a study saves to a folder and loads to the same graph" begin
            directory = mktempdir()
            try
                study = make_research_study_document_example()
                add_study_section!(study, "The answer", "A queue capacity of 13."; editor = nothing)
                embed_in_study!(study, study.evidence[1]; editor = nothing)
                @test save_study_folder!(study, directory) == directory
                @test Set(readdir(directory)) == Set(["study.pred", "study.md"])
                loaded = load_study_folder(directory)
                @test loaded.evidence[1].supports[1] === loaded.hypotheses[1]
                @test loaded.report.elements[end] === loaded.evidence[1]
                @test loaded.analyses[1].method isa FormulaEnvironment
                stamps = Dict(name => mtime(joinpath(directory, name)) for name in readdir(directory))
                sleep(0.01)
                save_study_folder!(loaded, directory)
                @test all(mtime(joinpath(directory, name)) == stamp for (name, stamp) in stamps)
            finally
                rm(directory; recursive = true, force = true)
            end
        end

        @testset "a study keeps the conversation that wrote it, with the writer of each answer" begin
            directory = mktempdir()
            try
                conversation = ConversationConversation([
                    ConversationTurn(:user, [ConversationPart("Study the buffer.")]),
                    ConversationTurn(:assistant, [ConversationPart("Done.")]; backend = :anthropic,
                                     model = "a-model")])
                save_study_folder!(make_research_study_document_example(), directory; conversation)
                @test RESEARCH_CONVERSATION_FILE_NAME in readdir(directory)
                text = read(joinpath(directory, RESEARCH_CONVERSATION_FILE_NAME), String)
                @test occursin("User:\nStudy the buffer.", text)
                @test occursin("Assistant (anthropic, a-model):\nDone.", text)
                # A conversation file keeps the writer of an answer, and none for the person.
                loaded = parse_pred_text(print_pred_text(conversation))
                person, answer = collect(loaded.turns)
                @test (person.backend, person.model) == (:none, "")
                @test (answer.backend, answer.model) == (:anthropic, "a-model")
                @test !occursin("backend = :none", print_pred_text(conversation))
            finally
                rm(directory; recursive = true, force = true)
            end
        end

        @testset "a block of the report that no item holds has a file of its own" begin
            directory = mktempdir()
            try
                study = make_research_study_document_example()
                note = ResearchExpectation(result_selection = PrimitiveString("a block"), upper = 1)
                add_study_prose!(study, "A block follows."; editor = nothing)
                embed_in_study!(study, note, study.evidence[1]; editor = nothing)
                save_study_folder!(study, directory)
                @test Set(readdir(directory)) == Set(["study.pred", "study.md", "report-2.pred"])
                loaded = load_study_folder(directory)
                @test loaded.report.elements[2] isa ResearchExpectation
                @test loaded.report.elements[3] === loaded.evidence[1]
            finally
                rm(directory; recursive = true, force = true)
            end
        end

        @testset "a node of a text format goes into a file of its format" begin
            directory = mktempdir()
            try
                study = make_research_study_document_example()
                paragraph = parse_markdown("A *queue* of 12 is enough.\n").elements[1]
                hypothesis = make_research_item(study, ResearchHypothesis; statement = paragraph,
                                                prediction = parse_math("P_block(12) < 0.01"))
                evaluate_operation(nothing, make_add_research_item_operation(study, hypothesis))
                save_study_folder!(study, directory)
                @test Set(readdir(directory)) ==
                      Set(["study.pred", "h2-statement-1.md", "h2-prediction-2.math"])
                @test count("ResearchHypothesis(", read(joinpath(directory, "study.pred"), String)) == 2
                loaded = load_study_folder(directory)
                @test nameof(typeof(loaded.hypotheses[2].statement)) == nameof(typeof(paragraph))
                @test loaded.hypotheses[2].prediction isa MathDocument
            finally
                rm(directory; recursive = true, force = true)
            end
        end
    end
end
