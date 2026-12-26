# The numbers of one run of the command, the file that keeps them, and the table that a person reads.

using Statistics: median

"One number of the table: its group and name in the plan, its unit, the program that it belongs to, and each value that was measured."
struct MeasuredRow
    group::String
    name::String
    unit::String
    program::String
    values::Vector{Float64}
end

"A row with a text in place of a number: the reason why a program does not have the number, or an answer in words."
struct TextRow
    group::String
    name::String
    program::String
    text::String
end

const TableRow = Union{MeasuredRow, TextRow}

"Write the rows into a file. Its first line is the text `head`."
function write_rows(path::AbstractString, rows::Vector{TableRow}, head::AbstractString)
    open(path, "w") do stream
        println(stream, "# ", head)
        for row in rows
            row isa TextRow ? println(stream, join(["text", row.group, row.name, row.program, row.text], '\t')) :
                println(stream, join(["measured", row.group, row.name, row.unit, row.program, join(row.values, ' ')], '\t'))
        end
    end
    return nothing
end

function read_rows(path::AbstractString)
    rows = TableRow[]
    for line in Iterators.drop(eachline(path), 1)
        fields = String.(split(line, '\t'))
        push!(rows, fields[1] == "text" ? TextRow(fields[2:5]...) : MeasuredRow(fields[2:5]..., parse.(Float64, split(fields[6]))))
    end
    return rows
end

"The number with three digits that count, and a unit that a person reads."
function format_value(value::Real, unit::AbstractString)
    scales = unit == "s" ? [1.0 => "s", 1e-3 => "ms", 1e-6 => "µs"] : unit == "bytes" ? [2.0^20 => "MB", 2.0^10 => "kB", 1.0 => "bytes"] :
        unit == "instructions" ? [1e9 => "G", 1e6 => "M", 1.0 => ""] : [1.0 => unit]
    scale, name = something(iterate(Iterators.filter(pair -> abs(value) >= pair[1], scales)), (last(scales), nothing))[1]
    number = value / scale
    digits = abs(number) >= 100 || scale == 1.0 && unit != "s" && isinteger(number) || number == 0 ? 0 : abs(number) >= 10 ? 1 : 2
    text = digits == 0 ? string(round(Int, number)) : string(round(number; digits))
    return rstrip("$text $name")
end

format_values(row::MeasuredRow) = length(row.values) == 1 ? format_value(row.values[1], row.unit) :
    "$(format_value(median(row.values), row.unit)) ($(format_value(minimum(row.values), row.unit)) to $(format_value(maximum(row.values), row.unit)))"

"Write one table for each group, with one column for each program."
function write_table(stream::IO, all_rows::Vector{TableRow}, programs::Vector{String})
    rows = filter(row -> row.program in programs, all_rows)
    for group in unique(row.group for row in rows)
        println(stream, "\n## ", group, "\n\n| Number | ", join(programs, " | "), " |\n|---|", repeat("---|", length(programs)))
        for name in unique(row.name for row in rows if row.group == group)
            cells = map(programs) do program
                found = findfirst(row -> row.group == group && row.name == name && row.program == program, rows)
                found === nothing ? "" : rows[found] isa TextRow ? rows[found].text : format_values(rows[found])
            end
            println(stream, "| ", name, " | ", join(cells, " | "), " |")
        end
    end
    return nothing
end

"""
Write one table with the compiles and the tests that the programs `first_name` and `second_name` both have: the elapsed time of the better one, its processor
time, its name, and the elapsed time of the other one. The better one counts for Julia.
"""
function write_better_table(stream::IO, rows::Vector{TableRow}, first_name::AbstractString, second_name::AbstractString)
    find_row(group, name, program) = (found = findfirst(row -> row isa MeasuredRow && (row.group, row.name, row.program) == (group, name, program), rows); found === nothing ? nothing : rows[found])
    println(stream, "\n## The better one of the two forms\n\n| Number | Time | Processor time | The better form | The time of the other form |\n|---|---|---|---|---|")
    for row in rows
        row isa MeasuredRow && row.group in ("Compile", "Tests") && startswith(row.program, first_name) && endswith(row.name, ", time") || continue
        other = find_row(row.group, row.name, replace(row.program, first_name => second_name; count = 1))
        other === nothing && continue
        better, worse = median(row.values) <= median(other.values) ? (row, other) : (other, row)
        name, way = chopsuffix(row.name, ", time"), split(row.program, ", "; limit = 2)[2]
        println(stream, "| ", name, way == "package" ? "" : ", $way", " | ", format_values(better), " | ", format_values(find_row(better.group, "$name, processor time", better.program)), " | ",
            better === row ? first_name : second_name, " | ", format_values(worse), " |")
    end
    return nothing
end

"The largest difference between the middle values of two runs, as a share: 1 % for a size and a count, and 5 % for all other numbers."
get_allowed_share(row::MeasuredRow) = row.group == "Size" ? 0.01 : 0.05

"Each number whose two runs do not agree, with both middle values."
function find_differences(first_rows::Vector{TableRow}, second_rows::Vector{TableRow})
    found = String[]
    for row in first_rows
        row isa MeasuredRow || continue
        index = findfirst(other -> other isa MeasuredRow && (other.group, other.name, other.program) == (row.group, row.name, row.program), second_rows)
        index === nothing && (push!(found, "$(row.program), $(row.name): only in the first run"); continue)
        before, after = median(row.values), median(second_rows[index].values)
        abs(after - before) <= get_allowed_share(row) * max(abs(before), abs(after)) ||
            push!(found, "$(row.program), $(row.name): $(format_value(before, row.unit)) and $(format_value(after, row.unit)), $(round(Int, 100 * abs(after / before - 1))) %")
    end
    return found
end
