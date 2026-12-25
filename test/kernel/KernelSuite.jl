"""
    test_kernel_layering()

Static layered-architecture guard for `ProjecturedKernel`: the top include list
must be a topological order over the real `import ..XxxModule` edges, every src
file reached exactly once, files under a declared layer folder may only
import from layers of index ≤ their own, cross-layer symbol imports may
name only exported symbols, and every interface file declares without
implementing (PAR-INTERFACE-DECLARES-ONLY).

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedKernel`, its example
package and its test package (`check_projectured_top_level`), and the check of
PAR-PER-EDITOR-STATE over the loaded package and its example package
(`check_projectured_global_state`).
"""
function test_kernel_layering()
    # `pkgdir` rejects the flat entryfile-at-root layout (main/ProjecturedKernel.jl
    # is not under a src/), so derive the package root from `pathof`.
    main = get_package_source_root(ProjecturedKernel)
    check_layering(main, pathof(ProjecturedKernel);
                   name = "kernel",
                   layers = ["immutable", "fault", "performance", "cell", "struct", "clock", "event",
                             "device", "gesture", "backend",
                             "document", "reference", "selection", "operation", "intent",
                             "binding", "iomap", "projection", "tool", "llm", "agent",
                             "feed", "editor", "playback"],
                   check_private_imports = true,
                   # A layer's contract file, and its owning module.
                   interface_files = Dict(
                       "fault/FaultInterface.jl"     => :FaultModule,
                       "cell/CellInterface.jl"       => :CellModule,
                       "event/EventInterface.jl"     => :EventModule,
                       "document/DocumentInterface.jl" => :DocumentModule,
                       "reference/ReferenceInterface.jl" => :ReferenceModule,
                       "selection/SelectionInterface.jl"      => :SelectionModule,
                       "operation/OperationInterface.jl" => :OperationModule,
                       "backend/BackendInterface.jl" => :BackendModule,
                       "feed/FeedInterface.jl"       => :FeedModule,
                       "device/DeviceInterface.jl"   => :DeviceModule,
                       "llm/LlmInterface.jl"         => :LlmModule,
                       "agent/AgentInterface.jl"     => :AgentModule,
                       "binding/GestureBindingInterface.jl" => :GestureBindingModule,
                       "projection/ProjectionInterface.jl" => :ProjectionModule,
                       "iomap/IoMapInterface.jl"     => :IoMapModule))
    check_projectured_top_level("ProjecturedKernel")
    check_projectured_global_state("ProjecturedKernel")
end

"""
    test_kernel()

Run the whole kernel suite: the static layering guard, the `check_layering`
self-tests, and every kernel unit test.
"""
const test_kernel = TestSuite("ProjecturedKernel", [
    test_kernel_layering,
    test_layering_checkers,
    test_top_level_checker,
    test_global_state_checker,
    test_suite_runner,
    test_supervised_runs,
    test_changed_parts,
    test_fault_defaults,
    test_fault_record,
    test_fault_store,
    test_fault_cascade,
    test_fault_barrier,
    test_fault_example,
    test_cell,
    test_cell_struct,
    test_cell_struct_plan,
    test_untracked_cell,
    test_cell_graph,
    test_cell_fault_scope,
    test_cell_world_age,
    test_cell_writer_check,
    test_cell_example,
    test_cell_struct_example,
    test_clock_example,
    test_performance_counter,
    test_performance_example,
    test_clock,
    test_immutable,
    test_printer_context_range,
    test_routed_change,
    test_reader_jobs,
    test_introduced_path,
    test_child_path_computations,
    test_projection_reference_step,
    test_projection_defaults,
    test_provisional_output,
    test_projection_macro,
    test_document_contract,
    test_document_macro,
    test_standard_library,
    test_reference_builder,
    test_reference_evaluation,
    test_reference_rules,
    test_reference_pair,
    test_referenced_document,
    test_type_reference,
    test_selection,
    test_operations,
    test_rerooting,
    test_inversion,
    test_traversal,
    test_description,
    test_intent,
    test_event_module,
    test_gesture_module,
    test_gesture_recognition,
    test_gesture_pattern,
    test_device_module,
    test_gesture_binding,
    test_command,
    test_iomap_reconcile,
    test_iomap_defaults,
    test_headless_backend,
    test_window_quit,
    test_editor_inbox,
    test_editor_held_frames,
    test_editor_frame_drain,
    test_editor_feeds,
    test_editor_wait,
    test_editor_timer,
    test_editor_background_cell,
    test_build_editor,
    test_editor_fault_barriers,
    test_editor_document_edits,
    test_frame_measurements,
    test_editor_frame_performance,
    test_frame_guard,
    test_kernel_frame_guards,
    test_playback,
    test_llm_defaults,
    test_agent_defaults,
    test_agent_loop,
    test_agent_connection_event,
    test_scripted_agent_connection,
    test_declared_api,
    test_search_query,
    test_method_keys,
    test_meaning_search,
    test_relevance_search,
    test_search_answer,
    test_code_execution,
    test_background_work,
    test_docstring_summary,
    test_construct_oracle,
])

