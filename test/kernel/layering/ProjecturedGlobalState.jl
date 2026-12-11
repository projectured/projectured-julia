# ═══════════════════════════════════════════════════════════════════════════
# layering/ProjecturedGlobalState.jl
#
# The lists of the check of PAR-PER-EDITOR-STATE at a load (`CheckGlobalState.jl`)
# for this repository: the facts of a process that stay, and the global values of
# main that can change in place, each with its end. Step 5 of
# `plan/pending/the-top-level-of-the-sources-only-declares.md` empties the second
# list.
# ═══════════════════════════════════════════════════════════════════════════

"""
The global values of this repository that stay: each is a fact of a process, and
the `__init__` of its file sets it, as `entry => what it holds`.
"""
const PROJECTURED_PROCESS_STATE = Pair{String,String}[
    "ProjecturedSDL.SdlModule._DISPLAY_DENSITY_DETECTED is a reference cell" =>
        "whether the probe found the density of the display; `__init__` resets it",
    "ProjecturedSDL.SdlModule._DISPLAY_DENSITY_PROBED is a reference cell" =>
        "whether the probe of the density of the display ran; `__init__` resets it",
    "ProjecturedSDL.SdlModule._EGL_AVAILABLE is a reference cell" =>
        "whether EGL answers on this machine; `__init__` resets it",
    "ProjecturedSDL.SdlModule._GLX_AVAILABLE is a reference cell" =>
        "whether GLX answers on this machine; `__init__` resets it",
    "ProjecturedSDL.SdlModule._PROBED_DISPLAY_DENSITY is a reference cell" =>
        "the density of the display that the probe found; `__init__` resets it",
    "ProjecturedSDL.SdlModule._REPLACED_KEY_WINDOW_METHODS is a table" =>
        "the methods of AppKit that the backend replaces in this process; `__init__` empties it",
]

const _END_SESSION = "state of a session: it moves to the editor (step 5, part 6)"
const _END_CACHE = "a cache: it moves to the editor (D11; step 5, part 6)"
const _END_PROCESS = "a fact of the process: `__init__` resets it (step 5, part 6)"
const _END_CHECK = "a check of the process for the tests: a scoped value (D12; step 5, part 7)"

