# ══════════════════════════════════════════════════════════════════════════════
# What every kind of task shares: the codes its results take, whether a result is
# the one that was expected, and the words a result is reported in. The rules and
# the words are those of `opp_repl` (`opp_repl/common/task.py`), so a person who
# reads one tool reads the other.
# ══════════════════════════════════════════════════════════════════════════════

"""
    AbstractTask

One piece of work that a [`TaskGroup`](@ref) runs: a run of a program, a test,
an update of a store, a step of a build. `opp_repl` calls it `Task`, which is a
type of `Base` here. A domain adds its kinds of task; this module knows none of
them.

A kind of task answers [`get_result_codes`](@ref), [`start_task`](@ref) and
[`format_task_parameters`](@ref).
"""
abstract type AbstractTask end

"""
    TaskResult

What one task ended with. Each kind of result holds the fields `task`, `result`,
`expected_result`, `reason` and `elapsed_wall_time`, named as `opp_repl` names
them. `result` and `expected_result` are codes of the [`ResultCodes`](@ref) of
the task, spelled as `opp_repl` spells them: `"DONE"`, `"PASS"`, `"KEEP"`.
"""
abstract type TaskResult end

"""
    ResultCodes(codes, roles, expected)

The codes that a family of results takes, in the order of `opp_repl`, the colour
role of each, and the code that a result is expected to take when nothing says
otherwise. The order matters: the worst case of a group reads it
([`TaskGroupResult`](@ref)).

A role says what `opp_repl` says with a terminal colour: `:success` for its
green, `:info` for its cyan, `:warning` for its yellow and `:error` for its red.
"""
struct ResultCodes
    codes::ImmutableList{String}
    roles::ImmutableList{Symbol}
    expected::String
end

ResultCodes(codes::AbstractVector, roles::AbstractVector, expected::AbstractString) =
    ResultCodes(ImmutableList{String}(codes), ImmutableList{Symbol}(roles), String(expected))

"""The codes of a task that runs something: `DONE`, `SKIP`, `CANCEL`, `ERROR`."""
const RUN_RESULT_CODES = ResultCodes(["DONE", "SKIP", "CANCEL", "ERROR"],
                                     [:success, :info, :info, :error], "DONE")

"""The codes of a test: `PASS`, `SKIP`, `CANCEL`, `FAIL`, `ERROR`."""
const TEST_RESULT_CODES = ResultCodes(["PASS", "SKIP", "CANCEL", "FAIL", "ERROR"],
                                      [:success, :info, :info, :warning, :error], "PASS")

"""The codes of an update of a store: `KEEP`, `SKIP`, `CANCEL`, `INSERT`,
`UPDATE`, `ERROR`."""
const UPDATE_RESULT_CODES = ResultCodes(["KEEP", "SKIP", "CANCEL", "INSERT", "UPDATE", "ERROR"],
                                        [:success, :info, :info, :warning, :warning, :error],
                                        "KEEP")

# A file keeps the codes of a group as their call, so a load gives the same codes.
is_pred_constructible(::Type{ResultCodes}) = true

# The environment of a task in a file: a mapping of names in the order of the names,
# because the notation holds no dictionary. The reader makes the dictionary again.
function _write_task_environment(environment::AbstractDict)
    names = sort!(collect(keys(environment)))
    NamedTuple{Tuple(Symbol.(names))}(Tuple(environment[name] for name in names))
end

_read_task_environment(::Nothing) = nothing
_read_task_environment(names::NamedTuple) =
    Dict{String,String}(String(name) => String(value) for (name, value) in pairs(names))

# The keywords that a file writes for a kind of task that is data: each field of
# `names` that holds something, with the environment as a mapping of names. A field
# that holds `nothing` or an empty environment is left out, so the constructor gives
# its default.
function _collect_task_keywords(task, names)
    keywords = Pair{Symbol,Any}[]
    for name in names
        value = getfield(task, name)
        value === nothing && continue
        if name === :environment
            isempty(value) && continue
            value = _write_task_environment(value)
        end
        push!(keywords, name => value)
    end
    keywords
end

# The keywords of a kind of task that a file gives, with the environment as a
# dictionary, for its constructor.
_read_task_keywords(keywords) =
    Pair{Symbol,Any}[name => (name === :environment ? _read_task_environment(value) : value)
                     for (name, value) in keywords]

"""
    get_result_codes(task) -> ResultCodes
    get_result_codes(result) -> ResultCodes

The codes that the results of `task` take. A result answers the codes of its
task.
"""
function get_result_codes end
get_result_codes(r::TaskResult) = get_result_codes(r.task)

