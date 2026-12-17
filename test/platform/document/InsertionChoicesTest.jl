# The kinds that a person picks from while typing: a whole name first, then a word
# of a name, and the traits that say what a kind shows and where it stands.

using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.OperationModule: CompoundOperation, ReplaceViewStateOperation
using ProjecturedKernel.SelectionModule: get_selection
using ProjecturedPlatform.DomainModule: DOCUMENT_INSERTION_PLACEHOLDER, DocumentInsertion,
    InsertionCandidates, complete_insertion, compute_insertion_candidates, find_insertion_choices,
    get_insertion_candidates, get_insertion_icon, get_insertion_names, is_element_type,
    make_name_completion, name_completion
using ProjecturedPlatform.SyntaxModule: DocumentInsertionToSyntaxLeaf,
    DomainInsertionToSyntaxLeaf
using ProjecturedPlatform.TextModule: TextBlock, TextDocument, TextInsertion
using ProjecturedPlatform.WidgetModule: OpenContextMenuOperation, WidgetChoiceList,
    WidgetChoiceListToWidget

function test_insertion_choices()
@testset "insertion choices" begin
    @testset "a word of a name finds a kind, after the kinds of which a whole name starts so" begin
        found = find_insertion_choices(Document, "block")
        @test TextBlock in found
        starts(T) = any(name -> startswith(lowercase(name), "block"), get_insertion_names(T))
        @test !starts(TextBlock)
        # The kinds of which a whole name starts so come first.
        whole = filter(starts, found)
        @test found[1:length(whole)] == whole
        # A word match completes, with no continuation: its name does not start so.
        completed = complete_insertion(Document, "block")
        @test completed.state !== :invalid
        any(starts, found) || @test completed.continuation == ""
        # Nothing finds nothing, and an empty text finds every kind that is kept.
        @test isempty(find_insertion_choices(Document, "zzzzz"))
        kept = find_insertion_choices(Document, ""; include = T -> T === TextBlock)
        @test kept == Type[TextBlock]
    end

    @testset "a field keeps the kinds that it offers until the loaded code changes" begin
        kept = InsertionCandidates()
        world = Base.get_world_counter()
        first_read = get_insertion_candidates(kept, Document)
        @test first_read == compute_insertion_candidates(Document)
        # Another root has its own kinds in the same field.
        @test get_insertion_candidates(kept, TextDocument) == compute_insertion_candidates(TextDocument)
        second_read = get_insertion_candidates(kept, Document)
        @test second_read === first_read || Base.get_world_counter() != world
        # A new method is a change of the loaded code, so the next read walks the types again.
        Core.eval(Module(:InsertionCandidatesProbe), :(probe() = 1))
        third_read = get_insertion_candidates(kept, Document)
        @test third_read !== second_read && third_read == second_read
        # A field that is empty needs no kind, so a print of it walks no module.
        unread = InsertionCandidates()
        @test make_name_completion(unread)(DocumentInsertion("")).state === :empty && isempty(unread.types)
        # The completion with the kept kinds gives what the completion with no kept kinds gives.
        complete = make_name_completion(kept)
        for typed in ("", "text", "block", "zzzzz")
            insertion = DocumentInsertion(typed)
            @test complete(insertion) == name_completion(insertion)
        end
    end

    @testset "a kind has no icon and stands as no element unless its domain says so" begin
        @test get_insertion_icon(TextBlock) === nothing
        @test !is_element_type(TextBlock)
    end

    @testset "an empty insertion shows a pale text that names what it takes" begin
        @test DOCUMENT_INSERTION_PLACEHOLDER == "Type a kind"
    end

    @testset "the first key of an insertion opens the list of the kinds it names, and the next keys open it again" begin
        leaf = DocumentInsertionToSyntaxLeaf()
        insertion = with_value_caret(DocumentInsertion(""), 0)
        iomap = print_document(leaf, nothing, insertion, PrinterContext())
        # The text domain answers the key with an edit of the text that the leaf
        # printed, at the caret, and the leaf answers that edit.
        caret = map_reference_forward(leaf, iomap, get_selection(insertion))
        answer = read_intent(leaf, nothing, Intent(ReplaceStringRangeOperation(caret, "c")), iomap).operation
        @test answer isa CompoundOperation
        typed, opened = answer.operations
        @test typed isa ReplaceStringRangeOperation && typed.replacement == "c"
        @test opened isa ReplaceViewStateOperation && opened.operation isa OpenContextMenuOperation
        list = opened.operation.layers[1][2]
        @test list isa WidgetChoiceList && list.query == "c"
        # The rows are the kinds that the text names, the whole-name matches first.
        @test [choice.value for choice in list.find("c")] == first(find_insertion_choices(Document, "c"), 12)
        @test all(choice -> !isempty(choice.label), list.find("c"))
        # The list gives a key of the text on to the field, which keeps the
        # selection, and the next edit of the field opens the list again with the
        # text of the field.
        choice_projection = WidgetChoiceListToWidget()
        listed = print_document(choice_projection, nothing, list, PrinterContext())
        @test read_intent(choice_projection, nothing, Intent(KeyPress('h'; time = 0.0)), listed).operation === nothing
        next = with_value_caret(DocumentInsertion("c"), 1)
        next_iomap = print_document(leaf, nothing, next, PrinterContext())
        reopened = read_intent(leaf, nothing, Intent(ReplaceStringRangeOperation(map_reference_forward(leaf, next_iomap, get_selection(next)), "h")), next_iomap).operation
        list = reopened.operations[2].operation.layers[1][2]
        @test list isa WidgetChoiceList && list.query == "ch"
        listed = print_document(choice_projection, nothing, list, PrinterContext())
        read_list(gesture) = read_intent(choice_projection, nothing, Intent(gesture), listed).operation
        # Return makes a document of the kind of the first row in place of the insertion.
        found = list.find("ch")
        if !isempty(found)
            chosen = read_list(KeyPress('\n'; time = 0.0))
            made = chosen.operations[1].operation
            @test made.operations[1].value isa found[1].value
        end
        # An insertion of a domain, which a person types in place, opens no list.
        domain = DomainInsertionToSyntaxLeaf(TextDocument)
        text = with_value_caret(TextInsertion(""), 0)
        domain_iomap = print_document(domain, nothing, text, PrinterContext())
        domain_caret = map_reference_forward(domain, domain_iomap, get_selection(text))
        @test read_intent(domain, nothing, Intent(ReplaceStringRangeOperation(domain_caret, "b")), domain_iomap).operation isa ReplaceStringRangeOperation
    end
end
end
