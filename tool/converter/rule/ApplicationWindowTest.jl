"The tests of the application window without a screen. They run in both languages, and the numbers come from Julia."
module ApplicationWindowTest

using Test
using ..ApplicationWindow

test_application_start() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_application_start()) == 21173806

# One test for each gesture. Its number stands for the picture before the first step and after each step.
test_gesture_menu_gestures() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Gestures")) == 458879037
test_gesture_menu_command_palette() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Command palette")) == 583638448
test_gesture_menu_documents() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Documents")) == 271508262
test_gesture_menu_projections() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Projections")) == 10884080
test_gesture_menu_about() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu About")) == 800836997
test_gesture_menu_new_tab() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu New tab")) == 866739055
test_gesture_menu_close_tab() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Close tab")) == 252050321
test_gesture_menu_split_vertically() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Split vertically")) == 240758181
test_gesture_menu_split_horizontally() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Split horizontally")) == 562496498
test_gesture_menu_gesture_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Gesture log")) == 733446598
test_gesture_menu_appearance() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Appearance")) == 253168133
test_gesture_menu_settings() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("menu Settings")) == 141581703
test_gesture_edit_a_json() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("edit a.json")) == 403503332
test_gesture_explorer() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Explorer")) == 771621961
test_gesture_files() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Files")) == 927092597
test_gesture_evaluator() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Evaluator")) == 316602236
test_gesture_message_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Message log")) == 517739995
test_gesture_gesture_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Gesture log")) == 183309409
test_gesture_fault_log() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Fault log")) == 773357891
test_gesture_frame_statistics() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Frame statistics")) == 305873284
test_gesture_frame_times() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Frame times")) == 863707982
test_gesture_selection() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Selection")) == 856108425
test_gesture_appearance() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Appearance")) == 426455595
test_gesture_settings() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("Settings")) == 348164592
test_gesture_name_a_buffer() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("name a buffer")) == 356821655
test_gesture_type_in_the_palette() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("type in the palette")) == 472668040
test_gesture_close_with_a_key() = @test ApplicationWindow.compute_text_number(ApplicationWindow.run_gesture("close with a key")) == 231136525

end # module
