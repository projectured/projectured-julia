# The verb of a table of a data frame in an application window, as the assistant
# meets one: a jump to a row, which moves the view and changes no data.

using Test

using ProjecturedKernel.DocumentModule: get_document
using ProjecturedPlatform.ApplicationModule: make_application_content_projections,
    make_application_document, make_application_projection, make_application_wrappers,
    start_application!
using ProjecturedPlatform.SettingsModule: make_settings
using ProjecturedPlatform.ShellModule: make_opened_window_projections
using ProjecturedPlatform.StyleModule: FontFileMeasure

# An application window with `document` in the tab `title`.
function _make_data_frame_verbs_application(document, title)
    root = mktempdir()
    settings = make_settings()
    window = make_application_document(String[]; root, settings)
    measure = FontFileMeasure()
    editor = build_editor(window, make_application_projection(; measure); backend = _ColumnWidthBackend(),
                          settings, tabs = false,
                          window = (; title = "ProjecturEd", width = 1280, height = 720,
                                    opened_window_projections = make_opened_window_projections(; measure,
                                        content = make_application_content_projections(; measure))),
                          make_application_wrappers(; measure, root, document = window)...)
    start_application!(editor)
    run_frame!(editor)
    open_pane!(document; title, editor)
    run_frame!(editor)
    editor
end

"""
    test_data_frame_verbs()

`jump_to_row!` shows a row of a table of the window at its top, and changes no
data.
"""
function test_data_frame_verbs()
@testset "the verb of a table of a data frame moves its view" begin
    frame = DataFrame(id = 101:600, price = collect(1.0:500.0))
    editor = _make_data_frame_verbs_application(DataFrameView(frame), "Prices")
    part = get_edited_document(find_pane("Prices"; editor))
    @test jump_to_row!(part, 120; editor) === part
    @test get_document(part).anchor == 120
    @test jump_to_row!(part, 9999; editor) === part
    @test get_document(part).anchor == 500
    @test frame[1, :id] == 101
end
end
