"""
    ProjecturedJSONTest

The Json tier of the test-package DAG: the suites whose fixtures are json
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_json()`.
"""
module ProjecturedJSONTest

using Test
import ProjecturedJSON
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
using ProjecturedJSONExample
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest

include("../../../test/domain/json/document/JsonParserTest.jl")
include("../../../test/domain/json/document/JsonDocumentTest.jl")
include("../../../test/domain/json/document/JsonFileNoteTest.jl")
include("../../../test/domain/json/editor/JsonContentClicksTest.jl")
include("../../../test/domain/json/editor/JsonPlaceholderNavTest.jl")
include("../../../test/domain/json/editor/JsonMouseTargetTest.jl")
include("../../../test/domain/json/projection/JsonToSyntaxTest.jl")
include("../../../test/domain/json/projection/JsonViewTest.jl")
include("../../../test/domain/json/projection/JsonObjectViewTest.jl")
include("../../../test/domain/json/projection/JsonViewKeysTest.jl")
include("../../../test/domain/json/projection/JsonViewNaturalRowTest.jl")
include("../../../test/domain/json/projection/JsonUndoBufferViewTest.jl")
include("../../../test/domain/json/projection/JsonViewRootWriteTest.jl")
include("../../../test/domain/json/projection/JsonViewPartTest.jl")
include("../../../test/domain/json/projection/JsonFileViewContentTest.jl")
include("../../../test/domain/json/projection/JsonDocumentInsertionViewTest.jl")
include("../../../test/domain/json/projection/JsonThemeTest.jl")

include("../../../test/domain/json/JsonSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead run_suite(test_json)

end # module ProjecturedJSONTest
