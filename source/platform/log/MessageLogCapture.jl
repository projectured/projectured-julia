# Fragment of `MessageLogModule`.
#
# The Julia logger that captures `@info`, `@warn` and `@error` into a
# [`MessageLog`](MessageLogDocument.jl).
#
# `Base.CoreLogging` is the module the `Logging` stdlib itself re-exports, so
# extending its generics here needs no dependency on that stdlib — the four
# methods below are the same generic functions a `Logging.AbstractLogger`
# implements.
#
# `MessageLogLogger` wraps the logger it replaces and is transparent to it:
# every decision (`min_enabled_level`, `shouldlog`, `catch_exceptions`) defers
# to the wrapped logger, so a capture changes nothing about what shows in the
# terminal. `handle_message` is the one method that does more: it records the
# message in the store of each editor, and then forwards the call.
#
# The global logger of Julia is the one place that a process has for a logger, so
# one capture stands there for all editors, and holds the store of each.
"""
    MessageLogLogger(store, previous)

A logger that records `(string(level), string(message))` into each of its
stores, `store` the first — a producer-side [`MessageLogStore`](@ref), never the
log document, because a logger runs on whatever task logs and only the editor
task may write a document — and then forwards every message to `previous`, the
logger it replaced. The [`MessageLogFeed`](@ref) of each editor moves the lines
of its store on.
"""
mutable struct MessageLogLogger <: Base.CoreLogging.AbstractLogger
    # A new vector at each change, so a task that logs reads it with no lock.
    @atomic stores::Vector{MessageLogStore}
    const previous::Base.CoreLogging.AbstractLogger
    const lock::ReentrantLock
end

MessageLogLogger(store::MessageLogStore, previous::Base.CoreLogging.AbstractLogger) =
    MessageLogLogger([store], previous, ReentrantLock())

Base.CoreLogging.min_enabled_level(logger::MessageLogLogger) =
    Base.CoreLogging.min_enabled_level(logger.previous)

Base.CoreLogging.shouldlog(logger::MessageLogLogger, level, _module, group, id) =
    Base.CoreLogging.shouldlog(logger.previous, level, _module, group, id)

Base.CoreLogging.catch_exceptions(logger::MessageLogLogger) =
    Base.CoreLogging.catch_exceptions(logger.previous)

function Base.CoreLogging.handle_message(logger::MessageLogLogger, level, message, _module,
                                         group, id, file, line; kwargs...)
    for store in (@atomic logger.stores)
        record_message!(store, string(level), string(message))
    end
    Base.CoreLogging.handle_message(logger.previous, level, message, _module, group, id, file, line;
                                    kwargs...)
end

# ── Install and remove ───────────────────────────────────────────────────────

"""
    install_message_log_capture!(store) -> MessageLogLogger

Record what the program logs into `store`, until
[`remove_message_log_capture!`](@ref) takes it out, and answer the capture that
does it. A capture that is the global logger gets one more store; else a new one
wraps the global logger and takes its place. So a message reaches each store one
time, and the terminal one time, whatever the number of editors. A second call
with the same store changes nothing.

Register a [`MessageLogFeed`](@ref) over the same store on the editor, or the
captured lines stay in the store.
"""
function install_message_log_capture!(store::MessageLogStore)
    while true
        current = Base.CoreLogging.global_logger()
        if !(current isa MessageLogLogger)
            capture = MessageLogLogger(store, current)
            Base.CoreLogging.global_logger(capture)
            return capture
        end
        # A capture that loses its last store on another task is no longer the
        # global logger, and the loop reads the global logger again.
        _add_captured_store!(current, store) && return current
    end
end

# Add `store` to the stores of `capture`, when it is still the global logger.
function _add_captured_store!(capture::MessageLogLogger, store::MessageLogStore)
    lock(capture.lock) do
        Base.CoreLogging.global_logger() === capture || return false
        stores = @atomic capture.stores
        any(other -> other === store, stores) || @atomic capture.stores = [stores; store]
        true
    end
end

"""
    remove_message_log_capture!(capture, store) -> Nothing

Record no more messages into `store`. `capture` is what
[`install_message_log_capture!`](@ref) answered. The capture that loses its last
store gives its place back to the logger that it wraps; when another logger took
its place, it stays under that logger and only forwards.
"""
function remove_message_log_capture!(capture::MessageLogLogger, store::MessageLogStore)
    lock(capture.lock) do
        stores = filter(other -> other !== store, @atomic capture.stores)
        @atomic capture.stores = stores
        isempty(stores) && Base.CoreLogging.global_logger() === capture &&
            Base.CoreLogging.global_logger(capture.previous)
        nothing
    end
end

# ── The message log of a window, as a wrapper of `build_editor` ──────────────

"""
    message_log = true

The wrapper of `build_editor` that fills the message log of the session of the
editor with what the program logs while the window is open. A start step gives the
store of the editor to the capture of the Julia logger, which records each message
and passes it on, so the terminal still shows it; a [`MessageLogFeed`](@ref) moves
the lines into the log; and a stop step takes the store out of the capture when the
loop of the editor ends. The capture of the last editor puts the logger back that
it replaced. It is off by default.
"""
function wrap_editor!(::Val{:message_log}, layer::Symbol, argument, parts::EditorParts)
    feed = MessageLogFeed()
    push!(parts.feeds, feed)
    add_editor_part!(parts, feed.log)
    capture = Ref{Union{Nothing,MessageLogLogger}}(nothing)
    push!(parts.start_steps, _ -> (capture[] = install_message_log_capture!(feed.store); nothing))
    push!(parts.stop_steps, _ -> (capture[] === nothing ||
                                      remove_message_log_capture!(capture[], feed.store);
                                  detach_message_log_wake!(feed.store, feed);
                                  nothing))
    parts
end

get_wrapper_layers(::Val{:message_log}) = (:screen => 10,)
