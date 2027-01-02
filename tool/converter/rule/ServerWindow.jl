"""
The start of the application window with the tools of the editor on a port of this computer. The code of a client can read and change the program that runs, as
`ServerReplacements.leia` says.
"""
module ServerWindow

using ..ApplicationWindow: open_projectured_window
using ProjecturedKernel.EditorModule: Editor, invalidate_projection!, wake_editor!
using ProjecturedMCP.McpModule.ModelContextProtocol: JSON

export change_editor_program!, get_definition_text, replace_definition_text

# The functions of `ServerReplacements.leia`. Julia has none of them, because only Leia has the changes of a program that runs.

"""
    change_editor_program!(editor, edit; values = NewFieldValue[]) -> String
    change_editor_program!(editor, version; values = NewFieldValue[]) -> String

Put the version of an edit, the answer of `edit_program`, into the window of `editor`. The number of an older version brings that one back. When a struct has a new field in the version, `values` has the code of its value, such as
`NewFieldValue("Box", "depth", "old.width / 2")`. The answer says which version the window runs now, which one it ran before, and the branch of the edit, and it names the
fields that went away.

For the assistant.
"""
function change_editor_program! end

"""
    get_definition_text(names...) -> String

The text of the definitions of the editor with the names `names`, one after the other. It is the code that `edit_program` takes back after a change.

For the assistant.
"""
function get_definition_text end

"""
    replace_definition_text(name, old => new, ...) -> String

The text of the definition `name` of the editor with each `old` replaced by its `new`, for `edit_program`. A text `old` that the definition does not have is an
`ArgumentError`.

For the assistant.
"""
function replace_definition_text end

function call_program_functions end

"How an agent changes the editor itself."
const CHANGE_INSTRUCTIONS = """
When the person asks for another look or another behavior of the editor, or for a thing that the editor can not do yet, change the program that runs. Its
language is Leia, which reads like Julia. The window shows the change at once, without a restart. Do it in these three steps, with one call of
`execute_julia_code` for each step:

1. Find the functions. `println(ask_program(["list", "scrollbar"]))` lists the definitions with this text in their names, and
   `println(ask_program(["uses", "_render_line!"]))` lists the callers of one. Leave this step out when you know the name. The functions that draw the shapes of
   a page are `_render_rect!`, `_render_circle!`, `_render_line!`, `_render_polyline!`, `_render_polygon!`, `_render_spline!`, `_render_arc!` and
   `_render_image!`, and `_dispatch_render_elem!` calls them. Each one draws its shape everywhere in the window. `search_api` does not show a function whose
   name starts with `_`.
2. Read them, all in one call: `println(get_definition_text("_render_line!", "_rgba8"))`.
3. Change them, show the change and look at it, all in one call. This example makes each line of the editor two pixels wider:

       edit = edit_program(replace_definition_text("_render_line!", "Int(line.width)" => "Int(line.width) + 2"))
       println(change_editor_program!(editor, edit))
       write_window_picture()

`replace_definition_text(name, old => new, ...)` gives the text of a definition with each `old` replaced. `edit_program` takes any text with complete
definitions, so add new functions and structs to this text, and join the texts of more definitions with `*`. An edit with an error changes nothing, and the
exception says what is wrong.

A new kind of shape needs four things in one edit: a small struct with `<: GraphicsDocument`, a function that draws it, and one more `elseif` in each of
`_dispatch_render_elem!` and `extend_element_bounds!`. Do not add a field to `GraphicsRect` or to another document for it, because a macro made many
definitions for each of them.

When an edit gives a struct a new field, the objects that the window has need a value for it. `change_editor_program!` takes its code, which reads the object
as `old`: `change_editor_program!(editor, edit; values = [NewFieldValue("Box", "depth", "old.width / 2")])`. Without it, nothing changes, and the
exception names each missing value.

To take a change back, give the number of the version before it, which the answer of the change has: `change_editor_program!(editor, 249)`. The answer says which
version the window runs. This is enough, so check nothing more. The next edit starts from this version.

At the end, tell the person in one to three short sentences what you changed and what else it reaches, and that you can take it back."""

"What a client of the server and the assistant of the window read about the program."
const SERVER_INSTRUCTIONS = """
This is the editor ProjecturEd in the language Leia, and a person uses its window now. The tool `execute_julia_code` runs code in the process of the window.
The variable `editor` is the running editor, and a variable of one call is still there in the next call. Code whose last value is a picture answers the
picture: `write_window_picture()` shows you the window as the person sees it. The window stands still while your code runs, so make few calls and short ones.

""" * CHANGE_INSTRUCTIONS

"Open the window as `run_projectured` does. The option `--mcp=PORT` offers the tools of the editor on the port `PORT`, and `--mcp=HOST:PORT` on another address too."
function run_projectured_with_server(arguments::Vector{String})
    first(arguments, 1) == ["--call-program-functions"] && return call_program_functions(arguments[2:end])
    return open_projectured_window(arguments, SERVER_INSTRUCTIONS)
end

end
