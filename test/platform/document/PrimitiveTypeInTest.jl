# The type-in of a number: a key whose text the number can not show replaces the
# number with a `PrimitiveInsertion` of that text, and the type-in becomes a number
# again at the key whose text a number shows exactly, and at Enter. The tests type
# through a real editor, on the natural renderer, which draws a primitive through
# the text domain, and on a renderer that draws it through the syntax domain. A key
# with Shift selects a part of a value, and a key replaces that part.

using ProjecturedKernel.DeviceModule: Display, Keyboard, Mouse
using ProjecturedKernel.EditorModule: build_editor, run_frame!
using ProjecturedKernel.EventModule: KeyPress, find_typed_character
using ProjecturedKernel.SelectionModule: get_selection, set_selection!
using ProjecturedKernelExample: HeadlessBackend, push_event!
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.PrimitiveModule: PrimitiveBool, PrimitiveInsertion,
    PrimitiveNumber
using ProjecturedPlatform.StyleModule: Appearance, FixedMeasure, FontFileMeasure
using ProjecturedPlatform.SyntaxModule: PrimitiveInsertionToSyntaxLeaf,
    PrimitiveNumberToSyntaxLeaf
using ProjecturedPlatform.TextModule: PrimitiveNumberToText, TextToGraphics

# The natural renderer with a row that draws each primitive on its own through
# the syntax domain. Inside a syntax tree, which a collection of the syntax
# domain prints, the tree maps a key back itself, so the reader of the leaf, and
# the rule of the type-in, do not run there.
_ti_syntax_renderer() = NaturalToGraphics(measure = FontFileMeasure(), extra = Pair{Type,Any}[
    PrimitiveDocument => ChainingProjection(
        RecursiveProjection(TypeDispatchingProjection(
            ProjecturedPlatform.SyntaxModule.make_natural_to_syntax_dispatch(; appearance = Appearance()))),
        RecursiveProjection(ProjecturedPlatform.SyntaxModule.SyntaxToText()),
        TextToGraphics(; measure = FontFileMeasure()))])

_ti_renderers() = (("the text domain", () -> NaturalToGraphics(measure = FontFileMeasure())),
                   ("the syntax domain", _ti_syntax_renderer))

# An editor on `document` with no window and no feature of a window, after its
# first frame.
# The event that a key gives its meaning by: the KeyPress of the character it
# types, or its KeyDown.
function _ti_key_event(key, modifiers)
    character = find_typed_character(key)
    character === nothing ? KeyDown(key, modifiers; time = 0.0) :
                            KeyPress(character, modifiers; time = 0.0)
end

function _ti_editor(document; projection = NaturalToGraphics(measure = FontFileMeasure()), keywords...)
    backend = HeadlessBackend()
    editor = build_editor(document, projection;
                          backend, devices = ProjecturedKernel.DeviceModule.Device[Keyboard(), Mouse(), Display()],
                          window = false, appearance = false, settings = false, tabs = false,
                          focus_cycling = false, keywords...)
    run_frame!(editor)
    (editor, backend)
end

_ti_press!(editor, backend, events...) =
    (foreach(event -> push_event!(backend, event), events); run_frame!(editor))

_ti_key(character) = KeyPress(character; time = 0.0)
_ti_down(key; ctrl = false) = _ti_key_event(key, ModifierKeys(ctrl = ctrl))

# The caret at `k` in the value of the first element of a list, after `prefix`.
_ti_caret(k; prefix = ()) =
    Reference(prefix..., RangeReferenceStep(0, 1), FieldReferenceStep("value"), RangeReferenceStep(k, k))

_ti_selection(editor) = repr(strip_reference_types(get_selection(editor.document)))

# A list of two values, numbers by default, with the caret at `k` in the first,
# in an editor.
function _ti_list_editor(k; values = Any[PrimitiveNumber(12), PrimitiveNumber(7)], keywords...)
    list = CellVector(values)
    editor, backend = _ti_editor(list; keywords...)
    root = editor.document
    prefix = root === list ? () : (FieldReferenceStep("content"),)
    set_selection!(root, annotate_reference_types(root, _ti_caret(k; prefix)))
    run_frame!(editor)
    (editor, backend, list)
end

function test_primitive_type_in()
@testset "the type-in of a number" begin

