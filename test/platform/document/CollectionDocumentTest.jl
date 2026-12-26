using ProjecturedPlatform.PrimitiveModule: PrimitiveNumber

# `CollectionModule` — the reactive collection documents. Covers the `CellVector`
# container protocol and the lazy `ListNode` chain (thunks, `take_first`,
# infinite lists). The seam method `child_reference_steps(::CellVector)` that
# base registers onto the kernel's `OperationModule` generic is validated by the
# kernel operation-layer test through the default fieldnames-walk.

# A schema with typed list fields: the native layout holds a plain vector, and the
# cell layout holds the list of the field. A list of a schema holds its family.
@document [M, C] struct TypedListEntry
    label::String
end

@document [M, C] struct TypedListHolder
    names::Vector{String} = String[]
    entries::Vector{TypedListEntry} = TypedListEntry[]
end

# A field that names a kind that is not reactive keeps its plain vector in the cell
# layout, as a scratch buffer does.
@document [M, C] struct BufferHolder
    buffer::MutableCell{Vector{String}}
end

# A field that names the reactive kind holds a list, as a field that names no kind does.
@document struct ReactiveListHolder
    offsets::ReactiveCell{Vector{Int}} = Int[]
end

# A field declared `CollectionDocument` takes a plain vector as the list of it.
@document struct CollectionHolder
    elements::CollectionDocument = CellVector()
end

function test_collection()
@testset "ReactiveCollection" begin

# ── ListNode basics ───────────────────────────────────────────────────────

node1 = ListNode(PrimitiveNumber(10))
@test node1.value.value == 10
@test node1.next === nothing
@test node1.prev === nothing

# ── Lazy ListNode with thunks ────────────────────────────────────────────────

# Helper to create a lazy node with thunk for next direction
function lazy_node(value, next_thunk::Function)
    node = ListNode(value)
    set_cell_computation!(getfield(node, :next), next_thunk)
    node
end

# Helper to force evaluation of next cell
function force_next(ln::ListNode)
    if ln.next isa Function
        ln.next = ln.next()
    end
    ln.next
end

# Create a lazy chain: 1 -> 2 -> 3 -> 4 -> 5
counter = Ref(1)
head = lazy_node(PrimitiveNumber(counter[]), function()
    counter[] += 1
    lazy_node(PrimitiveNumber(counter[]), function()
        counter[] += 1
        lazy_node(PrimitiveNumber(counter[]), function()
            counter[] += 1
            lazy_node(PrimitiveNumber(counter[]), function()
                counter[] += 1
                lazy_node(PrimitiveNumber(counter[]), () -> nothing)
            end)
        end)
    end)
end)

# Test traversal
current = head
@test current.value.value == 1
current = force_next(current)
@test current.value.value == 2
current = force_next(current)
@test current.value.value == 3
current = force_next(current)
@test current.value.value == 4
current = force_next(current)
@test current.value.value == 5

# ── take_first function ─────────────────────────────────────────────────

# Test take_first in :next direction
counter2 = Ref(1)
head2 = lazy_node(PrimitiveNumber(counter2[]), function()
    counter2[] += 1
    lazy_node(PrimitiveNumber(counter2[]), function()
        counter2[] += 1
        lazy_node(PrimitiveNumber(counter2[]), function()
            counter2[] += 1
            lazy_node(PrimitiveNumber(counter2[]), function()
                counter2[] += 1
                lazy_node(PrimitiveNumber(counter2[]), () -> nothing)
            end)
        end)
    end)
end)

result = take_first(head2, 3, :next)
@test length(result) == 3
@test result[1].value == 1
@test result[2].value == 2
@test result[3].value == 3

result5 = take_first(head2, 5, :next)
@test length(result5) == 5
@test result5[1].value == 1
@test result5[5].value == 5

# ── Infinite lazy integers (unidirectional) ───────────────────────────────

# Create infinite lazy integers starting from n
function lazy_integers_from(n)
    lazy_node(PrimitiveNumber(n), () -> lazy_integers_from(n + 1))
end

# Test infinite integers starting from 1
inf_ints = lazy_integers_from(1)
first_10 = take_first(inf_ints, 10, :next)
@test length(first_10) == 10
@test first_10[1].value == 1
@test first_10[2].value == 2
@test first_10[3].value == 3
@test first_10[4].value == 4
@test first_10[5].value == 5
@test first_10[6].value == 6
@test first_10[7].value == 7
@test first_10[8].value == 8
@test first_10[9].value == 9
@test first_10[10].value == 10

