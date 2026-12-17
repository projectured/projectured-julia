"""
    test_conversation()

Run every conversation test of the platform.
"""
const test_conversation = TestSuite("ProjecturedPlatform", [
    test_assistant_api,
    test_assistant_overview,
    test_assistant_list,
    test_conversation_theme,
    test_external_agent_turn,
    test_agent_work,
    test_assistant_work,
    test_agent_terminal,
    test_assistant_rounds,
    test_assistant_wake,
    test_assistant_kept_llm,
    test_assistant_picture,
    test_conversation_tree,
    test_draft_press,
    test_control_bar_light,
    test_assistant_round_trip,
])

export test_conversation
export test_assistant_api
export test_assistant_overview
export test_assistant_list
export test_conversation_theme
export test_external_agent_turn
export test_agent_work
export test_assistant_work
export test_agent_terminal
export test_assistant_rounds
export test_assistant_wake
export test_assistant_kept_llm
export test_assistant_picture
export test_conversation_tree
export test_draft_press
export test_control_bar_light
export test_assistant_round_trip
