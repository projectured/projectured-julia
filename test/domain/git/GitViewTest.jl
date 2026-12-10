using ProjecturedGit: GitModule
using ProjecturedGit.GitModule: GitCommit, GitCommitRange, GitFileRevision, GitFileSummary
using ProjecturedKernel.CellModule: Cell, ReactiveCell, is_cell_valid
using ProjecturedKernel.DeviceModule: Device, Display, Keyboard, Mouse
using ProjecturedKernel.EditorModule: build_editor, drain_operations!, run_frame!,
    wait_for_cell!
using ProjecturedKernel.EventModule: KeyDown, KeyPress, ModifierKeys, WindowInput
using ProjecturedKernel.GestureModule: MouseClick
using ProjecturedKernel.OperationModule: evaluate_operation
using ProjecturedKernel.ReferenceModule: @reference, strip_reference_types
using ProjecturedPlatform.CollectionModule: ListNode
using ProjecturedPlatform.DomainModule: get_document_decoration
using ProjecturedPlatform.GraphicsModule: GraphicsCanvas, GraphicsText, GraphicsViewport
using ProjecturedPlatform.NaturalModule: NaturalToGraphics
using ProjecturedPlatform.NavigatorModule: Navigator, find_navigator_sibling,
    get_navigator_page, make_navigator_back_operation, make_navigator_sibling_operation
using ProjecturedPlatform.StyleModule: FixedMeasure
using ProjecturedPlatform.TreeModule: format_tree_node_label