"""
    get_result_role(codes, code) -> Symbol

The colour role of `code`: `:success`, `:info`, `:warning` or `:error`. A code
that is not one of `codes` is an error.
"""
function get_result_role(codes::ResultCodes, code::AbstractString)
    index = findfirst(==(code), codes.codes)
    index === nothing && error("$(repr(code)) is not one of the codes " * join(codes.codes, ", "))
    codes.roles[index]
end

"""Whether `result` ended with the code that was expected of it."""
is_expected(r::TaskResult) = r.result == r.expected_result

"""
    get_inner_task_results(result) -> Vector

The results that `result` is made of: those of the tasks of a group, those of
the fingerprints of a fingerprint test. A result with none answers an empty
vector and is a leaf. The summary of a group counts its unexpected leaves by
reason.
"""
get_inner_task_results(::TaskResult) = TaskResult[]

"""
    find_error_message(result) -> Union{String,Nothing}

What a result that is `ERROR` says about the error, such as the error line that
a kind of task finds in the output of its process, or `nothing` when it says
nothing. A kind of task adds a method to it. The detail of a task shows the
message in a line under its header, and no line for `nothing`.
"""
find_error_message(::TaskResult) = nothing

"""
    get_error_message(result) -> String

The error message of `result` as `opp_repl` writes it: the message that
`find_error_message` finds, or `"<No error message>"` when it finds none.
"""
get_error_message(result::TaskResult) = something(find_error_message(result), "<No error message>")

"""
    format_task_parameters(task) -> String

The task in one line, as `opp_repl` writes it after the progress of a task. A
kind of task with no parameters answers `""`.
"""
format_task_parameters(::AbstractTask) = ""

"""
    get_task_columns(task) -> Vector{Pair{String,Int}}

The columns that a kind of task adds to a table of tasks, beside the columns
that every task has: each is the word of its header and the share of the width
that it takes, as a weight against the other columns. A kind with nothing to add
answers none.
"""
get_task_columns(::AbstractTask) = Pair{String,Int}[]

"""
    format_task_column(task, column) -> String

The text of `task` in `column`, one of the names that
[`get_task_columns`](@ref) answers for it. `""` for a column that the kind does
not know.
"""
format_task_column(::AbstractTask, ::AbstractString) = ""

"""
    get_task_column_value(task, result, column) -> value

The value of `task` in `column` when its execution has `result`, or `nothing`
for no result yet: a value that a table of tasks shows, filters and sorts. A
kind gives a method for a column whose value comes from the result, such as a
count that a test found. The default is the text of [`format_task_column`](@ref),
which the task alone gives.

Use it to give a column of a kind of task a number that the result holds, so a
filter such as `> 10` and a sort by size read it as a number.

# Example

    get_task_column_value(task, result, "changed")    # 14

See also `get_task_columns`.
"""
get_task_column_value(task::AbstractTask, result, column::AbstractString) = format_task_column(task, column)

"""
    get_task_actions(task) -> Vector{Pair{String,Function}}

The buttons that a kind of task adds to the detail of a task, beside Stop and
Run again: each is a label and the function that a press calls with the editor
that evaluates the press and the task, `action(editor, task)`. A kind with
nothing to add answers none.
"""
get_task_actions(::AbstractTask) = Pair{String,Function}[]

"""
    get_task_links(task) -> Vector{NamedTuple}

The links that a kind of task adds to the facts of a task, one a line: each is
`(label = …, text = …, document = …, reference = …)`, the name of the fact, the
text of the link, and the document and the path from it of the part that the
link opens, as an `OpenPageOperation` names them. The navigator around the page
opens the part where its content holds the document
([`find_navigator_address`](@ref)). A kind with nothing to link answers none.

# Example

    get_task_links(task) = [(label = "configuration", text = config.name,
                             document = config, reference = EmptyReference())]
"""
get_task_links(::AbstractTask) = NamedTuple[]

"""
    make_task_kind_document(task, result) -> Document or nothing

The document of the kind of `task`: its facts, its verdict, its tables and its
command. It exists from the start of the task, and the frame calls it again when
the result changes: `result` is `nothing` before the task ended, and what it
ended with after. The detail and the page of the task show the document below
their header. It draws by the method of `make_graphics_projection` for its type,
as it draws in any document. A kind with no document answers `nothing`, and the
frame shows its header, its buttons, its process and its streams.
"""
make_task_kind_document(::AbstractTask, result) = nothing