@testset "a text parses as a primitive, and a number shows a text exactly or not" begin
    @test parse_primitive_document(PrimitiveNumber, "12").value === 12
    @test parse_primitive_document(PrimitiveNumber, "1.5").value === 1.5
    @test parse_primitive_document(PrimitiveNumber, "1e") === nothing
    @test parse_primitive_document(PrimitiveNumber, "") === nothing
    @test parse_primitive_document(PrimitiveBool, "true").value === true
    @test parse_primitive_document(PrimitiveBool, "yes") === nothing
    @test parse_primitive_document(PrimitiveString, "yes").value == "yes"
    @test find_exact_primitive_document((PrimitiveNumber,), "-5").value === -5
    @test find_exact_primitive_document((PrimitiveNumber,), "12.") === nothing
    @test find_exact_primitive_document((PrimitiveNumber,), "1.50") === nothing
    @test find_exact_primitive_document((PrimitiveNumber,), "007") === nothing
    @test find_primitive_document((PrimitiveNumber,), "1.50").value === 1.5
    @test get_primitive_text(PrimitiveNumber(nothing)) == ""
end

@testset "keys that a number can not show make a type-in, and a number comes back, in $domain" for
        (domain, renderer) in _ti_renderers()
    editor, backend, list = _ti_list_editor(2; projection = renderer())
    steps = [(_ti_down(:backspace), PrimitiveNumber,    1,       "[1].value{1}"),
             (_ti_down(:backspace), PrimitiveInsertion, "",      "[1].value{0}"),
             (_ti_key('-'),         PrimitiveInsertion, "-",     "[1].value{1}"),
             (_ti_key('5'),         PrimitiveNumber,    -5,      "[1].value{2}"),
             (_ti_key('.'),         PrimitiveInsertion, "-5.",   "[1].value{3}"),
             (_ti_key('2'),         PrimitiveNumber,    -5.2,    "[1].value{4}"),
             (_ti_key('e'),         PrimitiveInsertion, "-5.2e", "[1].value{5}"),
             (_ti_key('3'),         PrimitiveInsertion, "-5.2e3", "[1].value{6}"),
             (_ti_down(:return),    PrimitiveNumber,    -5200.0, "[1].value{7}")]
    for (event, type, value, selection) in steps
        _ti_press!(editor, backend, event)
        @test list[1] isa type
        @test isequal(list[1].value, value)
        @test _ti_selection(editor) == selection
    end
    @test list[2].value === 7
    @test list[1] isa PrimitiveNumber
end

@testset "a type-in in a number is limited to a number" begin
    editor, backend, list = _ti_list_editor(2)
    _ti_press!(editor, backend, _ti_key('.'))
    @test list[1] isa PrimitiveInsertion
    @test list[1].allowed_types == (PrimitiveNumber,)
    leaf = PrimitiveInsertionToSyntaxLeaf()
    @test leaf.commit(list[1], "abc") === nothing
    @test leaf.commit(PrimitiveInsertion(), "true").value === true
    @test leaf.commit(PrimitiveInsertion(), "abc").value == "abc"
end

@testset "a letter changes no number" begin
    editor, backend, list = _ti_list_editor(2)
    _ti_press!(editor, backend, _ti_key('x'))
    @test list[1] isa PrimitiveNumber && list[1].value === 12
end

@testset "the text of a type-in is green when it parses and red when it does not" begin
    leaf = PrimitiveInsertionToSyntaxLeaf()
    limited(text) = PrimitiveInsertion(; value = text, allowed_types = (PrimitiveNumber,))
    @test leaf.completion(limited("")).state === :empty
    @test leaf.completion(limited("-")).state === :invalid
    @test leaf.completion(limited("1.50")).state === :unambiguous
end

@testset "Escape in a type-in puts an empty number, which takes a digit, in $domain" for
        (domain, renderer) in _ti_renderers()
    editor, backend, list = _ti_list_editor(2; projection = renderer())
    _ti_press!(editor, backend, _ti_key('e'))
    @test list[1] isa PrimitiveInsertion
    _ti_press!(editor, backend, _ti_down(:escape))
    @test list[1] isa PrimitiveNumber && list[1].value === nothing
    @test _ti_selection(editor) == "[1].value{0}"
    _ti_press!(editor, backend, _ti_key('5'))
    @test list[1] isa PrimitiveNumber && list[1].value === 5
end

@testset "undo takes back the key that made a type-in" begin
    editor, backend, list = _ti_list_editor(2; undo = true)
    _ti_press!(editor, backend, _ti_key('.'))
    @test list[1] isa PrimitiveInsertion
    _ti_press!(editor, backend, _ti_down(:z; ctrl = true))
    @test list[1] isa PrimitiveNumber && list[1].value === 12
end

@testset "a duplicate and a .pred save keep the limit of a type-in" begin
    insertion = PrimitiveInsertion(; value = "-5.", allowed_types = (PrimitiveNumber,))
    duplicate = copy_document(DuplicatePolicy(), insertion)
    @test duplicate !== insertion
    @test duplicate.value == "-5." && duplicate.allowed_types == (PrimitiveNumber,)
    serialization = ProjecturedPlatform.SerializationModule
    text = serialization.print_pred_text(insertion)
    @test occursin("allowed_types = (PrimitiveNumber,)", text)
    loaded = serialization.parse_pred_text(text)
    @test loaded isa PrimitiveInsertion
    @test loaded.value == "-5." && loaded.allowed_types == (PrimitiveNumber,)