# Test infinite integers starting from 100
inf_ints_100 = lazy_integers_from(100)
first_5_from_100 = take_first(inf_ints_100, 5, :next)
@test length(first_5_from_100) == 5
@test first_5_from_100[1].value == 100
@test first_5_from_100[2].value == 101
@test first_5_from_100[3].value == 102
@test first_5_from_100[4].value == 103
@test first_5_from_100[5].value == 104

# ── The count of the links that exist ───────────────────────────────────────

counted = lazy_integers_from(1)
@test count_computed_nodes(counted) == 1
@test counted[5].value == 5                       # reads four links
@test count_computed_nodes(counted) == 5
# The count computes nothing: the `next` of the fifth link is still not run.
fifth = counted.next.next.next.next
@test !is_cell_valid(getfield(fifth, :next))
@test count_computed_nodes(counted) == 5
# A link that holds its neighbour as a value counts too, in either direction:
# the fifth link counts itself and the one link back that it holds.
fifth.prev = counted.next.next.next
@test count_computed_nodes(fifth) == 2

# ── The primes around a number, both ways ───────────────────────────────────

# The primes that the tests expect, found by a test that shares no code with the
# example: no divisor from 2 to the number less one.
is_prime_by_all_divisors(n) = n >= 2 && all(d -> n % d != 0, 2:n-1)
around = make_primes_around(1000)
@test around.value.value == 1009
@test count_computed_nodes(around) == 1
@test around.next.value.value == 1013
@test around.prev.value.value == 997
# A link and the link back meet the same node.
@test around.next.prev === around
@test around.prev.next === around
@test count_computed_nodes(around) == 3
# Twenty links each way are the primes in order, and none is skipped.
forward, back = around, around
for _ in 1:20
    @test all(n -> !is_prime_by_all_divisors(n), forward.value.value+1:forward.next.value.value-1)
    @test all(n -> !is_prime_by_all_divisors(n), back.prev.value.value+1:back.value.value-1)
    forward, back = forward.next, back.prev
end
@test all(is_prime_by_all_divisors, [n.value.value for n in (forward, back)])
@test count_computed_nodes(around) == 41
# The chain ends at 2, whose `prev` is `nothing`.
low = make_primes_around(3)
@test low.value.value == 3
@test low.prev.value.value == 2
@test low.prev.prev === nothing
# A start far away costs the links that are read, and no prefix.
far = make_primes_around(10^12)
@test far.value.value == 1_000_000_000_039
@test far.prev.value.value == 999_999_999_989
@test count_computed_nodes(far) == 2

# ── Bidirectional lazy list (simple test) ───────────────────────────────────

# Note: Bidirectional lazy lists are not fully implemented/tested yet
# The make_lazy_bidirectional_document_example has issues with node chaining
# TODO: Add bidirectional tests once the implementation is fixed

@testset "a list is copied both ways from the node held, and its next is read" begin
    middle = ListNode(PrimitiveNumber(2))
    before = ListNode(PrimitiveNumber(1))
    set_cell_value!(getfield(before, :next), middle)
    set_cell_value!(getfield(middle, :prev), before)
    # The node after the middle one is built when it is read.
    set_cell_computation!(getfield(middle, :next), () -> ListNode(PrimitiveNumber(3)))
    copied = copy_document(middle)
    @test copied !== middle
    @test copied.value.value == 2 && copied.value !== middle.value
    @test copied.next.value.value == 3
    @test copied.next.prev === copied
    @test copied.prev.value.value == 1 && copied.prev !== before
    @test copied.prev.next === copied
    @test copied.next.next === nothing && copied.prev.prev === nothing
end

