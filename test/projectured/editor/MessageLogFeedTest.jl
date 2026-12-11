# The message log as a feed — a logger on any task writes the store, and the
# editor moves the lines into the `MessageLog` document once per frame. No
# task other than the editor's writes a cell of the document.

using ProjecturedKernel.DeviceModule: Device
using ProjecturedKernel.EditorModule: Editor, drain_feeds!
using ProjecturedKernel.FeedModule: Feed
using ProjecturedKernel.ToolModule: run_with_evaluation_editor
using ProjecturedKernelExample: HeadlessBackend
using ProjecturedPlatform.DomainModule: make_insertion_document
using ProjecturedPlatform.MessageLogModule: MessageLog, MessageLogFeed, MessageLogLogger,
    MessageLogStore, MessageLogToSyntax, detach_message_log_wake!, get_session_message_log,
    record_message!

function test_message_log_feed()
@testset "the message log feed" begin
    @testset "a captured line reaches the document through the drain" begin
        store = MessageLogStore()
        log = MessageLog()
        feed = MessageLogFeed(store = store, log = log)
        editor = Editor(log, MessageLogToSyntax(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        previous = Base.CoreLogging.global_logger()
        # The wrapper defers filtering to the logger it wraps, so wrap one
        # that accepts Info and prints nowhere.
        Base.CoreLogging.global_logger(
            MessageLogLogger(store, Base.CoreLogging.SimpleLogger(devnull)))
        try
            @info "a line from the test"
        finally
            Base.CoreLogging.global_logger(previous)
        end
        @test length(log.entries) == 0        # nothing wrote the document yet
        @test editor.wake_pending[]           # the capture woke the editor
        @test drain_feeds!(editor) >= 1
        @test length(log.entries) == 1
        @test log.entries[1].message == "a line from the test"
        @test drain_feeds!(editor) == 0       # drained means drained
    end

    @testset "a line from a foreign task stays out of the document until the drain" begin
        store = MessageLogStore()
        log = MessageLog()
        feed = MessageLogFeed(store = store, log = log)
        editor = Editor(log, MessageLogToSyntax(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        producer = @async record_message!(store, "Info", "from another task")
        wait(producer)
        @test length(log.entries) == 0
        drain_feeds!(editor)
        @test length(log.entries) == 1
    end

    @testset "two editors that read one store each copy every line into a log of their own" begin
        store = MessageLogStore()
        first_feed = MessageLogFeed(store = store)
        second_feed = MessageLogFeed(store = store)
        first_editor = Editor(MessageLog(), MessageLogToSyntax(); backend = HeadlessBackend(),
                              devices = Device[], feeds = Feed[first_feed], parts = Any[first_feed.log])
        second_editor = Editor(MessageLog(), MessageLogToSyntax(); backend = HeadlessBackend(),
                               devices = Device[], feeds = Feed[second_feed], parts = Any[second_feed.log])
        record_message!(store, "Info", "for both")
        @test first_editor.wake_pending[] && second_editor.wake_pending[]
        drain_feeds!(first_editor)
        drain_feeds!(second_editor)
        first_log = get_session_message_log(; editor = first_editor)
        second_log = get_session_message_log(; editor = second_editor)
        @test first_log === first_feed.log && second_log === second_feed.log
        @test first_log !== second_log
        @test [entry.message for entry in first_log.entries] == ["for both"]
        @test [entry.message for entry in second_log.entries] == ["for both"]
        # With no editor, a new log, which nothing keeps and no editor fills.
        @test get_session_message_log() !== first_log && isempty(get_session_message_log().entries)
        # The insertion of a log tab in the loop of an editor gives the log of that editor.
        @test run_with_evaluation_editor(() -> make_insertion_document(MessageLog), first_editor) === first_log
        # An editor that ended forgets its wake.
        detach_message_log_wake!(store, first_feed)
        @test collect(keys(store.wakes)) == Any[second_feed]
    end

    @testset "the store bounds what two frames can hold" begin
        store = MessageLogStore(capacity = 3)
        log = MessageLog()
        feed = MessageLogFeed(store = store, log = log)
        editor = Editor(log, MessageLogToSyntax(); backend = HeadlessBackend(),
                        devices = Device[], feeds = Feed[feed])
        for index in 1:5
            record_message!(store, "Info", "line $(index)")
        end
        drain_feeds!(editor)
        # Three lines survived, plus the one warning about the two that fell.
        @test length(log.entries) == 4
        @test occursin("dropped 2 lines", log.entries[1].message)
        @test log.entries[end].message == "line 5"
    end
end
end
