# The use of the editor whose methods are the list "thin chain": a JSON document gets one key
# press and is printed again. It has no window. The coverage file has the lines that ran.
#
#     julia --startup-file=no --project=environment/all --code-coverage=<file>.info tool/converter/rule/EditorThinChain.jl
#
# The tool write-method-list.jl then makes the list from the coverage file.

using ProjecturedKernel, ProjecturedPlatform, ProjecturedJSON
using ProjecturedKernel.CellModule: ReactiveCell
using ProjecturedKernel.ProjectionModule: print_document, read_intent
using ProjecturedKernel.EventModule: KeyPress
using ProjecturedKernel.IntentModule: Intent
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.SelectionModule: replace_selection!
using ProjecturedKernel.ReferenceModule: @reference

const EXAMPLE_FOLDER = joinpath(@__DIR__, "..", "..", "..", "example", "domain", "json")
include(joinpath(EXAMPLE_FOLDER, "JsonDocumentExample.jl"))
include(joinpath(EXAMPLE_FOLDER, "JsonProjectionExample.jl"))

"The document and its printed form, as `evaluate_operation` needs them."
mutable struct ChainHost
    document::Any
    iomap::Any
end

"Read each cell that the value `root` reaches, as a paint of the window does."
function read_all_cells(root)
    seen = IdDict{Any, Nothing}()
    waiting = Any[root]
    while !isempty(waiting)
        value = pop!(waiting)
        (value === nothing || isbits(value) || value isa Union{Number, AbstractString, Symbol, Type, Module, Function, AbstractDict, WeakRef, Ptr}) && continue
        haskey(seen, value) && continue
        seen[value] = nothing
        if value isa ReactiveCell
            push!(waiting, value[])
        elseif value isa AbstractArray
            append!(waiting, Any[value[index] for index in eachindex(value) if isassigned(value, index)])
        else
            append!(waiting, Any[getfield(value, index) for index in 1:nfields(value) if isdefined(value, index)])
        end
    end
    return nothing
end

"Open the document, give it the key press `x` in a text, and print it again."
function run_thin_chain()
    document, projection = make_json_document_example(), make_json_projection_example()
    replace_selection!(document, @reference(document, entries[1].value.value{2}))
    host = ChainHost(document, print_document(projection, document))
    read_all_cells(host.iomap.output)
    old = host.document.entries[1].value.value
    operation = read_intent(projection, nothing, Intent(KeyPress('x'; time = 0.0)), host.iomap).operation
    evaluate_operation(host, operation)
    host.iomap = print_document(projection, host.document)
    read_all_cells(host.iomap.output)
    new = host.document.entries[1].value.value
    new != old && occursin('x', new) || error("the key press did not change the text: ", new)
    return new
end

# The load of the packages also runs lines of the program, and they are no part of the chain.
Base.JLOptions().code_coverage == 0 && error("start Julia with --code-coverage=<file>.info")
ccall(:jl_clear_coverage_data, Cvoid, ())
println("the text after the key press: ", run_thin_chain())
