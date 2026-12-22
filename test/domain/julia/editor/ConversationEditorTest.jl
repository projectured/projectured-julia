# Tests for the Stage 3b user-message composer (ConversationModule):
# the gesture→operation reader and the part-growing operations that turn a draft
# `ConversationTurn` into a finished sequence of parts.

using ProjecturedKernel.ToolModule: ToolSet


using ProjecturedJulia.JuliaModule: JuliaDocument, JuliaInsertion
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ProjectionModule: get_projection_gesture_bindings,
    map_reference_backward, map_reference_forward, print_document, read_intent
using ProjecturedKernel.ReferenceModule: ConcreteReference, EmptyReference,
    FieldReferenceStep, RangeReferenceStep, Reference, get_reference_steps,
    strip_reference_types
using ProjecturedPlatform.ConversationModule: ComposerCommitChooserOperation,
    ComposerCommitSourceOperation, ComposerEvaluateOperation, ComposerInputOperation,
    ComposerInsertPartOperation, ComposerRevertOperation, ComposerSubmitOperation,
    ConversationComposerToWidget, ConversationDraft, ConversationPart, EvaluatorForm
using ProjecturedPlatform.DomainModule: DocumentInsertion
using ProjecturedPlatform.PrimitiveModule: PrimitiveString, ReplaceStringRangeOperation
using ProjecturedPlatform.TextModule: TextBlock, get_flat_string

# Flatten a TextBlock to its rendered string.
_ce_flatten(t::TextBlock) = get_flat_string(t)

# Apply an operation to the draft. No real editor is needed for the logic, but the
# stand-in must carry a `ToolSet`: the composer's evaluate operation runs code
# through the editor's own tools (PAR-PER-EDITOR-STATE — they live on the editor,
# never in a global). One set for the file, so the code-execution scratch
# namespace is built once rather than per operation.
const _CE_TOOLS = ToolSet()
_ce_apply!(op) = evaluate_operation((tools = _CE_TOOLS,), op)
_ce_type!(draft, s) = for ch in s
    _ce_apply!(ComposerInputOperation(draft, string(ch)))
end

# A fresh single-typein draft.
_ce_draft() = ConversationDraft([ConversationPart(PrimitiveString(""))])

