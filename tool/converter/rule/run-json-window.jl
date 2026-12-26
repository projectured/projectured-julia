# Runs the tests of the JSON editor in its window, all 1,000 inputs, all events and the sessions in Julia, for the list of the methods that run. JsonWindowRules.jl has
# the command. With two arguments, the first event and the step, a run takes only these events, so many processes can share them.
# An executable on another computer finds no font in the folder of the checkout, so the run also looks for one that is not at its place.

import Logging, SimpleDirectMediaLayer, ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON
# Giulia gets no lines of the log, so the methods that only write them are not in the list.
Logging.disable_logging(Logging.Error)
include(joinpath(@__DIR__, "JsonWindow.jl"))

# Giulia lists no types of a program, so the converter asks Julia for the kinds of the Insert menu. The methods that only their computation calls must not be in
# the list, so another process computes the kinds. Here `compute_insertion_candidates` gets them, and it does no more work.
const KIND_ROOTS = [ProjecturedJSON.JsonModule.JsonDocument, ProjecturedKernel.DocumentModule.Document]
const KIND_PROGRAM = "using ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL, ProjecturedJSON; foreach(root -> println(join([string(parentmodule(kind), '.', nameof(kind)) for kind in " *
    "ProjecturedPlatform.DomainModule.compute_insertion_candidates(root)], ' ')), [$(join(KIND_ROOTS, ", "))])"
const KIND_LINES = readlines(`$(first(Base.julia_cmd())) --startup-file=no --project=$(Base.active_project()) -e $KIND_PROGRAM`)
const KINDS = Dict{Type, Vector{Type}}(root => Type[eval(Meta.parse(name)) for name in split(line)] for (root, line) in zip(KIND_ROOTS, KIND_LINES))
@eval ProjecturedPlatform.DomainModule begin
    compute_document_types(root::Type) = $KINDS[root]
    _is_domain_entry(T::Type) = true
    insertable(T::Type) = true
end
include(joinpath(@__DIR__, "JsonWindowTest.jl"))
println(JsonWindowTest.test_first_picture(), " ", JsonWindowTest.test_window_inputs(), " ", JsonWindowTest.test_key_and_click_events(), " ", JsonWindow.compute_text_number(JsonWindow.run_json_windows(1000)))
JsonWindow.run_json_events(identity, parse(Int, get(ARGS, 1, "1")), parse(Int, get(ARGS, 2, "1")))
JsonWindow.run_json_editor(["session"])
# The caret of the JSON window blinks, so the loop comes back 30 times in a second. A window without a clock waits here.
ProjecturedSDL.SdlModule._wait_for_queued_event(1)
println(ProjecturedPlatform.StyleModule.font_file("no folder/no font.ttf"))
