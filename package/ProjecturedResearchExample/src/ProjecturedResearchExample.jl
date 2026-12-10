"""
    ProjecturedResearchExample

The Research tier of the example-package DAG: the document and projection
factories this domain's examples are built from.

The registry that names them (`examples`, `atomic_documents`) and the gallery
that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The loop below binds the namespace of this package's sources, as the other
example packages do.
"""
module ProjecturedResearchExample

import ProjecturedResearch
import ProjecturedKernel
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample

include("../../../example/domain/research/ResearchDocumentExample.jl")
include("../../../example/domain/research/ResearchStageExample.jl")

export make_research_question_document_example, make_research_source_document_example,
       make_research_expectation_document_example, make_research_hypothesis_document_example,
       make_research_experiment_document_example, make_research_analysis_document_example,
       make_research_result_document_example, make_research_evidence_document_example,
       make_research_decision_document_example, make_research_answer_document_example,
       make_research_study_document_example, make_research_projection_example,
       make_research_map_document_example, make_research_framed_study_document_example,
       make_research_grounded_study_document_example, make_research_planned_study_document_example,
       make_research_contested_study_document_example

end # module ProjecturedResearchExample
