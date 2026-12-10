# BookToSyntax: the structure a book renders as.
#
# Three of the five rules are hand-written rather than `@projection_template`,
# because their mapping cannot be expressed by the markers — a conditional
# author leaf in front of a spliced collection, a title leaf fusing numbering
# with title at a character offset, and a per-item bullet decorator. Those three
# are what this suite pins down; the templated rules carry their own generic
# coverage.
#
# The constructors are positional: `@document` generates an all-positional form
# that fills a trailing run of defaults, not a keyword form.

using Test

using ProjecturedBook.BookModule: BookBook, BookChapter, BookList, BookParagraph,
    BookPicture, BookToSyntax
using ProjecturedKernel.DeviceModule: Device
using ProjecturedKernel.EditorModule: build_editor, drain_operations!, run_frame!
using ProjecturedKernel.ProjectionModule: print_document
using ProjecturedKernel.ReferenceModule: get_edited_document
using ProjecturedPlatform.DomainModule: is_document_held
using ProjecturedPlatform.FileChangeModule: get_session_file_change_store
using ProjecturedPlatform.FileFormatModule: find_open_file_document
using ProjecturedPlatform.FileSystemModule: open_file!
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.PaneModule: close_pane!
using ProjecturedPlatform.PrimitiveModule: PrimitiveString
using ProjecturedPlatform.ProjectionAlgebraModule: RecursiveProjection
using ProjecturedPlatform.SerializationModule: print_pred_text
using ProjecturedPlatform.StyleModule: FixedMeasure, ImageFile
using ProjecturedPlatform.SyntaxModule: SyntaxToText, render
using ProjecturedPlatform.TextModule: TextBlock, TextLine, TextString, get_flat_string

"""
    test_book_to_syntax()

The book, chapter and list rules: what renders, what an absent author does, and
how numbering fuses into the chapter title.
"""
function test_book_to_syntax()
@testset "BookToSyntax" begin

b2s = RecursiveProjection(BookToSyntax())
render(doc) = get_flat_string(
    print_document(RecursiveProjection(SyntaxToText()),
                   print_document(b2s, doc).output).output)
para(text) = BookParagraph(TextBlock(TextLine(TextString(text))))

    @testset "a book renders its title, and its author only when it has one" begin
        text = render(BookBook("The Title", "An Author"))
        @test occursin("The Title", text)
        @test occursin("An Author", text)

        # `author` defaults to nothing, and the leaf disappears rather than
        # rendering an empty line — that conditional is why the rule is
        # hand-written.
        anonymous = render(BookBook("Just A Title"))
        @test occursin("Just A Title", anonymous)
        @test !occursin("An Author", anonymous)
        @test count('\n', anonymous) < count('\n', text)
    end

    @testset "a chapter fuses its numbering into the title" begin
        numbered = render(BookChapter("Beginnings", "1"))
        @test occursin("Beginnings", numbered)
        @test occursin("1", numbered)
        # Numbering defaults to empty, and then only the title shows.
        plain = render(BookChapter("Beginnings"))
        @test occursin("Beginnings", plain)
        @test length(plain) < length(numbered)
    end

    @testset "a book splices its elements" begin
        text = render(BookBook("Whole", nothing,
                               [BookChapter("One", "1"), BookChapter("Two", "2")]))
        @test occursin("Whole", text)
        @test occursin("One", text)
        @test occursin("Two", text)
        # The chapters land in document order, not sorted or reversed.
        @test findfirst("One", text).start < findfirst("Two", text).start
    end

    @testset "a list decorates each item" begin
        # The bullet is a per-item decorator wrapping each whole projected
        # element, which is the other reason a rule stayed hand-written.
        one = render(BookList([para("alpha")]))
        two = render(BookList([para("alpha"), para("beta")]))
        @test occursin("alpha", one)
        @test occursin("beta", two)
        @test length(two) > length(one)
    end

    @testset "a paragraph renders the flat string of its text" begin
        # An edit of the leaf goes back into the text by `splice_value!` at the
        # same offset, so the leaf holds one character for each flat position:
        # here the break between the two lines.
        content = TextBlock(TextLine(TextString("ab")), TextLine(TextString("cd")))
        @test occursin("ab\ncd", render(BookParagraph(content)))
    end

    @testset "an empty book still prints" begin
        # A book with no elements is a reachable intermediate state, so it must
        # render rather than throw.
        @test occursin("Empty", render(BookBook("Empty")))
    end

    @testset "the picture span asks for the size of its file" begin
        file = normpath(joinpath(@__DIR__, "..", "..", "..", "..", "asset", "image", "file.png"))
        held = ImageFile(file)
        ProjecturedPlatformTest.test_image_span_size_work(file) do
            picture = BookPicture(file, "logo")
            picture.picture = file => held
            print_document(b2s, picture).output.children[2].value
        end
        # A picture file in the content, as a `.pred` file gives it, draws that file.
        @test print_document(b2s, BookPicture(held, "logo")).output.children[2].value.content === held
        # A path that the picture holds no file for shows the path as text.
        @test print_document(b2s, BookPicture(file, "logo")).output.children[2].value isa TextString
    end

    @testset "a picture of a book in a file in a tab holds one picture of its path" begin
        asset = normpath(joinpath(@__DIR__, "..", "..", "..", "..", "asset", "image"))
        folder = mktempdir()
        chart = joinpath(folder, "chart.png")
        cp(joinpath(asset, "file.png"), chart)
        book = BookBook("Guide")
        push!(book.elements, BookPicture("chart.png", "Chart"))
        push!(book.elements, BookPicture("https://example.org/a.png", "Web"))
        path = joinpath(folder, "guide.pred")
        write(path, print_pred_text(book))
        editor = build_editor(PrimitiveString("x"), NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0));
                              backend = HeadlessBackend(), devices = Device[], window = false, tabs = true,
                              appearance = false, settings = false, file_change = true)
        try
            # The window holds its tabs before the file opens.
            drain_operations!(editor)
            run_frame!(editor)
            store = get_session_file_change_store(; editor)
            tab = open_file!(path; editor)
            drain_operations!(editor)
            run_frame!(editor)
            elements = get_edited_document(find_open_file_document(path; editor)).elements
            picture = find_open_file_document(chart; editor)
            @test picture isa ImageFile && elements[1].picture == ("chart.png" => picture)
            @test elements[2].picture === nothing
            @test is_document_held(editor, picture) && count(watch -> watch.receiver === picture, store.files) == 1
            @test print_document(b2s, elements[1]).output.children[2].value.content === picture
            close_pane!(tab; editor)
            drain_operations!(editor)
            run_frame!(editor)
            @test find_open_file_document(chart; editor) === nothing
        finally
            foreach(step -> step(editor), editor.stop_steps)
        end
    end

end # @testset "BookToSyntax"
end # test_book_to_syntax
