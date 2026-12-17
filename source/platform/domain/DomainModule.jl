"""
    DomainModule

The core document domain. Models document-level identity and basic structural
documents: a base abstract type, a nothing-document, an insertion placeholder,
and a reference document.

The acquire of a document that enters the window, `acquire_document!` and
`AcquireDocumentOperation`, the release of a document that leaves it,
`release_document!` and `ReleaseDocumentOperation`, and the count of the holders
of each document live in `DocumentRelease.jl`. The read of outside state for a
document on a task of its own, `start_document_read!`, lives in `DocumentRead.jl`.

The load/save/import/export document operations live with the serializers:
binary `Save`/`LoadDocumentOperation` in `SerializationModule`, and
`Export`/`ImportDocumentOperation` in `FileFormatModule`, which write and read a
file in the format of its extension.
"""
module DomainModule

using ..CellModule
using ..DocumentModule
using ..EventModule
using ..GestureBindingModule
using ..GestureModule
using ..OperationModule
using ..ProjectionModule
using ..ReferenceModule
using ..SelectionModule
using ..EditorModule
using ..FaultModule

# Imported to extend: this module adds a method to each of these.
import ..DocumentModule: has_document_duplicate
import ..EditorModule: wrap_editor!, get_wrapper_layers, is_wrapper_default
import ..GestureBindingModule: get_document_gesture_bindings_own
import ..OperationModule: evaluate_operation, make_inverse_operation, describe_operation,
                          is_self_contained_operation

export DocumentBase
export compute_loaded_subtypes, var"@domain", var"@insertion",
       get_insertion_root, get_nothing_document, get_insertion_document, get_domain_prefix,
       get_domain_insertion, is_domain_placeholder, insertable, get_insertion_aliases, get_insertion_icon, is_element_type,
       make_insertion_document, get_insertion_names, InsertionCandidates, get_insertion_candidates,
       compute_insertion_candidates, compute_concrete_subtypes, compute_document_types,
       complete_insertion, name_completion, make_name_completion, resolve_insertion, find_insertion_choices,
       find_declared_place_type,
       insert_document_operation, append_insertion_operation, move_to_field,
       replace_selected_document
export DocumentNothing, DocumentInsertion, DOCUMENT_INSERTION_PLACEHOLDER
export compute_context_menu
export acquire_document!, AcquireDocumentOperation, release_document!, ReleaseDocumentOperation,
       add_document_holder!, remove_document_holder!, is_document_held, hold_documents!,
       release_held_documents!, ChangeHeldDocumentsOperation, start_document_read!, DOCUMENT_READ_WAIT
export make_document_view, follow_content_selection!, is_following_content_selection, make_following_document,
       is_followable_document
export accepts_pasted_document, accepts_pasted_replacement, accepts_pasted_text,
       accepts_opened_file, make_pasted_document_operation
export DocumentCondition, DocumentCount, DocumentDecoration, get_document_decoration, ConditionLook,
       get_condition_look, DOCUMENT_CONDITIONS, find_decoration_tint, find_shared_decoration_tint,
       collect_decoration_marks, collect_decoration_conditions, format_decoration_words


include("DocumentCore.jl")
include("Domain.jl")
include("DocumentRelease.jl")
include("DocumentRead.jl")
include("DocumentView.jl")
include("DocumentDecoration.jl")


end # module
