"""
    ProjecturedPlatform

The platform: the slices that the domains, the backends and the adapters are
built on. The collections, the primitive values, the projection algebra, the
style, the graphics, the layout, the screen, the text, the syntax and the
natural notation; the widgets, the panes and the window; the clipboard, the
focus and the dragging; the conversation and the assistant; the file system, the
help, the logs, the statistics and the undo; and the application that puts
them in one window. Each slice is a module of its own, in
`source/platform/<slice>/`, and the order of the includes below is an order of
`PLATFORM_SLICE_EDGES`, the table of the edges between the slices.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedPlatform

using ProjecturedKernel

using ProjecturedKernel: AgentModule, BackendModule, CellModule, CellStructModule,
    ClockModule, DeviceModule, DocumentModule, EditorModule, EventModule, FaultModule,
    FeedModule, GestureBindingModule, GestureModule, ImmutableModule, IntentModule, IoMapModule, LlmModule,
    OperationModule, PerformanceModule, ProjectionModule, ReferenceModule, SelectionModule,
    ToolModule

include("../../../source/platform/collection/CollectionModule.jl")
include("../../../source/platform/component/ComponentModule.jl")
include("../../../source/platform/memory/MemoryModule.jl")
include("../../../source/platform/domain/DomainModule.jl")
include("../../../source/platform/settings/SettingsModule.jl")
include("../../../source/platform/focus/FocusModule.jl")
include("../../../source/platform/dragtracking/DragTrackingModule.jl")
include("../../../source/platform/gesturetracking/GestureTrackingModule.jl")
include("../../../source/platform/primitive/PrimitiveModule.jl")
include("../../../source/platform/projection/ProjectionAlgebraModule.jl")
include("../../../source/platform/dragging/DraggingModule.jl")
include("../../../source/platform/serialization/SerializationModule.jl")
include("../../../source/platform/style/StyleModule.jl")
include("../../../source/platform/graphics/GraphicsModule.jl")
include("../../../source/platform/layout/LayoutModule.jl")
include("../../../source/platform/arrangement/ArrangementModule.jl")
include("../../../source/platform/plot/PlotModule.jl")
include("../../../source/platform/screen/ScreenModule.jl")
include("../../../source/platform/text/TextModule.jl")
include("../../../source/platform/clipboard/ClipboardModule.jl")
include("../../../source/platform/tooltip/TooltipModule.jl")
include("../../../source/platform/versioning/VersioningModule.jl")
include("../../../source/platform/widget/WidgetModule.jl")
include("../../../source/platform/natural/NaturalModule.jl")
include("../../../source/platform/roster/RosterModule.jl")
include("../../../source/platform/tree/TreeModule.jl")
include("../../../source/platform/systemprocess/SystemProcessModule.jl")
include("../../../source/platform/workplan/WorkPlanModule.jl")
include("../../../source/platform/settingsmanaging/SettingsManagingModule.jl")
include("../../../source/platform/terminal/TerminalModule.jl")
include("../../../source/platform/conversation/ConversationModule.jl")
include("../../../source/platform/display/DisplayModule.jl")
include("../../../source/platform/essentials/EssentialsModule.jl")
include("../../../source/platform/inspector/InspectorModule.jl")
include("../../../source/platform/pane/PaneModule.jl")
include("../../../source/platform/reflection/ReflectionModule.jl")
include("../../../source/platform/syntax/SyntaxModule.jl")
include("../../../source/platform/link/LinkModule.jl")
include("../../../source/platform/outline/OutlineModule.jl")
include("../../../source/platform/appearance/AppearanceModule.jl")
include("../../../source/platform/fault/FaultViewModule.jl")
include("../../../source/platform/fileformat/FileFormatModule.jl")
include("../../../source/platform/filechange/FileChangeModule.jl")
include("../../../source/platform/undo/UndoModule.jl")
include("../../../source/platform/filesystem/FileSystemModule.jl")
include("../../../source/platform/gesturehelp/GestureHelpModule.jl")
include("../../../source/platform/gesturelog/GestureLogModule.jl")
include("../../../source/platform/help/HelpModule.jl")
include("../../../source/platform/log/MessageLogModule.jl")
include("../../../source/platform/statistics/FrameStatisticsModule.jl")
include("../../../source/platform/backgroundwork/BackgroundWorkModule.jl")
include("../../../source/platform/navigator/NavigatorModule.jl")
include("../../../source/platform/task/TaskModule.jl")
include("../../../source/platform/explorer/ExplorerModule.jl")
include("../../../source/platform/assistant/AssistantModule.jl")
include("../../../source/platform/shell/ShellModule.jl")
include("../../../source/platform/mcplog/McpLogModule.jl")
include("../../../source/platform/application/ApplicationModule.jl")

# The display of a value beside the REPL, at the level of the package: the four
# names that show a value, and not the other names of the slice.
using .DisplayModule: EditorDisplay, display_in_editor, close_display_editor!,
                      refresh_display_editor!
export EditorDisplay, display_in_editor, close_display_editor!, refresh_display_editor!

# The workload of this package: the first window of a session, with a backend
# that has no device, so that the image holds the code of the editor, the window
# and its tools. Then the gestures of the application window, so that a click on
# a menu, a tool of the toolbar, a file or the assistant compiles nothing.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    DisplayModule.run_display_workload(DisplayModule.make_workload_table())
    # The `__init__` functions of the slices, which Julia runs only after the
    # workload.
    DisplayModule.run_module_initializers!(@__MODULE__)
    ApplicationModule.run_window_workload()
end

end # module ProjecturedPlatform
