# A Markdown image that holds the picture file of its url renders an inline image in
# the rendered view: one position of the flat caret space of `SyntaxToText`. Every
# walk over it runs without an error, and an edit of the image through its syntax
# declines, so the image stays in the document.

using ProjecturedKernel.EventModule: KeyDown, ModifierKeys
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: ReplaceReferencedValueOperation, evaluate_operation
using ProjecturedKernel.ProjectionModule: PrinterContext, print_document, read_intent
using ProjecturedKernel.SelectionModule: clear_selection!, set_selection!
using ProjecturedMarkdown.MarkdownModule: MarkdownImage, MarkdownImageToStyledNode,
    MarkdownParagraph, MarkdownRoot, MarkdownText
using ProjecturedPlatform.StyleModule: FixedMeasure, ImageFile
using ProjecturedPlatform.TextModule: is_text_element_write

"""
    test_markdown_image_leaf()

The walks over a Markdown image leaf with a real image file, in the plain and the
rendered view, and Backspace and Delete at each caret of the rendered view.
"""
function test_markdown_image_leaf()
@testset "a markdown image with a real image file" begin
    image = joinpath(@__DIR__, "..", "..", "..", "asset", "image", "file.png")
    # The image holds its picture, as the open of its page gives it.
    function make_held_image(path, picture = ImageFile(path))
        node = MarkdownImage("logo", path)
        node.picture = path => picture
        node
    end
    picture = ImageFile(image)
    make_document() = MarkdownRoot([MarkdownParagraph([MarkdownText("see "), make_held_image(image, picture),
                                                       MarkdownText(" the end.")])])
    measure = FixedMeasure(10, 12, 4, 0)
    projections = (plain = () -> make_markdown_projection_example(measure = measure),
                   rendered = () -> make_markdown_rendered_projection_example(measure = measure))
    for (name, make_projection) in pairs(projections)
        @testset "$name" begin
            @test isempty(walk_printer_output(make_document(), make_projection())[1])
            @test isempty(walk_repl_loop(make_document(), make_projection()))
            @test isempty(explore_position_selections(make_document(), make_projection())[2])
            test_text_navigation_invariants("markdown image $name", make_document(), make_projection())
        end
    end

    # The rendered view shows the image. At every caret of a walk to the right,
    # Backspace and Delete make no element write, and the image stays.
    @testset "an edit of the image declines" begin
        walk = ProjecturedPlatformTest._walk_cursor(make_document(), projections.rendered(),
                                                     ProjecturedPlatformTest.TEXT_WALK_RIGHT)
        @test walk.error === nothing
        for place in walk.paths, key in (:backspace, :delete)
            document = make_document()
            projection = projections.rendered()
            clear_selection!(document)
            set_selection!(document, place)
            op = read_intent(projection, nothing, Intent(KeyDown(key, ModifierKeys(); time = 0.0)), print_document(projection, document)).operation
            @test !is_text_element_write(op)
            op isa ReplaceReferencedValueOperation && continue
            op === nothing || evaluate_operation(_MarkdownImageEditor(document), op)
            @test document.elements[1].content[2] isa MarkdownImage
        end
    end

    # The image span asks for the size of its file, and the pixels have no read.
    @testset "the image span asks for the size" begin
        file = normpath(image)
        held = ImageFile(file)
        ProjecturedPlatformTest.test_image_span_size_work(file) do
            node = print_document(MarkdownImageToStyledNode(), nothing, make_held_image(file, held),
                                  PrinterContext()).output
            node.children[2].value
        end
    end
end
end # test_markdown_image_leaf

# The editor an operation is applied against: the document, and no view.
mutable struct _MarkdownImageEditor
    document::Any
end
