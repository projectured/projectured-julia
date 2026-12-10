using ProjecturedPlatform.DragTrackingModule: DragTrackingState
using ProjecturedPlatform.PrimitiveModule: PrimitiveString

# The state of the drag tracking around a string, with no drag on.
make_drag_tracking_state_document_example() = DragTrackingState(; content = PrimitiveString("content"))
