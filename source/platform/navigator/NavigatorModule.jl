"""
    NavigatorModule

The navigator: a document that shows one part of another document, its page, as
a tab of a browser shows one page of a site. `Navigator` holds the content, which
can be a document of any domain, the address of the page in it, and the visits
before and after the current one. Back, Forward and Parent move between pages,
and an open of a part makes it the page. `NavigatorToWidget` draws a bar of
buttons and the address above the page, and the renderer draws the page with the
row of its own type, so the navigator knows nothing of the domain of the page. A
link answers `OpenPageOperation`: the nearest navigator around it opens the page,
and an open that no navigator takes opens a tab with a navigator of its own.
"""
module NavigatorModule

using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EventModule
using ..FileSystemModule
using ..GestureBindingModule
using ..GestureModule
using ..ImmutableModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..LinkModule
using ..NaturalModule
using ..OperationModule
using ..PaneModule
using ..AgentModule
using ..ToolModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..ScreenModule
using ..SelectionModule
using ..SerializationModule
using ..StyleModule
using ..SyntaxModule
using ..TextModule
using ..TooltipModule
using ..WidgetModule

# Imported to extend: this module adds a method to each of these.
import ..DocumentModule: get_document_title, get_edited_field, has_document_duplicate, is_walk_opaque, copy_document
import ..PaneModule: make_pane_tab_title
import ..SerializationModule: pred_arguments, make_pred_document
import ..ProjectionModule: print_document, read_intent, map_operation_backward, map_reference_forward, map_reference_backward
import ..GestureBindingModule: read_gesture
import ..EditorModule: make_change
import ..OperationModule: evaluate_operation
import ..ProjectionAlgebraModule: get_content_path, get_view_path
import ..DomainModule: acquire_document!, release_document!, get_document_decoration
import ..NaturalModule: make_natural_graphics_rows

export NavigatorViewSlot, NavigatorVisit, ReferenceInsertion, NavigatorAddress, Navigator
export get_navigator_page_address, get_navigator_address_steps, get_navigator_page, get_navigator_page_view,
       find_navigator_parent_address, is_navigator_stop, find_navigator_selected_address,
       make_navigator_open_operation, make_navigator_back_operation,
       make_navigator_forward_operation, make_navigator_parent_operation
export find_navigator_choices, make_navigator_choice_operation, find_navigator_sibling, make_navigator_sibling_operation
export make_navigator_address_edit_operation, make_navigator_address_commit_operation,
       make_navigator_address_reset_operation, is_navigator_address_selected
export GoToPreviousPageCommand, GoToNextPageCommand, GoToParentPageCommand, GoToNextItemCommand,
       GoToPreviousItemCommand, OpenPartAsPageCommand, EditNavigatorAddressCommand
export find_navigator_target, find_edited_document_target, find_navigator_address, open_page!
export make_navigator_address_projection, ReferenceStepToSyntaxLeaf
export NavigatorToWidget, make_navigator_projection

include("NavigatorDocument.jl")
include("NavigatorVisits.jl")
include("NavigatorChoices.jl")
include("NavigatorAddressEdits.jl")
include("NavigatorGestures.jl")
include("NavigatorPageOpen.jl")
include("NavigatorAddressToSyntax.jl")
include("NavigatorToWidget.jl")

# The row that lets a tab draw a navigator. Each call builds its own projection
# instance. The bar and the page come back through the
# recursion of the renderer, which draws the page with the row of its own type.
make_natural_graphics_rows(::Val{:navigator}; measure, appearance) = Pair{Type,Any}[
    Navigator => ChainingProjection(
        make_navigator_projection(; widget_theme = get_scaled_theme!(appearance, WidgetTheme),
                                  syntax_theme = get_scaled_theme!(appearance, SyntaxTheme)),
        GridLayoutToGraphicsCanvas())]

end # module
