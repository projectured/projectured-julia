"""
    RosterModule

A list of all the members of one kind, gathered from anywhere in a session. The
module holds the
`Roster`, its rows, the sources that give its items, the facets that name the
values of an item, and the projection that shows a roster as a table. A filter, a
sort and the other steps of an arrangement act on the rows of a roster as on any
collection. Each slice that owns a kind of item or a store adds its own source
and its own facets, so this module names none of them.
"""
module RosterModule

using ..ArrangementModule
using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EditorModule
using ..EventModule
using ..FocusModule
using ..GestureModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..NaturalModule
using ..OperationModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..ScreenModule
using ..SerializationModule
using ..StyleModule
using ..ToolModule
using ..WidgetModule
import ..BackendModule: decode_image
import ..FaultModule: is_fault_exception

# Imported to extend: this module adds a method to each of these.
import ..ArrangementModule: find_arrangement_key_value, get_arrangement_value, get_arranged_collection_steps
import ..EditorModule: make_change
import ..DocumentModule: get_document_title, is_walk_opaque
import ..ProjectionModule: print_document, read_intent, map_reference_forward, map_reference_backward,
                           get_child_iomaps
import ..ProjectionModule: map_operation_backward
import ..GestureBindingModule: read_gesture
import ..SerializationModule: pred_arguments, make_pred_document, is_pred_constructible

import ..DomainModule: get_document_decoration
import ..NaturalModule: make_natural_graphics_rows
export collect_roster_parts, collect_roster_items, get_roster_item_inside, get_roster_item_type, get_item_facets,
       compute_item_facet, make_item_facet_operation, make_roster_cell, get_item_facet_type, has_item_facet
export RosterItem, RosterRow, make_roster_row, compute_roster_value, collect_item_facets, format_roster_value,
       format_roster_column_label,
       Roster, link_roster!, RosterIndex, get_roster_item_place, find_roster_row, find_held_item_path,
       retarget_held_row_open
export CollectionItems, ItemsWithin, make_roster_source, describe_roster_source, get_roster_source_names,
       StoreRecords
export RosterToGraphics, RosterToGraphicsIoMap, RosterRowsToWidget, RosterRowsToWidgetIoMap, make_roster_value_cell
export show_roster!, describe_roster, describe_roster_sources, describe_item_facets, edit_shown_items!
export RecordTable, RecordTableToWidget

include("RosterInterface.jl")
include("RosterDefaults.jl")
include("RosterDocument.jl")
include("RosterSource.jl")
include("RosterToGraphics.jl")
include("RosterProgram.jl")
include("RecordTable.jl")
include("RecordTableToWidget.jl")

make_natural_graphics_rows(::Val{:roster}; measure, appearance) =
    _make_roster_graphics_entries(; measure, appearance)

end # module
