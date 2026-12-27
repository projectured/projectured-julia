# The settings that each converted program with a part of the editor has. `make_kernel_rules` is for a program that has only the kernel, and
# `make_editor_rules` for one that has the platform too, such as the whole editor of `EditorRules.jl` and the program with the window of
# `WindowPictureRules.jl`. A rules file loads its packages before it calls these functions. A rules file for the kernel does not load the
# platform, because a macro of the kernel gives another type for the field of a document when the platform is loaded.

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
    return nothing
end

"The questions of the editor whether a function of Julia has a method for some values."
make_method_questions() = [
    MethodQuestion(ProjecturedKernel.DocumentModule, :has_own_show, show, [IO, nothing], Tuple{IO, Any}),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_length, length, [nothing]),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_index, getindex, [nothing, nothing]),
    MethodQuestion(ProjecturedKernel.EditorModule, :has_backend_output, ProjecturedKernel.EditorModule.get_backend_output, [nothing])]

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
The rules of a program with the kernel of the editor and with no platform. Its modules are `modules`, and their first files are `entries`.
`replacements` names the files with replacements in this folder. The program changes no value of `fixed_types` after its constructor, beside
the values of the kernel that this function names, and it calls a type below one of `called_types` with a list of values. The other arguments are those of `ProgramRules` that only this program has.
"""
function make_kernel_rules(name::String, modules, entries, find_area; replacements::Vector{String}, fixed_types = Type[],
        start_constants = [], method_questions = MethodQuestion[], list_functions = Function[ProjecturedKernel.ToolModule.collect_method_keys], called_types = Type[], options...)
    add_editor_functions()
    documents, lists, bindings = ProjecturedKernel.DocumentModule, ProjecturedKernel.ImmutableModule, ProjecturedKernel.GestureBindingModule
    return ProgramRules(name, EDITOR_ROOT, modules, entries, find_area;
        replacements = [joinpath(@__DIR__, file) for file in replacements],
        has_one_thread = true, # all tasks of a program run on one thread in Giulia
        type_functions = Function[documents._get_cell_layout_value_type],
        list_functions,
        # The editor calls the type of a document, and that of an event or a gesture, with a list of values.
        list_constructor = ListConstructor(documents, :make_from_values, Union{documents.Document, ProjecturedKernel.EventModule.Event, ProjecturedKernel.GestureModule.Gesture, called_types...}, count_schema_parameters),
        method_questions = [make_method_questions(); method_questions],
        fixed_types = Type[lists.ImmutableTable, lists.ImmutableList, lists.ImmutableSet, ProjecturedKernel.GestureModule.GesturePattern, bindings.GestureBinding, Vector{bindings.GestureBinding}, fixed_types...],
        # Each frame reads the names of its measures.
        start_constants = [make_start_constant(ProjecturedKernel.EditorModule, :_FRAME_PART_MEASUREMENT_NAMES), start_constants...],
        macro_questions = Function[documents.get_cell_layout_field_type, documents.is_collection_field_type],
        # It makes the compiled files of a package.
        build_macros = [Symbol("@compile_ahead")], options...)
end

"The rules of a program with the kernel and the platform of the editor, with the arguments of `make_kernel_rules`."
function make_editor_rules(name::String, modules, entries, find_area; start_constants = [], options...)
    styles, naturals, settings = ProjecturedPlatform.StyleModule, ProjecturedPlatform.NaturalModule, ProjecturedPlatform.SettingsModule
    Core.eval(naturals, Expr(:function, :has_syntax_projection_method))
    Core.eval(settings, Expr(:function, :has_own_settings_method))
    return make_kernel_rules(name, modules, entries, find_area;
        foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
        called_types = Type[ProjecturedPlatform.SerializationModule.FileFormat],
        fixed_types = Type[styles.TablePalette, styles.FixedMeasure, typeof(styles._TAILWIND_SHADES), ProjecturedPlatform.TaskModule.ResultCodes,
            ProjecturedPlatform.TaskModule.StreamWindow, ProjecturedPlatform.WidgetModule._TableHeaderLevels],
        method_questions = [MethodQuestion(naturals, :has_syntax_projection_method, naturals.make_syntax_projection, [nothing]),
            MethodQuestion(settings, :has_own_settings_method, settings.apply_settings!, [nothing, nothing], Tuple{Any, settings.SettingsGroup})],
        # Each search for a font reads the first two lists, and one draw of the JSON example searches about 1,000 times. The work of the image sizes has
        # one place in the program, because an editor keeps its demands for each such work.
        start_constants = [make_start_constant(styles, :_FONT_FACES), make_start_constant(styles, :_FONT_FACE_PATHS), make_start_constant(styles, :_IMAGE_SIZE_SOURCE), start_constants...],
        # They read the methods of a function or the types of the loaded modules, which Giulia can not do.
        list_functions = Function[ProjecturedKernel.ToolModule.collect_method_keys, ProjecturedPlatform.WidgetModule.collect_graphics_projection_types,
            ProjecturedPlatform.NaturalModule._collect_syntax_projection_types, ProjecturedPlatform.SerializationModule.collect_file_formats,
            ProjecturedPlatform.DomainModule.compute_loaded_subtypes, ProjecturedPlatform.DomainModule.compute_concrete_subtypes, ProjecturedPlatform.DomainModule.compute_document_types,
            settings.compute_loaded_settings_types, ProjecturedPlatform.ApplicationModule._collect_session_explorer_entry_types], options...)
end
