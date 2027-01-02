"""
The application window of ProjecturEd without a screen. The program opens the window as `run_application` opens it, with one JSON file and the backend
`WorkloadBackend`, which reads the whole picture and shows nothing. It describes the picture as texts. The converter takes it to show that the
converted application gives the same picture as the one in Julia.

The time of the editor is the number of the frame, and the folder has a fixed name, so two runs give the same result. No file and no variable of the
computer changes the settings. The server is off, and the assistant is on only in the case of the chat.
"""
module ApplicationWindow

using ..ChatWindow: measure_chat_keys, run_chat_case
using ..ProgramOptions: check_program_options, choose_program_assistant!, get_option_text
using ProjecturedKernel.BackendModule: Backend, quit_backend!, wait_for_input
using ProjecturedKernel.CellModule: AbstractCell, RecordedCellFaultException, set_cell_computation!
using ProjecturedKernel.DocumentModule: Document
using ProjecturedKernel.EditorModule: Editor, post_operation!, run_editor!, run_measured_frame!
using ProjecturedKernel.EventModule: Event, MouseDown, MouseMove, MouseUp, WindowInput
using ProjecturedKernel.FaultModule: get_fault_records, make_strict_fault_policy
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ToolModule: run_with_evaluation_editor
using ProjecturedPlatform.ApplicationModule: ApplicationModule, DrawnText, RestoreExplorerContentOperation, StartSettings, WorkloadClick, WorkloadKey, WorkloadStep, WorkloadTyping, _find_target_place, _get_main_window_id, _is_window_busy, _make_application_editor,
    _make_file_edit_steps, _make_file_open_steps, _make_tool_target, find_workload_inputs, make_application_settings,
    parse_application_arguments
using ProjecturedPlatform.DisplayModule: WorkloadBackend, make_workload_file, send_workload_inputs!
using ProjecturedPlatform.DomainModule: compute_insertion_candidates, make_insertion_document
using ProjecturedPlatform.ExplorerModule: get_explorer_content_file, get_session_explorer_content, save_explorer_content!
using ProjecturedPlatform.FileFormatModule: find_open_file_document
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsLine, GraphicsPointerShape, GraphicsRect, GraphicsText, GraphicsViewport
using ProjecturedPlatform.NaturalModule: print_natural_text
using ProjecturedPlatform.PrimitiveModule: PrimitiveNumber
using ProjecturedPlatform.SettingsModule: get_settings_file, get_settings_group!, write_settings_file!
using ProjecturedPlatform.StyleModule: Appearance, FontFileMeasure, get_scaled_theme!, load_appearance!, save_appearance!
using ProjecturedPlatform.WidgetModule: WidgetTheme, make_insertion_choice
using ProjecturedSDL.SdlModule: SdlBackend, SdlWindowResources, _set_x11_cursor_path!, _set_x11_locale_directory!
using SimpleDirectMediaLayer.LibSDL2
using ProjecturedBook.BookModule: BookDocument
using ProjecturedChart.ChartModule: Chart
using ProjecturedFormula.FormulaModule: ComputeFormulasOperation, FormulaEnvironment, FormulaFormula
using ProjecturedGraph.GraphModule: GraphGraph
using ProjecturedJulia.JuliaModule: parse_julia
using ProjecturedResearch.ResearchModule: ResearchQuestion
using ProjecturedWorkflow.WorkflowModule: WorkflowStep

"The text of the JSON file that the window shows."
const JSON_TEXT = "{\"name\": \"one\", \"values\": [1, 2.5, true, null]}\n"

"The application window with the file `file` of the folder `root`."
function open_application_window(root::String; file::String = "a.json", backend::Backend = WorkloadBackend(; events = Event[]))
    settings = make_application_settings(nothing; assistant = :none, mcp = false)
    return _make_application_editor([joinpath(root, file)], settings; backend = backend, root = root,
        width = 1280, height = 800, measure = FontFileMeasure(), appearance = Appearance(), llm = nothing, system = "")
end

"The frames that the start of the window gets. After them, no operation waits."
const START_FRAME_COUNT = 10

"Write the folder that the window shows, with its one JSON file. The result is the path of the folder."
function write_example_folder()
    root = joinpath(mktempdir(), "root")
    mkpath(root)
    write(joinpath(root, "a.json"), JSON_TEXT)
    return root
end

