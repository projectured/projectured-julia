"""
    ProjecturedFormulaTest

The Formula tier of the test-package DAG: the suites whose fixtures are formula
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_formula()`.
"""
module ProjecturedFormulaTest

using Test
import ProjecturedFormula
import ProjecturedJulia
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedFormulaExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest
import ProjecturedMath
import ProjecturedMathExample

include("../../../test/domain/formula/projection/FormulaToSyntaxTest.jl")
include("../../../test/domain/formula/projection/FormulaThemeTest.jl")
include("../../../test/domain/formula/projection/FormulaToTableTest.jl")
include("../../../test/domain/formula/FormulaFileTest.jl")
include("../../../test/domain/formula/FormulaMathTest.jl")
include("../../../test/domain/formula/FormulaNameTest.jl")
include("../../../test/domain/formula/FormulaEvaluationTest.jl")
# After the file above: it uses the sheet that the file above makes.
include("../../../test/domain/formula/FormulaFrameGuardTest.jl")

include("../../../test/domain/formula/FormulaSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_formula)

end # module ProjecturedFormulaTest
