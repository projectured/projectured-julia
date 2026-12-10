"""
    ProjecturedYAMLExample

The Yaml tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedYAMLExample

import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedYAML
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/yaml/YamlDocumentExample.jl")
include("../../../example/domain/yaml/YamlProjectionExample.jl")

export make_yaml_null_document_example, make_yaml_bool_document_example, make_yaml_number_document_example
export make_yaml_string_document_example, make_yaml_sequence_document_example, make_yaml_mapping_document_example
export make_yaml_document_example, make_yaml_projection_example

end # module ProjecturedYAMLExample
