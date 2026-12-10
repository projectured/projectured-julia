include("PdfWriterTest.jl")

"""
    test_pdf_layering()

Static layered-architecture guard for `ProjecturedPDF`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedPDF`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_pdf_layering()
    main = get_package_source_root(ProjecturedPDF)
    check_layering(main, pathof(ProjecturedPDF);
                   name = "pdf")
    check_projectured_top_level("ProjecturedPDF")
    check_projectured_global_state("ProjecturedPDF")
end

"""
    test_pdf()

Run the whole suite of `ProjecturedPDF`: the layering guard and every test of the package.
"""
const test_pdf = TestSuite("ProjecturedPDF", [
    test_pdf_layering,
    test_write_pdf,
])

export test_pdf, test_pdf_layering, test_write_pdf
