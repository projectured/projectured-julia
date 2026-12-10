"""
    ProjecturedPDFTest

The test package of `ProjecturedPDF`: the PDF writer: a JSON document drawn to a PDF file.
"""
module ProjecturedPDFTest

using Test
import ProjecturedConsole
import ProjecturedJSON
import ProjecturedKernel
import ProjecturedPDF
import ProjecturedPlatform
using ProjecturedKernelExample
using ProjecturedPlatformExample
using ProjecturedJSONExample
using ProjecturedKernelTest

include("../../../test/backend/pdf/PdfSuite.jl")

# The image of this package holds the recorded calls of its parts (compile-ahead.md,
# Decision 11): its workload is all of its parts.
import ProjecturedKernelTest
using ProjecturedPrecompile: @compile_ahead
@compile_ahead ProjecturedKernelTest.run_suite(test_pdf)

end # module ProjecturedPDFTest
