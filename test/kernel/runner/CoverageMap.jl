# ============================================================================
# The map of what each part runs, and the parts of a change.
#
# A run with `--coverage FOLDER` writes, for each part, the source lines that the
# part executed (`run_covered`). `write_coverage_map` joins them into one map:
# each line that a part executed, with the parts that executed it. The parts of a
# change are then the parts that executed a line that the change touches, and not
# the parts of every package that uses a changed package. A change that no part
# runs, such as a `struct`, a `const` or a new file, keeps the rule of the folders
# (`reached_test_paths`).
# ============================================================================

# The path of `source` relative to `root` when it is in `root`, or else `source`.
function _root_relative(source::AbstractString, root::AbstractString)
    prefix = rstrip(root, '/') * "/"
    !isempty(root) && startswith(source, prefix) ? source[length(prefix) + 1:end] : String(source)
end

"""
    open_text_file(work, path)

Call `work(io)` with a stream of the text of the file `path`, which `gzip` unpacks first
when its name ends with `.gz`.
"""
open_text_file(work, path::AbstractString) =
    endswith(path, ".gz") ? work(IOBuffer(read(`gzip -dc $path`))) : open(work, path)

"""
    write_text_file!(work, path)

Call `work(io)` with a stream into the file `path`, which `gzip` packs when its name ends
with `.gz`. It makes the folder of `path` when it is not there.
"""
function write_text_file!(work, path::AbstractString)
    mkpath(dirname(abspath(path)))
    endswith(path, ".gz") || return open(work, path, "w")
    open(pipeline(`gzip -c`; stdout = path), "w") do io
        work(io)
    end
end

# The lines of a map, `FILE => LINE => PARTS`, into the map file `path`, with the parts
# `names` in the first line.
function _write_map_lines(path::AbstractString, lines::Dict{String, Dict{Int, Set{String}}},
                          names::Vector{String})
    numbers = Dict(name => k for (k, name) in enumerate(names))
    write_text_file!(path) do io
        println(io, "#parts\t", join(names, '\t'))
        for source in sort!(collect(keys(lines)))
            by_line = lines[source]
            ordered = sort!(collect(keys(by_line)))
            k = 1
            while k <= length(ordered)
                last = k                                 # the run of consecutive lines with the same parts
                while last < length(ordered) && ordered[last + 1] == ordered[last] + 1 &&
                      by_line[ordered[last + 1]] == by_line[ordered[k]]
                    last += 1
                end
                text = join(sort!([numbers[name] for name in by_line[ordered[k]]]), ',')
                println(io, source, '\t', ordered[k], '\t', ordered[last], '\t', text)
                k = last + 1
            end
        end
    end
end

# The coverage files of `folder` that `FOLDER/index.tsv` names, as (file, part), and the
# coverage files of the loads, as (file, "").
function _coverage_files(folder::AbstractString)
    index = joinpath(folder, "index.tsv")
    isfile(index) || error("no $index: the run had no --coverage")
    files = Tuple{String, String}[]
    for entry in eachline(index)
        fields = split(entry, '\t')
        length(fields) == 3 || continue
        file, suite, name = fields
        push!(files, (joinpath(folder, "parts", file), isempty(suite) ? String(name) : string(suite, "/", name)))
    end
    loads = joinpath(folder, "load")
    isdir(loads) && append!(files, [(joinpath(loads, file), "") for file in sort(readdir(loads))])
    files
end

# Call `line(source, number, count)` for each line of the coverage file `path`.
function _each_coverage_line(line, path::AbstractString)
    source = ""
    for row in eachline(path)
        if startswith(row, "SF:")
            source = row[4:end]
        elseif startswith(row, "DA:")
            number, count = split(row[4:end], ',')[1:2]
            line(source, parse(Int, number), parse(Int, count))
        end
    end
end