@testset "a copy of a list without an end ends, and copies a node when it is read" begin
    # Each `next` computes a new node when it is read, so the list has no end. A
    # read takes a millisecond, so a copy that walks the list does not end in the
    # bound below; `stop` then ends that walk at the next node it reads.
    stop = Threads.Atomic{Bool}(false)
    reads = Threads.Atomic{Int}(0)
    function make_endless_node(i)
        node = ListNode(PrimitiveNumber(i))
        set_cell_computation!(getfield(node, :next), () -> begin
            Threads.atomic_add!(reads, 1)
            sleep(0.001)
            stop[] ? nothing : make_endless_node(i + 1)
        end)
        node
    end
    head = make_endless_node(1)
    task = Threads.@spawn copy_document(head)
    finished = timedwait(() -> istaskdone(task), 5.0) === :ok
    finished || (stop[] = true)
    @test finished
    copied = fetch(task)
    @test reads[] == 0
    @test copied.value.value == 1 && copied.value !== head.value
    @test copied.next.next.value.value == 3
    @test copied.next.prev === copied
    @test copied.next.next.prev === copied.next
    @test reads[] == 2
    # A node of the copy, once read, does not follow a change of the original.
    head.next.value.value = 20
    @test copied.next.value.value == 2
end

@testset "a kinded copy of a list copies each node in the kind, and links it back" begin
    # Three nodes, held at the middle one. The node after the middle one is built
    # when `next` is read, and `reads` counts the reads.
    reads = Ref(0)
    function make_three_nodes()
        middle = ListNode(PrimitiveNumber(2))
        before = ListNode(PrimitiveNumber(1))
        set_cell_value!(getfield(before, :next), middle)
        set_cell_value!(getfield(middle, :prev), before)
        set_cell_computation!(getfield(middle, :next), () -> (reads[] += 1; ListNode(PrimitiveNumber(3))))
        middle
    end
    function test_links(copied, middle)
        @test copied.value.value == 2 && copied.value !== middle.value
        @test copied.next.value.value == 3 && copied.next.prev === copied
        @test copied.prev.value.value == 1 && copied.prev.next === copied
        @test copied.next.next === nothing && copied.prev.prev === nothing
    end

    @testset "a reactive copy copies a neighbour when it is read" begin
        middle = make_three_nodes()
        reads[] = 0
        copied = copy_document(ReactiveCell, middle)
        @test reads[] == 0
        @test getfield(copied, :next) isa ReactiveCell
        @test getfield(copied.value, :value) isa ReactiveCell
        test_links(copied, middle)
        @test reads[] == 1
    end

    @testset "a mutable copy copies every node" begin
        middle = make_three_nodes()
        copied = copy_document(MutableCell, middle)
        @test getfield(copied, :next) isa MutableCell
        @test getfield(copied.value, :value) isa MutableCell
        @test getfield(copied.next, :prev) isa MutableCell
        test_links(copied, middle)
    end

    @testset "an immutable copy copies a node with no neighbour, and refuses a chain" begin
        single = copy_document(ImmutableCell, ListNode(PrimitiveNumber(5)))
        @test getfield(single, :value) isa ImmutableCell
        @test single.value.value == 5 && single.next === nothing && single.prev === nothing
        @test_throws DocumentCopyException copy_document(ImmutableCell, make_three_nodes())
    end
end

