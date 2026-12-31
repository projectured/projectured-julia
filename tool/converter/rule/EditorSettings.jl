# The settings that each converted program with a part of the editor has. `make_kernel_rules` is for a program that has only the kernel, and
# `make_editor_rules` for one that has the platform too, such as the whole editor of `EditorRules.jl` and the program with the window of
# `WindowPictureRules.jl`. A rules file loads its packages before it calls these functions. A rules file for the kernel does not load the
# platform, because a macro of the kernel gives another type for the field of a document when the platform is loaded.

const EDITOR_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))

# The declarations of the library SDL, which the backend of the window calls.
import SimpleDirectMediaLayer

"Define the functions that the converter adds to the editor. Julia has them without a method."
function add_editor_functions()
    for name in (:make_from_values, :make_typed_cell, :make_typed_list, :has_list_conversion, :convert_to_number, :convert_to_length, :copy_fields_by_kind, :has_own_show)
        Core.eval(ProjecturedKernel.DocumentModule, Expr(:function, name))
    end
    for name in (:has_length, :has_index)
        Core.eval(ProjecturedKernel.SelectionModule, Expr(:function, name))
    end
    Core.eval(ProjecturedKernel.EditorModule, Expr(:function, :has_backend_output))
    return nothing
end

"""
Give the page About the language that runs the program: Giulia and its commit. The page shows a constant, and the converter writes the value that the constant has in this
process. The variable `GIULIA_COMMIT` names the commit, because a build can take another one than the file `giulia-commit` of the converter.
"""
function set_language_text!()
    commit = get(() -> strip(read(joinpath(@__DIR__, "..", "giulia-commit"), String)), ENV, "GIULIA_COMMIT")
    Core.eval(ProjecturedPlatform.HelpModule, :(const _LANGUAGE_TEXT = $(string("Giulia ", first(commit, 9)))))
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
    type <: documents.Document || return 0                          # an event, a gesture, a file format or a size
    documents.get_document_family(type) === type && return 0        # a document without a schema
    count = length(Base.unwrap_unionall(type).parameters)
    return type === documents.get_document_native_type(type) ? count : count - fieldcount(type)
end

get_editor_modules(names) = Module[getglobal(Main, Symbol(name)) for name in names]
get_editor_entries(names) = String[joinpath(EDITOR_ROOT, "package", name, "src", string(name, ".jl")) for name in names]

"""
The rules of a program with the kernel of the editor and with no platform. Its modules are `modules`, and their first files are `entries`.
`replacements` names the files with replacements in this folder. The program changes no value of `fixed_types` after its constructor, beside
the values of the kernel that this function names, and it calls a type below one of `called_types` with a list of values.
`find_other_counts` gives the counts of such a list besides the count of the fields. The other arguments are those of `ProgramRules` that only this program has.
"""
function make_kernel_rules(name::String, modules, entries, find_area; replacements::Vector{String}, fixed_types = Type[],
        start_constants = [], method_questions = MethodQuestion[], list_functions = Function[ProjecturedKernel.ToolModule.collect_method_keys], called_types = Type[], find_other_counts = type -> Int[], options...)
    add_editor_functions()
    documents, lists, bindings = ProjecturedKernel.DocumentModule, ProjecturedKernel.ImmutableModule, ProjecturedKernel.GestureBindingModule
    return ProgramRules(name, EDITOR_ROOT, modules, entries, find_area;
        replacements = [joinpath(@__DIR__, file) for file in replacements],
        has_one_thread = true, # all tasks of a program run on one thread in Giulia
        type_functions = Function[documents._get_cell_layout_value_type],
        list_functions,
        # The editor calls the type of a document, and that of an event or a gesture, with a list of values.
        list_constructor = ListConstructor(documents, :make_from_values, Union{documents.Document, ProjecturedKernel.EventModule.Event, ProjecturedKernel.GestureModule.Gesture, called_types...}, count_schema_parameters, find_other_counts),
        method_questions = [make_method_questions(); method_questions],
        fixed_types = Type[lists.ImmutableTable, lists.ImmutableList, lists.ImmutableSet, ProjecturedKernel.GestureModule.GesturePattern, bindings.GestureBinding, Vector{bindings.GestureBinding}, typeof(documents.LOADABLE_STANDARD_LIBRARIES), fixed_types...],
        start_constants,
        macro_questions = Function[documents.get_cell_layout_field_type, documents.is_collection_field_type],
        # It makes the compiled files of a package.
        build_macros = [Symbol("@compile_ahead")], options...)
end

