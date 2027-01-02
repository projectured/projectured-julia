# The settings that each converted program with a part of the editor has. `make_kernel_rules` is for a program that has only the kernel, and
# `make_editor_rules` for one that has the platform too, such as the whole editor of `EditorRules.jl` and the program with the window of
# `WindowPictureRules.jl`. A rules file loads its packages before it calls these functions. A rules file for the kernel does not load the
# platform, because a macro of the kernel gives another type for the field of a document when the platform is loaded.

const EDITOR_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))

# The declarations of the library SDL, which the backend of the window calls.
import SimpleDirectMediaLayer

"Define the functions that the converter adds to the editor. Julia has them without a method."
function add_editor_functions()
    Core.eval(ProjecturedKernel.DocumentModule, Expr(:function, :has_own_show))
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
    commit = get(ENV, "GIULIA_COMMIT", "")
    isempty(commit) && (commit = strip(read(joinpath(@__DIR__, "..", "giulia-commit"), String)))
    Core.eval(ProjecturedPlatform.HelpModule, :(const _LANGUAGE_TEXT = $(string("Giulia ", first(commit, 9)))))
    return nothing
end

"The questions of the editor whether a function of Julia has a method for some values."
make_method_questions() = [
    MethodQuestion(ProjecturedKernel.DocumentModule, :has_own_show, show, [IO, nothing], Tuple{IO, Any}),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_length, length, [nothing]),
    MethodQuestion(ProjecturedKernel.SelectionModule, :has_index, getindex, [nothing, nothing]),
    MethodQuestion(ProjecturedKernel.EditorModule, :has_backend_output, ProjecturedKernel.EditorModule.get_backend_output, [nothing])]

"The functions of the kernel that read the methods of a function, which Giulia can not do. The converter writes the list that each call gives."
const METHOD_LIST_FUNCTIONS = Function[ProjecturedKernel.ToolModule.collect_method_keys, ProjecturedKernel.LlmModule.get_llm_backend_names,
    ProjecturedKernel.AgentModule._collect_val_kinds, ProjecturedKernel.EditorModule._collect_wrapper_keywords, ProjecturedKernel.EditorModule.collect_backend_types]

get_editor_modules(names) = Module[getglobal(Main, Symbol(name)) for name in names]
get_editor_entries(names) = String[joinpath(EDITOR_ROOT, "package", name, "src", string(name, ".jl")) for name in names]

"""
The rules of a program with the kernel of the editor and with no platform. Its modules are `modules`, and their first files are `entries`.
`replacements` names the files with replacements in this folder. The program changes no value of `fixed_types` after its constructor, beside
the values of the kernel that this function names. The other arguments are those of `ProgramRules` that only this program has.
"""
function make_kernel_rules(name::String, modules, entries, find_area; replacements::Vector{String}, fixed_types = Type[],
        start_constants = [], method_questions = MethodQuestion[], list_functions = METHOD_LIST_FUNCTIONS, options...)
    add_editor_functions()
    documents, lists, bindings = ProjecturedKernel.DocumentModule, ProjecturedKernel.ImmutableModule, ProjecturedKernel.GestureBindingModule
    return ProgramRules(name, EDITOR_ROOT, modules, entries, find_area;
        replacements = [joinpath(@__DIR__, file) for file in replacements],
        has_one_thread = true, # all tasks of a program run on one thread in Giulia
        type_functions = Function[documents._get_cell_layout_value_type],
        list_functions,
        method_questions = [make_method_questions(); method_questions],
        fixed_types = Type[lists.ImmutableTable, lists.ImmutableList, lists.ImmutableSet, ProjecturedKernel.GestureModule.GesturePattern, bindings.GestureBinding, Vector{bindings.GestureBinding}, typeof(documents.LOADABLE_STANDARD_LIBRARIES), fixed_types...],
        start_constants,
        macro_questions = Function[documents.get_cell_layout_field_type, documents.is_collection_field_type],
        # It makes the compiled files of a package.
        build_macros = [Symbol("@compile_ahead")], options...)
end

"Define the functions that the converter adds to the platform. Julia has them without a method."
function add_platform_functions()
    Core.eval(ProjecturedPlatform.StyleModule, Expr(:function, :find_program_folder))
    for name in (:_find_pattern_entry, :get_nonmissing_type)
        Core.eval(ProjecturedPlatform.ArrangementModule, Expr(:function, name))
    end
    Core.eval(ProjecturedPlatform.WidgetModule, Expr(:function, :make_tree_item))
    Core.eval(ProjecturedPlatform.NaturalModule, Expr(:function, :has_syntax_projection_method))
    Core.eval(ProjecturedPlatform.SettingsModule, Expr(:function, :has_own_settings_method))
    files = ProjecturedPlatform.SerializationModule
    for asked in (collect_pred_names, collect_pred_functions)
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

"The rules of a program with the kernel and the platform of the editor, with the arguments of `make_kernel_rules`."
function make_editor_rules(name::String, modules, entries, find_area; fixed_types = Type[], method_questions = MethodQuestion[], options...)
    add_platform_functions()
    set_language_text!()
    styles, naturals, settings, files = ProjecturedPlatform.StyleModule, ProjecturedPlatform.NaturalModule, ProjecturedPlatform.SettingsModule, ProjecturedPlatform.SerializationModule
    return make_kernel_rules(name, modules, entries, find_area;
        foreign_packages = [SimpleDirectMediaLayer => pathof(SimpleDirectMediaLayer)],
        fixed_types = Type[styles.TablePalette, styles.FixedMeasure, typeof(styles._TAILWIND_SHADES), ProjecturedPlatform.TaskModule.ResultCodes,
            ProjecturedPlatform.TaskModule.StreamWindow, ProjecturedPlatform.WidgetModule._TableHeaderLevels, Regex, fixed_types...],
        method_questions = [MethodQuestion(naturals, :has_syntax_projection_method, naturals.make_syntax_projection, [nothing]),
            MethodQuestion(settings, :has_own_settings_method, settings.apply_settings!, [nothing, nothing], Tuple{Any, settings.SettingsGroup}), method_questions...],
        # The others read the methods of a function or the types of the loaded modules, which Giulia can not do.
        list_functions = Function[METHOD_LIST_FUNCTIONS..., ProjecturedPlatform.WidgetModule.collect_graphics_projection_types,
            ProjecturedPlatform.NaturalModule._collect_syntax_projection_types, ProjecturedPlatform.SerializationModule.collect_file_formats,
            ProjecturedPlatform.DomainModule.compute_loaded_subtypes, ProjecturedPlatform.DomainModule.compute_concrete_subtypes, ProjecturedPlatform.DomainModule.compute_document_types,
            settings.compute_loaded_settings_types], options...)
end