"Run the frame `number` of the editor. The time of the editor is the number of the frame in seconds, so a caret that blinks one time in a second has the same color in each frame, and a picture does not depend on the count of the frames."
function run_numbered_frame!(editor::Editor, number::Int)
    wait_for_input(editor.backend, editor.devices, 0.0)
    editor.wake_pending[] = false
    run_measured_frame!(editor, Float64(number))
    return nothing
end

"Open the window, run the frames of its start, and describe its picture."
function run_application_start()
    editor = open_application_window(write_example_folder())
    for number in 1:START_FRAME_COUNT
        run_numbered_frame!(editor, number)
    end
    texts = describe_picture(editor)
    quit_backend!(editor.backend)
    return texts
end

"The bytes of the window of SDL, four for each pixel, and its width and height in pixels."
function read_window_pixels(backend::SdlBackend)
    renderer = (first(values(backend.windows))::SdlWindowResources).renderer
    width, height = Ref{Cint}(0), Ref{Cint}(0)
    SDL_GetRendererOutputSize(renderer, width, height)
    bytes = [0x00 for _ in 1:4*Int(width[])*Int(height[])]
    GC.@preserve bytes SDL_RenderReadPixels(renderer, C_NULL, UInt32(SDL_PIXELFORMAT_ARGB8888), pointer(bytes), Cint(4 * width[]))
    return bytes, Int(width[]), Int(height[])
end

"The start of the program that draws the window with SDL. After the frames of the start, it writes the bytes of the picture into the file `arguments[1]` and prints the size of the picture."
function write_application_picture(arguments::Vector{String})
    backend = SdlBackend()
    editor = open_application_window(write_example_folder(); backend = backend)
    for number in 1:START_FRAME_COUNT
        run_numbered_frame!(editor, number)
    end
    bytes, width, height = read_window_pixels(backend)
    write(arguments[1], bytes)
    println(width, " ", height)
    quit_backend!(backend)
    return 0
end

"The help text of the program for a person."
get_usage_text() = string("""
Usage: projectured [options] [files...]

ProjecturEd, a structure editor. Each file gets a tab.

  --root=DIRECTORY         the directory that the Explorer lists (default: the
                           current directory)
""", get_option_text())

"""
The start of the program for a person. It opens the application window on the folder where the person starts it, with a tab for each file of `arguments`,
and runs the loop of the editor until the person closes the window. After a fault, the window shows a mark in the place of the part and goes on.

The window has the size of the usable part of the screen. The options are those of the program of Julia that this program can serve, as `check_program_options`
says. The window has no notice about threads, because this program has one thread. The assistant is a separate agent, which the first message starts: the command of the command line or of the settings, or `claude-code-acp`, which the
folder of the program can hold. The server is off.
"""
run_projectured(arguments::Vector{String}) = open_projectured_window(arguments, nothing)

"""
Open the application window as `run_projectured` says, with the tools of the editor on the address of the option `--mcp` when `instructions` is a text. The server gives this text to its
clients, and the assistant of the window reads it too. Without a text, the program does not have the option, and the assistant has no tools for the editor.
"""
function open_projectured_window(arguments::Vector{String}, instructions::Union{String, Nothing})
    stopped = check_program_options(arguments, "projectured", get_usage_text(); has_root = true, has_server = instructions !== nothing)
    stopped === nothing || return stopped
    command = parse_application_arguments(arguments)
    root = abspath(command.root)
    if !isdir(root)
        println(stderr, "projectured: there is no folder ", root)
        return 1
    end
    # The SDL package does this at its load in Julia. An executable of Giulia loads no package.
    _set_x11_locale_directory!()
    _set_x11_cursor_path!()
    settings = choose_program_assistant!(make_application_settings(get_settings_file(); agent_command = command.agent_command,
        fault_policy = command.strict_fault_policy ? make_strict_fault_policy() : nothing))
    command.assistant === nothing || (get_settings_group!(settings, StartSettings).assistant = command.assistant)
    editor = _make_application_editor(command.paths, settings; backend = SdlBackend(), root = root,
        measure = FontFileMeasure(), appearance = load_appearance!(Appearance()), llm = nothing, thread_notice = false,
        system = something(instructions, ""))
    content_file = get_explorer_content_file(root)
    post_operation!(editor, RestoreExplorerContentOperation(content_file; folder = root))
    run_editor!(editor; mcp = command.mcp === true ? (; instructions, host = command.mcp_host, port = command.mcp_port) : false)
    save_explorer_content!(get_session_explorer_content(; editor), content_file; folder = root, editor)
    return 0
end

