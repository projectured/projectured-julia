"""
    McpLogModule

The MCP log: one entry for each call that a client made over MCP and the server
answered. An entry holds the time, the method, the tool or the URI, the arguments,
the answer, how long the call held the editor, and whether it was a fault.

The server task writes a [`McpLogStore`](@ref) with no cell; a
[`McpLogFeed`](@ref) moves the calls into the [`McpLog`](@ref) document of the
session on the editor task, as the message log is filled. The wrapper
`mcp_log = true` of `build_editor` adds the feed, and gives the editor the store and
the log as parts; [`make_mcp_log_tool`](@ref) is the button of the toolbar that
opens the log. The MCP adapter writes the store of the editor that it serves; this
slice names no part of the adapter.
"""
module McpLogModule

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EditorModule
using ..ToolModule
using ..FeedModule
using ..GestureBindingModule
using ..IoMapModule
using ..LayoutModule
using ..NaturalModule
using ..OperationModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..RosterModule
using ..SerializationModule
using ..ShellModule
using ..StyleModule
using ..TooltipModule
using ..WidgetModule

# Imported to extend: this module adds a method to each of these.
import ..DocumentModule: get_document_title
import ..GestureBindingModule: get_document_gesture_bindings_own
import ..DomainModule: get_insertion_aliases, make_insertion_document, get_document_decoration
import ..FeedModule: drain_changes!, attach_wake_callback!
import ..ProjectionModule: print_document
import ..SerializationModule: pred_arguments, make_pred_document
import ..EditorModule: wrap_editor!, get_wrapper_layers
import ..NaturalModule: make_natural_graphics_rows
import ..RosterModule: describe_roster_source, make_roster_source

export McpCallEntry, McpLog, record_mcp_call!, get_session_mcp_log
export McpLogStore, read_mcp_calls, attach_mcp_log_wake!, detach_mcp_log_wake!, take_mcp_calls!
export McpLogFeed, make_mcp_log_tool
export McpLogTheme, ScaledMcpLogTheme
export McpLogToWidget, make_mcp_log_projection

include("McpLogDocument.jl")
include("McpLogStore.jl")
include("McpLogFeed.jl")
include("McpLogTheme.jl")
include("McpLogToWidget.jl")

end # module McpLogModule
