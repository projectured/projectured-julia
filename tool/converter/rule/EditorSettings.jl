# The settings that each converted program with the kernel and the platform of the editor has: the whole editor of `EditorRules.jl`
# and the program with the window of `WindowPictureRules.jl`. Such a rules file loads its packages before it calls these functions.

const EDITOR_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))

# The declarations of the library SDL, which the backend of the window calls.
import SimpleDirectMediaLayer

"Define the functions that the converter adds to the editor. Julia has them without a method."
function add_editor_functions()
    for name in (:make_from_values, :make_typed_cell, :make_schema_type, :make_typed_list, :copy_fields_by_kind, :has_own_show)
        Core.eval(ProjecturedKernel.DocumentModule, Expr(:function, name))
    end
    for name in (:has_length, :has_index)
        Core.eval(ProjecturedKernel.SelectionModule, Expr(:function, name))
    end
    Core.eval(ProjecturedKernel.EditorModule, Expr(:function, :has_backend_output))
    return nothing
end

"The questions of the editor whether a function of Julia has a method for some values."
make_method_questions() = [
    MethodQuestion(ProjecturedKernel.DocumentModule, :has_own_show, show, [IO, nothing], Tuple{IO, Any}),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_length, length, [nothing]),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_index, getindex, [nothing, nothing]),
    MethodQuestion(ProjecturedKernel.EditorModule, :has_backend_output, ProjecturedKernel.EditorModule.get_backend_output, [nothing])]

"""
The number of the type parameters of a document that its schema has. A copy keeps them, as `_apply_schema_parameters` of the
editor does. `make_schema_type` has a method for each document with such a parameter, so another one is an error here. A
document of a test package gives `nothing` in place of the error: it gets no `make_from_values`, so a copy of it stops the run.
"""
function count_schema_parameters(type)
    documents = ProjecturedKernel.DocumentModule
    type <: documents.Document || return 0                          # an event or a gesture
    documents.get_document_family(type) === type && return 0        # a document without a schema
    count = length(Base.unwrap_unionall(type).parameters)
    type === documents.get_document_native_type(type) || (count -= fieldcount(type))
    lists, files = ProjecturedPlatform.CollectionModule, ProjecturedPlatform.SerializationModule
    (count == 0 || type in (lists.CellVector, lists.MCellVector, files.File, files.MFile)) && return count
    endswith(string(nameof(Base.moduleroot(parentmodule(type)))), "Test") && return nothing
    error(type, " has a type parameter of its own, so `make_schema_type` needs a method for it")
end

get_editor_modules(names) = Module[getglobal(Main, Symbol(name)) for name in names]
get_editor_entries(names) = String[joinpath(EDITOR_ROOT, "package", name, "src", string(name, ".jl")) for name in names]

"""
The rules of a program with the modules `modules`, whose first files are `entries`. `replacements` names its files with replacements in
this folder, and the other arguments are those of `ProgramRules` that only this program has.
"""
function make_editor_rules(name::String, modules, entries, find_area; replacements::Vector{String}, options...)
    add_editor_functions()
    documents, lists = ProjecturedKernel.DocumentModule, ProjecturedKernel.ImmutableModule
    return ProgramRules(name, EDITOR_ROOT, modules, entries, find_area;
        replacements = [joinpath(@__DIR__, file) for file in replacements],
        has_one_thread = true, # all tasks of a program run on one thread in Giulia
        foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
        type_functions = Function[documents._get_cell_layout_value_type],
        # The editor calls the type of a document, and that of an event or a gesture, with a list of values.
        list_constructor = ListConstructor(documents, :make_from_values, Union{documents.Document, ProjecturedKernel.EventModule.Event, ProjecturedKernel.GestureModule.Gesture}, count_schema_parameters),
        method_questions = make_method_questions(),
        fixed_types = Type[lists.ImmutableTable, lists.ImmutableList, ProjecturedPlatform.StyleModule.TablePalette, Vector{ProjecturedKernel.GestureBindingModule.GestureBinding}],
        # Each search for a font reads the first two lists, and one draw of the JSON example searches about 1,000 times. Each frame reads the names of its measures.
        start_constants = [make_start_constant(ProjecturedPlatform.StyleModule, :_FONT_FACES), make_start_constant(ProjecturedPlatform.StyleModule, :_FONT_FACE_PATHS),
            make_start_constant(ProjecturedKernel.EditorModule, :_FRAME_PART_MEASUREMENT_NAMES)],
        macro_questions = Function[documents.get_cell_layout_field_type, documents.is_collection_field_type], options...)
end