"""
Write the files of the settings, of the appearance and of the Explorer of a window, and read them again. The result has the text of each file, and then the
text that comes from the values that the program read.
"""
function run_settings_files()
    root = write_example_folder()
    editor = open_application_window(root)
    run_until_quiet!(editor, 0)
    settings_file, appearance_file, content_file = joinpath(root, "settings.toml"), joinpath(root, "appearance.toml"), joinpath(root, "content.pred")

    settings = make_application_settings(nothing; assistant = :none, mcp = false)
    start = get_settings_group!(settings, StartSettings)
    start.model, start.context = "a \"model\"", 4096
    write_settings_file!(settings, settings_file)
    texts = [read(settings_file, String)]
    write_settings_file!(make_application_settings(settings_file), settings_file)
    push!(texts, read(settings_file, String))

    appearance = Appearance()
    get_scaled_theme!(appearance, WidgetTheme)
    appearance.scale.font_scale, appearance.colors.color_mode = 1.25, :dark
    save_appearance!(appearance, appearance_file)
    push!(texts, read(appearance_file, String))
    save_appearance!(load_appearance!(Appearance(), appearance_file), appearance_file)
    push!(texts, read(appearance_file, String))

    content = get_session_explorer_content(; editor)
    save_explorer_content!(content, content_file; folder = root, editor)
    push!(texts, read(content_file, String))
    content.entries = Any[]
    evaluate_operation(editor, RestoreExplorerContentOperation(content_file; folder = root))
    save_explorer_content!(get_session_explorer_content(; editor), content_file; folder = root, editor)
    push!(texts, read(content_file, String))
    # The folder has another name in each run, and the evaluator names it.
    return [replace(text, root => "root") for text in texts]
end

# ── the gestures ──

"The steps that click the item `item` of the menu `title`."
get_menu_steps(title::String, item::String) = WorkloadStep[WorkloadClick(DrawnText(title; pick = :topmost)), WorkloadClick(DrawnText(item))]

"The steps that click the tool with the text `label` in the bar of the tools."
get_tool_steps(label::String) = WorkloadStep[WorkloadClick(_make_tool_target(label))]

"A click at the place `x`, `y` of the window. A person can click each place, also one that has no text and no tool."
struct PlaceClick <: WorkloadStep
    x::Int
    y::Int
end

"A click on the arrow before the entry `text` in the tree of the Explorer."
struct ArrowClick <: WorkloadStep
    text::String
end

"The inputs of a click at the place `x`, `y` of the window with the name `window`."
make_click_inputs(window::Symbol, x::Int, y::Int) = WindowInput[WindowInput(window, MouseMove(x, y; time = 0.0)),
    WindowInput(window, MouseDown(:left, x, y; time = 0.0)), WindowInput(window, MouseUp(:left, x, y; time = 0.0))]

ApplicationModule.find_workload_inputs(editor, step::PlaceClick) = make_click_inputs(_get_main_window_id(editor), step.x, step.y)

function ApplicationModule.find_workload_inputs(editor, step::ArrowClick)
    place = _find_target_place(editor, DrawnText(step.text; pick = :leftmost))
    place === nothing && return nothing
    window, x, y = place
    return make_click_inputs(window, x - 38, y + 4)
end

"The text of the file that `run_file_workload` opens for a document of `type`, which Julia writes into the program."
macro workload_text(type)
    return make_workload_file(Core.eval(__module__, type)).text::String
end

"A file of a format, for a gesture: its name, its text, and a text that the window draws for it."
struct ExampleFile
    name::String
    text::String
    shown::String
end

"The file of the format `format`. JSON has the gesture `edit a.json`."
function get_example_file(format::String)
    format == "text" && return ExampleFile("a.txt", "one two three\nfour\n", "four")
    format == "YAML" && return ExampleFile("a.yaml", "name: Alice\nage: 7\n", "Alice")
    format == "XML" && return ExampleFile("a.xml", "<person><name>Alice</name></person>\n", "Alice")
    format == "Markdown" && return ExampleFile("a.md", "# Title\n\nAlice writes a text.\n", "Alice writes a text.")
    format == "RST" && return ExampleFile("a.rst", "Title\n=====\n\nAlice writes a text.\n", "Alice writes a text.")
    format == "SQL" && return ExampleFile("a.sql", "SELECT name FROM people;\n", "people")
    format == "Math" && return ExampleFile("a.math", "a + b", "b")
    format == "Mermaid" && return ExampleFile("a.mmd", "sequenceDiagram\n    Alice->>Bob: hello\n", "Alice")
    format == "book" && return ExampleFile("a.pred", @workload_text(BookDocument), "1  Introduction")
    format == "chart" && return ExampleFile("a.pred", @workload_text(Chart), "Queue delay")
    format == "graph" && return ExampleFile("a.pred", @workload_text(GraphGraph), "alpha")
    format == "workflow" && return ExampleFile("a.pred", @workload_text(WorkflowStep), "Survey the literature")
    format == "research" && return ExampleFile("a.pred", @workload_text(ResearchQuestion), "Which queue capacity keeps the drop rate low?")
    error(string("there is no file of the format ", format))