"""
    test_git_views()

The pages of the git documents in the window of a real editor with the headless
backend: the frames of the editor read git off the loop, and the test reads the
texts that the frame draws. The text domain draws the text of each page. A page of
a commit shows its header, its files, and each hunk and line of its diffs, with the
old and the new number of a line in its gutter; a page of a change shows its diff;
a file at a revision numbers its lines and marks the named line; a read that failed
shows the words of git; and a key in a text edits nothing.
"""
function test_git_views()
    @testset "the tree of the changed files of a commit" begin
        source = GitModule._make_git_source()
        change(kind, old, new, added, removed; binary = false) =
            GitModule._make_file_change(source, "/tmp/repository", "c" ^ 40, "p" ^ 40,
                                        GitFileSummary(kind, old, new, added, removed, binary))
        tree(changes) = GitModule._make_changed_folder(changes, "/tmp/repository")
        labels(node) = [format_tree_node_label(child) for child in node.children]

        # Files at the top and in two folders: the top node is the repository.
        top = tree([change(:modified, "a.txt", "a.txt", 1, 1), change(:added, nothing, "src/x.c", 5, 0),
                    change(:deleted, "doc/y.md", nothing, 0, 3)])
        @test (top.path, format_tree_node_label(top)) == ("", "repository  +6 −4")
        @test labels(top) == ["doc  +0 −3", "src  +5 −0", "a.txt  +1 −1"]
        @test [get_document_decoration(child).icon for child in top.children[1].children] == [:file_minus]
        @test get_document_decoration(top).icon === :folder

        # Every file under one chain of folders: the top node is the deepest folder.
        top = tree([change(:modified, "show/tsn/t/a.anf", "show/tsn/t/a.anf", 107, 2238),
                    change(:modified, "show/tsn/t/doc/index.rst", "show/tsn/t/doc/index.rst", 124, 90),
                    change(:modified, "show/tsn/t/omnetpp.ini", "show/tsn/t/omnetpp.ini", 63, 35)])
        @test (top.path, format_tree_node_label(top)) == ("show/tsn/t", "show/tsn/t  +294 −2363")
        @test labels(top) == ["doc  +124 −90", "a.anf  +107 −2238", "omnetpp.ini  +63 −35"]
        @test top.children[1].path == "show/tsn/t/doc"
        @test [get_document_decoration(child).icon for child in top.children[2:3]] == [:file_diff, :file_diff]

        # A chain of folders below the top node is one node; a rename, a binary file.
        top = tree([change(:renamed, "src/inet/l/ieee/old.cc", "src/inet/l/ieee/new.cc", 2, 2),
                    change(:renamed, "src/inet/n/moved.cc", "src/inet/l/ieee/b.cc", 0, 0),
                    change(:added, nothing, "src/inet/n/pic.png", 0, 0; binary = true)])
        @test format_tree_node_label(top) == "src/inet  +2 −2"
        @test labels(top) == ["l/ieee  +2 −2", "n  +0 −0"]
        @test top.children[1].path == "src/inet/l/ieee"
        @test labels(top.children[1]) == ["b.cc ← src/inet/n/moved.cc  +0 −0", "old.cc → new.cc  +2 −2"]
        @test labels(top.children[2]) == ["pic.png  binary"]
        @test get_document_decoration(top.children[2].children[1]).icon === :file_plus
        @test [something(c.new_path, c.old_path) for c in GitModule._collect_node_changes(top)] ==
              ["src/inet/l/ieee/b.cc", "src/inet/l/ieee/new.cc", "src/inet/n/pic.png"]
    end
    @testset "git views" begin
        mktempdir() do folder
            repository = make_git_example_repository(joinpath(folder, "repository"))
            _git_view_commit_long_files!(repository)

            @testset "the page of a commit shows its header, the tree of its files and the diffs of a node" begin
                commit = GitCommit(repository, "v1")
                editor, backend = _git_view_editor(commit; height = 1400)
                texts() = first.(_git_view_texts(backend))
                @test _git_view_run_frames_until(editor, () -> "+LINE 19" in texts() && "-bye" in texts())
                @test "second subject continues here" in texts()
                @test "fd72243 · Ann Author <ann@example.org> · 2026-01-03T04:05:06-02:30" in texts()
                @test "Parent 73521a2" in texts()
                # The tree: the files are at the top of the repository, so the top node
                # is its folder; each file shows its counts.
                @test all(text -> text in texts(), ("repository  +4 −4", "a.txt → b.txt  +2 −2", "bin.dat  binary",
                                                    "gone.txt  +0 −1", "mode.sh  +0 −0", "sp ace é.txt  +1 −1"))
                # The top node: the message after the subject, and every diff.
                @test "Body line one." in texts()
                @test "@@ -16,5 +16,5 @@ line 15" in texts()
                @test _git_view_has_label(backend, "-line 19", "19   ")
                @test _git_view_has_label(backend, "+LINE 19", "   19")
                @test _git_view_has_label(backend, " line 20", "20 20")
                @test "@@ -1 +0,0 @@" in texts()
                @test _git_view_has_label(backend, "-bye", " 1   ")
                @test "A binary file: no lines to show." in texts()
                @test "No line changed: the mode of the file changed." in texts()
                # A file of the tree: its diff alone.
                (x, y) = _git_view_place(backend, "gone.txt  +0 −1")
                _git_view_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 0.0))
                @test _git_view_run_frames_until(editor, () -> "-bye" in texts() && !("+LINE 19" in texts()))
                @test !("Body line one." in texts())
                # A click in the diffs keeps them, and the tree keeps the chosen file.
                (x, y) = _git_view_place(backend, "-bye")
                _git_view_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 0.0))
                @test occursin("diff", string(strip_reference_types(commit.selection)))
                @test "-bye" in texts() && !("+LINE 19" in texts())
                # The top node again: every diff.
                (x, y) = _git_view_place(backend, "repository  +4 −4")
                _git_view_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 0.0))
                @test _git_view_run_frames_until(editor, () -> "+LINE 19" in texts() && "Body line one." in texts())
            end

            @testset "the page of a change shows its path, its facts and its diff" begin
                change = first(collect(wait_for_cell!(getfield(GitCommit(repository, "main"), :changes);
                                                      editor = nothing)))
                @test change.new_path == "long.txt"
                editor, backend = _git_view_editor(change)
                texts() = first.(_git_view_texts(backend))
                @test _git_view_run_frames_until(editor, () -> "+long 1" in texts())
                @test "long.txt" in texts()
                @test "added · +5000 −0 · 74beec4 → $(_format_git_view_hash(change.new_revision))" in texts()
                @test "@@ -0,0 +1,5000 @@" in texts()
                @test _git_view_has_label(backend, "+long 1", "        1")
            end

            @testset "a file at a revision numbers its lines and marks the named line" begin
                file = GitFileRevision(repository, "main", "long.txt"; line = 3000)
                editor, backend = _git_view_editor(file)
                texts() = first.(_git_view_texts(backend))
                @test _git_view_run_frames_until(editor, () -> "long 1" in texts())
                @test "long.txt at main" in texts()
                @test _git_view_has_label(backend, "long 1", "   1")
                lines = file.content.lines
                @test length(lines) == 5000
                @test [line.kind for line in lines[2999:3001]] == [:kept, :marked, :kept]
                # The page starts with the named line in the middle of the pane, and
                # the caret at its start; the first line is above the view.
                @test _git_view_run_frames_until(editor, () -> any(entry -> first(entry) == "long 3000" &&
                                                                            150 < entry[3] < 500,
                                                                   _git_view_texts(backend)))
                @test all(entry -> entry[3] < 0, (entry for entry in _git_view_texts(backend) if first(entry) == "long 1"))
                @test string(strip_reference_types(file.content.selection)) == ".lines[3000]"
            end

            @testset "a key in a text edits nothing, and a click puts the caret" begin
                file = GitFileRevision(repository, "v1", "b.txt")
                editor, backend = _git_view_editor(file)
                @test _git_view_run_frames_until(editor, () -> "line 3" in first.(_git_view_texts(backend)))
                text = file.content.text
                (_, x, y) = only(entry for entry in _git_view_texts(backend) if first(entry) == "line 3")
                _git_view_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 0.0))
                @test occursin("content", string(file.selection))
                # A key that moves the caret reaches the text and moves it.
                before = string(file.content.selection)
                _git_view_press!(editor, backend, KeyDown(:right, ModifierKeys(); time = 0.0))
                @test string(file.content.selection) != before
                _git_view_press!(editor, backend, KeyPress('x'; time = 0.0),
                                 KeyDown(:backspace, ModifierKeys(); time = 0.0), KeyPress('\n'; time = 0.0))
                @test file.content.text == text
                @test "line 3" in first.(_git_view_texts(backend))
            end

            @testset "the page of a range shows its commits in a table" begin
                editor, backend = _git_view_editor(GitCommitRange(repository, "v1"))
                texts() = first.(_git_view_texts(backend))
                @test _git_view_run_frames_until(editor, () -> "v1 · 2 commits" in texts())
                @test _git_view_run_frames_until(editor, () -> "fd72243" in texts())
                @test all(text -> text in texts(), ("hash", "subject", "author", "date"))
                @test all(text -> text in texts(), ("second subject continues here", "first",
                                                    "Ann Author <ann@example.org>", "2026-01-02 03:04:05", "73521a2"))
                # The cells of a row stand on one row of the table, from left to right; the
                # subject shows in the header of the commit below the table too.
                (hash_x, hash_y) = _git_view_place(backend, "fd72243")
                (subject_x, subject_y) = _git_view_place(backend, "second subject continues here")
                @test abs(subject_y - hash_y) <= 4 && hash_x < subject_x
            end

            @testset "the page of a range shows the chosen commit below its table" begin
                range = GitCommitRange(repository, "v1")
                editor, backend = _git_view_editor(range; height = 900)
                texts() = first.(_git_view_texts(backend))
                click(x, y) = _git_view_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 0.0))
                # No row is chosen: the first commit of the log shows below the table.
                @test _git_view_run_frames_until(editor, () -> "Parent 73521a2" in texts())
                @test _git_view_place(backend, "fd72243")[2] < _git_view_place(backend, "Parent 73521a2")[2]
                # A press on a row shows its commit below.
                click(_git_view_place(backend, "first")...)
                @test _git_view_run_frames_until(editor, () -> "No parent: the first commit" in texts())
                @test !("Parent 73521a2" in texts())
                # Up in the table shows the commit of the row above.
                _git_view_press!(editor, backend, KeyDown(:up, ModifierKeys(); time = 0.0))
                @test _git_view_run_frames_until(editor, () -> "Parent 73521a2" in texts())
                # A press in the commit below puts the selection there, and the table
                # keeps its row, so the commit stays.
                click(_git_view_place(backend, "gone.txt  +0 −1")...)
                @test _git_view_run_frames_until(editor, () -> "-bye" in texts() && !("+LINE 19" in texts()))
                @test occursin("commits[1]", string(strip_reference_types(range.selection)))
                @test "Parent 73521a2" in texts()
                # A double press on a row puts the keys into the commit below, and opens no page.
                click(_git_view_place(backend, "first")...)
                @test _git_view_run_frames_until(editor, () -> "No parent: the first commit" in texts())
                (x, y) = _git_view_place(backend, "first")
                _git_view_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 2, ModifierKeys(); time = 0.0))
                @test occursin("commits[2]", string(strip_reference_types(range.selection)))
                @test "No parent: the first commit" in texts()
            end

            @testset "Next and Previous step through the commits of a range" begin
                range = GitCommitRange(repository, "v1")
                wait_for_cell!(getfield(range, :commits); editor = nothing)
                @test length(range.commits) == 2
                navigator = Navigator(range, @reference(range, commits[1]))
                holder = _GitViewHolder(navigator)
                @test find_navigator_sibling(navigator, -1) === nothing
                evaluate_operation(holder, make_navigator_sibling_operation(navigator, 1))
                @test get_navigator_page(navigator) === range.commits[2]
                @test find_navigator_sibling(navigator, 1) === nothing
                evaluate_operation(holder, make_navigator_back_operation(navigator))
                @test get_navigator_page(navigator) === range.commits[1]
            end

            @testset "a commit with a long message shows its tree, and its diffs in the pane" begin
                mkpath(joinpath(repository, "deep", "inner"))
                write(joinpath(repository, "deep", "inner", "x.txt"), "x\n")
                _git_view_commit!(repository, string("long message\n\n", join(("line $k of the body" for k in 1:60), '\n')),
                                  "2026-01-07T08:09:10+00:00")
                commit = GitCommit(repository, "HEAD")
                editor, backend = _git_view_editor(commit; height = 600)
                texts() = first.(_git_view_texts(backend))
                @test _git_view_run_frames_until(editor, () -> "line 1 of the body" in texts())
                # The tree stands in the window beside the message, which fills the pane.
                (_, y) = _git_view_place(backend, "x.txt  +1 −0")
                @test y < 600
                (x, y) = _git_view_place(backend, "x.txt  +1 −0")
                _git_view_press!(editor, backend, MouseClick(:left, x + 2, y + 2, 1, ModifierKeys(); time = 0.0))
                @test _git_view_run_frames_until(editor, () -> "+x" in texts() && !("line 1 of the body" in texts()))
                @test _git_view_place(backend, "+x")[2] < 600
            end

            @testset "the message of a commit wraps at the view, and a line of code keeps its columns" begin
                words = join(("word$k" for k in 1:60), ' ')
                code = string("x = ", join(("a$k" for k in 1:80), " + "))
                write(joinpath(repository, "wide.txt"), code * "\n")
                _git_view_commit!(repository, string("wide\n\n", words), "2026-01-08T08:09:10+00:00")
                editor, backend = _git_view_editor(GitCommit(repository, "HEAD"); height = 600)
                drawn() = _git_view_texts(backend)
                @test _git_view_run_frames_until(editor, () -> any(entry -> startswith(first(entry), "word1 "), drawn()) &&
                                                               any(entry -> first(entry) == "+" * code, drawn()))
                # The message: rows from the top down, which hold its words in order,
                # each inside the window of 900 pixels at 8 pixels for a character.
                rows = sort([entry for entry in drawn() if startswith(first(entry), "word")]; by = entry -> entry[3])
                @test length(rows) > 1
                @test join(first.(rows)) == words
                @test all(entry -> entry[2] + 8 * length(rstrip(first(entry))) <= 900, rows)
                # The line of code: one row, wider than the window.
                @test count(entry -> occursin("a1 + a2", first(entry)), drawn()) == 1
            end

            @testset "a read that failed shows the words of git" begin
                editor, backend = _git_view_editor(GitCommit(repository, "no-such-revision"))
                @test _git_view_run_frames_until(editor,
                    () -> "git: fatal: bad revision 'no-such-revision^{commit}'" in first.(_git_view_texts(backend)))
                @test "no-such-revision" in first.(_git_view_texts(backend))
            end
        end
    end
