# Writes the input of the program "key press": the JSON example and 1,000 keys. The keys come from a fixed seed.
#
#     julia tool/converter/measure/write-input.jl <file>
#
# The 1,000 keys leave the document as it was, so a run can repeat them and the document does not grow. They are made of two kinds of blocks:
# a word that is typed, a move of the caret in it to the left and back, and the word deleted; and a move of the caret through the
# next texts and back.

using Random

const EXAMPLE_LINES = ["{", ":name", "\"Alice", ":age", "#30", ":active", "!true",
    ":address", "{", ":street", "\"123 Main St", ":city", "\"Wonderland", ":zip", "\"12345", "}",
    ":scores", "[", "#95", "#87", "#100", "]",
    ":tags", "[", "\"admin", "\"editor", "\"reviewer", "]",
    ":meta", "{", ":created", "\"2025-01-15", ":version", "#2", ":draft", "!false", "}",
    ":placeholder", "?", "}"]
const KEY_COUNT = 1000

function make_word_block(random)
    count = rand(random, 3:8)
    moves = rand(random, 0:count)
    return [["press $(rand(random, 'a':'z'))" for _ in 1:count]; fill("down left", moves); fill("down right", moves); fill("down backspace", count)]
end

function make_move_block(random)
    count = rand(random, 5:40)
    return [fill("down right", count); fill("down left", count)]
end


"Blocks until the list has `KEY_COUNT` keys. The last block is a move that fills the list, so each block has an even number of keys."
function make_keys()
    random = Xoshiro(20261225)
    keys = String[]
    while true
        block = rand(random) < 0.8 ? make_word_block(random) : make_move_block(random)
        length(keys) + length(block) > KEY_COUNT && break
        append!(keys, block)
    end
    moves = (KEY_COUNT - length(keys)) ÷ 2
    return [keys; fill("down right", moves); fill("down left", moves)]
end

open(io -> foreach(line -> println(io, line), [EXAMPLE_LINES; "keys"; make_keys()]), ARGS[1], "w")