"""
    write_coverage_map(folder, path; root = "") -> Int

Join the coverage files of `folder` (`FOLDER/index.tsv` and `FOLDER/parts`) into the
map file `path`, and give the count of the source lines that a part executed. The
first line of the map is `#parts` and the name `SUITE/NAME` of each part that wrote its
coverage, and the position of a name is the number of its part. Each other line is
`FILE FIRST LAST NUMBERS`: the lines `FIRST` to `LAST` of `FILE` are consecutive, and
the parts of the comma-separated `NUMBERS` executed each of them. `FILE` is relative
to `root` for a file in it, so the map of a commit serves each checkout of the commit.
A `path` that ends with `.gz` is packed with `gzip`.
"""
function write_coverage_map(folder::AbstractString, path::AbstractString; root::AbstractString = "")
    lines = Dict{String, Dict{Int, Set{String}}}()
    parts = Set{String}()
    for (file, key) in _coverage_files(folder)
        isempty(key) && continue                         # a load is no part
        push!(parts, key)
        _each_coverage_line(file) do source, number, count
            count > 0 || return
            by_line = get!(Dict{Int, Set{String}}, lines, _root_relative(source, root))
            push!(get!(Set{String}, by_line, number), key)
        end
    end
    _write_map_lines(path, lines, sort!(collect(parts)))
    sum(length, values(lines); init = 0)
end

"""
    write_coverage_lcov!(folder, path; root = "") -> Int

Add up the coverage files of `folder`, of the loads and of the parts, into one file
`path` in the form `lcov`, and give the count of its files. `FILE` is relative to `root`
for a file in it, as in [`write_coverage_map`](@ref). A service of coverage, such as
Codecov, reads this file.
"""
function write_coverage_lcov!(folder::AbstractString, path::AbstractString; root::AbstractString = "")
    counts = Dict{String, Dict{Int, Int}}()
    for (file, _) in _coverage_files(folder)
        _each_coverage_line(file) do source, number, count
            by_line = get!(Dict{Int, Int}, counts, _root_relative(source, root))
            by_line[number] = get(by_line, number, 0) + count
        end
    end
    write_text_file!(path) do io
        for source in sort!(collect(keys(counts)))
            println(io, "SF:", source)
            by_line = counts[source]
            for number in sort!(collect(keys(by_line)))
                println(io, "DA:", number, ",", by_line[number])
            end
            println(io, "LH:", count(>(0), values(by_line)))
            println(io, "LF:", length(by_line))
            println(io, "end_of_record")
        end
    end
    length(counts)
end

"""
    join_coverage_maps!(path, paths) -> Int

Join the map files `paths` ([`write_coverage_map`](@ref)), each of other parts, into the
map file `path`, and give the count of its lines. A line that two maps hold gets the
parts of both. A path that ends with `.gz` is packed with `gzip`.
"""
function join_coverage_maps!(path::AbstractString, paths::AbstractVector{<:AbstractString})
    lines = Dict{String, Dict{Int, Set{String}}}()
    parts = Set{String}()
    for source in paths
        union!(parts, read_coverage_map_parts(source))
        for (file, by_line) in read_coverage_map(source)
            joined = get!(Dict{Int, Set{String}}, lines, file)
            for (number, names) in by_line
                union!(get!(Set{String}, joined, number), names)
            end
        end
    end
    _write_map_lines(path, lines, sort!(collect(parts)))
    sum(length, values(lines); init = 0)
end

"""
    read_coverage_map(path) -> Dict{String, Dict{Int, Vector{String}}}

The map of `write_coverage_map`: for each file, for each line, the parts that
executed it. The lines of one run share one vector.
"""
function read_coverage_map(path::AbstractString)
    map = Dict{String, Dict{Int, Vector{String}}}()
    names = String[]
    open_text_file(path) do io
        for row in eachline(io)
            fields = split(row, '\t')
            if fields[1] == "#parts"
                names = String.(fields[2:end])
            elseif length(fields) == 4
                parts = [names[parse(Int, number)] for number in split(fields[4], ',') if !isempty(number)]
                lines = get!(Dict{Int, Vector{String}}, map, fields[1])
                for number in parse(Int, fields[2]):parse(Int, fields[3])
                    lines[number] = parts
                end
            end
        end
    end
    map
end

