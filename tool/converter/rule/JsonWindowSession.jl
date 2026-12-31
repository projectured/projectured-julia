# The sessions of the program `JsonWindow.jl`: one window in the loop of the real editor, `run_editor!`, as a person has it. A feed of the editor
# gives the window its inputs, because the loop does not come back until the window closes. The editor goes on after a fault, as for a person.

"""
The sessions, each a list of inputs. In the first one, the window gets what no other input of the program has: a time with no input, two steps of the
wheel in one frame, a new place and a new size, and the loss and the return of the focus. The arrow is a letter that the font of the editor does not have,
so another font draws it. In the second session, a fault in an operation, one in a reader, and a method that only stops in Giulia have a letter after them,
because the editor must still take it. An equal fault comes three times, because the editor counts it then. In the last session, a person deletes the
whole document, writes what is no value, and goes back to the empty document with Escape.
The number of an event of the window is that of SDL: 11 is the pointer that leaves, 12 and 13 are the focus, and 14 is the close. After
the close of the last window, SDL gives the end of the program too.
"""
list_sessions() = [["window 11 0 0", "click 35 173", make_letter_inputs('7'), "wheel 1 110 17;turn 2", "place 60 40", "size 640 480", "window 13 0 0", "window 12 0 0",
        "click 95 17", make_letter_inputs('x'), make_letter_inputs('→'), "key 122 64", "window 14 0 0"],
    ["click 35 173", "fault operation", make_letter_inputs('8'), "fault operation", "fault operation", "fault reader", make_letter_inputs('9'), "fault stop", "fault stop",
        make_letter_inputs('7'), "window 14 0 0"],
    ["click 95 17", "window 14 0 0;quit"], ["click 95 17", "quit"],
    ["click 5 5", "key 97 64", "key 127 0", make_letter_inputs('0'), make_letter_inputs('.'), make_letter_inputs('/'), "key 27 0", "key 97 320", make_letter_inputs('7'),
        "window 14 0 0"]]

# ── the feed ──

"""
The feed that plays the person. It waits until the window shows the result of its last input, keeps a text for it, and gives the window the next one.
The caret blinks with the clock of the editor, so the texts wait for a picture that shows it. `shown_time` is the time of the last frame, which the
window shows. A session that does not end after `SESSION_FRAME_LIMIT` frames gets the end of the program.

After the first paint at a new size, a graphics driver can give a black picture to `read_window_pixels`. The next paint gives the right one, and the blink
of the caret is such a paint. So a new size makes the text wait for one blink: `blink_step` is 2 until a frame without a waiting input shows the caret, 1
until a frame hides it, and 0 then.

With `frame_seconds` above 0, each frame moves the clock of the editor by this time, and the loop does not wait for the next frame. So the caret blinks
also in a run that is much faster than a person. With 0, the clock of the computer moves the caret, as for a person.
"""
mutable struct SessionFeed <: Feed
    lines::Vector{String}
    texts::Vector{String}
    shown_time::Float64
    frame_count::Int
    blink_step::Int
    frame_seconds::Float64
end

const SESSION_FRAME_LIMIT = 2000

"The caret shows in the first half of each second."
is_caret_shown(time::Float64) = time - floor(time) < 0.5

function FeedModule.drain_changes!(feed::SessionFeed, editor::Editor)
    feed.frame_count += 1
    feed.frame_count == SESSION_FRAME_LIMIT && push_end()
    if feed.frame_seconds > 0
        set_clock_time!(editor.clock, feed.frame_count * feed.frame_seconds)
        editor.backend.last_hover_motion = 0.0   # A move of the mouse comes at once, as in `run_input_frame!`.
    end
    shown_time = feed.shown_time
    feed.shown_time = get_clock_time(editor.clock)
    (has_waiting_input(editor.backend) || editor.iomap === nothing) && return 0
    is_shown = is_caret_shown(shown_time)
    if feed.blink_step == (is_shown ? 2 : 1)
        feed.blink_step -= 1
    end
    (is_shown && feed.blink_step == 0) || return 0
    place = length(feed.texts)
    place > length(feed.lines) && return 0
    push!(feed.texts, string(place == 0 ? "start" : feed.lines[place], " | ", describe_place(editor), " | ", describe_window(editor)))
    place == length(feed.lines) && return 1
    line = feed.lines[place + 1]
    startswith(line, "size ") && (feed.blink_step = 2)
    foreach(part -> push_session_input(editor, String(part)), split(line, ';'))
    return 1
