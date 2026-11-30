# ============================================================================
# The worker process of the runner of the suites.
#
# `tool/run-tests.jl` starts a worker with `run_test_worker()`. The worker loads
# the test packages, lists the parts of a suite, and runs one part at a time,
# as the supervisor asks. The supervisor stops a worker that takes too long or
# uses too much memory, and starts a new one for the next part, so a part that
# hangs or crashes loses no result of another part.
# ============================================================================

"""
    WORKER_LINE_PREFIX

The start of each line that a worker writes for the supervisor. The output of
the tests goes to the same stream, so the supervisor reads only these lines.
"""
const WORKER_LINE_PREFIX = "@@test-worker@@\t"

"""
    HeldTestSet(description)

A testset that keeps the results of its children and gives them to no parent,
and prints no summary. A worker runs each part inside one, so a part that fails
ends nothing but its own testset. A test of the runner uses one to run a suite
that fails on purpose.
"""
mutable struct HeldTestSet <: Test.AbstractTestSet
    description::String
    results::Vector{Any}
end

HeldTestSet(description::AbstractString; _...) = HeldTestSet(String(description), Any[])
Test.record(ts::HeldTestSet, result) = (push!(ts.results, result); result)
Test.finish(ts::HeldTestSet) = ts

_worker_answer(output::IO, fields...) =
    (println(output, WORKER_LINE_PREFIX, join(fields, '\t')); flush(output))

# The form of a filter on a command line: empty for none, `r"…"` for a Regex,
# any other text for a part of a name.
function read_name_filter(text::AbstractString)
    isempty(text) && return nothing
    startswith(text, "r\"") && endswith(text, "\"") && length(text) >= 3 &&
        return Regex(text[3:end-1])
    String(text)
end

# The module of a package, or of a file whose module has the name of the file.
_package_package_modulename(package::AbstractString) =
    Symbol(endswith(package, ".jl") ? first(splitext(basename(package))) : package)

# The file that defined each module that a `load` of a file defined, by its name.
const _LOADED_FILES = Dict{Symbol, String}()

"""
    part_home(run, package) -> (home, locator)

Where a worker finds the function `run` of a part with no other package loaded: the
package that defines it, or the file of a fixture that a `load` included, and the
name of the function with its modules, such as `"ProjecturedJSONTest.test_json_document"`.
A part whose function has no name of its own in its module, such as a closure, gets
`(package, "")`: the package of the suite, which runs it by its place.
"""
function part_home(run, package::AbstractString)
    run isa Function || return (String(package), "")
    mod, name = parentmodule(run), nameof(run)
    (isdefined(mod, name) && getfield(mod, name) === run) || return (String(package), "")
    path = fullname(mod)
    if first(path) === :Main
        length(path) >= 2 || return (String(package), "")
        home = get(_LOADED_FILES, path[2], "")
        if isempty(home)
            # A fixture that another file included: the file of the method, when it has
            # the name of the module.
            file = _method_file(run)
            basename(file) == string(path[2], ".jl") && isfile(file) && (home = file)
        end
        path = path[2:end]
    else
        home = String(first(path))
    end
    isempty(home) && return (String(package), "")
    (home, join(string.(path), ".") * "." * string(name))
end

# The count of the coverage files that this worker wrote.
const _COVERAGE_COUNT = Ref(0)

"""
    run_covered(run_record, suite, name)

Run `run_record()`, the run of the part `name` of `suite`. When the environment names a
folder in PROJECTURED_TEST_COVERAGE, as `--coverage` of the runner does, the coverage data
of Julia is cleared before the part and written after it into a file of `FOLDER/parts`,
and `FOLDER/index.tsv` gets the line `FILE SUITE NAME`. So each file holds the lines that
one part executed, and none that the load of the packages executed. Before its first
part, the worker writes the lines that the load executed into a file of `FOLDER/load`,
which only the coverage of all the code reads (`write_coverage_lcov!`).
"""
function run_covered(run_record, suite::AbstractString, name::AbstractString)
    folder = get(ENV, "PROJECTURED_TEST_COVERAGE", "")
    isempty(folder) && return run_record()
    if _COVERAGE_COUNT[] == 0
        mkpath(joinpath(folder, "load"))
        ccall(:jl_write_coverage_data, Cvoid, (Cstring,),
              joinpath(folder, "load", string(getpid(), ".info")))
    end
    ccall(:jl_clear_coverage_data, Cvoid, ())
    record = run_record()
    mkpath(joinpath(folder, "parts"))
    file = joinpath(folder, "parts", string(getpid(), "-", _COVERAGE_COUNT[] += 1, ".info"))
    ccall(:jl_write_coverage_data, Cvoid, (Cstring,), file)
    open(io -> write(io, string(basename(file), '\t', suite, '\t', name, '\n')),
         joinpath(folder, "index.tsv"), "a")
    record