"""
    read_coverage_map_parts(path) -> Set{String}

The parts that wrote their coverage into the map `path` (`write_coverage_map`). A part
that is not among them, such as a new part or a part that ended at its time limit, has
no lines in the map.
"""
function read_coverage_map_parts(path::AbstractString)
    open_text_file(path) do io
        for row in eachline(io)
            startswith(row, "#parts\t") && return Set{String}(split(row, '\t')[2:end])
            break
        end
        Set{String}()
    end
end

# The path relative to `root` of the file `key` of a map, or `nothing` for a file
# outside `root`.
function _map_file(key::AbstractString, root::AbstractString)
    isabspath(key) || return key
    startswith(key, root * "/") ? key[length(root) + 2:end] : nothing
end

# The changes of each file since `base`: the changed lines of the base side, the
# line ranges of the new side, and whether the file is new.
function _changed_lines(root::AbstractString, base::AbstractString)
    changes = Dict{String, NamedTuple{(:base, :new, :is_new), Tuple{Vector{Int}, Vector{UnitRange{Int}}, Bool}}}()
    file = ""
    for line in split(_git_text(root, `diff -U0 --no-color --no-renames $base --`), '\n')
        if startswith(line, "--- ")
            file = ""
        elseif startswith(line, "+++ ")
            path = line[5:end]
            file = path == "/dev/null" ? "" : replace(path, r"^b/" => "")
            isempty(file) || (changes[file] = (base = Int[], new = UnitRange{Int}[], is_new = false))
        elseif startswith(line, "@@") && !isempty(file)
            m = match(r"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@", line)
            m === nothing && continue
            a, b = parse(Int, m[1]), m[2] === nothing ? 1 : parse(Int, m[2])
            c, d = parse(Int, m[3]), m[4] === nothing ? 1 : parse(Int, m[4])
            entry = changes[file]
            # A line that went or changed; for a line that came, the two lines around it.
            append!(entry.base, b > 0 ? (a:a + b - 1) : (a:a + 1))
            d > 0 && push!(entry.new, c:c + d - 1)
            changes[file] = (base = entry.base, new = entry.new, is_new = a == 0 && b == 0)
        end
    end
    # A changed file with no lines in the diff, such as a picture.
    for path in split(_git_text(root, `diff --name-only --no-renames $base --`), '\n')
        isempty(path) || haskey(changes, path) ||
            (changes[String(path)] = (base = Int[], new = UnitRange{Int}[], is_new = false))
    end
    # A file that git does not hold yet is new.
    for path in split(_git_text(root, `ls-files --others --exclude-standard`), '\n')
        isempty(path) || (changes[String(path)] = (base = Int[], new = UnitRange{Int}[], is_new = true))
    end
    # A deleted file: each line of the base side went.
    for path in split(_git_text(root, `diff --name-only --diff-filter=D $base --`), '\n')
        isempty(path) && continue
        count = length(split(_git_text(root, `show $base:$path`), '\n'))
        changes[String(path)] = (base = collect(1:count), new = UnitRange{Int}[], is_new = false)
    end
    changes
end