end

@testset "only a dispatch that prints the type-in turns it on" begin
    @test !PrimitiveNumberToSyntaxLeaf().allows_type_in
    @test PrimitiveNumberToSyntaxLeaf(; allows_type_in = true).allows_type_in
    @test !PrimitiveNumberToText().allows_type_in
end

@testset "a Bool switches with one key, in $domain" for (domain, renderer) in _ti_renderers()
    editor, backend, list = _ti_list_editor(0; values = Any[PrimitiveBool(false), PrimitiveBool(true)],
                                            projection = renderer())
    for (event, value) in ((_ti_key('t'), true), (_ti_key('f'), false), (_ti_key(' '), true),
                           (_ti_key(' '), false), (_ti_key('x'), false))
        _ti_press!(editor, backend, event)
        @test list[1] isa PrimitiveBool && list[1].value === value
    end
    @test list[2].value === true
end

# The selection after each of the keys with Shift, from the caret at 1 in a value
# whose text is `value`. `last` is the length of the text.
_ti_part(first, last) = first == last ? "[1].value{$first}" :
                        last == first + 1 ? "[1].value[$last]" : "[1].value{$first:$last}"
_ti_shift_steps(last) = ((:right, _ti_part(1, 2)), (:right, _ti_part(1, 3)), (:end, _ti_part(1, last)),
                         (:left, _ti_part(1, last - 1)))

@testset "Shift selects a part of a number and of a Bool, as in a text, in $domain" for
        (domain, renderer) in _ti_renderers()
    for (value, last) in ((PrimitiveNumber(120), 3), (PrimitiveNumber(12.5), 4), (PrimitiveBool(true), 4),
                          (PrimitiveString("abc"), 3))
        before = value.value
        editor, backend, list = _ti_list_editor(1; values = Any[value, PrimitiveNumber(7)], projection = renderer())
        for (key, selection) in _ti_shift_steps(last)
            _ti_press!(editor, backend, KeyDown(key, ModifierKeys(shift = true); time = 0.0))
            @test _ti_selection(editor) == selection
        end
        @test list[1] === value && value.value === before
    end
end

@testset "a key replaces the selected part of a number, as in a text, in $domain" for
        (domain, renderer) in _ti_renderers()
    for (value, event, edited, selection) in (
            (PrimitiveNumber(120), _ti_key('7'), 170, "[1].value{2}"),
            (PrimitiveNumber(120), _ti_down(:delete), 10, "[1].value{1}"),
            (PrimitiveNumber(12.5), _ti_key('7'), 17.5, "[1].value{2}"),
            (PrimitiveNumber(12.5), _ti_down(:backspace), 1.5, "[1].value{1}"),
            (PrimitiveNumber(120), _ti_key('x'), 120, "[1].value[2]"),
            (PrimitiveBool(true), _ti_key('f'), false, "[1].value[2]"),
            (PrimitiveString("abc"), _ti_key('7'), "a7c", "[1].value{2}"))
        editor, backend, list = _ti_list_editor(1; values = Any[value, PrimitiveNumber(7)], projection = renderer())
        _ti_press!(editor, backend, KeyDown(:right, ModifierKeys(shift = true); time = 0.0))
        _ti_press!(editor, backend, event)
        @test isequal(list[1].value, edited)
        @test _ti_selection(editor) == selection
        @test list[2].value === 7
    end
end

# The texts that a graphics tree draws, in their order.
function _ti_texts(node, found = String[])
    if node isa GraphicsCanvas
        foreach(element -> _ti_texts(element, found), node.elements)
    elseif node isa GraphicsViewport
        _ti_texts(node.content, found)
    elseif node isa GraphicsText
        push!(found, string(node.text))
    end
    found
end

@testset "the natural renderer draws a primitive with no quotes, and a type-in its placeholder" begin
    natural = NaturalToGraphics(measure = FixedMeasure(8, 12, 4, 0))
    drawn(document) = join(_ti_texts(print_document(natural, document).output))
    @test drawn(PrimitiveString("item 1")) == "item 1"
    @test drawn(CellVector(Any[PrimitiveString("a"), PrimitiveNumber(2), PrimitiveBool(true)])) == "a2true"
    @test drawn(PrimitiveInsertion(; allowed_types = (PrimitiveNumber,))) == "enter a value"
    @test drawn(PrimitiveInsertion(; allowed_types = (PrimitiveNumber,), placeholder = "missing")) == "missing"
    @test drawn(PrimitiveInsertion(; value = "1e", allowed_types = (PrimitiveNumber,))) == "1e"
end

end # @testset
end
