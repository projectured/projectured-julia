"""
    DateTexts

A time in the forms that the workflow and the research of the editor use, because the library of Leia has no dates. The replacements of
[FormatReplacements.leia](FormatReplacements.leia) use it in the place of `DateTime`, `Dates.format` and `strftime`.
"""
module DateTexts

export DateParts, make_date_parts, compute_unix_seconds, find_date_parts, format_date_day, format_date_clock, format_date_time, format_short_day

"A time, to the second."
struct DateParts
    year::Int
    month::Int
    day::Int
    hour::Int
    minute::Int
    second::Int
end

is_leap_year(year::Int) = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)

"The days of a month: 31 in the odd months up to July and in the even months from August."
function count_month_days(year::Int, month::Int)
    month == 2 && return is_leap_year(year) ? 29 : 28
    return 30 + (month + div(month, 8)) % 2
end

"The short name of a month, for example `Oct`."
get_month_name(month::Int) = String(SubString("JanFebMarAprMayJunJulAugSepOctNovDec", 3 * month - 2, 3 * month))

"The count of the days from 1970-01-01 to a day. The year starts in March here, so the leap day is its last one."
function compute_day_number(year::Int, month::Int, day::Int)
    shifted_year = month > 2 ? year : year - 1
    shifted_month = month > 2 ? month - 3 : month + 9
    era = fld(shifted_year, 400)
    year_of_era = shifted_year - 400 * era
    day_of_year = div(153 * shifted_month + 2, 5) + day - 1
    return 146097 * era + 365 * year_of_era + div(year_of_era, 4) - div(year_of_era, 100) + day_of_year - 719468
end

"The UTC time that is `seconds` after the start of 1970."
function make_date_parts(seconds::Int)
    days = fld(seconds, 86400)
    rest = seconds - 86400 * days
    shifted_days = days + 719468
    era = fld(shifted_days, 146097)
    day_of_era = shifted_days - 146097 * era
    year_of_era = div(day_of_era - div(day_of_era, 1460) + div(day_of_era, 36524) - div(day_of_era, 146096), 365)
    day_of_year = day_of_era - (365 * year_of_era + div(year_of_era, 4) - div(year_of_era, 100))
    shifted_month = div(5 * day_of_year + 2, 153)
    month = shifted_month < 10 ? shifted_month + 3 : shifted_month - 9
    year = year_of_era + 400 * era + (month <= 2 ? 1 : 0)
    return DateParts(year, month, day_of_year - div(153 * shifted_month + 2, 5) + 1, div(rest, 3600), div(rest % 3600, 60), rest % 60)
end

"The seconds from the start of 1970 to the UTC time `time`."
compute_unix_seconds(time::DateParts) = 86400 * compute_day_number(time.year, time.month, time.day) + 3600 * time.hour + 60 * time.minute + time.second

"The time that `text` has in the form `yyyy-mm-ddTHH:MM:SS`, or `nothing`. The text can end after each number, and the numbers that it does not have are those of the first second. Julia also takes the hour 24, which the editor never writes."
function find_date_parts(text::AbstractString)
    separators = ['-', '-', 'T', ':', ':']
    numbers = [1, 1, 1, 0, 0, 0]
    index, digit_count, number = 1, 0, 0
    for letter in text
        if '0' <= letter <= '9' && digit_count < 9
            number = 10 * number + (Int(letter) - Int('0'))
            digit_count += 1
        elseif digit_count > 0 && index <= length(separators) && letter == separators[index]
            numbers[index] = number
            index, digit_count, number = index + 1, 0, 0
        else
            return nothing
        end
    end
    digit_count > 0 && (numbers[index] = number)
    digit_count == 0 && index == 1 && return nothing
    1 <= numbers[2] <= 12 && 1 <= numbers[3] <= count_month_days(numbers[1], numbers[2]) && numbers[4] <= 23 && numbers[5] <= 59 && numbers[6] <= 59 || return nothing
    return DateParts(numbers[1], numbers[2], numbers[3], numbers[4], numbers[5], numbers[6])
end

format_two_digits(number::Int) = lpad(string(number), 2, '0')

"`2026-10-09`"
format_date_day(time::DateParts) = string(lpad(string(time.year), 4, '0'), "-", format_two_digits(time.month), "-", format_two_digits(time.day))

"`13:40`"
format_date_clock(time::DateParts) = string(format_two_digits(time.hour), ":", format_two_digits(time.minute))

"`2026-10-09T13:40:05`"
format_date_time(time::DateParts) = string(format_date_day(time), "T", format_date_clock(time), ":", format_two_digits(time.second))

"`9 Oct`"
format_short_day(time::DateParts) = string(time.day, " ", get_month_name(time.month))

end