end

"The steps that open `file`, type a key into it, save it, undo the key, open a new tab, look for a kind of document, and close the tab."
get_file_steps(file::ExampleFile) = WorkloadStep[_make_file_open_steps(file.name, file.shown)..., _make_file_edit_steps(file.shown)...,
    WorkloadKey(:t; ctrl = true), WorkloadTyping("a"), WorkloadKey(:escape), WorkloadKey(:w; ctrl = true)]

"The steps that click five places in the page of a tool, of a file or of a new tab."
get_place_steps() = WorkloadStep[PlaceClick(400, 500), PlaceClick(60, 75), PlaceClick(700, 300), PlaceClick(120, 110), PlaceClick(300, 160)]

"The steps that click the places of `get_place_steps`, type a letter and go one line down."
get_page_steps() = WorkloadStep[get_place_steps()..., WorkloadTyping("x"), WorkloadKey(:down)]

"The steps that click the places of a window with the tab of `file`, change its text, save it and undo the change."
get_file_page_steps(file::ExampleFile) = WorkloadStep[WorkloadClick(DrawnText(file.name; pick = :topmost)), get_place_steps()..., WorkloadClick(DrawnText(file.shown)),
    WorkloadTyping("x"), WorkloadKey(:s; ctrl = true), WorkloadKey(:z; ctrl = true), WorkloadKey(:down)]

"The steps that open a new tab with a document of the kind `kind` and click the places of its page."
get_tab_page_steps(kind::String) = WorkloadStep[WorkloadKey(:t; ctrl = true), WorkloadTyping(kind), WorkloadKey(:return), get_page_steps()...]

"The steps that click entries in the tree of the Explorer, for each one first its arrow and then its name."
function get_tree_steps()
    steps = WorkloadStep[]
    for text in ["Files", "Open files", "Evaluators", "Dashboards", "Editor", "Settings", "Appearance", "Help"]
        push!(steps, ArrowClick(text), WorkloadClick(DrawnText(text; pick = :leftmost)))
    end
    return steps
end

"The steps of the gesture `name`. A name that is no other gesture is the text of a tool."
function get_gesture_steps(name::String)
    name == "menu Gestures" && return WorkloadStep[get_menu_steps("Help", "Gestures")..., WorkloadKey(:f1)]
    name == "menu Command palette" && return WorkloadStep[get_menu_steps("Help", "Command palette")..., WorkloadKey(:escape)]
    name in ("menu Documents", "menu Projections", "menu About") && return get_menu_steps("Help", String(name[6:end]))
    name in ("menu New tab", "menu Close tab") && return get_menu_steps("File", String(name[6:end]))
    startswith(name, "menu ") && return get_menu_steps("View", String(name[6:end]))
    name == "edit a.json" && return WorkloadStep[_make_file_open_steps("a.json", "one")..., _make_file_edit_steps("one")...]
    name == "name a buffer" && return WorkloadStep[WorkloadKey(:t; ctrl = true), WorkloadTyping("evaluator"), WorkloadKey(:return)]
    name == "run code" && return WorkloadStep[WorkloadKey(:t; ctrl = true), WorkloadTyping("evaluator"), WorkloadKey(:return), WorkloadTyping("1+1"), WorkloadKey(:return)]
    name == "type in the palette" && return WorkloadStep[WorkloadKey(:p; ctrl = true, shift = true), WorkloadTyping("ab"), WorkloadKey(:escape)]
    name == "close with a key" && return WorkloadStep[WorkloadKey(:w; ctrl = true)]
    name == "each entry of the tree" && return get_tree_steps()
    startswith(name, "places of ") && return WorkloadStep[get_tool_steps(String(name[11:end]))..., get_page_steps()...]
    startswith(name, "new tab ") && return get_tab_page_steps(String(name[9:end]))
    return get_tool_steps(name)
end

"The most frames that the window gets for one step."
const STEP_FRAME_LIMIT = 400