@testset "a sync of a list shadow walks each way from the node held, and ends" begin
    # Three nodes, held at the middle one.
    function make_linked_nodes()
        before, middle, after = ListNode(PrimitiveNumber(1)), ListNode(PrimitiveNumber(2)), ListNode(PrimitiveNumber(3))
        set_cell_value!(getfield(before, :next), middle)
        set_cell_value!(getfield(middle, :prev), before)
        set_cell_value!(getfield(middle, :next), after)
        set_cell_value!(getfield(after, :prev), middle)
        (before, middle, after)
    end
    # The sync runs in a task, so a walk that does not end fails in five seconds.
    function sync_in_time(shadow, source)
        task = Threads.@spawn sync_document!(shadow, source)
        timedwait(() -> istaskdone(task), 5.0) === :ok || return nothing
        fetch(task)
    end

    @testset "each node of the shadow follows its source, both ways" begin
        for K in (ReactiveCell, MutableCell)
            before, middle, after = make_linked_nodes()
            shadow = copy_document(K, middle)
            shadow_before, shadow_after = shadow.prev, shadow.next
            before.value.value = 10; middle.value.value = 20; after.value.value = 30
            @test sync_in_time(shadow, middle) === shadow
            @test shadow.value.value == 20
            @test shadow.prev === shadow_before && shadow.prev.value.value == 10
            @test shadow.next === shadow_after && shadow.next.value.value == 30
            @test shadow.next.prev === shadow && shadow.prev.next === shadow
        end
    end

    @testset "a node that the source gained is copied, and one it lost is gone" begin
        for K in (ReactiveCell, MutableCell)
            before, middle, after = make_linked_nodes()
            shadow = copy_document(K, middle)
            shadow.prev; shadow.next
            push!(after, PrimitiveNumber(4))
            pushfirst!(before, PrimitiveNumber(0))
            @test sync_in_time(shadow, middle) === shadow
            @test shadow.next.next.value.value == 4 && shadow.next.next.prev === shadow.next
            @test shadow.prev.prev.value.value == 0 && shadow.prev.prev.next === shadow.prev
            middle.next = nothing
            @test sync_in_time(shadow, middle) === shadow
            @test shadow.next === nothing
        end
    end

    @testset "a shadow of a list without an end syncs the nodes that it holds" begin
        reads = Ref(0)
        function make_endless_node(i)
            node = ListNode(PrimitiveNumber(i))
            set_cell_computation!(getfield(node, :next), () -> (reads[] += 1; make_endless_node(i + 1)))
            node
        end
        head = make_endless_node(1)
        shadow = copy_document(ReactiveCell, head)
        @test shadow.next.next.value.value == 3
        @test reads[] == 2
        head.next.value.value = 20
        @test sync_in_time(shadow, head) === shadow
        @test shadow.next.value.value == 20
        @test reads[] == 2
        # A link that was not read copies its node when it is read, and no sooner.
        @test shadow.next.next.next.value.value == 4
    end

    @testset "a list in a document syncs through the walk of the document" begin
        before, middle, after = make_linked_nodes()
        source = CellVector([middle])
        shadow = copy_document(ReactiveCell, source)
        @test shadow[1].next.value.value == 3
        middle.value.value = 20
        @test sync_in_time(shadow, source) === shadow
        @test shadow[1].value.value == 20
    end
end

@testset "a lazy link builds its neighbour when first read, and the neighbour links back" begin
    built = Ref(0)
    node = ListNode(1)
    set_lazy_link!(node, :next, () -> (built[] += 1; ListNode(2)))
    set_lazy_link!(node, :prev, () -> nothing)
    @test built[] == 0
    @test node.next.value == 2
    @test node.next.prev === node
    @test node.next === node.next && built[] == 1
    @test node.prev === nothing
    @test_throws ArgumentError set_lazy_link!(node, :up, () -> nothing)
end

@testset "a mapped list mirrors a list, with the count and the neighbour of each node" begin
    words = make_index_list(4, 2, i -> ("one", "two", "three", "four")[i])
    seen = Tuple{String,Int,Any,Any}[]
    mapped = make_mapped_list(words) do node, k, before, after
        push!(seen, (node.value, k, before === nothing ? nothing : before.value,
                     after === nothing ? nothing : after.value))
        length(node.value)
    end
    @test mapped.value == 3                               # "two", the head of `words`
    @test mapped.next.value == 5 && mapped.next.prev === mapped
    @test mapped.prev.value == 3 && mapped.prev.next === mapped
    @test mapped.next.next.value == 4 && mapped.next.next.next === nothing
    @test mapped.prev.prev === nothing
    @test seen[1] == ("two", 1, nothing, nothing)
    @test ("three", 2, 3, nothing) in seen                # reached from the node before it
    @test ("one", 0, nothing, 3) in seen                  # reached from the node after it
    @test make_mapped_list((node, k, _, _) -> k, words; at = 7).next.value == 8

    @testset "a computed value follows the cells that it reads" begin
        factor = Cell(2)
        doubled = make_mapped_list((node, _, _, _) -> length(node.value) * factor[], words; computed = true)
        @test doubled.value == 6
        factor[] = 3
        @test doubled.value == 9
    end
end