# The functions that `text` defines, as (name, first line, last line of the header, last
# line), in modules too. The header is the docstring and the signature: the lines before
# the first line of the body.
function _definitions(text::AbstractString)
    found = Tuple{Symbol, Int, Int, Int}[]
    tree = try
        Meta.parseall(text)
    catch
        return found
    end
    last_line = count(==('\n'), text) + 1
    function name_of(signature)
        signature isa Expr || return nothing
        signature.head === :where && return name_of(signature.args[1])
        signature.head === :(::) && length(signature.args) == 2 && return name_of(signature.args[1])
        signature.head === :call || return nothing
        callee = signature.args[1]
        callee isa Symbol && return callee
        callee isa Expr && callee.head === :. && callee.args[end] isa QuoteNode && return callee.args[end].value
        nothing
    end
    function definition_of(ex)
        ex isa Expr || return nothing
        ex.head === :macrocall && return definition_of(ex.args[end])
        is_definition = ex.head === :function ||
            (ex.head === :(=) && ex.args[1] isa Expr && ex.args[1].head in (:call, :where))
        is_definition || return nothing
        name = name_of(ex.args[1])
        name === nothing && return nothing
        body = length(ex.args) >= 2 ? ex.args[2] : nothing
        line = body isa Expr && body.head === :block ?
            findfirst(a -> a isa LineNumberNode, body.args) : nothing
        (name, line === nothing ? 0 : body.args[line].line)
    end
    function walk(block, stop)
        arguments = block.args
        for (k, ex) in enumerate(arguments)
            ex isa LineNumberNode && continue
            start = k > 1 && arguments[k - 1] isa LineNumberNode ? arguments[k - 1].line : 0
            start == 0 && continue
            next = findnext(a -> a isa LineNumberNode, arguments, k + 1)
            finish = next === nothing ? stop : arguments[next].line - 1
            if ex isa Expr && ex.head === :module
                walk(ex.args[3], finish)
            else
                definition = definition_of(ex)
                if definition !== nothing
                    name, body = definition
                    header = body > start ? body - 1 : start
                    push!(found, (name, start, min(header, finish), finish))
                end
            end
        end
    end
    tree isa Expr && walk(tree, last_line)
    found
end

"""
    other_file_rule(file) -> Symbol

What a change of `file`, a file of the repository that is not Julia, reaches:

- `:file_texts`, only the parts that read the text of files: a file of `plan/`, of
  `documentation/` or of `.github/`, a Markdown file, and a file at the top of the
  repository;
- `:folders`, the folders of the change ([`reached_test_paths`](@ref)): the `Project.toml`
  of a package;
- `:all`, all the parts: a file of `environment/`;
- `:none`, no part: a list of recorded calls in `precompile/`, which only the load of a
  package reads;
- `:other`, the folders of the change when they reach a test, or else all the parts.
"""
function other_file_rule(file::AbstractString)
    (startswith(file, "plan/") || startswith(file, "documentation/") || startswith(file, ".github/") ||
     endswith(file, ".md") || !occursin('/', file)) && return :file_texts
    startswith(file, "environment/") && return :all
    startswith(file, "package/") && basename(file) == "Project.toml" && return :folders
    occursin("/precompile/", file) && endswith(file, ".txt") && return :none
    :other
end

