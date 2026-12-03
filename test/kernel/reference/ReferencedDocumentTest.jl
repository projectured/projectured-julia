"""
`ReferencedDocument` and `DocumentLocator` over a test-local tree of toy documents:
a referenced document acts like its document, every document or collection it
answers holds the reference to its place, and a document that is given one keeps
its document.
"""

using Test
using ProjecturedKernel.ReferenceModule
using ProjecturedKernel.DocumentModule: @document, Document, get_document

@document struct ReferencedLeaf
    name::String
end

# A document with a field of any value, which its constructor and a write fill.
@document struct ReferencedHolder
    content::Any
end

@document struct ReferencedBranch
    name::String
    children::Vector{Any}
end

@document struct ReferencedTable
    entries::Dict{String, Any}
end

# A document that iterates its items and has no index, so a read through a
# referenced document finds each item by its identity.
@document struct ReferencedBag
    items::Vector{Any}
end

Base.iterate(bag::ReferencedBag, state...) = iterate(bag.items, state...)

# A function that takes a part and nothing else.
_take_referenced_part(part::ReferencedDocument; mark = 1) = mark

function _make_referenced_tree()
    ReferencedBranch("root",
        Any[ReferencedLeaf("a", nothing),
            ReferencedBranch("b", Any[ReferencedLeaf("c", nothing)], nothing)],
        nothing)
end