end

# The top folder of the repository of the first part of `suite`.
function _suite_root(suite)
    first_part = _first_part(suite)
    file = first_part === nothing ? "" : _method_file(first_part.run)
    _git_text(isfile(file) ? dirname(file) : pwd(), `rev-parse --show-toplevel`)
end

# The table of the edges between the slices of the package, or an empty one.
function _slice_edges(package::AbstractString)
    package_module = getglobal(Main, _package_package_modulename(package))
    isdefined(package_module, :TEST_SLICE_EDGES) ? getglobal(package_module, :TEST_SLICE_EDGES) :
                                                   Dict{String, Any}()
end

"""
    _select_listed_parts!(output, package, suite, parts, base, source) -> parts

Keep in `parts`, the listed parts of `suite`, the parts that the changes reach, and print
what chose them. `source` says where the choice comes from:

- `tested`: the newest tested commit among the first parents of `HEAD`
  ([`find_tested_commit`](@ref)). The changes since it choose the parts by its map, and the
  parts that failed in it run too. When no first parent is a tested commit, the folders of
  the changes since `base` choose. When the store holds no clone for the repository, all
  parts run.
- a map file of the commit `base` ([`write_coverage_map`](@ref)): the changes since `base`
  choose by it.
- empty: the folders of the changes since `base` choose ([`reached_test_paths`](@ref)).

With a map, the folders choose what the map can not place, and each part that the map does
not know.
"""
function _select_listed_parts!(output::IO, package::AbstractString, suite, parts,
                               base::AbstractString, source::AbstractString)
    root = _suite_root(suite)
    edges = _slice_edges(package)
    listed = length(parts)
    map_path = source
    names_path = ""
    failed = String[]
    if isempty(root)
        println(output, "$package: the suite is in no git repository, so all $listed parts run.")
        return parts
    end
    if source == "tested"
        store = joinpath(get_tested_commit_store(), repository_name(root))
        if !isdir(store)
            println(output, "$package: no clone of a repository of tested commits is in $store, ",
                    "so all $listed parts run.")
            return parts
        end
        found = find_tested_commit(root)
        if found === nothing
            map_path = ""
            println(output, "$package: no first parent of HEAD is a tested commit in $store; ",
                    "the folders of the changes since $base choose the parts.")
        else
            status = read_tested_commit_status(joinpath(found.folder, TESTED_COMMIT_FILES.status))
            map_path = joinpath(found.folder, TESTED_COMMIT_FILES.map)
            names_path = joinpath(found.folder, TESTED_COMMIT_FILES.names)
            base = found.commit
            failed = status.failed_parts
            println(output, "$package: the tested commit $(base[1:12]) chooses the parts; it is ",
                    is_tested_commit_green(status) ? "green" : "red", " and $(found.distance) ",
                    found.distance == 1 ? "commit" : "commits", " before HEAD.")
        end
    end
    if isempty(map_path)
        reached = reached_test_paths(root, changed_files(root; base); slice_edges = edges)
        filter!(listed -> _is_reached(_part_path(listed.part, root), reached), parts)
    else
        table = isfile(names_path) ? read_name_table(names_path) : nothing
        selection = select_covered_parts(read_coverage_map(map_path), root, base; names = table)
        reached = reached_test_paths(root, selection.fallback; slice_edges = edges)
        # A file of the table of the other files: its folders, or all the parts when they
        # reach no test.
        is_all = selection.is_all
        for file in selection.others
            found = reached_test_paths(root, [file]; slice_edges = edges)
            isempty(found) ? (is_all = true) : union!(reached, found)
        end
        is_all && println(output, "$package: a change reaches all the parts.")
        # A part with no lines in the map goes by the folders of all the changes.
        known = read_coverage_map_parts(map_path)
        folders = reached_test_paths(root, changed_files(root; base); slice_edges = edges)
        filter!(parts) do listed
            key = listed.suite * "/" * listed.part.name
            path = _part_path(listed.part, root)
            is_all || key in selection.parts || key in failed || _is_reached(path, reached) ||
                any(in(selection.kinds), listed.part.reads) ||
                (!(key in known) && _is_reached(path, folders))
        end
        uncovered = selection.uncovered
        isempty(uncovered) ||
            println(output, "No part executes the changed lines ", join(first(uncovered, 10), ", "),
                    length(uncovered) > 10 ? " and $(length(uncovered) - 10) more." : ".")
    end
    again = [listed.suite * "/" * listed.part.name for listed in parts
             if listed.suite * "/" * listed.part.name in failed]
    isempty(again) || println(output, "$package: the parts that failed in the tested commit run again: ",
                              join(again, ", "), ".")
    println(output, "$package: $(length(parts)) of $listed parts run, and $(listed - length(parts)) do not run.")
    parts
