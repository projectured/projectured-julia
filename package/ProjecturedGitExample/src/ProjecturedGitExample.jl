"""
    ProjecturedGitExample

The Git tier of the example-package DAG: the repository that the examples and the
tests of the git domain read.

The registry that names the examples (`examples`, `atomic_documents`) and the
gallery that runs them live in the `ProjecturedExample` umbrella, which is where a
cross-domain composition belongs.

The loop below rebuilds the flat `Projectured` namespace over this package's
sources.
"""
module ProjecturedGitExample

import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedGit
using ProjecturedKernelExample
using ProjecturedPlatformExample
import ProjecturedKernelExample: Example, AtomicDocument, make_typein_gestures

include("../../../example/domain/git/GitRepositoryExample.jl")

export make_git_example_repository, make_git_commit_document_example, make_git_projection_example

end # module ProjecturedGitExample