function test_referenced_document()
@testset "ReferencedDocument" begin

    @testset "get wraps the value that the index wraps, and answers the default for a key that is missing" begin
        tree = ReferencedDocument(_make_referenced_tree(), EmptyReference())
        children = tree.children
        @test get(children, 2, :miss) isa ReferencedDocument
        @test get_document(get(children, 2, :miss)) === get_document(children[2])
        @test get(children, 3, :miss) === :miss && get(children, 0, :miss) === :miss
        dict = ReferencedDocument(ReferencedHolder(Dict("a" => ReferencedLeaf("x", nothing))), EmptyReference()).content
        @test get_document(get(dict, "a", :miss)) === get_document(dict["a"])
        @test get(dict, "b", :miss) === :miss
        # A document with no `get` of its own answers the default.
        bag = ReferencedDocument(ReferencedBag(Any[]), EmptyReference())
        @test get(bag, 1, :miss) === :miss
    end

    @testset "a read answers a referenced document or a plain leaf" begin
        root = _make_referenced_tree()
        tree = ReferencedDocument(root, EmptyReference())
        @test get_document(tree) === root
        @test get_document(root) === root
        children = tree.children
        @test children isa ReferencedDocument
        @test get_document(children) === root.children
        first_child = tree.children[1]
        @test first_child isa ReferencedDocument
        @test get_document(first_child) === root.children[1]
        @test evaluate_reference(root, get_reference(first_child)) === root.children[1]
        @test first_child.name == "a"
        @test tree.children[2].children[1].name == "c"
        grandchild = tree.children[2].children[1]
        @test evaluate_reference(root, get_reference(grandchild)) === root.children[2].children[1]
    end

    @testset "iteration answers each element with its reference" begin
        root = _make_referenced_tree()
        tree = ReferencedDocument(root, EmptyReference())
        @test [child.name for child in tree.children] == ["a", "b"]
        @test length(tree.children) == 2
        for (i, child) in enumerate(tree.children)
            @test evaluate_reference(root, get_reference(child)) === root.children[i]
        end
    end

    @testset "a key of a dictionary is a step of the reference" begin
        root = ReferencedTable(Dict{String, Any}("leaf" => ReferencedLeaf("d", nothing)), nothing)
        table = ReferencedDocument(root, EmptyReference())
        leaf = table.entries["leaf"]
        @test leaf isa ReferencedDocument
        @test leaf.name == "d"
        @test evaluate_reference(root, get_reference(leaf)) === root.entries["leaf"]
    end

    @testset "a collection answers its keys, its values and a default" begin
        root = ReferencedTable(Dict{String, Any}("leaf" => ReferencedLeaf("d", nothing)), nothing)
        entries = ReferencedDocument(root, EmptyReference()).entries
        @test haskey(entries, "leaf")
        @test collect(keys(entries)) == ["leaf"]
        @test [value.name for value in values(entries)] == ["d"]
        @test get(entries, "missing", :none) === :none
        leaf = get(entries, "leaf", :none)
        @test evaluate_reference(root, get_reference(leaf)) === root.entries["leaf"]
        children = ReferencedDocument(_make_referenced_tree(), EmptyReference()).children
        @test !isempty(children)
        @test children[end].name == "b"
        @test get(children, 3, :none) === :none
    end

    @testset "every reference a read makes records its types" begin
        root = _make_referenced_tree()
        tree = ReferencedDocument(root, EmptyReference())
        @test is_fully_typed_reference(get_reference(tree.children[2].children[1]))
        @test all(child -> is_fully_typed_reference(get_reference(child)), tree.children)
        leaf = ReferencedDocument(ReferencedTable(Dict{String, Any}("leaf" => ReferencedLeaf("d", nothing)),
                                                  nothing), EmptyReference()).entries["leaf"]
        @test is_fully_typed_reference(get_reference(leaf))
    end

    @testset "a dictionary reads by any key, and iterates its members with references" begin
        numbers = ReferencedDocument(Dict(1 => Any[1], 2 => Any[2]), EmptyReference())
        @test get_document(numbers)[1] == (numbers[1] isa ReferencedDocument ? get_document(numbers[1]) : numbers[1])
        @test get(numbers, 3, :none) === :none
        root = ReferencedTable(Dict{String, Any}("leaf" => ReferencedLeaf("d", nothing)), nothing)
        for (key, value) in ReferencedDocument(root, EmptyReference()).entries
            @test key == "leaf"
            @test evaluate_reference(root, get_reference(value)) === root.entries["leaf"]
        end
    end

    @testset "a value found by its identity gets its own place, or none" begin
        # The collection sits under a document, and the reference names the
        # collection, not the document around it.
        bag = ReferencedBag(Any[Any[1, 2]], nothing)
        item = first(ReferencedDocument(bag, EmptyReference()))
        @test item isa ReferencedDocument
        @test evaluate_reference(bag, get_reference(item)) === bag.items[1]
        # The step of a key that is not a name does not lead back to the value, so
        # the value has no reference.
        numbers = ReferencedDocument(Dict(1 => Any[1]), EmptyReference())
        @test !(numbers[1] isa ReferencedDocument)
    end

    @testset "a write goes to the document, and stores a document, never a referenced one" begin
        root = _make_referenced_tree()
        tree = ReferencedDocument(root, EmptyReference())
        first_child = tree.children[1]
        first_child.name = "A"
        @test root.children[1].name == "A"
        tree.children[1] = tree.children[2].children[1]
        @test root.children[1] isa ReferencedLeaf
        push!(tree.children, tree.children[2])
        @test length(root.children) == 3
        @test root.children[3] isa ReferencedBranch
        deleteat!(tree.children, 3)
        @test length(root.children) == 2
    end

    @testset "a document keeps the document of a referenced value, from its constructor and from a write" begin
        root = _make_referenced_tree()
        first_child = ReferencedDocument(root, EmptyReference()).children[1]
        holder = ReferencedHolder(first_child, nothing)
        @test holder.content === root.children[1]
        holder.content = ReferencedDocument(root, EmptyReference())
        @test holder.content === root
        holder.content = 42
        @test holder.content == 42
        @test ReferencedHolder("plain", nothing).content == "plain"
        # A list field takes the elements of the vector that a referenced read answers.
        branch = ReferencedBranch("copy", ReferencedDocument(root, EmptyReference()).children, nothing)
        @test !(branch.children isa ReferencedDocument) && length(branch.children) == 2
        @test branch.children[1] === root.children[1]
    end

    @testset "the display says what and where" begin
        root = _make_referenced_tree()
        first_child = ReferencedDocument(root, EmptyReference()).children[1]
        shown = repr(first_child)
        @test startswith(shown, "ReferencedDocument{ReferencedLeaf} at .children[1]: ")
        # The display of the REPL has the same header, then the document as the REPL shows it.
        @test startswith(repr(MIME"text/plain"(), first_child), "ReferencedDocument{ReferencedLeaf} at .children[1]: ")
        @test propertynames(first_child) == propertynames(root.children[1])
    end

    @testset "convert answers the document or the reference" begin
        root = _make_referenced_tree()
        first_child = ReferencedDocument(root, EmptyReference()).children[1]
        @test convert(ReferencedLeaf, first_child) === root.children[1]
        @test convert(Reference, first_child) === get_reference(first_child)
        leaves = ReferencedLeaf[]
        push!(leaves, first_child)
        @test only(leaves) === root.children[1]
    end

    @testset "get_parent answers the document that holds a part, past a collection" begin
        root = _make_referenced_tree()
        tree = ReferencedDocument(root, EmptyReference())
        grandchild = tree.children[2].children[1]
        parent = get_parent(root, grandchild)
        @test get_document(parent) === root.children[2]
        @test is_fully_typed_reference(get_reference(parent))
        @test get_document(get_parent(root, get_reference(tree.children[1]))) === root
        @test get_document(get_parent(root, tree.children)) === root
        @test get_parent(root, tree) === nothing
        gone = extend_reference(EmptyReference(), FieldReferenceStep("missing"), FieldReferenceStep("name"))
        @test get_parent(root, gone) === nothing
    end

    @testset "a locator finds its document again, or answers nothing" begin
        root = _make_referenced_tree()
        first_child = ReferencedDocument(root, EmptyReference()).children[1]
        found = find_referenced_document(DocumentLocator(root, get_reference(first_child)))
        @test found isa ReferencedDocument
        @test get_document(found) === root.children[1]
        gone = extend_reference(EmptyReference(), FieldReferenceStep("missing"))
        @test find_referenced_document(DocumentLocator(root, gone)) === nothing
    end

    @testset "a constructor and a write store the documents of the parts in a list" begin
        root = _make_referenced_tree()
        whole = ReferencedDocument(root, EmptyReference())
        a, b = whole.children[1], whole.children[2]
        @test a isa ReferencedDocument && b isa ReferencedDocument
        made = ReferencedBranch("made", [a, b])
        @test made.children[1] === get_document(a) && made.children[2] === get_document(b)
        holder = ReferencedHolder(nothing, nothing)
        holder.content = [a, b]
        @test holder.content[1] === get_document(a) && holder.content[2] === get_document(b)
        # A list with no part is stored as it is.
        plain = Any[get_document(a)]
        holder.content = plain
        @test holder.content === plain
    end

    @testset "a record, a named tuple, is a part, and a document stores the documents of its fields" begin
        records = ReferencedHolder(Any[(number = 1, state = "waiting"), (number = 2, state = "waiting")], nothing)
        whole = ReferencedDocument(records, EmptyReference())
        second = whole.content[2]
        @test second isa ReferencedDocument
        @test get_document(second) === records.content[2]
        @test strip_reference_types(get_reference(second)) == strip_reference_types(@reference(records, content[2]))
        # A field of a record is a leaf.
        @test second.state == "waiting"
        # The write of a field of a record copies the record into its slot, and the
        # other records stay the same objects.
        first_record = records.content[1]
        ProjecturedKernel.OperationModule.evaluate_operation((; document = records),
            ProjecturedKernel.OperationModule.ReplaceReferencedValueOperation(nothing,
                @reference(records, content[2].state), "equal"))
        @test records.content[2] == (number = 2, state = "equal")
        @test records.content[1] === first_record
        # A record that holds a part stores the document of the part.
        root = _make_referenced_tree()
        part = ReferencedDocument(root, EmptyReference()).children[1]
        holder = ReferencedHolder((number = 3, leaf = part), nothing)
        @test holder.content.leaf === root.children[1]
        @test holder.content.number == 3
        # A record with no part is stored as it is.
        plain = (number = 4, state = "equal")
        holder.content = plain
        @test holder.content === plain
    end

    @testset "a plain document has no place, and the error says how to get a part" begin
        leaf = ReferencedLeaf("a", nothing)
        refusal = try get_reference(leaf); "" catch exception; sprint(showerror, exception) end
        @test occursin("A ReferencedLeaf has no place", refusal)
        @test occursin("places = true", refusal)
        hint(call) = try call(); "" catch exception; sprint(showerror, exception) end
        @test occursin("The argument 1 is a plain document, a ReferencedLeaf, and `_take_referenced_part` takes a part there.",
                       hint(() -> _take_referenced_part(leaf)))
        @test occursin("takes a part there", hint(() -> _take_referenced_part(leaf; mark = 2)))
        # An argument that is no document gets no hint.
        @test !occursin("takes a part there", hint(() -> _take_referenced_part(1)))
        @test _take_referenced_part(ReferencedDocument(leaf, EmptyReference())) == 1
    end

    @testset "a walk stops at a locator: a holder of an address holds no document" begin
        root = _make_referenced_tree()
        is_leaf(node) = node isa ReferencedLeaf
        @test length(search_references(ReferencedHolder(root, nothing), is_leaf)) == 2
        @test isempty(search_references(ReferencedHolder(DocumentLocator(root, EmptyReference()), nothing), is_leaf))
    end
end
end # test_referenced_document
