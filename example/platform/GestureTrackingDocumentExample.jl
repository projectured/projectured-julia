using ProjecturedPlatform.GestureTrackingModule: GestureTrackingState
using ProjecturedPlatform.PrimitiveModule: PrimitiveString

# The state of the gesture tracking around a string, with no recognition started.
make_gesture_tracking_state_document_example() = GestureTrackingState(; content = PrimitiveString("content"))