@testset "the kept prints of a list follow an element to its new count" begin
    a, b, c, d = Any["a"], Any["b"], Any["c"], Any["d"]
    list_of(values) = make_index_list(length(values), 1, i -> values[i])
    head = Cell(list_of([a, b, c, d]))
    keep = make_kept_list_prints(() -> head[])
    # The link of the node `k - 1` links after the head, as a view links it: the
    # kept print of its element, or a new print with the count of its link.
    function link!(k)
        node = head[]
        foreach(_ -> (node = node.next), 2:k)
        element = node.value
        kept = take_kept_list_print!(keep, element, k, _ -> true)
        fresh = kept === nothing
        if fresh
            count, linked = make_kept_list_count(keep, element, k)
            kept = record_kept_list_print!(keep, element, KeptListPrint("print of $(element[1])", count, linked))
        end
        note_kept_list_link!(keep, k, node)
        (kept, fresh)
    end
    # The first head: each element prints, with the count of its link.
    start_kept_list_head!(keep, head[])
    first = Dict(element => link!(k)[1] for (k, element) in enumerate([a, b, c, d]))
    @test all(p -> p.count[] == findfirst(==(p.value), ["print of a", "print of b", "print of c", "print of d"]),
              values(first))
    # A new head without b: a, c and d keep their prints, at their new counts.
    head[] = list_of([a, c, d])
    start_kept_list_head!(keep, head[])
    taken = [link!(k) for k in 1:3]
    @test all(t -> !t[2], taken)
    @test [t[1] for t in taken] == [first[a], first[c], first[d]]
    @test [first[x].count[] for x in (a, c, d)] == [1, 2, 3]
    @test haskey(keep.before, b)
    # b waits for one head and then goes.
    head[] = list_of([a, c, d])
    start_kept_list_head!(keep, head[])
    foreach(link!, 1:3)
    @test !haskey(keep.before, b) && !haskey(keep.current, b)
    # An element at two places is kept at neither, and each print takes its link.
    head[] = list_of([a, c, a])
    start_kept_list_head!(keep, head[])
    @test link!(1)[2] && link!(3)[2]
    @test !haskey(keep.current, a)
end

@testset "the kept prints of a list follow a head that moves inside the list" begin
    elements = [Any[k] for k in 1:40]
    old_head = make_index_list(40, 1, i -> elements[i])
    head = Cell(old_head)
    keep = make_kept_list_prints(() -> head[])
    function link!(k)
        node = head[]
        foreach(_ -> (node = node.next), 2:k)
        kept = take_kept_list_print!(keep, node.value, k, _ -> true)
        fresh = kept === nothing
        if fresh
            count, linked = make_kept_list_count(keep, node.value, k)
            kept = record_kept_list_print!(keep, node.value, KeptListPrint(node.value[1], count, linked))
        end
        note_kept_list_link!(keep, k, node)
        (kept, fresh)
    end
    # The view shows the elements 11 to 15, counted from the head.
    start_kept_list_head!(keep, old_head)
    foreach(link!, 11:15)
    @test ProjecturedPlatform.CollectionModule._count_computed_links(old_head, :next) == 14
    # The head moves to the node of element 11, and the view shows the same elements
    # at the counts 1 to 5 from it: each keeps its print, and the walk of the counts
    # reaches the same nodes and builds none past them. The reach holds the head
    # before, so it goes back over the nodes of the elements 1 to 10.
    moved = old_head.next.next.next.next.next.next.next.next.next.next
    head[] = moved
    start_kept_list_head!(keep, moved)
    @test keep.extent == (-9, 5)
    taken = [link!(k) for k in 1:5]
    @test all(t -> !t[2], taken)
    @test [t[1].value for t in taken] == 11:15
    @test ProjecturedPlatform.CollectionModule._count_computed_links(moved, :next) == 4
    # A new list with its head at element 11, which the head before linked at the
    # count 11, is another list: the counts linked under the head before stay as
    # they are.
    head[] = old_head
    start_kept_list_head!(keep, old_head)
    foreach(link!, 11:15)
    other = make_index_list(40, 11, i -> elements[i])
    head[] = other
    start_kept_list_head!(keep, other)
    @test keep.extent == (1, 15)
end