end

_format_git_view_hash(hash) = first(hash, 7)

# What an operation of a navigator is evaluated against with no editor: an object
# that holds the navigator, as an editor holds its document.
mutable struct _GitViewHolder
    document::Any
end

# Whether the frame draws `label` in a gutter on the row of the text `text`.
function _git_view_has_label(backend, text, label)
    drawn = _git_view_texts(backend)
    rows = [entry[3] for entry in drawn if first(entry) == text]
    labels = [entry for entry in drawn if first(entry) == label]
    any(row -> any(entry -> abs(entry[3] - row) <= 4 && entry[2] < minimum(e[2] for e in drawn if first(e) == text),
                   labels), rows)
end

# The place `(x, y)` of the text `text` that the frame draws highest.
function _git_view_place(backend, text)
    found = [(entry[2], entry[3]) for entry in _git_view_texts(backend) if first(entry) == text]
    found[argmin(last.(found))]
end

# Send `events` to the window of `editor` and run a frame.
_git_view_press!(editor, backend, events...) =
    (foreach(event -> push_event!(backend, WindowInput(:W, event)), events); run_frame!(editor))

# Add a commit to `repository` that adds a file of 5000 lines and a small file.
function _git_view_commit_long_files!(repository::String)
    write(joinpath(repository, "long.txt"), join(("long $n\n" for n in 1:5000)))
    write(joinpath(repository, "zz.txt"), "last\n")
    _git_view_commit!(repository, "long files", "2026-01-06T07:08:09+00:00")
    nothing