end

# The answers `part … HOME LOCATOR` of `parts`, then `listed COUNT`.
function _answer_parts(output::IO, package::AbstractString, parts)
    for listed in parts
        home, locator = part_home(listed.part.run, package)
        _worker_answer(output, "part", _index_text(listed.index), listed.suite,
                       listed.part.name, listed.part.limit, listed.part.is_alone,
                       home, locator)
    end
    _worker_answer(output, "listed", length(parts))
end

# The function that `locator` names: its modules from `Main`, then its name.
function _located_function(locator::AbstractString)
    names = Symbol.(split(locator, '.'))
    value = getglobal(Main, first(names))
    for name in names[2:end]
        value = getglobal(value, name)
    end
    value
end

# The suite `name` of `package`. A plain test function is a suite of one part.
function _worker_suite(package::AbstractString, name::AbstractString)
    suite = getglobal(getglobal(Main, _package_package_modulename(package)), Symbol(name))
    suite isa TestSuite && return suite
    suite isa Function && return TestSuite(String(name), [TestPart(suite)])
    error("$package.$name is no TestSuite and no function")
end

_index_text(index::Vector{Int}) = join(index, '.')
_read_index(text::AbstractString) = parse.(Int, split(text, '.'))

"""
    run_test_worker(input::IO = stdin, output::IO = stdout) -> Nothing

The loop of a worker process. It reads one command on each line of `input`,
with its fields separated by tabs, and answers with lines that start with
[`WORKER_LINE_PREFIX`](@ref) on `output`:

- `load PACKAGE`: load the package, or include the file when `PACKAGE` ends with
  `.jl`, with `Revise.includet` when Revise is loaded; answer `loaded PACKAGE SECONDS`.
- `revise`: apply the changes of the files with Revise; answer `revised yes`, or
  `revised no` when Revise is not loaded. A change that Revise can not apply
  gets the answer `failed`.
- `list PACKAGE SUITE ONLY SKIP BASE LEVEL`, where a plain test function is a suite of
  one part: answer one line `part INDEX SUITEPATH NAME LIMIT ALONE` for each part
  that [`list_parts`](@ref) chooses, then `listed COUNT`. A filter is empty for
  none, `r"…"` for a `Regex`, or a part of a name. A `BASE` that is not empty
  keeps only the parts that the changes since `BASE` reach
  ([`reached_test_paths`](@ref)), with the `TEST_SLICE_EDGES` of the package when
  it has them. `LEVEL` is `all`, `fast` or `slow`.
- `select PACKAGE SUITE ONLY SKIP BASE LEVEL SOURCE`: as `list`, and the parts that the
  changes reach as [`_select_listed_parts!`](@ref) chooses them by `SOURCE`: `tested`,
  the path of a map, or empty.
- `list` gives each part two more fields, `HOME LOCATOR` ([`part_home`](@ref)):
  the package that defines the function of the part, and its name.
- `run PACKAGE SUITE INDEX`: run the part at `INDEX`, with no standard input;
  answer `record` and the values of its [`PartRecord`](@ref), in the order of
  `PART_RECORD_COLUMNS`.
- `call LOCATOR SUITEPATH NAME`: run the function that `LOCATOR` names as the part
  `NAME` of `SUITEPATH`, after a `load` of its home only; answer as `run` does.
- `names PATH ROOT`: write the table of names of the code that the worker loaded from
  the repository at `ROOT` into the file `PATH` ([`compute_name_table`](@ref)); answer
  `named COUNT`.
- `quit`: end the loop.

When it starts, the worker answers `columns` and the names of
`PART_RECORD_COLUMNS`, and `ready`. A command that throws gets the answer
`failed` and the message of the error.
"""
function run_test_worker(input::IO = stdin, output::IO = stdout)
    _worker_answer(output, "columns", PART_RECORD_COLUMNS...)
    _worker_answer(output, "ready")
    for line in eachline(input)
        fields = split(line, '\t')
        command = first(fields)
        command == "quit" && break
        try
            # The newest world, so a command sees what an earlier `load` defined.
            Base.invokelatest(_worker_command, output, command, fields[2:end])
        catch error
            _worker_answer(output, "failed", replace(sprint(showerror, error), r"\s+" => " "))
        end
    end
    nothing
