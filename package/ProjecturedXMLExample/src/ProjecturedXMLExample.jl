"""
    ProjecturedXMLExample

The Xml tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedXMLExample

import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedXML
import ProjecturedJSON
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/xml/XmlDocumentExample.jl")
include("../../../example/domain/xml/XmlProjectionExample.jl")

include("../../../example/domain/xml/MixedDocumentExample.jl")

include("../../../example/domain/xml/MixedProjectionExample.jl")

export make_mixed_document_example, make_mixed_projection_example, JsonXmlToSyntax
export make_xml_text_document_example, make_xml_element_document_example, make_xml_attribute_document_example
export make_xml_document_example, make_xml_projection_example

end # module ProjecturedXMLExample