end

function _git_view_commit!(repository::String, message::String, date::String)
    for arguments in (["add", "-A"], ["commit", "-q", "-m", message])
        run(addenv(`git -C $repository $arguments`, "GIT_CONFIG_GLOBAL" => "/dev/null", "GIT_CONFIG_NOSYSTEM" => "1",
                   "GIT_AUTHOR_NAME" => "Ann Author", "GIT_AUTHOR_EMAIL" => "ann@example.org", "GIT_AUTHOR_DATE" => date,
                   "GIT_COMMITTER_NAME" => "Ann Author", "GIT_COMMITTER_EMAIL" => "ann@example.org",
                   "GIT_COMMITTER_DATE" => date))
    end
    nothing
end

# An editor of `document` in a window of the headless backend, so that its page has
# a size.
function _git_view_editor(document; height::Int = 600, tabs::Bool = false, command_palette::Bool = false,
                          shell::Bool = false)
    backend = HeadlessBackend()
    editor = build_editor(document, NaturalToGraphics(; measure = FixedMeasure(8, 12, 4, 0)); backend,
                          devices = Device[Keyboard(), Mouse(), Display()],
                          window = (; title = "W", width = 900, height), tabs, appearance = false,
                          settings = false, command_palette, shell)
    run_frame!(editor)
    (editor, backend)
