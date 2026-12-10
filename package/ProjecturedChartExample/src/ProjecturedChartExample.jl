"""
    ProjecturedChartExample

The Chart tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The factories were written against the flat `Projectured` namespace, so the
loop below rebuilds that namespace over this package's sources.
"""
module ProjecturedChartExample

import ProjecturedChart
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/chart/ChartDocumentExample.jl")
include("../../../example/domain/chart/ChartProjectionExample.jl")

export make_chart_line_document_example, make_chart_bar_document_example, make_chart_histogram_document_example
export make_chart_scatter_document_example, make_chart_strip_document_example, make_chart_document_example
export make_chart_inspector_document_example, make_chart_plot_document_example, make_chart_pipeline_example
export make_chart_line_projection_example, make_chart_bar_projection_example, make_chart_histogram_projection_example
export make_chart_scatter_projection_example, make_chart_strip_projection_example, make_chart_projection_example
export make_chart_inspector_projection_example

end # module ProjecturedChartExample
