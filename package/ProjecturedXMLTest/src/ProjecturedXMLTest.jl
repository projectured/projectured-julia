"""
    ProjecturedXMLTest

The Xml tier of the test-package DAG: the suites whose fixtures are xml
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_xml()`.
"""
module ProjecturedXMLTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedXML
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest
using ProjecturedXMLExample

include("../../../test/domain/xml/document/XmlParserTest.jl")
include("../../../test/domain/xml/document/XmlFileNoteTest.jl")
include("../../../test/domain/xml/projection/XmlToSyntaxTest.jl")
include("../../../test/domain/xml/projection/XmlThemeTest.jl")

include("../../../test/domain/xml/XmlSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_xml)

end # module ProjecturedXMLTest
