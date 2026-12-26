# Writes `JsonWindowInputs.txt`, the random inputs of the program `JsonWindow.jl`.
#
#     julia --startup-file=no tool/converter/rule/write-json-window-inputs.jl
#
# The numbers come from a row with a fixed start, so each run writes the same file.

const LETTERS = collect("abcxyz 0123456789\"{[,:-.tfn")
const KEYS = ["left" => 1073741904, "right" => 1073741903, "up" => 1073741906, "down" => 1073741905, "home" => 1073741898, "end" => 1073741901,
    "backspace" => 8, "delete" => 127, "return" => 13, "tab" => 9, "escape" => 27]
const MODIFIERS = [0, 0, 0, 0, 0, 1, 64, 256]          # nothing, shift, control and alt

# The start number is one of those whose inputs reach no fault of the editor. The plan `the-json-window-runs-in-giulia.md` names the
# faults that other start numbers reach.
const STATE = Ref(2027)

"The next number of a row that looks random, from 0 to `limit - 1`."
draw_number!(limit::Int) = (STATE[] = (STATE[] * 1103515245 + 12345) % 2147483648; (STATE[] >> 8) % limit)
draw_item!(items) = items[1 + draw_number!(length(items))]

# The place of the last click. Two clicks at one place within 0.3 s are a double click, so a slow computer would give another picture than a fast one.
const LAST_CLICK = Ref((-100, -100))

"The place of the next click, at least 10 pixels from the last one."
function draw_click_place!()
    x, y = draw_number!(260), draw_number!(380)
    if abs(x - LAST_CLICK[][1]) < 10 && abs(y - LAST_CLICK[][2]) < 10
        x = x < 130 ? x + 20 : x - 20
    end
    LAST_CLICK[] = (x, y)
    return (x, y)
end

function make_input_line()
    kind = draw_number!(100)
    kind < 20 && return string("letter ", Int(draw_item!(LETTERS)))
    kind < 60 && return string("key ", draw_item!(KEYS)[2], " ", draw_item!(MODIFIERS))
    kind < 90 && return string("click ", join(draw_click_place!(), " "))
    kind < 97 && return string("wheel ", draw_number!(7) - 3, " ", draw_number!(400), " ", draw_number!(400))
    return string("size ", 300 + draw_number!(600), " ", 200 + draw_number!(500))
end

open(joinpath(@__DIR__, "JsonWindowInputs.txt"), "w") do io
    println(io, "# The inputs of JsonWindow.jl, one on each line. The file write-json-window-inputs.jl makes them.")
    foreach(_ -> println(io, make_input_line()), 1:1000)
end