function test_conversation_editor()
    @testset "Conversation composer (Stage 3b)" begin

        @testset "worked case: prose · evaluated 2+2 · prose" begin
            turn = _ce_draft()

            _ce_type!(turn, "hey assistant, look what I've got")
            _ce_apply!(ComposerInsertPartOperation(turn))   # INSERT → kind chooser
            @test turn.parts[length(turn.parts)].content isa DocumentInsertion

            _ce_type!(turn, "julia")
            _ce_apply!(ComposerCommitChooserOperation(turn)) # ENTER → JuliaInsertion
            @test turn.parts[length(turn.parts)].content isa JuliaInsertion

            _ce_type!(turn, "2+2")
            _ce_apply!(ComposerEvaluateOperation(turn))      # ALT+ENTER → EvaluatorForm
            @test turn.parts[length(turn.parts)].content isa PrimitiveString  # fresh typein

            _ce_type!(turn, "see, it's not that complicated")
            _ce_apply!(ComposerSubmitOperation(turn))        # ENTER → finalize

            @test length(turn.parts) == 3
            p1, p2, p3 = turn.parts[1].content, turn.parts[2].content, turn.parts[3].content
            # A committed text is the text that the person typed.
            @test p1 isa PrimitiveString
            @test p1.value == "hey assistant, look what I've got"
            @test p2 isa EvaluatorForm
            @test p2.form isa JuliaDocument
            @test !p2.is_error
            @test occursin("4", _ce_flatten(p2.result))
            @test p3 isa PrimitiveString
            @test p3.value == "see, it's not that complicated"
        end

        @testset "a committed text draws in the font of a message, and keeps its places" begin
            turn = _ce_draft()
            _ce_type!(turn, "first\nsecond")
            _ce_apply!(ComposerInsertPartOperation(turn))
            proj = ConversationComposerToWidget()
            io = print_document(proj, turn)
            body = io.output.children[1].child.content
            @test get_flat_string(body) == "first\nsecond"
            @test body.elements[1].elements[1].font == proj.message_text.font
            place = ConcreteReference(FieldReferenceStep("parts"),
                ConcreteReference(RangeReferenceStep(0, 1),
                    ConcreteReference(FieldReferenceStep("content"),
                        ConcreteReference(FieldReferenceStep("value"),
                            ConcreteReference(RangeReferenceStep(2, 8), EmptyReference())))))
            forward = map_reference_forward(proj, io, place)
            @test forward isa Reference
            @test string(strip_reference_types(map_reference_backward(proj, io, forward))) == string(place)
        end

        @testset "ESC reverts a structured insertion to a text typein" begin
            turn = _ce_draft()
            _ce_type!(turn, "hi")
            _ce_apply!(ComposerInsertPartOperation(turn))    # → DocumentInsertion
            _ce_type!(turn, "jul")
            _ce_apply!(ComposerRevertOperation(turn))        # ESC
            @test turn.parts[length(turn.parts)].content isa PrimitiveString
            @test length(turn.parts) == 2                    # committed "hi" + fresh typein
        end

        @testset "unknown chooser keyword is a no-op" begin
            turn = _ce_draft()
            _ce_apply!(ComposerInsertPartOperation(turn))    # drop blank → chooser
            _ce_type!(turn, "zzz")
            _ce_apply!(ComposerCommitChooserOperation(turn)) # not a known kind
            @test turn.parts[length(turn.parts)].content isa DocumentInsertion
        end

        @testset "INSERT drops a blank typein" begin
            turn = _ce_draft()
            _ce_apply!(ComposerInsertPartOperation(turn))
            @test length(turn.parts) == 1
            @test turn.parts[1].content isa DocumentInsertion
        end

        @testset "reader: gesture → operation per active state" begin
            proj = ConversationComposerToWidget()
            turn = _ce_draft()
            iom = print_document(proj, turn)

            # text typein. The text keys are the text layer's, Tab among them,
            # which this projection alone does not hold; the composer answers its
            # own keys, and a line break is an edit of the draft's value.
            @test read_intent(proj, nothing, Intent(KeyPress('a'; time = 0.0)), iom).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyDown(:backspace, ModifierKeys(); time = 0.0)), iom).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyPress('\t'; time = 0.0)), iom).operation === nothing
            @test read_intent(proj, nothing, Intent(KeyPress('\n'; time = 0.0)), iom).operation isa ComposerSubmitOperation
            newline = read_intent(proj, nothing, Intent(KeyPress('\n', ModifierKeys(shift=true); time = 0.0)), iom).operation
            @test newline isa ReplaceStringRangeOperation
            @test newline.replacement == "\n"
            @test get_reference_steps(newline.reference) ==
                  Any[FieldReferenceStep("parts"), RangeReferenceStep(0, 1), FieldReferenceStep("content"),
                      FieldReferenceStep("value"), RangeReferenceStep(0, 0)]
            @test read_intent(proj, nothing, Intent(KeyDown(:insert, ModifierKeys(); time = 0.0)), iom).operation isa ComposerInsertPartOperation

            # kind chooser
            _ce_apply!(ComposerInsertPartOperation(turn))
            @test read_intent(proj, nothing, Intent(KeyPress('\n'; time = 0.0)), iom).operation isa ComposerCommitChooserOperation
            @test read_intent(proj, nothing, Intent(KeyDown(:escape, ModifierKeys(); time = 0.0)), iom).operation isa ComposerRevertOperation

            # julia source
            _ce_type!(turn, "julia")
            _ce_apply!(ComposerCommitChooserOperation(turn))
            @test turn.parts[length(turn.parts)].content isa JuliaInsertion
            @test read_intent(proj, nothing, Intent(KeyPress('\n'; time = 0.0)), iom).operation isa ComposerCommitSourceOperation
            @test read_intent(proj, nothing, Intent(KeyPress('\n', ModifierKeys(alt=true); time = 0.0)), iom).operation isa ComposerEvaluateOperation
            @test read_intent(proj, nothing, Intent(KeyPress('\n', ModifierKeys(shift=true); time = 0.0)), iom).operation isa ReplaceStringRangeOperation
        end

        @testset "show: get_projection_gesture_bindings mirrors what the reader fires (fire == show)" begin
            proj = ConversationComposerToWidget()
            turn = _ce_draft()
            iom = print_document(proj, turn)
            descs() = Set(b.description for b in get_projection_gesture_bindings(proj, iom))

            # text typein mode — Submit / New line / Add a structured part / Insert
            @test "Submit" in descs()
            @test "New line" in descs()
            @test "Add a structured part" in descs()
            @test !("Insert character" in descs())        # the text layer's row
            @test !("Choose insertion kind" in descs())   # chooser-only, not here

            # kind chooser mode — Submit is gone, Choose appears
            _ce_apply!(ComposerInsertPartOperation(turn))
            @test "Choose insertion kind" in descs()
            @test !("Submit" in descs())

            # julia source mode — Evaluate + Commit source
            _ce_type!(turn, "julia")
            _ce_apply!(ComposerCommitChooserOperation(turn))
            @test "Evaluate" in descs()
            @test "Commit source" in descs()
        end
    end
end
