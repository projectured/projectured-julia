"The tests of the small program with `Dates`."
module DateTest

using Test
using Dates: Dates, Date, DateTime, Day
using ..DateProgram: DateProgram, Entry

test_date_texts() = @testset "texts of days and moments" begin
    time = DateProgram.find_time("2026-02-28T09:05:01")
    @test time == DateTime(2026, 2, 28, 9, 5, 1) && string(time) == "2026-02-28T09:05:01"
    @test DateProgram.find_time("2026-02-29T09:05:01") === nothing && DateProgram.find_time("today") === nothing
    @test string(Date(2026, 1, 31) + Dates.Month(1)) == "2026-02-28"
    # Giulia writes the type without its module.
    @test endswith(repr(Date("2026-11-24")), "Date(\"2026-11-24\")")
end

test_own_names() = @testset "own functions with the names of the package" begin
    entry = Entry("walk", DateTime(2026, 11, 4, 7, 30))
    @test DateProgram.format(12) == "<12>" && DateProgram.format(entry) == "walk 4 Nov 07:30" && DateProgram.format(Entry("rest", nothing)) == "rest"
    @test DateProgram.value(entry) == 4 && Dates.value(Day(3)) == 3
    @test DateProgram.describe_day(Date(2026, 3, 9)) == "3/9"
end

test_time_axis() = @testset "the axis of a chart" begin
    time = DateTime(2026, 12, 31, 23, 15)
    @test DateProgram.get_coordinate(Date(1969, 12, 31)) == DateProgram.get_coordinate(DateTime(1969, 12, 31)) && DateProgram.get_coordinate(2) == 2.0
    @test [Dates.format(start, "yyyy-mm-dd HH:MM") for start in DateProgram.list_starts(time, :hour, 2)] == ["2026-12-31 23:00", "2027-01-01 00:00"]
    @test string.(Date.(DateProgram.list_starts(time, :week, 2))) == ["2026-12-28", "2027-01-04"]
    @test DateProgram.list_starts(time, :month, 3) == [DateTime(2026, 12), DateTime(2027), DateTime(2027, 2)]
    @test DateProgram.find_ends(Union{Date, DateTime}[Date(2026, 3, 1), DateTime(2026, 2, 28, 12)]) == (DateTime(2026, 2, 28, 12), DateTime(2026, 3, 1))
end

test_date_types() = @testset "the types of the package" begin
    @test [DateProgram.describe_type(type) for type in (Date, DateTime, Int, String)] == ["time", "time", "number", "other"]
    # A test in Giulia has a clock of its own, so the year is not known here.
    @test abs(DateProgram.count_seconds() - time()) < 60
end

end
