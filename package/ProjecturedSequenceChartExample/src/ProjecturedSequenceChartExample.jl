"""
    ProjecturedSequenceChartExample

The SequenceChart tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedSequenceChartExample

import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedSequenceChart
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/sequencechart/SequenceChartDocumentExample.jl")
include("../../../example/domain/sequencechart/SequenceChartProjectionExample.jl")

export make_sequencechart_document_example, make_sequencechart_vertical_document_example, make_sequencechart_linear_document_example
export make_sequencechart_large_document_example, make_sequencechart_inspector_document_example, make_sequence_chart_plot_document_example
export make_sequencechart_pair_document_example, make_sequencechart_pipeline_example, make_sequencechart_projection_example
export make_sequencechart_vertical_projection_example, make_sequencechart_linear_projection_example, make_sequencechart_large_projection_example
export make_sequencechart_composite_projection_example, make_sequencechart_pair_projection_example, make_sequencechart_inspector_projection_example

end # module ProjecturedSequenceChartExample
