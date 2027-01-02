# The rules of the application window of `ApplicationRules.jl` with the tool server of the editor and with the code that a client sends to it. The last value of the file
# is the `ProgramRules`. The package ModelContextProtocol must be the version that uses the package JSON.

import ProjecturedMCP
include(joinpath(@__DIR__, "ApplicationPackages.jl"))

"The packages of the server that the application does not have. StructUtils and JSON are there for the chat."
const SERVER_PACKAGES = Module[only(package for package in values(Base.loaded_modules) if nameof(package) === name && pathof(package) !== nothing)
    for name in (:URIs, :LoggingExtras, :ConcurrentUtilities, :SimpleBufferStream, :ExceptionUnwrapping, :OrderedCollections, :DataStructures, :HTTP, :ModelContextProtocol)]

"It loads the packages while the rules of the window make their texts."
const SECOND_JULIA = make_second_julia(SERVER_PACKAGES)

"The rules `rules` with other values for the fields that `changes` names."
change_rules(rules::ProgramRules; changes...) = ProgramRules((get(changes, name, getfield(rules, name)) for name in fieldnames(ProgramRules))...)

const APPLICATION_RULES = include(joinpath(@__DIR__, "ApplicationRules.jl"))
include(joinpath(@__DIR__, "ServerWindow.jl"))
include(joinpath(@__DIR__, "..", "test", "package", "ServerConstants.jl"))
include(joinpath(@__DIR__, "EditorGaps.jl"))
Core.eval(last(SERVER_PACKAGES), Expr(:function, :has_items))

"""
The functions, the types and the constants of the packages `packages` that the assistant of the window can write, each with its name. They are the names of
`make_editor_api`. A name of several types, such as a document with a layout for each way to hold its cells, gives each of these types. Leia has no macro of Julia, so
the list has none.
"""
function collect_assistant_names(packages)
    rows = Pair{Symbol, Any}[]
    for entry in ProjecturedPlatform.ApplicationModule.make_editor_api()
        for (name, given) in something(entry.names, [name => name for name in names(entry.module_)])
            startswith(string(name), "@") && continue
            value = getglobal(entry.module_, name)
            value isa Module && continue
            for part in (value isa Type ? Base.uniontypes(value) : value isa Function ? [value] : [GlobalRef(Base.binding_module(entry.module_, name), name)])
                Base.moduleroot(part isa GlobalRef ? part.mod : parentmodule(part)) in packages && push!(rows, given => part)
            end
        end
    end
    return sort!(unique(rows); by = first)
end
Core.eval(ServerWindow, Expr(:const, Expr(:(=), :collect_assistant_names, collect_assistant_names)))

let rules = APPLICATION_RULES, protocol = last(SERVER_PACKAGES)
    change_rules(rules; name = "the application window with a tool server", branch = "server-application",
        packages = [rules.packages; SERVER_PACKAGES; ProjecturedMCP; ServerWindow],
        entries = [rules.entries; map(normpath ∘ pathof, SERVER_PACKAGES); get_editor_entries(["ProjecturedMCP"]); joinpath(@__DIR__, "ServerWindow.jl")],
        # The program has the compiler of Leia, so it runs the formulas and the code of a client.
        replacements = [filter(file -> basename(file) != "MissingCodeReplacements.leia", rules.replacements);
            [joinpath(@__DIR__, file) for file in ("RunCodeReplacements.leia", "FormulaReplacements.leia", "ServerReplacements.leia")]; ConverterModule.define_package_replacements!(SERVER_PACKAGES)],
        branch_functions = ["leia-compiler" => ["run_code", "convert_julia_code", "parse_written_code", "ask_program", "edit_program", "ProgramEdit", "EditException", "change_program", "get_program_version", "ChangeException", "NewFieldValue",
            "showerror(IO, CodeException)", "showerror(IO, EditException)", "showerror(IO, ChangeException)"]],
        start_constants = [rules.start_constants; list_server_constants(SERVER_PACKAGES, SECOND_JULIA)], second_julia = SECOND_JULIA,
        known_gaps = [list_known_gaps([rules.packages; SERVER_PACKAGES]); EDITOR_GAPS],
        method_questions = [rules.method_questions; MethodQuestion(protocol, :takes_second_value, nothing, [nothing, nothing]); MethodQuestion(protocol, :has_items, iterate, [nothing])],
        task_store_functions = [(protocol, name) for name in (:run_server_loop, :process_message, :handle_modern_request, :handle_message, :send_notification, :legacy_session_notification)],
        # Only the code of a client calls `change_editor_program!`. The other names that only this code writes are in the table of `call_program_functions`.
        parts = Dict("application" => ProgramPart([:run_projectured_with_server, :change_editor_program!], Module[], String[]; stops = true, whole_lists = true)))
end
