"""
The start of the application window with the tools of the editor on a port of this computer. The code of a client can read and change the program that runs, as
`ServerReplacements.gl` says.
"""
module ServerWindow

using ..ApplicationWindow: open_projectured_window
using ProjecturedKernel.EditorModule: Editor, invalidate_projection!, wake_editor!

export change_editor_program!

# The functions of `ServerReplacements.gl`. Julia has none of them, because only Giulia has the changes of a program that runs.

"""
    change_editor_program!(editor, version)

Put the version `version` of the program into the window of `editor`. The answer of `edit_program` has the number of the new version, and the number of an
older version brings that one back.

For the assistant.
"""
function change_editor_program! end
function call_program_functions end

"How an agent changes the editor itself."
const CHANGE_INSTRUCTIONS = """
When the person asks for another look or another behavior of the editor, change the program that runs. Its language is Giulia, which reads like Julia. The
tool `execute_julia_code` runs the calls of these steps, and the variable `editor` is the editor:

1. Find the function. `ask_program(["list", "circle"])` lists the definitions with this text in their names. A function that draws can have a name that starts
   with `_`, and `search_api` does not show it.
2. Read it. `ask_program(["show", "_render_circle!"])` gives its text, and `ask_program(["uses", "_render_circle!"])` names its callers.
3. Make a new version with `edit = edit_program(text)`, where `text` has each changed definition from its first to its last line. An edit with an error changes
   nothing, and the exception says what is wrong.
4. Show it with `change_editor_program!(editor, edit.version)`. The window has the new look at once. A struct keeps its fields while the program runs, so an edit
   that adds a field to a struct ends here with an exception.

Steps 3 and 4 fit into one call of the tool. The number of an older version brings that one back. Tell the person what you changed, and that you can take it back."""

"What a client of the server and the assistant of the window read about the program."
const SERVER_INSTRUCTIONS = """
This is the editor ProjecturEd in the language Giulia, and a person uses its window now. The tool `execute_julia_code` runs Julia code in the process of the
window.

""" * CHANGE_INSTRUCTIONS

"Open the window as `run_projectured` does. The option `--mcp=PORT` offers the tools of the editor on the port `PORT`, and `--mcp=HOST:PORT` on another address too."
function run_projectured_with_server(arguments::Vector{String})
    first(arguments, 1) == ["--call-program-functions"] && return call_program_functions(arguments[2:end])
    return open_projectured_window(arguments, SERVER_INSTRUCTIONS)
end

end
