# One whole key press of the JSON editor without a window, for a measure in Julia and in Giulia. The steps are those of `EditorThinChain.jl`.

module EditorKeyPress

using Test
using ProjecturedJSON.JsonModule: JsonArray, JsonBool, JsonInsertion, JsonNumber, JsonObject, JsonString, JsonToSyntax
using ProjecturedKernel.CellModule: AbstractCell, ReactiveCell
using ProjecturedKernel.DocumentModule: Document
using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ProjectionModule: print_document, read_intent
using ProjecturedKernel.ReferenceModule: @reference
using ProjecturedKernel.SelectionModule: replace_selection!
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, RecursiveProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics

function make_example_document()
    return JsonObject(
        "name" => JsonString("Alice"),
        "age" => JsonNumber(30),
        "active" => JsonBool(true),
        "address" => JsonObject("street" => JsonString("123 Main St"), "city" => JsonString("Wonderland"), "zip" => JsonString("12345")),
        "scores" => JsonArray(JsonNumber(95), JsonNumber(87), JsonNumber(100)),
        "tags" => JsonArray(JsonString("admin"), JsonString("editor"), JsonString("reviewer")),
        "meta" => JsonObject("created" => JsonString("2025-01-15"), "version" => JsonNumber(2), "draft" => JsonBool(false)),
        "placeholder" => JsonInsertion())
end

function make_example_projection()
    return ChainingProjection(RecursiveProjection(JsonToSyntax()), RecursiveProjection(SyntaxToText()), TextToGraphics(measure = FontFileMeasure()))
end

"The document and its printed form, as `evaluate_operation` needs them."
mutable struct KeyPressHost
    document::Any
    iomap::Any
end

"The number `mark` with the characters of `text` added, by the rule of FNV-1a. Each language gives the same number for the same text."
function add_to_mark(mark::UInt64, text::String)::UInt64
    for place in 1:ncodeunits(text)
        mark = xor(mark, UInt64(codeunit(text, place))) * 0x00000100000001b3
    end
    return mark
end

"Read each cell that the value `root` reaches, as a paint of the window does, and count the values."
function read_all_cells(root)::Int
    seen = Base.IdSet{Any}()
    waiting = Any[root]
    while !isempty(waiting)
        value = pop!(waiting)
        (value === nothing || isbits(value) || value isa Union{Number, String, Symbol, Type, Function, AbstractDict}) && continue
        value in seen && continue
        push!(seen, value)
        if value isa ReactiveCell
            push!(waiting, value[])
        elseif value isa Vector
            for item in value
                push!(waiting, item)
            end
        else
            for index in 1:fieldcount(typeof(value))
                isdefined(value, index) && push!(waiting, getfield(value, index))
            end
        end
    end
    return length(seen)
end

"""
A number for the plain values of the picture `root`: the names, the numbers and the texts of its parts, in their order. Two pictures with
the same number show the same.
"""
function compute_picture_mark(root)::UInt64
    seen = Base.IdSet{Any}()
    waiting = Any[root]
    mark = 0xcbf29ce484222325
    while !isempty(waiting)
        value = pop!(waiting)
        if value === nothing || value isa Union{Bool, Int, Int32, Int16, UInt8, Float64, String, Symbol}
            mark = add_to_mark(mark, string(value, ";"))
        elseif value isa ReactiveCell
            push!(waiting, value[])
        elseif value isa Vector
            mark = add_to_mark(mark, string(length(value), ";"))
            append!(waiting, value)
        elseif value isa Document || value isa AbstractCell || value isa Tuple
            value in seen && continue
            ismutable(value) && push!(seen, value)
            for index in 1:fieldcount(typeof(value))
                isdefined(value, index) && push!(waiting, getfield(value, index))
            end
        end
    end
    return mark
end

"Open the document and print it for the first time."
function open_example(projection)
    document = make_example_document()
    replace_selection!(document, @reference(document, entries[1].value.value{2}))
    host = KeyPressHost(document, print_document(projection, document))
    read_all_cells(host.iomap.output)
    return host
end

"Give the document the key press `x`."
function press_key!(host::KeyPressHost, projection)
    operation = read_intent(projection, nothing, Intent(KeyPress('x'; time = 0.0)), host.iomap).operation
    evaluate_operation(host, operation)
    return nothing
end

"Print the whole document again, and read each cell of the picture."
function draw_again!(host::KeyPressHost, projection)::Int
    host.iomap = print_document(projection, host.document)
    return read_all_cells(host.iomap.output)
end

get_name_text(host::KeyPressHost) = host.document.entries[1].value.value

"Do the whole work `count` times, each time with a new document, and print the nanoseconds of the first draw, the key press and the second draw, and the mark of the last picture."
function measure_key_press(arguments::Vector{String})
    projection = make_example_projection()
    for round in 1:parse(Int, arguments[1])
        start = time_ns()
        host = open_example(projection)
        opened = time_ns()
        press_key!(host, projection)
        pressed = time_ns()
        values = draw_again!(host, projection)
        drawn = time_ns()
        println("round ", round, " ", Int(opened - start), " ", Int(pressed - opened), " ", Int(drawn - pressed), " ", values, " ", get_name_text(host), " ", compute_picture_mark(host.iomap.output))
    end
    return nothing
end

function test_key_press()
    @testset "one key press" begin
        projection = make_example_projection()
        host = open_example(projection)
        @test get_name_text(host) == "Alice"
        press_key!(host, projection)
        draw_again!(host, projection)
        @test get_name_text(host) == "Alxice"
    end
    @testset "the measure" begin
        measure_key_press(["1"])
        @test true
    end
end

end
