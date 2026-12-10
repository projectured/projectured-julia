"""
    ProjecturedFormulaExample

The Formula tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedFormulaExample

import ProjecturedFormula
import ProjecturedJulia
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/formula/FormulaDocumentExample.jl")
include("../../../example/domain/formula/FormulaProjectionExample.jl")

export make_formula_document_example, make_formula_formula_document_example, make_formula_environment_document_example
export make_formula_insertion_document_example, make_formula_projection_example
export make_formula_invoice_document_example, make_formula_queue_document_example
export make_formula_estimate_document_example, make_formula_grid_projection_example

end # module ProjecturedFormulaExample