"""
    select_covered_parts(map, root, base; names = nothing) -> NamedTuple

The parts of the changes since `base` in the repository at `root`, by the coverage `map`
of `base` ([`read_coverage_map`](@ref)) and its table of names `names`
([`read_name_table`](@ref)), when there is one. Each changed Julia file is compared by its
parsed code ([`compare_code_units`](@ref)), so a comment, a blank line and code that only
moved choose no part:

- a changed body of a function: each part that executed a changed line of it;
- a changed signature and a method that came or went: each part that executed a method of
  that name, and each part that executed a unit that reads the methods of that name;
- a macro that changed, came or went: each definition that calls it counts as changed;
- with a table of names, a changed or removed type, constant or statement that defines a
  name, and a name of a changed `export` or `import` line: each part that executed a line
  of a unit whose code uses the name, and of the unit itself, so the constructor of a type
  counts; a unit outside a function that uses the name counts as changed, so a constant
  made from a type counts too;
- with a table of names, a changed docstring: each part that executed a unit that reads
  docstrings; with no table, the rule of a change of the unit;
- each other changed unit, such as an `include`, or with no row in the table: the folders
  of its file, in `fallback`;
- a file under `test/` with a change of its code: also the parts that the file defines,
  through `fallback`.

The rule by names is a guess. It misses a part that reaches a changed type only through a
value that a load made and kept, such as a table of instances that the part reads, and a
part that finds a name at run time, such as by `getglobal`, with no mark.

The result also holds `kinds`, what changed that a part can read other than by a call
(the `reads` of a [`TestPart`](@ref)): `:file_texts` for each changed file, and
`:docstrings`, `:method_tables` and `:module_names`; `others`, the changed files that
[`other_file_rule`](@ref) gives `:other`; `is_all`, true when a change reaches all the
parts; and `uncovered`, the `FILE:LINE` of the changed lines of a function that no part
executes.
"""
function select_covered_parts(map, root::AbstractString, base::AbstractString;
                              names::Union{Nothing, AbstractVector} = nothing)
    parts, fallback, uncovered, others = Set{String}(), String[], String[], String[]
    kinds = Set{Symbol}()
    is_all = false
    by_name = Dict{Symbol, Set{String}}()           # the parts of each function name
    definitions = Dict{String, Vector{Tuple{Symbol, Int, Int, Int}}}()
    function base_definitions(file)
        get!(definitions, file) do
            _definitions(_git_text(root, `show $base:$file`))
        end
    end
    function parts_of_name(name)
        get!(by_name, name) do
            found = Set{String}()
            for (key, lines) in map
                file = _map_file(key, root)
                file !== nothing && endswith(file, ".jl") || continue
                for (n, first, _, last) in base_definitions(file)
                    n == name || continue
                    for number in first:last
                        union!(found, get(lines, number, String[]))
                    end
                end
            end
            found
        end
    end
    add_fallback!(file) = (file in fallback || push!(fallback, file); nothing)
    # The table of names: its rows by file, by the name that they use, and by the kind of
    # the code that they read.
    rows_of_file = Dict{String, Vector{NameTableRow}}()
    users_of = Dict{String, Vector{NameTableRow}}()
    readers_of = Dict{Symbol, Vector{NameTableRow}}()
    defined_by_symbol = Dict{Symbol, Vector{String}}()
    for row in something(names, NameTableRow[])
        push!(get!(Vector{NameTableRow}, rows_of_file, row.file), row)
        for name in row.uses
            push!(get!(Vector{NameTableRow}, users_of, name), row)
            kind = get(NAME_TABLE_READERS, name, nothing)
            kind === nothing || push!(get!(Vector{NameTableRow}, readers_of, kind), row)
        end
        for name in row.defines
            push!(get!(Vector{String}, defined_by_symbol, Symbol(last(split(name, '.')))), name)
        end
    end
    function row_parts!(row::NameTableRow)
        lines = get(() -> get(map, joinpath(root, row.file), Dict{Int, Vector{String}}()), map, row.file)
        for number in row.first:row.last
            union!(parts, get(lines, number, String[]))
        end
    end
    chosen_names = Set{String}()
    function choose_name!(name::String)
        name in chosen_names && return
        push!(chosen_names, name)
        for row in get(users_of, name, NameTableRow[])
            row_parts!(row)
            row.kind === :function || foreach(choose_name!, row.defines)
        end
    end
    # A unit outside a function that changed or went: by the names that its row defines;
    # false when the table has no such row.
    function choose_by_names!(file, unit::CodeUnit)
        names === nothing && return false
        row = findfirst(row -> row.first == unit.first && row.kind === unit.kind,
                        get(rows_of_file, file, NameTableRow[]))
        row === nothing && return false
        found = rows_of_file[file][row]
        isempty(found.defines) && return false
        row_parts!(found)
        foreach(choose_name!, found.defines)
        true
    end
    # The names that differ between the `export` and `import` lines of the old and the new
    # text of a file: by each of them that the table defines; false when one is not there.
    function choose_listed_names!(old_units, new_units)
        names === nothing && return false
        listed(units) = reduce(union!, (_code_symbols!(Set{Symbol}(), unit.code) for unit in units
                                        if unit.kind in (:export, :import)); init = Set{Symbol}())
        changed = symdiff(listed(old_units), listed(new_units))
        found = [get(defined_by_symbol, symbol, String[]) for symbol in changed]
        any(isempty, found) && return false
        foreach(choose_name!, reduce(vcat, found; init = String[]))
        true
    end
    function choose_readers!(kind::Symbol; of = nothing)
        for row in get(readers_of, kind, NameTableRow[])
            of === nothing || "Base.visit" in row.uses ||
                any(name -> endswith(name, "." * string(of)), row.uses) || continue
            row_parts!(row)
        end
    end
    chosen_macros = Set{Symbol}()
    function choose_macro!(name::Symbol)
        name in chosen_macros && return
        push!(chosen_macros, name)
        call = Symbol("@", name)
        for line in split(_git_text(root, `grep -l -F $(string(call)) $base -- '*.jl'`), '\n')
            isempty(line) && continue
            file = String(last(split(line, ':'; limit = 2)))      # `BASE:FILE`
            units = read_code_units(_git_text(root, `show $base:$file`))
            units === nothing && (add_fallback!(file); continue)
            for unit in units
                _calls_macro(unit.code, call) || continue
                unit.kind === :function && unit.name !== Symbol("") ?
                    union!(parts, parts_of_name(unit.name)) : add_fallback!(file)
            end
        end
    end
    # A unit that came or went; `is_old` for a unit of the text of `base`.
    function choose_unit!(file, unit::CodeUnit, is_old::Bool)
        unit.docstring === nothing || (push!(kinds, :docstrings); choose_readers!(:docstrings))
        if unit.kind === :function
            push!(kinds, :method_tables)
            unit.name === Symbol("") && return add_fallback!(file)
            union!(parts, parts_of_name(unit.name))
            choose_readers!(:method_tables; of = unit.name)
        elseif unit.kind === :macro
            choose_macro!(unit.name)
        elseif unit.kind in (:export, :import)
            # The names of the lines choose below, for the whole file.
            unit.kind === :export && (push!(kinds, :module_names); choose_readers!(:module_names))
        elseif unit.kind in (:type, :constant) && !is_old && names !== nothing
            # A new name: no unit of `base` uses it.
        elseif unit.kind in (:type, :constant, :statement) && is_old
            choose_by_names!(file, unit) || add_fallback!(file)
        else
            unit.kind === :module && (push!(kinds, :module_names); choose_readers!(:module_names))
            add_fallback!(file)
        end
    end
    for (file, change) in _changed_lines(root, base)
        push!(kinds, :file_texts)
        if !endswith(file, ".jl")
            rule = other_file_rule(file)
            rule === :all && (is_all = true)
            rule === :folders && add_fallback!(file)
            rule === :other && push!(others, file)
            continue
        end
        path = joinpath(root, file)
        old_units = read_code_units(change.is_new ? "" : _git_text(root, `show $base:$file`))
        new_units = read_code_units(isfile(path) ? read(path, String) : "")
        if old_units === nothing || new_units === nothing
            add_fallback!(file)                                  # a text that does not parse
            continue
        end
        difference = compare_code_units(old_units, new_units)
        isempty(difference.removed) && isempty(difference.added) && isempty(difference.changed) && continue
        startswith(file, "test/") && add_fallback!(file)        # the parts that the file defines
        lines = get(() -> get(map, joinpath(root, file), Dict{Int, Vector{String}}()), map, file)
        foreach(unit -> choose_unit!(file, unit, true), difference.removed)
        foreach(unit -> choose_unit!(file, unit, false), difference.added)
        if any(unit -> unit.kind in (:export, :import), vcat(difference.removed, difference.added))
            choose_listed_names!(difference.removed, difference.added) || add_fallback!(file)
        end
        for (old, new) in difference.changed
            is_documented = old.docstring != new.docstring
            is_documented && push!(kinds, :docstrings)
            is_documented && names !== nothing && choose_readers!(:docstrings)
            if old.kind === :function
                is_documented && names === nothing && union!(parts, parts_of_name(old.name))
                old.code == new.code && continue
                for number in change.base
                    old.first <= number <= old.last || continue
                    haskey(lines, number) ? union!(parts, lines[number]) :
                                            push!(uncovered, string(file, ":", number))
                end
            elseif old.kind === :macro
                choose_macro!(old.name)
            elseif old.kind === :module || (is_documented && old.code == new.code && names !== nothing)
                # Only a docstring changed, or the docstring of a module: its readers chose.
            elseif old.kind in (:type, :constant, :statement)
                choose_by_names!(file, old) || add_fallback!(file)
            else
                add_fallback!(file)
            end
        end
    end
    (; parts, fallback = sort!(fallback), uncovered, kinds, others = sort!(others), is_all)
end