export test_kernel, test_kernel_layering
# the runner of a suite (used by every test package)
export TestPart, TestSuite, run_suite, run_part, select_parts, select_by_name, list_parts, find_part
export PartRecord, PART_RECORD_COLUMNS, write_part_record, read_part_records, test_suite_runner
export WORKER_LINE_PREFIX, HeldTestSet, run_test_worker, read_name_filter
export test_supervised_runs, repository_name
export reached_test_paths, changed_files, select_changed_parts, run_changed_parts, test_changed_parts
# layering guard (shared by base/visual/domain test packages)
export check_layering, check_slice_edges, get_package_source_root, test_layering_checkers
# the guard of PAR-TOP-LEVEL-DECLARES (shared with each test package and downstream)
export collect_top_level_violations, check_top_level, test_top_level_checker,
       check_projectured_top_level
# the check of PAR-PER-EDITOR-STATE at a load (shared with each test package and downstream)
export collect_package_modules, collect_global_state, check_global_state, test_global_state_checker,
       check_projectured_global_state
# kernel unit suites
export test_fault_defaults, test_fault_record, test_fault_store,
       test_fault_cascade, test_fault_barrier, test_fault_example,
       test_cell, test_cell_struct, test_cell_struct_plan, test_untracked_cell, test_cell_graph, test_cell_fault_scope, test_cell_world_age, test_cell_example, test_cell_struct_example, test_clock_example, test_performance_counter, test_performance_example, test_clock, test_immutable, test_printer_context_range, test_provisional_output,
       test_routed_change, test_reader_jobs, test_introduced_path, test_child_path_computations,
       test_projection_reference_step, test_projection_defaults, test_projection_macro,
       test_document_contract, test_document_macro, test_standard_library,
       test_reference_builder, test_reference_evaluation, test_reference_rules, test_reference_pair, test_referenced_document,
       test_type_reference, test_selection,
       test_operations, test_rerooting,
       test_inversion, test_traversal, test_description, test_intent,
       test_event_module, test_gesture_module, test_gesture_recognition,
       test_gesture_pattern,
       test_device_module, test_gesture_binding, test_command,
       test_iomap_reconcile, test_iomap_defaults,
       test_headless_backend, test_llm_defaults, test_agent_defaults, test_agent_loop,
       test_agent_connection_event, test_scripted_agent_connection,
       test_declared_api, test_search_query, test_method_keys, test_meaning_search, test_relevance_search,
       test_search_answer,
       test_code_execution, test_background_work,
       test_docstring_summary,
       test_editor_inbox, test_editor_frame_drain, test_editor_feeds,
       test_editor_wait, test_editor_timer, test_editor_background_cell, test_build_editor,
       test_frame_measurements,
       test_editor_frame_performance,
       test_frame_guard, report_frame_guard_calibration, test_kernel_frame_guards,
       test_editor_fault_barriers, test_editor_document_edits, test_playback
# the frame guard: the harness that the guards of every package use
export FrameScene, FrameWork, FrameGrowth, measure_frame_work, compute_frame_growth,
       print_frame_work, check_frame_growth, FLAT_TIME_RATIO, FLAT_ALLOCATION_RATIO,
       FLAT_WORK_RATIO
# generic drivers + walker internals reused by the higher test packages
export WalkStatus, _walk!, _WALK_MAX_DEPTH, _WALK_MAX_NODES,
       walk_printer_output, test_printer,
       _ALL_READER_EVENTS, walk_reader_events, test_reader,
       walk_repl_loop, test_repl,
       explore_selections, test_navigation, _assert_reaches_all,
       compare_content, test_construct_oracle
