"""
    ProjecturedAll

The kernel, the platform, the console and PDF backends and the 19 domains in one
package, with their submodules as `ProjecturedAll.XxxModule`. It exports no name: a
file imports each name that it uses from the module that owns it. The tests, the
examples and the REPL of this repository load it, and so do the downstream
repositories. The registry does not hold it: a user loads `Projectured` and the
packages that the user installed.

The aliases of the submodules are written in `source/all/ProjecturedAll.jl`. A new
package needs an edit here and there: put it in the `import` list, and its modules
in that file.
"""
module ProjecturedAll

import ProjecturedKernel
import ProjecturedPlatform
import ProjecturedConsole
import ProjecturedPDF

# The concrete domains, in dependency order: the ones that need no other domain,
# then the ones that build on them, then the application on top.
import ProjecturedJSON
import ProjecturedYAML
import ProjecturedXML
import ProjecturedMarkdown
import ProjecturedRST
import ProjecturedBook
import ProjecturedMath
import ProjecturedJulia
import ProjecturedSQL
import ProjecturedDatabase
import ProjecturedGraph
import ProjecturedChart
import ProjecturedSequenceChart
import ProjecturedDBCatalog
import ProjecturedFormula
import ProjecturedFSM
import ProjecturedProcess
import ProjecturedGit
import ProjecturedPivot
import ProjecturedWorkflow
import ProjecturedResearch
import ProjecturedMermaid

include("../../../source/all/ProjecturedAll.jl")

end # module ProjecturedAll
