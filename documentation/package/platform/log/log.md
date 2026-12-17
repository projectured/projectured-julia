# Message log

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [editor.md](../../kernel/editor.md), [domain-anatomy.md](../../../design/domain-anatomy.md)

The log slice of `ProjecturedPlatform` shows the messages that the program logs with `@info`, `@warn` and `@error` as a document in a tab. This document says how a message from any task reaches the document without a write to a cell from that task.

## How it works

A message travels through three parts. This is the feed pattern of the editor; [the feeds](../../kernel/editor.md) in editor.md describe the contract.

1. **`MessageLogLogger`** is an `AbstractLogger` that wraps the logger that was installed before it. It writes each message into the store of each editor, and then gives it to the previous logger, so the terminal shows what it showed before. The global logger of Julia is the one place that a process has for a logger, so one capture stands there for all editors. `install_message_log_capture!(store)` gives the capture one more store, and makes the capture for the first one. A second call with the same store does nothing, so no message is recorded twice. `remove_message_log_capture!(capture, store)` takes the store out, and the last one puts the previous logger back.
2. **`MessageLogStore`** is a plain object with a lock and a ring of up to 1000 lines. Any task can write it. After a write it calls the wake function of the editor, outside the lock.
3. **`MessageLogFeed`** empties the store once per frame, on the editor task, into the `MessageLog` document. If the ring dropped lines since the last frame, the feed first adds a `Warn` entry that says how many.

`MessageLog` holds `entries`, a `capacity` of 200 and a `count` of all messages so far. One log exists for each editor, `get_session_message_log()`, with a store and a feed of its own. Two log tabs are two views of the same document, and the insertion name `log` gives that document, not a new empty one.

`MessageLogToSyntax` prints one line for each entry, newest first, so the newest line keeps its place on the screen. The level and the message are two columns in DejaVu Sans Mono, because a glyph that falls back to another font has another width and breaks the columns. The view has no reader: a log is not edited.

### The theme

`MessageLogTheme` holds the text of the level and the message of a line of the message log, and of an empty log. Each value has the default that the slice draws with no
appearance. `MessageLogToSyntax` holds its styles and no theme. `make_message_log_projection(; theme)`
fills them with `get_message_log_style`, from a `MessageLogTheme` scaled or not, or the default values for
`nothing`. The registration of the message log gives the scaled theme of the `Appearance`.

## How it fits

The log slice depends on the kernel for the feed contract, and on the syntax and text slices for the view. It gives the view with `make_syntax_projection`, and the lines of the log as the roster source `:log` with `make_roster_source(::Val{:log}, link)`. `pred_arguments` writes no field, and a loaded log is the message log of the session of the editor that loads it (`make_pred_document`), so a window file keeps that a tab shows the log, not its entries.

The `message_log` wrapper of `build_editor`, in this slice, gives the editor a `MessageLogFeed`, gives the store of the feed to the capture in a start step, and takes it out again in a stop step when the loop of the editor ends. Two editors in one process each get every message while their loop runs, and the end of one leaves the log of the other. The toolbar of the shell slice has a button that opens the log, only when the wrapper is on.

The library of the MCP server installs a logger of its own when its server starts. `start_mcp!` puts the logger that was installed before back, so the capture stays in place when the editor runs with `--mcp`; see [mcp.md](../../adapter/mcp/mcp.md).

## Design decisions

- **No task writes a document cell except the editor task.** A write from the logging task raced the frame. The store is the only state that other tasks write, and the drain is the only writer of the document. See [plan/done/the-editor-waits-for-events.md](../../../../plan/done/the-editor-waits-for-events.md) and the invariant `PAR-STORE-THEN-DRAIN`.
- **A lost line is reported, not hidden.** The warning entry shows that the ring was full.
- **One log for an editor.** A second log document would never fill, because the feed of the editor fills the one log. The feed owns the store, so no store outlives its editor.

## Usage

```julia
feed = MessageLogFeed()
capture = install_message_log_capture!(feed.store)
run_editor!(document, projection; window = (; title = "Title"),
            feeds = Feed[feed])
remove_message_log_capture!(capture, feed.store)
```

`message_log = true`, as a wrapper of `build_editor`, does these steps for you. `run_message_log_feed_example()` in `example/projectured/FeedExamples.jl` opens a window with a log.

- Tests: `test_message_log_feed()` and `test_message_log()`, in the application test package. `test_message_log()` installs the capture, drains the feed by hand, and checks the log and its view. `test_window_wrappers()` of the platform checks the logs of two editors. `test_mcp_server()` checks that the capture keeps its records after an MCP server starts. The package has no suite of its own.

## Limits

- Two different bounds exist: 1000 lines in the store between frames, and 200 entries in the document.
- If a program gives the capture a store that no `MessageLogFeed` reads, the lines stay in the store and no view shows them.
