"""
A small program that uses the package `Dates` of Julia, for the tests of the converter. It also has functions of its own with the names
`format` and `value`, which `Dates` has too.
"""
module DateProgram

import Dates
using Dates: Date, DateTime, Month

const TIME_FORMAT = "yyyy-mm-ddTHH:MM:SS"

"A row of a diary."
struct Entry
    title::String
    time::Union{Nothing, DateTime}
end

format(value::Int) = string("<", value, ">")
format(entry::Entry) = entry.time === nothing ? entry.title : string(entry.title, " ", Dates.format(entry.time, "d u HH:MM"))
value(entry::Entry) = length(entry.title)

"The time that `text` has, or `nothing`."
function find_time(text::AbstractString)
    try
        return Dates.DateTime(text, TIME_FORMAT)
    catch exception
        exception isa ArgumentError || rethrow()
        return nothing
    end
end

"The place of a day or a moment on the axis of a chart."
get_coordinate(time::Union{Dates.Date, Dates.DateTime}) = Float64(Dates.value(Dates.DateTime(time)))
get_coordinate(count::Int) = Float64(count)

"The start of the unit that has `time`."
function floor_time(time::Dates.DateTime, unit::Symbol)
    unit === :hour && return Dates.DateTime(Dates.year(time), Dates.month(time), Dates.day(time), Dates.hour(time))
    unit === :week && return Dates.DateTime(Dates.firstdayofweek(Dates.Date(time)))
    return DateTime(Dates.year(time), Dates.month(time))
end

get_step(unit::Symbol) = unit === :hour ? Dates.Hour(1) : unit === :week ? Dates.Week(1) : Month(1)

"The starts of `count` units, from the one that has `time`."
function list_starts(time::DateTime, unit::Symbol, count::Int)
    starts = Dates.DateTime[]
    start = floor_time(time, unit)
    for _ in 1:count
        push!(starts, start)
        start += get_step(unit)
    end
    return starts
end

"What a column holds: days and moments, numbers, or other values."
describe_type(type::Type) = type <: Dates.TimeType ? "time" : type <: Number ? "number" : "other"

"The first and the last moment of `times`, which can have days too."
find_ends(times::Vector{Union{Date, DateTime}}) = (minimum(DateTime, times), maximum(DateTime, times))

"The number of the day in its month, and the names of the variables are those of the functions."
function describe_day(day::Date)
    month = Dates.month(day)
    value = Dates.value(Dates.Day(Dates.day(day)))
    return string(month, "/", value)
end

"The seconds of the clock from the year 2026 on. A run after this year has more of them."
count_seconds() = Dates.datetime2unix(Dates.now(Dates.UTC)) - Dates.datetime2unix(DateTime(2026))

end