"Define the functions that the converter adds to the platform. Julia has them without a method."
function add_platform_functions()
    for name in (:get_environment_text, :find_program_folder, :read_x11_resource_text, :find_font_resolution)
        Core.eval(ProjecturedPlatform.StyleModule, Expr(:function, name))
    end
    for name in (:_find_pattern_entry, :get_nonmissing_type)
        Core.eval(ProjecturedPlatform.ArrangementModule, Expr(:function, name))
    end
    Core.eval(ProjecturedPlatform.WidgetModule, Expr(:function, :make_tree_item))
    Core.eval(ProjecturedPlatform.NaturalModule, Expr(:function, :has_syntax_projection_method))
    Core.eval(ProjecturedPlatform.SettingsModule, Expr(:function, :has_own_settings_method))
    files = ProjecturedPlatform.SerializationModule
    for name in (:make_from_names, :find_pred_fields)
        Core.eval(files, Expr(:function, name))
    end
    for asked in (collect_pred_names, collect_pred_functions, collect_pred_fields)
        isdefined(files, nameof(asked)) || Core.eval(files, Expr(:const, Expr(:(=), nameof(asked), asked)))
    end
    isdefined(ProjecturedPlatform.DomainModule, :collect_domain_placeholders) ||
        Core.eval(ProjecturedPlatform.DomainModule, Expr(:const, Expr(:(=), :collect_domain_placeholders, collect_domain_placeholders)))
    isdefined(ProjecturedPlatform.ApplicationModule, :collect_session_entry_candidates) ||
        Core.eval(ProjecturedPlatform.ApplicationModule, Expr(:const, Expr(:(=), :collect_session_entry_candidates, collect_session_entry_candidates)))
    return nothing
end

"The types of documents that a domain of the packages `packages` uses as its placeholder, each with its name."
function collect_domain_placeholders(packages)
    domains = ProjecturedPlatform.DomainModule
    types = filter(type -> Base.moduleroot(parentmodule(type)) in packages && domains.is_domain_placeholder(type), domains.compute_concrete_subtypes(ProjecturedKernel.DocumentModule.Document))
    return sort!(Pair{Symbol, Any}[nameof(type) => type for type in types]; by = first)
end

"The types of the packages `packages` that have a method which says whether the explorer of a session shows them, each with its name."
function collect_session_entry_candidates(packages)
    arguments = Any[Base.unwrap_unionall(method.sig).parameters[2] for method in methods(ProjecturedPlatform.TreeModule.is_session_explorer_entry_type)]
    types = Any[argument.parameters[1] for argument in arguments if Base.isType(argument) && argument.parameters[1] isa Type]
    return sort!(Pair{Symbol, Any}[nameof(type) => type for type in types if Base.moduleroot(parentmodule(Base.unwrap_unionall(type))) in packages]; by = first)
end

"The functions that a `.pred` file can name in a program with the packages `packages`, each with its name."
function collect_pred_functions(packages)
    rows = Pair{Symbol, Any}[]
    for method in methods(ProjecturedPlatform.SerializationModule.is_pred_constructible)
        type = Base.unwrap_unionall(method.sig).parameters[2]
        type isa DataType && type <: Function && Base.issingletontype(type) || continue
        Base.moduleroot(parentmodule(type.instance)) in packages && push!(rows, nameof(type.instance) => type.instance)
    end
    return sort!(rows; by = first)
end

"""
The names that a `.pred` file can use in a program with the packages `packages`, each with its type or its function. A name that Julia
refuses, because two types have it, has the text of the error.
"""
function collect_pred_names(packages)
    files = ProjecturedPlatform.SerializationModule
    modules = filter(owner -> Base.moduleroot(owner) in packages, files._collect_named_modules())
    names = Set{Symbol}(first(row) for row in collect_pred_functions(packages))
    for owner in modules, name in Base.unsorted_names(owner; all = true)
        value = Base.isdeprecated(owner, name) || !isdefined(owner, name) ? nothing : getglobal(owner, name)
        (value isa DataType || value isa UnionAll) && files.is_pred_constructible(value) && push!(names, nameof(value), ProjecturedKernel.DocumentModule.get_document_schema_name(value))
    end
    held = files._PredNames(Base.get_world_counter(), modules, Dict{Symbol, Any}())
    find_value(name) = try
        files._find_pred_type(held, name)
    catch exception
        sprint(showerror, exception)
    end
    return Pair{Symbol, Any}[name => value for (name, value) in ((name, find_value(name)) for name in sort!(collect(names))) if value !== nothing]
end

