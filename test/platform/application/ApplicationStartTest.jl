# The start of the application window: one declaration of the names of the assistant
# serves the system text, the tools and the text of the server.

using ProjecturedKernel.EventModule: Event, KeyDown, ModifierKeys
using ProjecturedKernel.ToolModule: ApiEntry, describe_api_index
using ProjecturedPlatform: AssistantModule
using ProjecturedPlatform.ApplicationModule: _make_application_editor,
    make_application_settings, make_application_system, make_editor_api, run_application
using ProjecturedPlatform.AssistantModule: get_assistant_api_declaration
using ProjecturedPlatform.DisplayModule: WorkloadBackend
using ProjecturedPlatform.StyleModule: Appearance, FontFileMeasure

"""
    test_application_start()

`run_application` collects the names of the assistant once for a whole run of the
window, and the system text and the tools hold the declaration that they get.
"""
function test_application_start()
@testset "the start of the application window" begin

    @testset "one run of the application collects the names of the assistant once" begin
        # A package offers its names with a method, and each collection calls it.
        calls = Ref(0)
        directory = mktempdir()
        try
            @eval AssistantModule.get_assistant_api_declaration(::Val{:application_start_test}) =
                ($calls[] += 1; $(ApiEntry[]))
            # The Explorer of the window keeps its file in the state folder.
            withenv("XDG_STATE_HOME" => joinpath(directory, "state")) do
                quit = KeyDown(:q, ModifierKeys(ctrl = true); time = 0.0)
                Base.invokelatest(run_application; backend = WorkloadBackend(; events = Event[quit]),
                                  assistant = :none, mcp = false, root = directory,
                                  width = 800, height = 600, appearance = Appearance(),
                                  settings_file = nothing)
            end
        finally
            foreach(Base.delete_method, methods(get_assistant_api_declaration,
                                                Tuple{Val{:application_start_test}}))
            rm(directory; recursive = true, force = true)
        end
        @test calls[] == 1
    end

    @testset "the system text and the tools hold the declaration that they get" begin
        api = first(make_editor_api(), 1)
        @test length(api) == 1
        @test endswith(make_application_system(; api), describe_api_index(api, :anthropic))
        mktempdir() do directory
            settings = make_application_settings(nothing; assistant = :none, mcp = false)
            editor = _make_application_editor(String[], settings;
                                              backend = WorkloadBackend(; events = Event[]),
                                              root = directory, width = 800, height = 600,
                                              measure = FontFileMeasure(), appearance = Appearance(),
                                              thread_notice = false, api)
            @test editor.tools.api == api
        end
    end

end
end
