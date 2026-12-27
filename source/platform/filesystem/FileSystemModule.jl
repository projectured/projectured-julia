"""
    FileSystemModule

File and folder documents: `FileSystemFile` for a file, and `FileSystemDirectory`
for a folder that holds `elements` in a `CellVector`. Both carry their `pathname` as
identity.

`Workspace` groups one or more named folder roots (`WorkspaceFolder`) into a
single container; `WorkspaceToFileSystem` projects it onto a file-system tree.
A workspace is the tool view a person opens by typing `explorer`, seeded with
the working directory. The slice evaluates `OpenFileOperation`: it reads the
file into the document of its type and opens it in a new tab.
"""
module FileSystemModule

using ..AgentModule: run_on_editor_task!
using ..CellModule
using ..CollectionModule
using ..DocumentModule
using ..DomainModule
using ..EditorModule
using ..EventModule
using ..FileChangeModule
using ..FileFormatModule
using ..FocusModule
using ..GestureBindingModule
using ..GestureModule
using ..GraphicsModule
using ..IntentModule
using ..IoMapModule
using ..LayoutModule
using ..NaturalModule
using ..OperationModule
using ..PaneModule
using ..PrimitiveModule
using ..ProjectionAlgebraModule
using ..ProjectionModule
using ..ReferenceModule
using ..SelectionModule
using ..SerializationModule
using ..SettingsManagingModule
using ..SettingsModule
using ..StyleModule
using ..SyntaxModule
using ..TextModule
using ..ToolModule: find_evaluation_editor, get_evaluation_editor
using ..TooltipModule
using ..UndoModule
using ..TreeModule
using ..WidgetModule

# Imported to extend: this module adds a method to each of these.
import ..EditorModule: wrap_editor!, get_wrapper_layers, is_wrapper_default
import ..DocumentModule: get_document_title, has_document_duplicate, copy_document, get_view_state_fields,
                         is_field_walked
import ..FocusModule: get_content_path, get_view_path, get_content_field
import ..DomainModule: get_insertion_aliases, make_insertion_document, accepts_opened_file,
                       acquire_document!, release_document!, get_document_decoration
import ..FileChangeModule: receive_folder_change!
import ..FileFormatModule: open_file_document!
import ..OperationModule: evaluate_operation
import ..ProjectionModule: print_document, read_intent, map_reference_forward, map_reference_backward
import ..ProjectionModule: map_operation_backward
import ..GestureBindingModule: read_gesture
import ..WidgetModule: make_graphics_projection
import ..SerializationModule: make_pred_document, pred_arguments
import ..TreeModule: get_tree_children_steps, format_tree_node_label, has_tree_children, is_explorer_entry_type,
                     demand_tree_children
import ..NaturalModule: make_natural_graphics_rows, make_natural_syntax_rows

export FileSystemDocument, make_filesystem_pathname, read_filesystem_folder!, has_folder_entries,
       ApplyFolderListingOperation, ApplyFolderEmptinessOperation
export FileSystemTheme, ScaledFileSystemTheme
export FileSystemFileToSyntaxLeaf, FileSystemDirectoryToSyntaxNode, FileSystemToSyntax,
       is_filesystem_marker_eligible
export FileSystemToWidgetTree, FileSystemToWidget
export FileSystemFile, FileSystemDirectory
export FileSystemChooser, make_filesystem_chooser, get_chosen_path
export open_file!
export FileSystemChooserToWidget, WriteChosenNameOperation
export FileSystemDirectoryToWidget
export FileSystemFileToWidget
export WorkspaceDocument, Workspace, WorkspaceFolder, WorkspaceExplorer
export WorkspaceFolderToFileSystemDirectory, WorkspaceToFileSystem
export GitIgnoreRule, read_gitignore_rules, is_gitignored
export WORKSPACE_FILE_LIMIT, WorkspaceFiles, WorkspaceFileList, get_session_workspace_file_list,
       read_workspace_files_again!, make_workspace_file_search


include("FileSystemDocument.jl")
include("Workspace.jl")
include("GitIgnore.jl")
include("WorkspaceFileList.jl")
include("WorkspaceToFileSystem.jl")
include("FileSystemTheme.jl")
include("FileSystemToSyntax.jl")
include("FileSystemToWidget.jl")
include("FileSystemChooserToWidget.jl")
include("FileSystemTree.jl")
include("FileSystemDirectoryToWidget.jl")
include("FileSystemFileToWidget.jl")

end # module
