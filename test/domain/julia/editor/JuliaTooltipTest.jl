# The computed tooltips of Julia: a definition says what to pass, and a documented
# one says what it is for as well.

using ProjecturedJulia.JuliaModule: JuliaDocstring, JuliaFile, JuliaFunction,
    compute_julia_signature, parse_julia
using ProjecturedKernel.GestureBindingModule: collect_document_gesture_bindings,
    read_gesture
using ProjecturedKernel.GestureModule: MouseDwell
using ProjecturedKernel.OperationModule: get_wrapped_operation
using ProjecturedKernel.ReferenceModule: search_documents
using ProjecturedPlatform.TooltipModule: TooltipNote

# The content of the one layer that the dwell binding of `document` answers, or
# `nothing` when the binding does not answer.
function _read_julia_tooltip(document)
    operation = read_gesture(document, MouseDwell(0, 0; time = 0.0))
    operation === nothing ? nothing : only(get_wrapped_operation(operation).layers)[2]
end

function test_julia_tooltip()
@testset "a Julia definition says what it is" begin

_function() = parse_julia("function add(a::Int, b)::Int\n    a + b\nend")

@testset "a function answers its signature" begin
    found = search_documents(_function(), node -> node isa JuliaFunction)
    @test !isempty(found)
    @test compute_julia_signature(first(found)) == "add(a::Int, b)::Int"
    note = _read_julia_tooltip(first(found))
    @test note isa TooltipNote
    @test note.title == "add"
    @test note.code == "add(a::Int, b)::Int"
end

@testset "a signature names the keyword parameters after the `;`" begin
    found = search_documents(parse_julia("function scale(p, factor = 2; by = 1.5, unit)\n    p\nend"),
                             node -> node isa JuliaFunction)
    @test compute_julia_signature(first(found)) == "scale(p, factor; by, unit)"
end

@testset "a documented function answers the prose as well" begin
    source = "\"\"\"\nAdd two numbers.\n\"\"\"\nfunction add(a, b)\n    a + b\nend"
    found = search_documents(parse_julia(source), node -> node isa JuliaDocstring)
    @test !isempty(found)
    note = _read_julia_tooltip(first(found))
    # The name and the signature, because a caller reads what to pass before
    # why, and the prose as the text.
    @test note.title == "add"
    @test note.code == "add(a, b)"
    @test occursin("Add two numbers.", note.text)
end

@testset "a documented field answers its documentation" begin
    source = "struct Point\n    \"The x of the point.\"\n    x::Float64\nend"
    found = search_documents(parse_julia(source), node -> node isa JuliaDocstring)
    @test length(found) == 1
    @test occursin("The x of the point.", _read_julia_tooltip(first(found)).text)
end

@testset "each binding has the name that a command shows" begin
    names = [binding.name for binding in collect_document_gesture_bindings(JuliaFunction)
             if binding.domain == "tooltip"]
    @test names == ["Show the signature"]
    names = [binding.name for binding in collect_document_gesture_bindings(JuliaDocstring)
             if binding.domain == "tooltip"]
    @test names == ["Show the documentation"]
    # The table of a file counts once, though it names the files of one format.
    file = JuliaFile("a.jl", parse_julia("f(1)"))
    names = [binding.name for binding in collect_document_gesture_bindings(typeof(file))
             if binding.domain == "tooltip"]
    @test names == ["Show the function that is called"]
end

end # @testset
end # function
