# The rules of the program that draws the JSON example with the SDL backend. The last value of the file is the `ProgramRules`.
#
# The program has the kernel, the platform and the SDL backend of the editor, and no domain.

import SimpleDirectMediaLayer
import ProjecturedKernel, ProjecturedPlatform, ProjecturedSDL
include(joinpath(@__DIR__, "WindowPicture.jl"))
include(joinpath(@__DIR__, "WindowPictureTest.jl"))

# The functions that the converter adds to the editor. Julia has them without a method.
for name in (:make_from_values, :make_typed_cell, :has_own_show)
    Core.eval(ProjecturedKernel.DocumentModule, Expr(:function, name))
end
for name in (:has_length, :has_index)
    Core.eval(ProjecturedKernel.SelectionModule, Expr(:function, name))
end

"The number of the type parameters of a document that its schema has. A copy keeps them, as `_apply_schema_parameters` of the editor does."
function count_schema_parameters(type)
    documents = ProjecturedKernel.DocumentModule
    documents.get_document_family(type) === type && return 0        # a document without a schema
    count = length(Base.unwrap_unionall(type).parameters)
    return type === documents.get_document_native_type(type) ? count : count - fieldcount(type)
end

let root = normpath(joinpath(@__DIR__, "..", "..", "..")), names = ["ProjecturedKernel", "ProjecturedPlatform", "ProjecturedSDL"]
    find_area(path) = (parts = splitpath(path); length(parts) > 3 ? joinpath(parts[2], parts[3]) : parts[1])
    ProgramRules("the window with the JSON example", root, Module[[getglobal(Main, Symbol(name)) for name in names]; WindowPicture],
        String[[joinpath(root, "package", name, "src", string(name, ".jl")) for name in names]; joinpath(@__DIR__, "WindowPicture.jl")], find_area;
        branch = "window", replacements = [joinpath(@__DIR__, "EditorReplacements.gl"), joinpath(@__DIR__, "WindowReplacements.gl")], has_one_thread = true,
        parts = Dict("window" => ProgramPart([:test_window_picture, :test_window_events], Module[WindowPictureTest], [joinpath(@__DIR__, "WindowPictureTest.jl")])),
        foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
        type_functions = Function[ProjecturedKernel.DocumentModule._get_cell_layout_value_type],
        list_constructor = ListConstructor(ProjecturedKernel.DocumentModule, :make_from_values, ProjecturedKernel.DocumentModule.Document, count_schema_parameters),
        method_questions = [
            MethodQuestion(ProjecturedKernel.DocumentModule, :has_own_show, show, [IO, nothing], Tuple{IO, Any}),
            MethodQuestion(ProjecturedKernel.SelectionModule, :has_length, length, [nothing]),
            MethodQuestion(ProjecturedKernel.SelectionModule, :has_index, getindex, [nothing, nothing])],
        fixed_types = Type[ProjecturedKernel.ImmutableModule.ImmutableTable, ProjecturedKernel.ImmutableModule.ImmutableList, ProjecturedPlatform.StyleModule.TablePalette])
end
