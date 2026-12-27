"The tests of the application window without a screen. They run in both languages, and the numbers come from Julia."
module ApplicationWindowTest

using Test
using ..ApplicationWindow
using ..TomlTexts

test_application_start() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_application_start()) == 24503840

# One test for each gesture. Its number stands for the picture before the first step and after each step.
# The two gestures of the gesture log have a second number. The log prints each command as its language
# prints a value: Julia writes the modules of a name and its own name of a closure, Giulia the plain name.
test_gesture_menu_gestures() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Gestures")) == 153411288
test_gesture_menu_command_palette() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Command palette")) == 883680988
test_gesture_menu_documents() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Documents")) == 855763978
test_gesture_menu_projections() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Projections")) == 856071448
test_gesture_menu_about() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu About")) == 552345498
test_gesture_menu_new_tab() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu New tab")) == 169264094
test_gesture_menu_close_tab() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Close tab")) == 56023326
test_gesture_menu_split_vertically() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Split vertically")) == 227211393
test_gesture_menu_split_horizontally() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Split horizontally")) == 198051849
test_gesture_menu_gesture_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Gesture log")) in (128880958, 0)
test_gesture_menu_appearance() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Appearance")) == 1399502
test_gesture_menu_settings() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Settings")) == 679166654
test_gesture_edit_a_json() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("edit a.json")) == 979243747
test_gesture_explorer() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Explorer")) == 90629952
test_gesture_files() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Files")) == 450550442
test_gesture_evaluator() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Evaluator")) == 136373845
test_gesture_message_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Message log")) == 549341575
test_gesture_gesture_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Gesture log")) in (127937989, 0)
test_gesture_fault_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Fault log")) == 840096035
test_gesture_frame_statistics() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Frame statistics")) == 635994291
test_gesture_frame_times() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Frame times")) == 594495943
test_gesture_selection() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Selection")) == 694401478
test_gesture_appearance() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Appearance")) == 451690034
test_gesture_settings() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Settings")) == 65830522
test_gesture_name_a_buffer() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("name a buffer")) == 245090810
test_gesture_type_in_the_palette() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("type in the palette")) == 96345419
test_gesture_close_with_a_key() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("close with a key")) == 170917531

# The two parts that the program does not have yet. In Julia they give a value, and in the program they give a message.
test_gesture_run_code() = @test ApplicationWindow.has_code_answer(ApplicationWindow.run_gesture("run code"))
test_example_formula() = @test ApplicationWindow.compute_example_formula() in ("2", "This part is not available yet: this program can not compute formulas.")

# One text of the file fails. The window shows a mark in its place and all other parts.
test_failing_part() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_failing_part()) == 458724005

# Each kind of document that a person can choose in a new tab.
test_chosen_documents() = @test ApplicationWindow.describe_chosen_documents() == "248 documents, and these kinds fail: Mcp log"

# One test for the file of each format. Its number also stands for the saved file.
test_file_text() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("text")) == 733893005
test_file_yaml() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("YAML")) == 83567653
test_file_xml() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("XML")) == 293028069
test_file_markdown() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("Markdown")) == 611484151
test_file_rst() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("RST")) == 134637759
test_file_sql() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("SQL")) == 407426589
test_file_math() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("Math")) == 477781990
test_file_mermaid() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("Mermaid")) == 539504483
test_file_book() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("book")) == 864540665
test_file_chart() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("chart")) == 230118415
test_file_graph() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("graph")) == 937151196
test_file_workflow() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("workflow")) == 342863620
test_file_research() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_file_gesture("research")) == 501130931

# The files of the settings, of the appearance and of the Explorer, each one written, read and written again.
test_settings_files() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_settings_files()) == 557206466

"A TOML text with each form that a file of settings can have."
const TOML_TEXT = "# a comment\ntitle = \"one \\\"two\\\" \\u00e9\"\nsize = 1.25\ncount = -1_000\nis_on = true\nlimit = +inf\npadding = [2, 2.5, \"a\", [1, 2]]\nplain = 'C:\\\\'\nlines = \"\"\"\na\nb \\\n   c\"\"\"\n\n[ColorTheme.light]\ntext = \"#rrggbb\"\npoint = { x = 1, y = -2 }\n\n[ColorTheme.light.accent]\nhue = \"blue\"\nstep = 3\n\n[\"a b\"]\n\n[[item]]\nname = \"first\"\n[[item]]\nname = \"second\"\n[item.inner]\nvalue = 1e3\n"

function test_toml_texts()
    table = parse_toml_text(TOML_TEXT)
    text = format_toml_text(table)
    @test length(text) == 391
    @test format_toml_text(parse_toml_text(text)) == text
    @test table["size"] == 1.25 && table["count"] == -1000 && table["lines"] == "a\nb c" && table["plain"] == "C:\\\\"
end

"The reader names the line of each fault."
function test_toml_faults()
    count = 0
    for text in ("a", "a = ", "a = 1 b = 2", "a = \"x", "a = 1979-05-27", "a = 0x1F", "[a", "[a]\n[a]", "a = 1\na = 2", "a = [1, 2", "a = 1\n[a]", "= 1", "a = \"\\q\"", "a = {b = 1")
        try
            parse_toml_text(text)
        catch exception
            startswith(sprint(showerror, exception), "the TOML text has a fault in line ") && (count += 1)
        end
    end
    @test count == 14
end

end # module