"Whether the picture has a part that a file still fills, or a part that failed when this function read it. The editor shows a mark in the place of such a part in its next frame."
function has_unfinished_part(editor::Editor)
    try
        return any(text -> endswith(text, " reading"), describe_picture(editor))
    catch exception
        exception isa RecordedCellFaultException || rethrow()
        return true
    end
end

"Run frames until the window has no more work. The result is the number of the last frame."
function run_until_quiet!(editor::Editor, number::Int)
    for count in 1:STEP_FRAME_LIMIT
        number += 1
        run_numbered_frame!(editor, number)
        yield()
        if has_unfinished_part(editor)
            sleep(0.01)
        elseif count > 2 && !_is_window_busy(editor)
            return number
        elseif !isempty(editor.timers)
            sleep(max(0.0, find_first_timer(editor.timers) - time()))
        end
    end
    error(string("the window has work after ", STEP_FRAME_LIMIT, " frames"))
end

"The time at which the first of `timers` ends."
function find_first_timer(timers)
    first_time = Inf
    for ending in values(timers)
        first_time = min(first_time, ending)
    end
    return first_time
end

"Run frames until the window draws the target of `step`. The result is the number of the last frame and the inputs of the step, or `nothing` with no target."
function find_step_inputs!(editor::Editor, step::WorkloadStep, number::Int)
    for _ in 1:STEP_FRAME_LIMIT
        inputs = find_workload_inputs(editor, step)
        inputs === nothing || return number, inputs
        number += 1
        run_numbered_frame!(editor, number)
    end
    return number, nothing
end

"Open the window and do the gesture `name`. The result has the texts of the picture before the first step and after each step, and a text of its own for a step with no target."
run_gesture(name::String) = run_window_steps(write_example_folder(), get_gesture_steps(name))

"Open the window on a folder with the file of the format `format`, and do the steps of the file. The last text of the result is the saved file."
function run_file_gesture(format::String)
    root = write_example_folder()
    file = get_example_file(format)
    write(joinpath(root, file.name), file.text)
    texts = run_window_steps(root, get_file_steps(file))
    push!(texts, string("saved ", read(joinpath(root, file.name), String)))
    return texts
end

"Open the window with the file of the format `format` in its first tab, and click the places of its page. The last text of the result is the saved file."
function run_file_page(format::String)
    root = write_example_folder()
    file = get_example_file(format)
    write(joinpath(root, file.name), file.text)
    texts = run_window_steps(root, get_file_page_steps(file); file = file.name)
    push!(texts, string("saved ", read(joinpath(root, file.name), String)))
    return texts
end

"Open the window on the folder `root` with the tab of `file`, and do `steps`. The result has the texts of the picture before the first step and after each step, and a text of its own for a step with no target."
function run_window_steps(root::String, steps::Vector{WorkloadStep}; file::String = "a.json")
    editor = open_application_window(root; file = file)
    number = run_until_quiet!(editor, 0)
    texts = describe_picture(editor)
    for step in steps
        number, inputs = find_step_inputs!(editor, step, number)
        if inputs === nothing
            push!(texts, "a step has no target")
            break
        end
        send_workload_inputs!(editor.backend, inputs)
        number = run_until_quiet!(editor, number)
        append!(texts, describe_picture(editor))
    end
    quit_backend!(editor.backend)
    return texts
end

# ── the picture ──

"The texts of a picture, one for each part, each with its place in the window. After them come the faults of the editor."
function describe_picture(editor::Editor)
    texts = String[]
    for window in editor.iomap.output.windows
        push!(texts, string("window ", window.id, " ", window.title, " ", window.width, " ", window.height))
        describe_part!(texts, window.content, 0, 0)
    end
    append!(texts, [string("fault ", record.message) for record in get_fault_records(editor.faults)])
    return texts
end

