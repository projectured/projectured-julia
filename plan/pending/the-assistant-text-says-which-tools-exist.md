# The assistant text says which tools exist

> **Status (2027-01-01):** approved by the user on 2027-01-01 ("agreed"). Step 1 and the keyword `system` of step 2 are on this branch. The rest of step 2 is a change of the converter, and it is on the branch of the converter.

## The problem

An agent in the Assistant tab gets a text that says what it can do in the window. ProjecturEd has one fixed text, and it is right only for a window of Julia with the tool server. The converter replaces it by hand for the executable of Giulia.

| The window | What the agent reads today | What a person sees |
|---|---|---|
| Julia, with the tool server | The text of the source: use the tools, and do not change the code of ProjecturEd. | It works. |
| Giulia, with the tool server | A text that the converter put there: "You have no tools for this editor". | The assistant says that it can not change the window, although its tools can. |
| no tool server | In Julia, the text of the source: use the tools of the server `projectured`. In Giulia, "You have no tools". | In Julia, the agent looks for tools that do not exist. |

## The change

**The start of a session knows if the agent gets tools.** `_start_agent_tool_server!` gives the server, or `nothing` when no package offers one. So the start can choose the text, and nothing new is necessary in the kernel.

```julia
# source/platform/assistant/ExternalAgentTurn.jl, today
instructions = DEFAULT_AGENT_INSTRUCTIONS * "\n\n" * system

# after
instructions = server === nothing ? TOOLLESS_AGENT_INSTRUCTIONS : DEFAULT_AGENT_INSTRUCTIONS * "\n\n" * system
```

**What a window can do stands in the `system` text of the window,** as today. Each window already gives this text to its assistant. The window of Julia gives `make_application_system()`, and the window of Giulia gives its own text with the four steps.

## The three texts

### 1. A window with tools: two phrases change in `DEFAULT_AGENT_INSTRUCTIONS`

| Old | New |
|---|---|
| "You run inside ProjecturEd, the projectional editor built in Julia that the person uses now, " | "You run inside ProjecturEd, the projectional editor that the person uses now, " |
| "Do not write source files, change the code of ProjecturEd, or start a git worktree for such a request." | "Do not write source files or start a git worktree for such a request." |

The second phrase forbids what the window of Giulia offers.

**What the window of Julia loses.** The rule "do not write source files" still forbids a change of the files of ProjecturEd. But nothing forbids any more that the agent defines a method of ProjecturEd again with the tool `execute_julia_code`, in the process that runs. Such a change has no check, no undo and no file, and it is gone after the next start. So the ban stays for that window: `APPLICATION_SYSTEM`, the text of the window of Julia, has the sentence "Do not change the code of ProjecturEd for a request about what the window shows." The window of Giulia does not have it.

### 2. The window of Giulia: its `system` text

Old: an empty text, from a replacement of `make_assistant_system`. New, after the paragraph about `execute_julia_code`:

> When the person asks for another look or another behavior of the editor, change the program that runs. Its language is Giulia, which reads like Julia. The tool `execute_julia_code` runs the calls of these steps, and the variable `editor` is the editor:
>
> 1. Find the function. `ask_program(["list", "circle"])` lists the definitions with this text. A function that draws can have a name that starts with `_`, and `search_api` does not show it.
> 2. Read it. `ask_program(["show", "_render_circle!"])` gives its text, and `ask_program(["uses", "_render_circle!"])` names its callers.
> 3. Make a new version with `edit = edit_program(text)`, where `text` has each changed definition from its first to its last line. An edit with an error changes nothing, and the exception says what is wrong.
> 4. Show it with `change_editor_program!(editor, edit.version)`. The window has the new look at once. A struct keeps its fields while the program runs, so an edit that adds a field to a struct ends here with an exception.
>
> Steps 3 and 4 fit into one call of the tool. The number of an older version brings that one back. Tell the person what you changed, and that you can take it back.

This text is `CHANGE_INSTRUCTIONS` in `ServerWindow.jl`, which is the window of Giulia and no replacement. `open_projectured_window` gives the same text to the server and to the assistant. An outside client of the tool server reads the same text.

### 3. A window without tools: the new constant `TOOLLESS_AGENT_INSTRUCTIONS`

Old: the text of a window with tools. New, and then `ASSISTANT_ANSWER_INSTRUCTIONS`:

> You run inside ProjecturEd, the projectional editor that the person uses now, as the agent of its assistant pane.
>
> You have no tools for this editor: you can not see or change its windows, tabs and open documents. When the person asks you to show, open, change or arrange something in the editor, say that you can not do it. Do not search for a server or a command that controls the editor. For work on files and for commands, use your own tools.

## The replacements of the converter

| Replacement | After this plan |
|---|---|
| `DEFAULT_AGENT_INSTRUCTIONS` | goes |
| `make_assistant_system` | stays, and no call uses it: each window of Giulia gives its `system` text with the new keyword `system` of `_make_application_editor`. Two default values still name the function, so the converter reaches it, and its index of the names needs the modules of Julia. |
| `get_application_greeting_text` | stays for now. It names packages and the backends of a model. Its last paragraph asks `get_agent_server_names()` if the program has tools for the editor, so one replacement is right for both programs. |

## The connection with the plan "The assistant has only ACP agents"

That plan is approved and comes after the conversion. Its step 1 changes the greeting of the window for all agents. So this plan does not touch the greeting, and the third replacement goes with that step.

`make_assistant_system` does not go away with that plan. An ACP agent in a window of Julia still reads the index of the names, and an outside client reads it too. That plan removes only the choice of the size for `:ollama`.

## The steps

- [x] **1. The two constants and the choice in `ExternalAgentTurn.jl`,** with a test for a session with a tool server and one without. Both use the scripted agent, so no test reaches a model. The tests are in `test/platform/conversation/ExternalAgentTurnTest.jl`. 
- [ ] **2. The window of Giulia gives its `system` text,** and the first replacement goes. The code is on the branch of the converter. The proof is open: it is a conversion, and a fixed agent without a model that plays "make the circles red" in the tab.
- [x] **3. The guide of the assistant** says how a window tells its agent what it can do.

## Not checked yet

- No conversion ran with this design.
- No real assistant read the text of step 2.

## Questions for the user

- Can a small real assistant try "make the circles red" in the window of Giulia? The fixed agent of step 2 proves only that the path works. It does not prove that an assistant understands the text. The tests never reach a model, so this is one trial by hand.
