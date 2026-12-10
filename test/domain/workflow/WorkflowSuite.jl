"""
    test_workflow_layering()

Static layered-architecture guard for `ProjecturedWorkflow`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedWorkflow`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_workflow_layering()
    main = get_package_source_root(ProjecturedWorkflow)
    check_layering(main, pathof(ProjecturedWorkflow);
                   name = "workflow",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedWorkflow; all = true)
                         if isdefined(ProjecturedWorkflow, n) &&
                            getfield(ProjecturedWorkflow, n) isa Module &&
                            getfield(ProjecturedWorkflow, n) !== ProjecturedWorkflow &&
                            parentmodule(getfield(ProjecturedWorkflow, n)) !== ProjecturedWorkflow))
    check_projectured_top_level("ProjecturedWorkflow")
end

"""
    test_workflow()

Run this package's whole suite: the layering guard and every workflow test.
"""
const test_workflow = TestSuite("ProjecturedWorkflow", [
    test_workflow_layering,
    test_workflow_document,
    test_workflow_edits,
    test_workflow_stage_examples,
    test_workflow_to_widget,
    test_workflow_journal_to_widget,
    test_workflow_list,
    test_workflow_walkthrough,
    test_workflow_assistant_api,
    test_workflow_conversation,
])

export test_workflow, test_workflow_layering, test_workflow_document, test_workflow_edits,
       test_workflow_stage_examples, test_workflow_to_widget,
       test_workflow_journal_to_widget, test_workflow_list, test_workflow_walkthrough,
       test_workflow_assistant_api, test_workflow_conversation