"""
The fields that a `.pred` file gives for each type of [`collect_pred_names`](@ref): a row with the names of the fields in one text, and then
a row with the type. The second row of a type can be absent in a part of the program, and then the text before it means nothing.
"""
function collect_pred_fields(packages)
    documents = ProjecturedKernel.DocumentModule
    types = unique!(Any[last(row) for row in collect_pred_names(packages) if last(row) isa Type && isstructtype(Base.unwrap_unionall(last(row)))])
    find_fields(type) = join((name for name in fieldnames(type) if !documents.is_view_state_field(type, name)), ' ')
    return Pair{Symbol, Any}[row for type in types for row in (:fields => find_fields(type), nameof(type) => type)]
end

"""
The counts of values, besides the count of its fields, with which the reader of a `.pred` file calls the type `type`. A person can write each
count that the type has a constructor for, as in `StyleFont("DejaVu Sans", 14)`. A type with a list of elements takes more values than it has fields.
"""
find_file_counts(type) = ProjecturedPlatform.SerializationModule.is_pred_constructible(type) ? collect(1:max(3, fieldcount(type))) : Int[]

"""
The counts of values of [`find_file_counts`](@ref), the one value of an undo buffer, and each count of a step of a reference:
`make_file_tab(path, UndoBuffer)` calls the type with the content, and a step can leave out its direction.
"""
find_editor_counts(type) = type <: ProjecturedPlatform.UndoModule.UndoBuffer ? [1; find_file_counts(type)] :
    type <: ProjecturedKernel.ReferenceModule.ReferenceStep ? collect(1:fieldcount(type)) : find_file_counts(type)

"The types that a `.pred` file can build: each document, and the values that are data but no document."
function make_file_type()
    others = Type[]
    for method in methods(ProjecturedPlatform.SerializationModule.is_pred_constructible)
        type = Base.unwrap_unionall(method.sig).parameters[2]
        # `Type{<:FileFormat}` stands for each file format, and `Type{T}` alone asks whether the type is a document.
        named = ConverterModule.find_type_inside(type)
        named isa TypeVar && (named = named.ub)
        named === nothing || named === Any || push!(others, named)
    end
    return Union{ProjecturedKernel.DocumentModule.Document, others...}
end

"The rules of a program with the kernel and the platform of the editor, with the arguments of `make_kernel_rules`."
function make_editor_rules(name::String, modules, entries, find_area; called_types = Type[], fixed_types = Type[], options...)
    add_platform_functions()
    set_language_text!()
    styles, naturals, settings, files = ProjecturedPlatform.StyleModule, ProjecturedPlatform.NaturalModule, ProjecturedPlatform.SettingsModule, ProjecturedPlatform.SerializationModule
    return make_kernel_rules(name, modules, entries, find_area;
        foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
        called_types = Type[files.FileFormat, ProjecturedKernel.LlmModule.LlmEvent, styles.ThemeLength, make_file_type(), ProjecturedPlatform.ArrangementModule.ArrangementBarProjection,
            ProjecturedPlatform.UndoModule.UndoOperation, ProjecturedPlatform.UndoModule.RedoOperation, called_types...], find_other_counts = find_editor_counts,
        # The reader of a `.pred` file calls a type with the names of its values.
        name_constructor = NameConstructor(files, :make_from_names, make_file_type(), type -> files._get_schema_type(type) === type),
        fixed_types = Type[styles.TablePalette, styles.FixedMeasure, typeof(styles._TAILWIND_SHADES), ProjecturedPlatform.TaskModule.ResultCodes,
            ProjecturedPlatform.TaskModule.StreamWindow, ProjecturedPlatform.WidgetModule._TableHeaderLevels, Regex, fixed_types...],
        method_questions = [MethodQuestion(naturals, :has_syntax_projection_method, naturals.make_syntax_projection, [nothing]),
            MethodQuestion(settings, :has_own_settings_method, settings.apply_settings!, [nothing, nothing], Tuple{Any, settings.SettingsGroup})],
        # They read the methods of a function or the types of the loaded modules, which Giulia can not do.
        list_functions = Function[ProjecturedKernel.ToolModule.collect_method_keys, ProjecturedPlatform.WidgetModule.collect_graphics_projection_types,
            ProjecturedPlatform.NaturalModule._collect_syntax_projection_types, ProjecturedPlatform.SerializationModule.collect_file_formats,
            ProjecturedPlatform.DomainModule.compute_loaded_subtypes, ProjecturedPlatform.DomainModule.compute_concrete_subtypes, ProjecturedPlatform.DomainModule.compute_document_types,
            settings.compute_loaded_settings_types,
            ProjecturedKernel.LlmModule.get_llm_backend_names, ProjecturedKernel.AgentModule._collect_val_kinds, ProjecturedKernel.EditorModule.collect_backend_types], options...)
end
