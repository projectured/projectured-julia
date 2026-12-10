"""
    ProjecturedJSONExample

The Json tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedJSONExample

import ProjecturedJSON
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/json/JsonDocumentExample.jl")
include("../../../example/domain/json/JsonProjectionExample.jl")
include("../../../example/domain/json/JsonViewDocumentExample.jl")
include("../../../example/domain/json/JsonViewProjectionExample.jl")

export make_json_document_example, make_json_null_document_example, make_json_bool_document_example
export make_json_number_document_example, make_json_insertion_document_example, make_json_string_document_example
export make_json_array_document_example, make_json_object_document_example, make_json_object_entry_document_example
export make_json_projection_example, make_json_console_projection_example, make_json_sorted_projection_example
export make_json_null_projection_example, make_json_string_projection_example
export make_json_string_view_document_example, make_json_string_view_projection_example
export make_json_array_view_document_example, make_json_array_view_projection_example
export make_json_view_places_document_example
export make_json_object_view_document_example, make_json_object_view_projection_example
export make_json_file_view_document_example, make_json_file_view_projection_example

end # module ProjecturedJSONExample
