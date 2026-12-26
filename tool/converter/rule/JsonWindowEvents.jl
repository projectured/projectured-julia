# The events of the program `JsonWindow.jl`: what a person can do with the keys and the mouse, one after the other. Each event gets a new window,
# so an event does not depend on another one. An event is a list of inputs with `;` between them, and the first input puts the caret at its place.
# `push_input_line` names the inputs. The codes of the keys and of the modifiers are the numbers of SDL.

"A click for each kind of place: in a string, a number, a Boolean value and the key of an entry, in the empty place, and at the bracket of an array."
list_caret_clicks() = ["click 95 17", "click 35 173", "click 95 53", "click 35 17", "click 125 341", "click 95 137"]

"The keys without a letter: the four arrows, Home, End, Page Up, Page Down, Backspace, Delete, Return, Tab, Escape, Space, Insert, Caps Lock and F1 to F12."
list_plain_keys() = append!([1073741904, 1073741903, 1073741906, 1073741905, 1073741898, 1073741901, 1073741899, 1073741902, 8, 127, 13, 9, 27, 32, 1073741897, 1073741881],
    1073741882:1073741893)

const LETTER_KEYS = "abcdefghijklmnopqrstuvwxyz0123456789[]{},.:;-+=/\\'`"
const TYPED_LETTERS = "abnxyzABNXYZ0123456789 \"{}[],:;-+._/\\'`~!@#%^&*()=<>?|éű€😀"

"Nothing, Shift, Control, Alt, Control with Shift, and Control with Alt. A letter key with nothing or with Shift gives a letter."
const PLAIN_KEY_MODIFIERS = (0, 1, 64, 256, 65, 320)
const LETTER_KEY_MODIFIERS = (64, 256, 65, 320)

"A person who types a letter gives the window three inputs: the key goes down, the letter comes, and the key goes up."
function make_letter_inputs(letter::Char)
    code, modifiers = Int(lowercase(letter)), 'A' <= letter <= 'Z' ? 1 : 0
    return string("press ", code, " ", modifiers, ";letter ", Int(letter), ";release ", code, " ", modifiers)
end

make_text_inputs(text::String) = join([make_letter_inputs(letter) for letter in text], ";")

"Each key with each modifier, and each letter."
function list_key_inputs()
    inputs = [string("key ", code, " ", modifiers) for code in list_plain_keys() for modifiers in PLAIN_KEY_MODIFIERS]
    append!(inputs, [string("key ", Int(letter), " ", modifiers) for letter in LETTER_KEYS for modifiers in LETTER_KEY_MODIFIERS])
    append!(inputs, [make_letter_inputs(letter) for letter in TYPED_LETTERS])
    return inputs
end

"What selects: Shift with Left, two times Left, Right, Up, Down, Home and End, then Control with A, and Alt with Up and with Down."
list_selection_inputs() = ["key 1073741904 1", "key 1073741904 1;key 1073741904 1", "key 1073741903 1", "key 1073741906 1", "key 1073741905 1", "key 1073741898 1", "key 1073741901 1",
    "key 97 64", "key 1073741906 256", "key 1073741905 256"]

"What a person does with a selection: a letter, a digit, Backspace, Delete, copy and paste, cut and paste, Left, Right, Return, Escape, and Backspace with undo and redo."
list_selection_uses() = [make_letter_inputs('x'), make_letter_inputs('5'), "key 8 0", "key 127 0", "key 99 64;key 118 64", "key 120 64;key 118 64", "key 1073741904 0", "key 1073741903 0",
    "key 13 0", "key 27 0", "key 8 0;key 122 64;key 121 64"]

"Texts and values of JSON, and names of its documents. An empty place takes such a name too, and completes it."
list_typed_texts() = ["ab", "\"ab\"", "[1,2", "{\"a\":1", "true", "false", "null", "-1.5", ",7", "arr", "json", "string", "object entry"]

"What a person does after a text: nothing, Return, Tab, two times Backspace, and undo with redo."
list_text_ends() = ["", ";key 13 0", ";key 9 0", ";key 8 0;key 8 0", ";key 122 64;key 121 64"]

"Clicks on the whole document with the left button, and the other clicks at some of its places: two and three times, with the other buttons, and with a modifier."
function list_mouse_events()
    events = [string("click ", x, " ", y) for y in 5:12:350 for x in 5:30:215]
    for place in ["95 17", "35 173", "95 53", "35 17", "125 341", "95 137", "5 5", "5 77", "110 89", "300 300"]
        push!(events, string("down ", place, " 1 1;up ", place, " 1 1;down ", place, " 1 2;up ", place, " 1 2"))
        push!(events, string("down ", place, " 1 1;up ", place, " 1 1;down ", place, " 1 2;up ", place, " 1 2;down ", place, " 1 3;up ", place, " 1 3"))
        append!(events, [string("down ", place, " ", button, " 1;up ", place, " ", button, " 1") for button in 2:5])
        for (key, modifiers) in [(1073742049, 1), (1073742048, 64), (1073742050, 256)]
            push!(events, string("click 80 281;press ", key, " ", modifiers, ";click ", place, ";release ", key, " 0"))
        end
        append!(events, [string("down ", place, " 1 1;move ", target, " 1;up ", target, " 1 1") for target in ["110 17", "50 173", "65 197", "170 281", "20 329"]])
        append!(events, [string("click ", place, ";wheel ", steps, " ", place) for steps in [-3, 3]])
        push!(events, string("move ", place, " 0"))
    end
    return events
end

"The Insert key makes the empty place take the name of each document of the editor, and not only of those of JSON."
list_insertion_events() = [string("click 125 341;key 1073741897 0;", make_text_inputs(text), rest) for text in ["json arr", "array", "string", "zzz"] for rest in list_text_ends()]

"All events. A run can take each n-th one, so the order has the events of one place behind each other."
function list_events()
    events = append!(list_mouse_events(), list_insertion_events())
    for click in list_caret_clicks()
        append!(events, [string(click, ";", input) for input in list_key_inputs()])
        append!(events, [string(click, ";", selection, ";", use) for selection in list_selection_inputs() for use in list_selection_uses()])
        append!(events, [string(click, ";", make_text_inputs(text), rest) for text in list_typed_texts() for rest in list_text_ends()])
    end
    return events
end