end

"The feed needs the next frame also when the window gets no input."
FeedModule.compute_wake_deadline(feed::SessionFeed, editor) = feed.frame_seconds > 0 ? 0.0 : 0.05

function push_session_input(editor::Editor, line::String)
    if line == "fault operation"
        post_operation!(editor, SessionFaultOperation())
    elseif line == "fault stop"
        post_operation!(editor, SessionStopOperation())
    elseif line == "fault reader"
        push!(editor.backend.pending_inputs, WindowInput(only(values(editor.backend.windows)).id, SessionFaultEvent()))
    else
        push_input_line(editor, line)
    end
    return nothing
end

"The place and the size of the window in the document of the editor."
function describe_place(editor::Editor)
    window = get_wrapped_document(editor.document).windows[1]
    return string(window.x, " ", window.y, " ", window.width, " ", window.height)
end

# ── the faults ──

"An operation that always fails."
struct SessionFaultOperation <: Operation end

OperationModule.evaluate_operation(editor, ::SessionFaultOperation) = error("a fault in an operation")

"An operation that always fails, and whose method only stops in Giulia, because Giulia has no list of the methods of a function. A person can meet such a method of the editor."
struct SessionStopOperation <: Operation end

OperationModule.evaluate_operation(editor, ::SessionStopOperation) = error("no text has ", length(methods(is_caret_shown)))

"An event that no part of the window can read."
struct SessionFaultEvent <: Event end

GraphicsModule.shift_event_position(::SessionFaultEvent, ::Integer, ::Integer) = error("a fault in a reader")

"The count of the errors of `raise_sample_fault`."
const SAMPLE_FAULT_COUNT = 6

"Errors that occur in practice, a text of two lines, and a text that is too long for the message."
function raise_sample_fault(number::Int)
    number == 1 && return [1, 2][number + 2]
    number == 2 && return Dict("a" => 1)["b"]
    number == 3 && return div(1, number - 3)
    number == 4 && return parse(Int, "x")
    number == 5 && error("a text\nof two lines")
    return error(repeat("a long text ", 50))
end

"The message that a person reads after an error."
function describe_sample_fault(number::Int)
    try
        raise_sample_fault(number)
    catch exception
        return make_fault_record(:read; origin = :sample, exception).message
    end
    return ""
end

# ── the run ──

"""
Run one session, and give a text for the start, for each input, and for the end. The last input has no text of its own, because the loop ends in its
frame. The text of the end has the count of the windows in the document: a close takes the window away, and the end of the program does not.
[`SessionFeed`](@ref) says what `frame_seconds` does. The texts do not depend on it.
"""
function run_json_session(lines::Vector{String}; frame_seconds::Float64 = 0.0)
    feed = SessionFeed(lines, String[], 0.0, 0, 0, frame_seconds)
    editor = open_json_window(; feeds = Feed[feed], fault_policy = FaultPolicy())
    run_editor!(editor)
    push!(feed.texts, string(last(lines), " | windows ", length(get_wrapped_document(editor.document).windows), " | ended ", editor.has_loop_ended))
    return feed.texts
end

"Run each session and make the message of each sample error, and give the texts to `take_text`."
function run_json_sessions(take_text)
    foreach(number -> take_text(string("message ", number, " | ", describe_sample_fault(number))), 1:SAMPLE_FAULT_COUNT)
    for lines in list_sessions()
        foreach(take_text, run_json_session(lines))
    end
    return nothing
end