@testset "an index list builds a node when a walk reaches it, and stops at both ends" begin
    built = Int[]
    head = make_index_list(5, 3, i -> (push!(built, i); i * 10))
    @test head.value == 30
    @test built == [3]
    @test count_computed_nodes(head) == 1
    @test head.next.value == 40
    @test head.next.prev === head
    @test head.prev.prev.value == 10
    @test head.prev.prev.prev === nothing
    @test head.next.next.value == 50
    @test head.next.next.next === nothing
    @test sort(built) == [1, 2, 3, 4, 5]

    @testset "the index of a node counts from the head, both ways" begin
        @test find_list_index(head, head) == 1
        @test find_list_index(head, head.next.next) == 3
        @test find_list_index(head, head.prev.prev) == -1
        @test find_list_index(head, make_index_list(5, 3, identity)) === nothing
        @test find_list_index(CellVector(), head) === nothing
    end

    @testset "the head is clamped to the range" begin
        @test make_index_list(5, 9, identity).value == 5
        @test make_index_list(5, 0, identity).value == 1
    end

    @testset "a computed value follows its cell" begin
        factor = Cell(2)
        node = make_index_list(3, 1, i -> () -> i * factor[]; computed = true)
        @test node.next.value == 4
        factor[] = 3
        @test node.next.value == 6
    end
end

end # @testset "ReactiveCollection"

@testset "CellVector protocol" begin

    @testset "CellVector constructs and iterates" begin
        v = CellVector([1, 2, 3])
        @test length(v) == 3
        @test v[1] == 1
        @test v[3] == 3
        @test collect(v) == [1, 2, 3]
    end

    @testset "CellVector push/pop mutates in place" begin
        v = CellVector(Any[])
        push!(v, 10)
        push!(v, 20)
        @test length(v) == 2
        @test v[2] == 20
        pop!(v)
        @test length(v) == 1
    end

    @testset "a function is an element" begin
        # `CellVector(f)` used to call `f` and splat the result: a callback returning a
        # String became a vector of its characters, silently.
        callback() = "I am a callback"
        one = CellVector(callback)
        @test length(one) == 1
        @test one[1] === callback

        # every other way of putting one in agrees
        @test CellVector([callback])[1] === callback
        @test CellVector(1, 2, callback)[3] === callback   # 2-arg is (elements, selection)
        @test last(push!(CellVector([1]), callback)) === callback

        # deriving the element list is what the marker is for
        src = Cell(2)
        derived = CellVector(@computation [10i for i in 1:src[]])
        @test [x for x in derived] == [10, 20]
        src[] = 3
        @test [x for x in derived] == [10, 20, 30]   # re-derives on upstream change
        @test [x for x in CellVector(@computation [1, 2])] == [1, 2]
    end

    @testset "a list in a document copies in a kind by its own method" begin
        # The walk calls the four-argument form for a child. A list of the mutable
        # kind holds plain values, so a `push!` to the copy works.
        copied = copy_document(MutableCell, ListNode(CellVector([1, 2])))
        inner = copied.value
        @test !any(x -> x isa AbstractCell, getfield(inner, :elements)[])
        push!(inner, 3)
        @test collect(inner) == [1, 2, 3]
    end

    # A write of one element goes into the slot cell that is there, so the way
    # back of the write holds the old value and not that cell.
    @testset "the way back of an element overwrite puts back the old value" begin
        operation_module = ProjecturedKernel.OperationModule
        v = CellVector(["a", "b"])
        slot = get_cell_at(v, 2)
        editor = (document = nothing,)
        reference = Reference(RangeReferenceStep(1, 2))
        write = ReplaceReferencedValueOperation(v, reference, "z")
        inverse = operation_module.evaluate_invertible_operation!(editor, write)
        @test collect(v) == ["a", "z"]
        operation_module.evaluate_operation(editor, inverse)
        @test collect(v) == ["a", "b"]
        @test get_cell_at(v, 2) === slot
    end

    @testset "a kinded copy of a native layout holds the list of the field" begin
        native = TypedListHolder(; names = ["a", "b"], entries = [TypedListEntry("x")])
        @test getfield(native, :names) isa Vector{String}
        @test getfield(native, :entries) isa Vector{MTypedListEntry}
        for kind in (ReactiveCell, MutableCell, ImmutableCell)
            copied = copy_document(kind, native)
            @test getfield(copied, :names)[] isa CellVector{String}
            @test collect(copied.names) == ["a", "b"]
            @test getfield(copied, :entries)[] isa CellVector{ATypedListEntry}
            @test only(collect(copied.entries)) isa ACTypedListEntry
            @test only(collect(copied.entries)).label == "x"
        end
    end

    @testset "a native layout takes the list of a cell layout as a vector" begin
        shadow = copy_document(ReactiveCell, TypedListHolder(; names = ["a", "b"]))
        native = TypedListHolder(; names = shadow.names)
        @test getfield(native, :names) isa Vector{String}
        @test getfield(native, :names) == ["a", "b"]
        @test convert(Vector{String}, CellVector(Any["x"])) == ["x"]
    end

    @testset "a field that names a kind that is not reactive holds a plain vector" begin
        buffer = Vector{String}(undef, 2)
        shadow = ACBufferHolder(buffer, nothing)
        @test getfield(shadow, :buffer) isa MutableCell{Vector{String}}
        @test shadow.buffer === buffer
        shadow.buffer = ["a"]
        @test shadow.buffer isa Vector{String}
        @test shadow.buffer == ["a"]
    end

    @testset "a field that names the reactive kind holds a list" begin
        holder = ReactiveListHolder()
        @test holder.offsets isa CellVector{Int}
        holder.offsets = [3, 7]
        @test holder.offsets isa CellVector{Int} && holder.offsets == [3, 7]
    end

    @testset "a plain vector in a field declared CollectionDocument becomes a list" begin
        holder = CollectionHolder(; elements = Any["a", "b"])
        @test holder.elements isa CellVector
        @test collect(holder.elements) == ["a", "b"]
    end

    @testset "a plain vector of parts becomes a list of their documents" begin
        root = CellVector(Any[PrimitiveString("a"), PrimitiveString("b")])
        whole = ReferencedDocument(root, EmptyReference())
        parts = [whole[1], whole[2]]
        @test all(part -> part isa ReferencedDocument, parts)
        list = CellVector(parts)
        @test list[1] === root[1] && list[2] === root[2]
        holder = CollectionHolder(; elements = parts)
        @test holder.elements[1] === root[1] && holder.elements[2] === root[2]
    end

    @testset "a list finds an element by its index" begin
        list = CellVector(["a", "b", "b"])
        @test findfirst(==("b"), list) == 2
        @test findall(==("b"), list) == [2, 3]
        @test collect(keys(list)) == [1, 2, 3]
    end

