"""
    ProjecturedYAMLTest

The Yaml tier of the test-package DAG: the suites whose fixtures are yaml
documents. A suite whose fixture names several domains lives in
`ProjecturedTest` instead.

Everything is aggregated by `test_yaml()`.
"""
module ProjecturedYAMLTest

using Test
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedConsole
import ProjecturedPlatform
import ProjecturedYAML
using ProjecturedKernelExample
using ProjecturedKernelTest
using ProjecturedPlatformExample
using ProjecturedPlatformTest
using ProjecturedYAMLExample

include("../../../test/domain/yaml/document/YamlParserTest.jl")
include("../../../test/domain/yaml/document/YamlFileNoteTest.jl")
include("../../../test/domain/yaml/projection/YamlThemeTest.jl")

include("../../../test/domain/yaml/YamlSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_yaml)

end # module ProjecturedYAMLTest