"""
The global values of main that can change in place, as `entry => end`. An entry
is the text of `collect_global_state` (`CheckGlobalState.jl`).
"""
const PROJECTURED_GLOBAL_STATE_KNOWN = Pair{String,String}[
    "ProjecturedAdaptagrams.AdaptagramsModule._WARNED_UNAVAILABLE is a reference cell" => _END_PROCESS,
    "ProjecturedAnthropic.AnthropicModule._NEWEST_MODELS is a table" => _END_CACHE,
    "ProjecturedAnthropic.AnthropicModule._NEWEST_MODELS_LOCK is a lock" => _END_SESSION,
    "ProjecturedDataFrames.DataFramesModule._EXPRESSION_FUNCTIONS is a table" => _END_CACHE,
    "ProjecturedDataFrames.DataFramesModule._EXPRESSION_FUNCTIONS_LOCK is a lock" => _END_SESSION,
    "ProjecturedKernel.CellModule._CELL_WRITERS is a value of type `_CellWriters`" => _END_CHECK,
    "ProjecturedKernel.CellModule._CELL_WRITERS_LOCK is a lock" => _END_CHECK,
    "ProjecturedKernel.CellModule._FOREIGN_WRITES is a list" => _END_CHECK,
    "ProjecturedKernel.CellModule._FOREIGN_WRITES_LOCK is a lock" => _END_CHECK,
    "ProjecturedKernel.DocumentModule._DECLARED_TYPE_CHECK_MODE is a reference cell" => _END_CHECK,
    "ProjecturedKernel.DocumentModule._DECLARED_TYPE_MISMATCHES is a table" => _END_CHECK,
    "ProjecturedKernel.DocumentModule._DECLARED_TYPE_MISMATCH_LOCK is a lock" => _END_CHECK,
    "ProjecturedKernel.EditorModule._SESSION_DOCUMENTS_LOCK is a lock" => _END_SESSION,
    "ProjecturedKernel.ToolModule._API_INDEX is a reference cell" => _END_CACHE,
    "ProjecturedKernel.ToolModule._DECLARED_INDEX is a table" => _END_CACHE,
    "ProjecturedKernel.ToolModule._GUIDE_INDEX is a reference cell" => _END_CACHE,
    "ProjecturedKernel.ToolModule._INDEX_LOCK is a lock" => _END_SESSION,
    "ProjecturedKernel.ToolModule._MEANING_FOLDER is a reference cell" => _END_CACHE,
    "ProjecturedKernel.ToolModule._MEANING_STORES is a table" => _END_CACHE,
    "ProjecturedKernel.ToolModule._MEANING_STORES_LOCK is a lock" => _END_SESSION,
    "ProjecturedKernel.ToolModule._MEANING_WAIT_SECONDS is a reference cell" => _END_CACHE,
    "ProjecturedPlatform.AssistantModule._ASSISTANT_COUNT is an atomic value" => _END_SESSION,
    "ProjecturedPlatform.AssistantModule._TURN_WORKS is a table" => _END_SESSION,
    "ProjecturedPlatform.AssistantModule._TURN_WORKS_LOCK is a lock" => _END_SESSION,
    "ProjecturedPlatform.ClipboardModule._CLIPBOARD_WRITES_LOCK is a lock" => _END_SESSION,
    "ProjecturedPlatform.ClipboardModule._LAST_CLIPBOARD_WRITE is a reference cell" => _END_SESSION,
    "ProjecturedPlatform.ClipboardModule._READER is a reference cell" => _END_SESSION,
    "ProjecturedPlatform.ClipboardModule._WRITER is a reference cell" => _END_SESSION,
    "ProjecturedPlatform.ConversationModule._EVALUATOR_SESSIONS is a reference cell" => _END_SESSION,
    "ProjecturedPlatform.ConversationModule._EVALUATOR_SESSIONS_LOCK is a lock" => _END_SESSION,
    "ProjecturedPlatform.DisplayModule._SESSION is a reference cell" => _END_SESSION,
    "ProjecturedPlatform.DisplayModule._SESSION_LOCK is a lock" => _END_SESSION,
    "ProjecturedPlatform.DomainModule._CANDIDATE_CACHE is a table" => _END_CACHE,
    "ProjecturedPlatform.DomainModule._CONCRETE_CACHE is a table" => _END_CACHE,
    "ProjecturedPlatform.GraphicsModule._checker_counter is a reference cell" => _END_CACHE,
    "ProjecturedPlatform.McpLogModule._SESSION_MCP_LOG_STORE is a value of type `McpLogStore`" => _END_SESSION,
    "ProjecturedPlatform.MessageLogModule._SESSION_MESSAGE_LOG_STORE is a value of type `MessageLogStore`" => _END_SESSION,
    "ProjecturedPlatform.SerializationModule._PRED_NAMES is a table" => _END_CACHE,
    "ProjecturedPlatform.SerializationModule._PRED_NAMES_LOCK is a lock" => _END_SESSION,
    "ProjecturedPlatform.StyleModule._FONT_AVAILABLE is a table" => _END_CACHE,
    "ProjecturedPlatform.StyleModule._THEME_DEFAULTS is a table" => _END_CACHE,
    "ProjecturedPlatform.StyleModule._THEME_DEFAULTS_LOCK is a lock" => _END_SESSION,
    "ProjecturedPlatform.StyleModule._TTF_CACHE is a table" => _END_CACHE,
    "ProjecturedPlatform.StyleModule._UNIT_APPEARANCE is a reference cell" => _END_CACHE,
    "ProjecturedPlatform.TaskModule.SESSION_TASK_FEED_STORE holds a lock in the field lock" => _END_SESSION,
    "ProjecturedPlatform.TaskModule._OUTPUT_FILE_COUNT is an atomic value" => _END_SESSION,
    "ProjecturedPlatform.TaskModule._SESSION_OUTPUT_FOLDER is a reference cell" => _END_SESSION,
    "ProjecturedPlatform.TaskModule._TASK_GROUP_COUNT is an atomic value" => _END_SESSION,
    "ProjecturedPlatform.TerminalModule._RUNNING_GROUPS holds a table in the field dict" => _END_SESSION,
    "ProjecturedPlatform.TerminalModule._RUNNING_GROUPS_LOCK is a lock" => _END_SESSION,
    "ProjecturedSDL.SdlModule._HELD_FRAMES is a table" => _END_SESSION,
    "ProjecturedSDL.SdlModule._LAST_PIXELS_PER_WINDOW_UNIT is a reference cell" => _END_SESSION,
    "ProjecturedSDL.SdlModule._font_cache is a table" => _END_SESSION,
    "ProjecturedSDL.SdlModule._text_texture_cache is a table" => _END_SESSION,
]

"""
    check_projectured_global_state(package_name; name)
    check_projectured_global_state(; name = "projectured")

The check of PAR-PER-EDITOR-STATE for the loaded package `package_name` of this
repository and for its example package when it is loaded: the packages whose
suite is the suite of the test package. With no package, the check reads each
loaded package of projectured that is not a test package; the outside packages
that `package/` holds are not read.
"""
function check_projectured_global_state(package_name::AbstractString; name = package_name)
    packages = Module[]
    for (id, m) in Base.loaded_modules
        id.name in (package_name, package_name * "Example") && push!(packages, m)
    end
    @assert any(m -> nameof(m) === Symbol(package_name), packages) "$package_name is not loaded"
    check_global_state(sort!(packages; by = nameof); name,
                       process_state = PROJECTURED_PROCESS_STATE,
                       known = PROJECTURED_GLOBAL_STATE_KNOWN)
end

function check_projectured_global_state(; name = "projectured")
    folder = joinpath(PROJECTURED_REPOSITORY_ROOT, "package")
    names = Set(candidate for candidate in readdir(folder)
                if startswith(candidate, "Projectured") && !endswith(candidate, "Test") &&
                   isfile(joinpath(folder, candidate, "src", candidate * ".jl")))
    packages = Module[m for (id, m) in Base.loaded_modules if id.name in names]
    check_global_state(sort!(packages; by = nameof); name,
                       process_state = PROJECTURED_PROCESS_STATE,
                       known = PROJECTURED_GLOBAL_STATE_KNOWN)
end
