# The test sets that do not count for the editor in Giulia: they test Julia itself, or a tool of the tests.
# The user decided about the first four kinds on 2026-12-29 and about the fifth on 2026-12-30, and a new set needs a word of the user.
# A set enters this list only after somebody read its text. A set that is only difficult does not go here.
# The count shows these sets in a row of their own, and not as passed.
const UNCOUNTED_TEST_SETS = [
    "the source text of the editor, or a tool of the tests" => [
        :test_layering_checkers_check_layering_accepts_a_top_file_outside_src_root,
        :test_layering_checkers_interface_purity_errors_separates_declaration_from_implementation,
        :test_layering_checkers_qualified_reference_errors_flags_non_exported_qualification,
        :test_layering_checkers_relative_import_errors_enforces_the_PAR_QUALIFIED_EXTENSION_import_form,
        :test_layering_checkers_the_package_module_and_the_modules_that_its_file_binds_are_aliases,
        :test_layering_checkers_walk_includes_handles_module_files_and_layer_fragments,
        :test_suite_runner_a_plain_function_in_the_table_is_a_part_with_the_name_of_the_function,
        :test_suite_runner_a_suite_runs_its_parts_in_their_order_and_a_part_that_throws_stops_no_other,
        :test_suite_runner_only_and_skip_choose_the_parts_by_their_names_and_the_names_of_their_suites,
        :test_top_level_checker, :test_marker_parser, :test_widget_printer_projection, :test_widget_gap_role,
        :test_julia_parser_a_real_file_keeps_every_comment_in_order,
        :test_julia_expression_every_Julia_example_becomes_the_Expr_of_its_own_text,
        :test_julia_to_syntax_the_print_of_each_comment_is_Julia_that_parses],
    "a text with `module`, `using` or `import`, which the parser of Giulia does not take" => [
        :test_julia_expression_source_keeps_its_meaning_through_the_document,
        :test_julia_parser_a_comment_after_a_statement_on_its_line_is_the_end_of_line_comment_of_that_statement,
        :test_julia_parser_a_whole_file_is_a_document, :test_julia_parser_blocks_that_carry_a_body,
        :test_julia_parser_the_print_of_the_code_reads_back_as_the_same_tree,
        :test_julia_parser_a_body_with_no_statement_keeps_its_end_on_a_line_of_its_own, :test_julia_theme],
    "the environment of Julia: packages, preferences, the stack, the binary form of values" => [
        :test_standard_library_a_library_of_the_list_loads_another_name_gives_nothing,
        :test_standard_library_the_load_needs_no_stdlib_in_the_load_path,
        :test_performance_counter_the_switch_is_the_preference_that_the_kernel_was_compiled_with,
        :test_fault_record_a_traceback_is_empty_with_no_backtrace_and_a_long_one_is_cut,
        :test_build_editor_a_pinned_task_stays_on_its_thread,
        :test_reference_rules_serialization_round_trips_the_data_not_the_compiled_form],
    "a test that adds a method to a finished function" => [
        :test_graph_projection_the_engine_a_caller_gets_when_it_names_none,
        :test_fruchterman_reingold_layout_a_preferred_engine_is_resolved_for_the_size_of_the_graph,
        :test_assistant_api_a_loaded_package_offers_names_to_the_assistant,
        :test_assistant_api_a_loaded_package_tells_the_model_about_its_names,
        :test_declared_api_a_guide_root_that_an_application_gives_is_read,
        :test_marker_language_nested_calls_evaluate_inside_out,
        :test_file_format_a_format_of_a_later_world_stops_no_search_of_an_older_world,
        :test_file_format_an_extension_that_two_formats_declare_is_an_error_that_names_both,
        :test_pred_file_one_read_lists_the_loaded_modules_once_and_finds_a_type_that_the_read_loads],
    "a refusal of a macro, which runs before the conversion, and no other check" => [
        :test_gesture_binding_gestures_rejects_a_nameless_or_overriding_nothing_rule,
        :test_reference_rules_the_retired_catch_all_says_so, :test_gesture_binding_a_block_takes_one_precondition,
        :test_content_view_declaration_A_declaration_that_names_a_field_of_the_content_again_is_an_error,
        :test_settings_a_declaration_that_breaks_a_rule_is_an_error_that_names_it]]