"""
    get_task_kind_name(task) -> String

The name of the kind of `task`, such as `"statistical test"`, which the header of
the detail and of the page shows in muted text beside the name of the task. A
kind with no name answers an empty string.
"""
get_task_kind_name(::AbstractTask) = ""

"""
    find_task_output_mark(task, stream, line) -> Symbol or nothing

The mark of one line that `task` printed on `stream`, `:output` or
`:error_output`: `:error`, `:warning`, `:notice` or `:progress`, or `nothing` for a
line with no mark. The stream counts the lines of each mark and keeps the number
of the first line of each, and the page of a stream draws a mark in the colour of
its role. It runs for each line under the lock of the execution, so a method
answers from the line alone. A kind with no marks answers `nothing`.
"""
find_task_output_mark(::AbstractTask, stream::Symbol, line::AbstractString) = nothing

"""
    get_task_output_folder(task) -> String or nothing

The folder where the streams of each execution of `task` are written, one file for
each stream. `nothing`, the default, is the folder of the process
([`get_session_output_folder!`](@ref)).
"""
get_task_output_folder(::AbstractTask) = nothing

# ── Words ────────────────────────────────────────────────────────────────────

"""
    format_elapsed_time(seconds; precision = 3) -> String

A time span as `format_timedelta` of `opp_repl` writes it: `H:MM:SS`, `M:SS` or
`S`, with no leading zero unit, and the fraction rounded to `precision` places
with its trailing zeros removed — `0.12`, `45`, `1:05.1`, `1:01:01`.
"""
function format_elapsed_time(seconds::Real; precision::Integer = 3)
    0 <= precision <= 6 || error("precision must be between 0 and 6")
    # Whole microseconds first, as a `timedelta` holds them, so that no float
    # rounding reaches the digits.
    total = round(Int, seconds * 1_000_000)
    sign = total < 0 ? "-" : ""
    total = abs(total)
    if precision < 6
        factor = 10^(6 - precision)
        total = (total + factor ÷ 2) ÷ factor * factor
    end
    whole, micro = divrem(total, 1_000_000)
    hours, rest = divrem(whole, 3600)
    minutes, secs = divrem(rest, 60)
    base = hours > 0 ? string(hours, ":", lpad(minutes, 2, '0'), ":", lpad(secs, 2, '0')) :
           minutes > 0 ? string(minutes, ":", lpad(secs, 2, '0')) :
           string(secs)
    fraction = ""
    if precision > 0 && micro > 0
        digits = rstrip(lpad(string(micro), 6, '0')[1:precision], '0')
        isempty(digits) || (fraction = "." * digits)
    end
    sign * base * fraction
end

"""
    PAST_TENSE

The past tense of the action of a group, as `opp_repl` writes it when the group
ends: `"Running"` becomes `"Ran"`. An action that is not here stays as it is.
"""
const PAST_TENSE = ImmutableTable{String,String}(
    "Building" => "Built", "Cleaning" => "Cleaned", "Compiling" => "Compiled",
    "Generating" => "Generated", "Linking" => "Linked", "Copying" => "Copied",
    "Running" => "Ran", "Testing" => "Tested", "Updating" => "Updated",
    "Removing" => "Removed", "Installing" => "Installed", "Capturing" => "Captured")

"""The past tense of `action`, or `action` itself when [`PAST_TENSE`](@ref) has
no entry for it."""
format_past_tense(action::AbstractString) = get(PAST_TENSE, String(action), String(action))

"""
    format_task_result(result) -> String

One result in the words of `opp_repl` (`TaskResult.get_description`): the code;
`(unexpected)` when it is not the expected one, or `(expected)` when it is and its
role is not `:success`; the reason; the error message of an `ERROR`; and the
time it took — `FAIL (unexpected) (Fingerprint mismatch) in 1.5`.
"""
function format_task_result(r::TaskResult)
    role = get_result_role(get_result_codes(r), r.result)
    text = r.result
    expected = is_expected(r)
    expected || (text *= " (unexpected)")
    expected && role !== :success && (text *= " (expected)")
    _has_text(r.reason) && (text *= " (" * r.reason * ")")
    r.result == "ERROR" && (text *= " " * get_error_message(r))
    _has_time(r.elapsed_wall_time) && (text *= " in " * format_elapsed_time(r.elapsed_wall_time))
    text
end

# What `opp_repl` tests with the truth of a value: a reason that is `None` or
# empty says nothing, and a time that is `None` or zero is not written.
_has_text(value) = value !== nothing && !isempty(value)
_has_time(value) = value !== nothing && value != 0
