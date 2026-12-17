"""
    EditorModule

The editor loop: it reads input, evaluates the operation that the input makes on the
document, and prints the result. Each frame: poll input via the backend, call
run_read_stage! to produce a domain operation, apply the operation to the document
via run_evaluate_stage!, call run_print_stage! and render the updated canvas. The
latest IoMap is retained between frames so the reader has access to the current
coordinate mapping.

The module lives in eleven fragments that share this namespace:

- [`Editor.jl`](Editor.jl) — `Editor`, its constructor, the invalidation of its
  projection, the editor as the start of a reference, and its fault store.
- [`Inbox.jl`](Inbox.jl) — `post_operation!`, `wake_editor!`,
  `drain_operations!`, and the calls that another task runs on the editor task.
- [`Feeds.jl`](Feeds.jl) — `InboxFeed`, the timeout of the wait, the frame
  measurements and the parts of a frame, and `drain_feeds!`.
- [`ReadEvaluatePrint.jl`](ReadEvaluatePrint.jl) — the three stages of a frame,
  `run_read_stage!`, `run_evaluate_stage!` and `run_print_stage!`, and
  `read_rooted_operation` and `read_rooted_command`.
- [`DocumentEdits.jl`](DocumentEdits.jl) — `find_rooted_operation`, the changes
  as values (`RootedOperation`, `make_change`, `combine_changes`,
  `apply_change!`), `insert_elements!` and `delete_elements!`.
- [`SafeMode.jl`](SafeMode.jl) — the safe mode, which shows the fault list in
  place of a projection that fails.
- [`FaultBarriers.jl`](FaultBarriers.jl) — the barrier of each stage, the report
  of the faults of a frame, the limits of the fault counts, and the repairs after
  an operation that failed.
- [`HeldFrames.jl`](HeldFrames.jl) — `run_code_unit!`, which runs a code unit on a
  thread of its own, and the held frames that the loop runs meanwhile.
- [`EditorLoop.jl`](EditorLoop.jl) — the counter log, `run_frame!`,
  `run_measured_frame!`, `get_frame_clock_time`, `run_editor!` and `make_editor`.
- [`BackendChoice.jl`](BackendChoice.jl) — the seams by which a backend type
  says what it is, and `make_default_backend`.
- [`EditorBuild.jl`](EditorBuild.jl) — `EditorParts`, the seams of a wrapper,
  `make_document_projection`, `build_editor` and `make_editor_parts`.
"""
module EditorModule

using Base.ScopedValues: ScopedValue, with
using ..AgentModule
using ..BackendModule
using ..CellModule
using ..CellModule: CellWriterCheck
using ..ClockModule
using ..DeviceModule
using ..DocumentModule
using ..EventModule
using ..FaultModule
using ..FeedModule
using ..GestureBindingModule
using ..ImmutableModule
using ..IntentModule
using ..IoMapModule
using ..OperationModule
using ..PerformanceModule
using ..ProjectionModule
using ..ReferenceModule
using ..SelectionModule
using ..ToolModule

# Imported to extend: `InboxFeed` answers `drain_changes!` with the drain of the inbox.
import ..FeedModule: drain_changes!

export Editor, make_editor, run_editor!, run_read_stage!, read_rooted_operation, read_rooted_command,
       run_evaluate_stage!, run_print_stage!, run_frame!,
       run_measured_frame!,
       find_rooted_operation, insert_elements!, delete_elements!,
       RootedOperation, make_change, combine_changes, apply_change!,
       get_frame_clock_time,
       post_operation!, drain_operations!, is_editor_degraded,
       get_editor_part, find_editor_part,
       get_consecutive_fault_limit,
       is_editor_in_safe_mode, make_safe_mode_projection, enter_safe_mode!,
       leave_safe_mode!,
       report_frame_faults!, record_paint_fault!,
       InboxFeed, wake_editor!, drain_feeds!, FRAME_PARTS, FRAME_PART_MEASURES,
       get_frame_part_measurement_name, run_code_unit!, find_code_unit_thread_notice,
       get_backend_name, get_backend_output, collect_backend_types, DEFAULT_BACKEND,
       make_default_backend,
       EditorParts, add_editor_part!, EDITOR_WRAPPER_LAYERS, wrap_editor!, get_wrapper_layers,
       get_excluded_wrappers, is_wrapper_default, make_wrapper_argument,
       wrap_window_content, WindowLayers, make_window_content,
       make_document_projection, build_editor, make_editor_parts,
       BackgroundSource, make_background_cell, wait_for_cell!,
       BackgroundWorkRecord, BackgroundWorkStore, get_background_work_store

include("BackgroundCellState.jl")
include("Editor.jl")
include("Inbox.jl")
include("Feeds.jl")
include("ReadEvaluatePrint.jl")
include("DocumentEdits.jl")
include("SafeMode.jl")
include("FaultBarriers.jl")
include("HeldFrames.jl")
include("BackgroundCells.jl")
include("EditorLoop.jl")
include("BackendChoice.jl")
include("EditorBuild.jl")

end # module
