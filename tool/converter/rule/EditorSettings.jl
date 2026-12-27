# The settings that each converted program with the kernel and the platform of the editor has: the whole editor of `EditorRules.jl`
# and the program with the window of `WindowPictureRules.jl`. Such a rules file loads its packages before it calls these functions.

const EDITOR_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))

# The declarations of the library SDL, which the backend of the window calls.
import SimpleDirectMediaLayer

"Define the functions that the converter adds to the editor. Julia has them without a method."
function add_editor_functions()
    for name in (:make_from_values, :make_typed_cell, :make_typed_list, :copy_fields_by_kind, :has_own_show)
        Core.eval(ProjecturedKernel.DocumentModule, Expr(:function, name))
    end
    for name in (:has_length, :has_index)
        Core.eval(ProjecturedKernel.SelectionModule, Expr(:function, name))
    end
    Core.eval(ProjecturedKernel.EditorModule, Expr(:function, :has_backend_output))
    for name in (:get_environment_text, :find_program_folder, :read_x11_resource_text, :find_font_resolution)
        Core.eval(ProjecturedPlatform.StyleModule, Expr(:function, name))
    end
    Core.eval(ProjecturedPlatform.NaturalModule, Expr(:function, :has_syntax_projection_method))
    Core.eval(ProjecturedPlatform.SettingsModule, Expr(:function, :has_own_settings_method))
    return nothing
end

"The questions of the editor whether a function of Julia has a method for some values."
make_method_questions() = [
    MethodQuestion(ProjecturedKernel.DocumentModule, :has_own_show, show, [IO, nothing], Tuple{IO, Any}),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_length, length, [nothing]),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_index, getindex, [nothing, nothing]),
    MethodQuestion(ProjecturedKernel.EditorModule, :has_backend_output, ProjecturedKernel.EditorModule.get_backend_output, [nothing]),
    MethodQuestion(ProjecturedPlatform.NaturalModule, :has_syntax_projection_method, ProjecturedPlatform.NaturalModule.make_syntax_projection, [nothing]),
    MethodQuestion(ProjecturedPlatform.SettingsModule, :has_own_settings_method, ProjecturedPlatform.SettingsModule.apply_settings!, [nothing, nothing], Tuple{Any, ProjecturedPlatform.SettingsModule.SettingsGroup})]

"""
The number of the type parameters of a document that its schema has. A copy keeps them, so `make_from_values` takes them from
the type. The cell layout has one more type parameter for each field after them.
"""
function count_schema_parameters(type)
    documents = ProjecturedKernel.DocumentModule
    type <: documents.Document || return 0                          # an event, a gesture or a file format
    documents.get_document_family(type) === type && return 0        # a document without a schema
    count = length(Base.unwrap_unionall(type).parameters)
    return type === documents.get_document_native_type(type) ? count : count - fieldcount(type)
end

get_editor_modules(names) = Module[getglobal(Main, Symbol(name)) for name in names]
get_editor_entries(names) = String[joinpath(EDITOR_ROOT, "package", name, "src", string(name, ".jl")) for name in names]

"""
The rules of a program with the modules `modules`, whose first files are `entries`. `replacements` names its files with replacements in
this folder, `start_constants` has the constants of the start that only this program has, and the other arguments are those of
`ProgramRules` that only this program has.
"""
function make_editor_rules(name::String, modules, entries, find_area; replacements::Vector{String}, start_constants = Tuple{Module, Symbol}[], options...)
    add_editor_functions()
    documents, lists, bindings, styles = ProjecturedKernel.DocumentModule, ProjecturedKernel.ImmutableModule, ProjecturedKernel.GestureBindingModule, ProjecturedPlatform.StyleModule
    return ProgramRules(name, EDITOR_ROOT, modules, entries, find_area;
        replacements = [joinpath(@__DIR__, file) for file in replacements],
        has_one_thread = true, # all tasks of a program run on one thread in Giulia
        foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
        type_functions = Function[documents._get_cell_layout_value_type],
        # They read the methods of a function or the types of the loaded modules, which Giulia can not do.
        list_functions = Function[ProjecturedKernel.ToolModule.collect_method_keys, ProjecturedPlatform.WidgetModule.collect_graphics_projection_types,
            ProjecturedPlatform.NaturalModule._collect_syntax_projection_types, ProjecturedPlatform.SerializationModule.collect_file_formats,
            ProjecturedPlatform.DomainModule.compute_loaded_subtypes, ProjecturedPlatform.DomainModule.compute_concrete_subtypes, ProjecturedPlatform.DomainModule.compute_document_types,
            ProjecturedPlatform.SettingsModule.compute_loaded_settings_types, ProjecturedPlatform.ApplicationModule._collect_session_explorer_entry_types],
        # The editor calls the type of a document, and that of an event, a gesture or a file format, with a list of values.
        list_constructor = ListConstructor(documents, :make_from_values, Union{documents.Document, ProjecturedKernel.EventModule.Event, ProjecturedKernel.GestureModule.Gesture,
            ProjecturedPlatform.SerializationModule.FileFormat}, count_schema_parameters),
        method_questions = make_method_questions(),
        fixed_types = Type[lists.ImmutableTable, lists.ImmutableList, lists.ImmutableSet, ProjecturedKernel.GestureModule.GesturePattern, bindings.GestureBinding, Vector{bindings.GestureBinding},
            styles.TablePalette, styles.FixedMeasure, typeof(styles._TAILWIND_SHADES), ProjecturedPlatform.TaskModule.ResultCodes,
            ProjecturedPlatform.TaskModule.StreamWindow, ProjecturedPlatform.WidgetModule._TableHeaderLevels],
        # Each search for a font reads the first two lists, and one draw of the JSON example searches about 1,000 times. Each frame reads the names of its measures.
        start_constants = [make_start_constant(ProjecturedPlatform.StyleModule, :_FONT_FACES), make_start_constant(ProjecturedPlatform.StyleModule, :_FONT_FACE_PATHS),
            make_start_constant(ProjecturedKernel.EditorModule, :_FRAME_PART_MEASUREMENT_NAMES), start_constants...],
        macro_questions = Function[documents.get_cell_layout_field_type, documents.is_collection_field_type],
        # It makes the compiled files of a package.
        build_macros = [Symbol("@compile_ahead")], options...)
end
