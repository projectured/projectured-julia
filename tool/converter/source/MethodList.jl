# The methods that one use of the program runs, as a list of names in a file. The rules name each
# list. A run counts how many methods of a list Giulia accepts, and it writes a report about the list.

"The names of the methods in the file of a list. A line that starts with `#` is a comment."
read_method_list(file::String) = [String(line) for line in eachline(file) if !isempty(line) && !startswith(line, '#')]

"""
The names of the definitions that a person wrote, as the index and the name of each one. Two
definitions with one name get a number behind it.
"""
function collect_definition_names(program::ConvertedProgram)
    counts = Dict{String, Int}()
    names = Pair{Int, String}[]
    for (index, converted) in enumerate(program.definitions)
        definition = converted.definition
        definition.macro_name === nothing && (converted.thing !== nothing || definition.kind === :method) || continue
        name = get_definition_name(program.names, definition, converted.thing)
        number = counts[name] = get(counts, name, 0) + 1
        push!(names, index => (number == 1 ? name : string(name, " (", number, ")")))
    end
    return names
end

"""
The lines that ran, for each file of a coverage file. Julia writes it with
`--code-coverage=<file>.info`: `SF:` names a file, and `DA:` has a line with its count.
"""
function read_run_lines(coverage_file::String)
    lines = Dict{String, Set{Int}}()
    file = ""
    for text in eachline(coverage_file)
        if startswith(text, "SF:")
            file = normpath(chopprefix(text, "SF:"))
        elseif startswith(text, "DA:")
            line, count = split(chopprefix(text, "DA:"), ',')
            parse(Int, count) > 0 && push!(get!(() -> Set{Int}(), lines, file), parse(Int, line))
        end
    end
    return lines
end

"""
The lines of the source that show that a definition ran. The code that a macro makes keeps the
lines of the code that the macro quotes, so a line of quoted code runs at each use of the macro.
Such a line counts only when the definition has no other one. The line that starts the definition counts only for a
method in one line, because a load of the program runs it too.
"""
function find_code_lines(definition::Definition)
    lines, quoted_lines = Set{Int}(definition.line), Set{Int}()
    function visit(x, is_quoted::Bool)
        if x isa LineNumberNode && x.file !== nothing && normpath(string(x.file)) == definition.file
            push!(is_quoted ? quoted_lines : lines, x.line)
        elseif x isa Expr
            foreach(part -> visit(part, x.head === :quote || is_quoted && x.head !== :$), x.args)
        end
        return nothing
    end
    visit(definition.written, false)
    issubset(lines, quoted_lines) || setdiff!(lines, quoted_lines)
    return length(lines) > 1 ? delete!(lines, definition.line) : lines
end

"""
The names of the methods with a line that ran, in the order of a load. The program can have
another root folder in the coverage file, so the end of a path must fit.
"""
function find_run_methods(program::ConvertedProgram, coverage_file::String)
    run_lines = read_run_lines(coverage_file)
    root = program.names.rules.root
    find_lines(file) = reduce(union, [lines for (path, lines) in run_lines if endswith(path, string("/", relpath(file, root)))]; init = Set{Int}())
    lines_of = Dict{String, Set{Int}}()
    has_run(definition) = definition.kind === :method && any(in(get!(() -> find_lines(definition.file), lines_of, definition.file)), find_code_lines(definition))
    return String[name for (index, name) in collect_definition_names(program) if has_run(program.definitions[index].definition)]
end

"Write the file of a list. `label` is the name of the list."
function write_method_list(io::IO, label::String, names::Vector{String})
    println(io, "# The methods of the list \"", label, "\". The tool write-method-list.jl writes this file.")
    foreach(name -> println(io, name), names)
    return nothing
end

"The rows of a record for the methods of a list, in the order of the list. A name without a method has no row."
function find_list_rows(record::DayRecord, names::Vector{String})
    rows = Dict{String, DefinitionRow}(row.name => row for row in record.definitions if row.part == "" && row.kind == "method")
    return DefinitionRow[rows[name] for name in names if haskey(rows, name)]
end

count_rows(rows::Vector{DefinitionRow}) = (methods = length(rows), accepted = count(row -> row.is_accepted, rows),
    lower = count(row -> row.can_run == "yes", rows), upper = count(row -> row.can_run != "no", rows))

"""
Write the report about one list: the counts of each part of the program, the reasons that more
than one method has, and each method with its reasons.
"""
function write_list_report(io::IO, label::String, record::DayRecord, names::Vector{String})
    rows = find_list_rows(record, names)
    counts = count_rows(rows)
    println(io, "# The methods of the list \"", label, "\"\n")
    println(io, "- The program is `", record.program_version, "`, Giulia is `", record.giulia_version, "`, and Julia is ", record.julia_version, ".")
    println(io, "- The list has ", counts.methods, " methods. Giulia accepts ", counts.accepted, " of them (", format_share(counts.accepted, counts.methods), ").")
    println(io, "- Between ", counts.lower, " and ", counts.upper, " of them can run, because Giulia also accepts all that they need.\n")
    areas = unique([row.area for row in rows])
    println(io, "## The parts of the program\n")
    write_table(io, ["Part", "Methods", "Accepted", "Can run, lower limit", "Can run, upper limit"],
        [(string("`", area, "`"), count_rows(filter(row -> row.area == area, rows))...) for area in areas])
    refused = filter(row -> !row.is_accepted, rows)
    texts = [row.reasons for row in refused]
    shared = sort!([(count(==(text), texts), text) for text in unique(texts) if count(==(text), texts) > 1]; by = ((number, text),) -> (-number, text))
    if !isempty(shared)
        println(io, "## The refused methods with the same reasons\n")
        println(io, "Each other refused method has reasons that no second method has in this form.\n")
        foreach(((number, text),) -> println(io, "- ", number, " methods: ", text), shared)
        println(io)
    end
    println(io, "## The methods\n")
    for area in areas
        println(io, "### ", area, "\n")
        for row in rows
            row.area == area || continue
            println(io, "- `", row.name, "`: ", !row.is_accepted ? string("refused, ", row.reasons) :
                row.can_run == "yes" ? "can run" : row.can_run == "perhaps" ? "accepted, can perhaps run" : "accepted")
        end
        println(io)
    end
    return nothing
end

"The counts of each list for the report of the day, and the names of a list that have no method now."
function write_list_counts(io::IO, lists, record::DayRecord, before::Union{DayRecord, Nothing})
    isempty(lists) && return nothing
    println(io, "## The lists of methods\n")
    println(io, "A list has the methods that one use of the program runs.\n")
    rows = Any[]
    for (label, names) in lists
        now, old = count_rows(find_list_rows(record, names)), before === nothing ? nothing : count_rows(find_list_rows(before, names))
        append!(rows, make_count_rows(string("the list \"", label, "\""), now, old))
    end
    write_table(io, ["", "Count", "This run", "The run before", "Change"], rows; numbers = 3:5)
    for (label, names) in lists
        found = Set(row.name for row in find_list_rows(record, names))
        write_names(io, string("names of the list \"", label, "\" that have no method now"), String[string("`", name, "`") for name in names if !(name in found)])
    end
    return nothing
end