end

# Run frames of `editor` until `done()` holds; the frames start the reads of git and
# write their answers.
function _git_view_run_frames_until(editor, done; seconds::Real = 30)
    deadline = time() + seconds
    while time() < deadline
        drain_operations!(editor)
        run_frame!(editor)
        done() && return true
        sleep(0.02)
    end
    false
end

# Each text of the last frame, with its place: (text, x, y).
function _git_view_texts(backend)
    frame = last(rendered_output(backend))
    _git_view_drawn(hasproperty(frame, :windows) ? frame.windows[1].content : frame, 0, 0, Tuple{String,Int,Int}[])
end

function _git_view_drawn(canvas, ox, oy, found)
    x = ox + Int(canvas.x)
    y = oy + Int(canvas.y)
    elements = canvas.elements
    if elements isa ListNode
        # A list builds a node when a walk first reads its link, so the walk follows
        # only the links that the layout read, from the head in both directions.
        for direction in (:next, :prev)
            node = elements
            direction === :prev && (node = _git_view_find_built_link(node, :prev))
            while node !== nothing
                _git_view_drawn_element(node.value, x, y, found)
                node = _git_view_find_built_link(node, direction)
            end
        end
    else
        for element in elements
            _git_view_drawn_element(element isa Cell ? element[] : element, x, y, found)
        end
    end
    found
end

# The neighbour of `node` on the side `direction` when the layout built it, else
# `nothing`.
function _git_view_find_built_link(node::ListNode, direction::Symbol)
    link = getfield(node, direction)
    link isa ReactiveCell && !is_cell_valid(link) && return nothing
    link[]
end

function _git_view_drawn_element(element, x, y, found)
    if element isa GraphicsText
        push!(found, (String(element.text), x + Int(element.x), y + Int(element.y)))
    elseif element isa GraphicsCanvas
        _git_view_drawn(element, x, y, found)
    elseif element isa GraphicsViewport
        _git_view_drawn(element.content, x + Int(element.x) + round(Int, element.transform.e),
                        y + Int(element.y) + round(Int, element.transform.f), found)
    end
    nothing
end