"Add the texts of `part`, whose canvas starts at the place `x`, `y` of the window."
function describe_part!(texts::Vector{String}, part, x, y)
    if part isa AbstractCell
        describe_part!(texts, part[], x, y)
    elseif part isa GraphicsCanvas
        for element in part.elements
            describe_part!(texts, element, x + part.x, y + part.y)
        end
    elseif part isa GraphicsViewport
        push!(texts, string("viewport ", x + part.x, " ", y + part.y, " ", part.w, " ", part.h))
        describe_part!(texts, part.content, x + part.x, y + part.y)
    elseif part isa GraphicsText
        push!(texts, string("text ", x + part.x, " ", y + part.y, " ", describe_color(part.color), " ", part.text))
    elseif part isa GraphicsRect
        push!(texts, string("rectangle ", x + part.x, " ", y + part.y, " ", part.w, " ", part.h, " ", describe_color(part.color)))
    elseif part isa GraphicsLine
        push!(texts, string("line ", x + part.x1, " ", y + part.y1, " ", x + part.x2, " ", y + part.y2, " ", describe_color(part.color)))
    elseif part isa GraphicsPointerShape
        push!(texts, string("pointer ", x + part.x, " ", y + part.y, " ", part.w, " ", part.h, " ", part.shape))
    else
        push!(texts, string(nameof(typeof(part))))
    end
    return nothing
end

"A color in parts of 255, so that the last digits of a number do not count."
describe_color(color) = string(round(Int, 255 * color.red), ",", round(Int, 255 * color.green), ",", round(Int, 255 * color.blue), ",", round(Int, 255 * color.alpha))

"The value of a formula with the code `2` as a text, after the editor computed it. A program that can not compute formulas gives a message."
function compute_example_formula()
    editor = open_application_window(write_example_folder())
    formula = FormulaFormula("a", PrimitiveNumber(2))
    evaluate_operation(editor, ComputeFormulasOperation(FormulaEnvironment([formula])))
    quit_backend!(editor.backend)
    return string(formula.result)
end

"Open the tab of the file `a.json`, make one text of the file fail, and describe the picture. The other parts of the window must stay."
function run_failing_part()
    root = write_example_folder()
    editor = open_application_window(root)
    number = run_until_quiet!(editor, 0)
    for step in _make_file_open_steps("a.json", "one")
        number, inputs = find_step_inputs!(editor, step, number)
        send_workload_inputs!(editor.backend, inputs)
        number = run_until_quiet!(editor, number)
    end
    object = find_open_file_document(joinpath(root, "a.json"); editor).content.content
    set_cell_computation!(getfield(object.entries[1].value, :value), () -> error("this part fails"))
    run_until_quiet!(editor, number)
    texts = describe_picture(editor)
    quit_backend!(editor.backend)
    return texts
end

"Make a document of each kind that a person can choose in a new tab. The result has the count of the documents and the names of the kinds that fail. The log of the server is one of them, because the window has no server."
function describe_chosen_documents()
    editor = open_application_window(write_example_folder())
    text = run_with_evaluation_editor(editor) do
        count, failed = 0, String[]
        for type in compute_insertion_candidates(Document)
            choice = make_insertion_choice(type)
            try
                make_insertion_document(choice.value)
                count += 1
            catch
                push!(failed, choice.label)
            end
        end
        return string(count, " documents, and these kinds fail: ", join(failed, ", "))
    end
    quit_backend!(editor.backend)
    return text
end

# ── the cases of the tests ──

"""
The texts of the case `name` of the script `application-window-tests.jl`: the start of the window, a part that fails, the files of the settings, the documents
of a new tab, a formula, the text of a formula, `chat` or `keys of the chat` with the command of an agent, `file` or `page of the file` with the
name of a format, or the name of a gesture.

The logger of the case takes errors only, so the tab "Message log" shows no line about the time of a frame.
"""
run_window_case(name::String) =
    Base.CoreLogging.with_logger(() -> compute_case_texts(name), Base.CoreLogging.ConsoleLogger(stderr, Base.CoreLogging.Error))

"The texts of the case `name`, with the logger of the caller."
function compute_case_texts(name::String)
    name == "start" && return run_application_start()
    name == "part that fails" && return run_failing_part()
    name == "files of the settings" && return run_settings_files()
    name == "documents of a new tab" && return [describe_chosen_documents()]
    name == "formula" && return [compute_example_formula()]
    name == "text of a formula" && return [print_natural_text(parse_julia("a + b * 2"))]
    startswith(name, "chat ") && return run_chat_case(String(name[6:end]))
    startswith(name, "keys of the chat ") && return measure_chat_keys(String(name[18:end]))
    startswith(name, "file ") && return run_file_gesture(String(name[6:end]))
    startswith(name, "page of the file ") && return run_file_page(String(name[18:end]))
    return run_gesture(name)
end

"The start of the program that runs one case. It writes the texts of the case `arguments[1]` into the file `arguments[2]`, one on each line."
function write_window_case(arguments::Vector{String})
    write(arguments[2], string(join(run_window_case(arguments[1]), "\n"), "\n"))
    return 0
end

end # module