end

function _worker_command(output::IO, command, arguments)
    if command == "load"
        package = arguments[1]
        seconds = @elapsed if endswith(package, ".jl")
            if isdefined(Main, :Revise)
                Base.invokelatest(getglobal(Main, :Revise).includet, Main, package)
            else
                Base.include(Main, package)
            end
            _LOADED_FILES[_package_package_modulename(package)] = String(package)
        else
            Core.eval(Main, Expr(:using, Expr(:., Symbol(package))))
        end
        _worker_answer(output, "loaded", package, round(seconds; digits = 1))
    elseif command == "revise"
        if isdefined(Main, :Revise)
            sleep(1.0)                                   # Revise sees a write a moment later
            Base.invokelatest(getglobal(Main, :Revise).revise; throw = true)
            _worker_answer(output, "revised", "yes")
        else
            _worker_answer(output, "revised", "no")
        end
    elseif command == "list" || command == "select"
        # `list` with a `base` chooses the parts by the folders of the changes since `base`,
        # and with no `base` lists all; `select` chooses them as `_select_listed_parts!` says.
        package, name, only_text, skip_text, base, level = arguments[1:6]
        suite = _worker_suite(package, name)
        parts = list_parts(suite; only = read_name_filter(only_text),
                           skip = read_name_filter(skip_text), level = Symbol(level))
        if command == "select"
            parts = _select_listed_parts!(output, package, suite, parts, base, arguments[7])
        elseif !isempty(base)
            root = _suite_root(suite)
            reached = reached_test_paths(root, changed_files(root; base);
                                         slice_edges = _slice_edges(package))
            filter!(listed -> _is_reached(_part_path(listed.part, root), reached), parts)
        end
        _answer_parts(output, package, parts)
    elseif command == "names"
        path, root = arguments
        rows = compute_name_table(root)
        write_name_table!(path, rows)
        _worker_answer(output, "named", length(rows))
    elseif command == "run"
        package, name, index = arguments
        suite = _worker_suite(package, name)
        part = find_part(suite, _read_index(index))
        path = only(listed.suite for listed in list_parts(suite)
                    if _index_text(listed.index) == index)
        source = _source_commit(suite)
        part_record = nothing
        redirect_stdin(devnull) do
            @testset HeldTestSet "worker" begin
                part_record = run_covered(path, part.name) do
                    run_part(part; suite = path, repository = source[1], commit = source[2])
                end
            end
        end
        values = (_record_text(getfield(part_record, column)) for column in PART_RECORD_COLUMNS)
        _worker_answer(output, "record", values...)
    elseif command == "call"
        locator, path, name = arguments
        part = TestPart(_located_function(locator); name = String(name))
        source = _source_commit(TestSuite(String(path), [part]))
        part_record = nothing
        redirect_stdin(devnull) do
            @testset HeldTestSet "worker" begin
                part_record = run_covered(path, part.name) do
                    run_part(part; suite = path, repository = source[1], commit = source[2])
                end
            end
        end
        values = (_record_text(getfield(part_record, column)) for column in PART_RECORD_COLUMNS)
        _worker_answer(output, "record", values...)
    else
        error("no command $command")
    end
end