end # @testset "CellVector protocol"

@testset "a copy of a list keeps the type of its items" begin
    # The type of the items is a parameter of the list, and no cell of `Any` binds it.
    for source in (CellVector{Int}([1, 2]), CellVector(Any[1, 2]), CellVector{Int}(Int[]))
        copy = copy_document(source)
        @test typeof(copy) === typeof(source) && copy !== source
        @test collect(copy) == collect(source)
        @test get_document_schema_type(copy_document(ReactiveCell, source)) == get_document_schema_type(source)
    end
    @test copy_document(CellVector{Int}([1, 2])) isa CellVector{Int}
    # The native layout stays native in a copy, and a copy into cells is a list.
    native = MCellVector{Int}([1, 2], nothing)
    @test copy_document(native) isa MCellVector{Int} && copy_document(native).elements == [1, 2]
    @test copy_document(ReactiveCell, native) isa CellVector{Int}
end

@testset "get answers an element by its index, and the default where the index throws" begin
    plain = CellVector(Any[10, 20, 30])
    @test get(plain, 2, :miss) == 20 && get(plain, 3, :miss) == 30
    @test get(plain, 4, :miss) === :miss && get(plain, 0, :miss) === :miss
    reactive = copy_document(ReactiveCell, CellVector(Any[10, 20]))
    @test get(reactive, 1, :miss) == 10 && get(reactive, 2, :miss) == 20
    @test get(reactive, 3, :miss) === :miss && get(reactive, -1, :miss) === :miss
    @test get(CellVector(Any[]), 1, :miss) === :miss

    head = ListNode(10)
    second = ListNode(20)
    head.next = second
    second.prev = head
    @test get(head, 1, :miss) == 10 && get(head, 2, :miss) == 20
    @test get(head, 3, :miss) === :miss && get(head, 0, :miss) === :miss
    @test get(second, 0, :miss) == 10 && get(second, -1, :miss) === :miss
    @test get(second, 2, :miss) === :miss
    @test get(head, 1, :miss) == head[1] && get(second, 0, :miss) == second[0]
    @test_throws BoundsError head[3]
    @test_throws BoundsError second[-1]
end
end # test_collection
