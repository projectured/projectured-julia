# The declared API — what a model may write, and what it may find.
#
# A `ToolSet` that names modules gets those and nothing else, in both directions:
# `execute_julia_code!` resolves their names and no others, and the documentation
# tools offer their names and no others. The two are one list, because a model that
# finds a function it cannot call wastes a round.

using Test
using ProjecturedKernel.ToolModule

# A function documented as a whole and method by method, and one documented only
# by its methods: what a search answers for each.
module ToyDocumented
export toy_shape, toy_size

"""
    toy_shape(x)

The shape of a toy, whatever the toy is. Use it to name a shape.
"""
function toy_shape end

"""
    toy_shape(x::Int)

The shape of a numbered toy.
"""
toy_shape(x::Int) = :square

"""
    toy_shape(x::String)

The shape of a named toy.
"""
toy_shape(x::String) = :round

"""
    toy_size(x::Int)

The size of a numbered toy.
"""
toy_size(x::Int) = x

"""
    toy_size(x::String)

The size of a named toy.

Use it to say how large a toy is.
"""
toy_size(x::String) = length(x)
end

# A module of the kind a caller declares: a few verbs and nothing more. Julia
# allows `module` only at the top level, so the fixture lives here rather than
# inside the testset.
module ToyApi
export toy_verb, toy_count, toy_limit, _toy_inside
"""Answer the word this verb is named after."""
toy_verb() = "toy"
"""Count what it is given."""
toy_count(xs) = length(xs)
"""
    toy_limit

How many toys a box holds. Use it to bound a count.
"""
const toy_limit = 3
"""What the module keeps to itself, although it is exported."""
_toy_inside() = "inside"
end

"""
Toys that an index lists. A second sentence that the index leaves out.
"""
module ToyIndexed
export toy_index_verb, ToyIndexedBox, ToyIndexedCrate
"""
    toy_index_verb(toy)

Index a toy. Then put it back.
"""
toy_index_verb(toy) = toy
struct ToyIndexedBox end
struct ToyIndexedCrate end
end

# A docstring shaped the way this repository writes one: an indented signature
# block, a blank line, then the sentence that says what the thing does. Julia
# strips a docstring's common indentation before storing it, so that block
# arrives flush left — which is what made every entry index its signature and
# nothing else.
module ToyShaped
export toy_arrange
"""
    toy_arrange(window) -> String

Put every pane where the person asked for it.
"""
toy_arrange(window) = "arranged"
end

# A second one, to prove that two declared modules both arrive.
module ToyExtra
export toy_extra
"""A verb from a second declared module."""
toy_extra() = 7
end

# A module that re-exports another's verb: the same binding under two modules,
# which is what a wide declaration is full of.
module ToyEcho
import ..ToyApi: toy_verb
export toy_verb, toy_echo
"""Say the word twice."""
toy_echo() = "toytoy"
end

# A document type as `@document` writes one: the schema, and the names the macro
# writes beside it, one per storage kind. The macro exports them all.
module ToyStorage
export ToyBox, ACToyBox, DCToyBox, ICToyBox, MCToyBox, RCToyBox, AToyBox, MToyBox, Action
"""
    ToyBox(lid)

A box a document holds.
"""
struct ToyBox
    lid::Bool
end
const ACToyBox = ToyBox
const DCToyBox = ToyBox
const ICToyBox = ToyBox
const MCToyBox = ToyBox
const RCToyBox = ToyBox
const AToyBox = ToyBox
# The native layout is a struct of its own, not an alias.
struct MToyBox
    lid::Bool
end
"""A command, whose name opens with the letter of a variant."""
struct Action
    label::String
end
end

# A document type whose bare name is an alias of its native struct: the docstring
# stands on the native struct, as `@document [M, C]` writes it.
module ToyAliased
using ProjecturedKernel.CellModule
using ProjecturedKernel.CellStructModule
using ProjecturedKernel.DocumentModule
using ProjecturedKernel.ReferenceModule: Reference, EmptyReference
export ToyAliasedBox
"""
    ToyAliasedBox(; lid)

A box that a document holds under an alias.
"""
@document [M, C] struct ToyAliasedBox
    lid::Bool = false
end
end

# A module with a verb of its own under a name another module also gives. This
# is the collision a declaration must refuse.
module ToyRival
export toy_verb
"""A different verb under a word another module owns."""
toy_verb(x) = x
end

# The answer of `string(Cell)` where `Cell` resolves. The text of an
# `UndefVarError` for `Cell` also holds the name, so the answer must hold no error.
_is_cell_name_answer(answer) =
    occursin("Cell", answer) && !occursin("UndefVarError", answer)

# A module with a value of its own under a word the model looks the API up with.
module ToyLookalike
export search_api
"""A search of toys only."""
search_api(query) = "toys"
end

# A module whose docstrings offer two of its names with the mark. The mark on the
# docstring of one method offers nothing, because a model reads the docstring of
# the generic function.
module ToyMarked
export toy_offered, toy_hidden, toy_on_method, ToyOffered
"""
    toy_offered(x)

A verb that a model may write.

Use it to answer what it is given.

# Example

    toy_offered(1)

See also `ToyOffered`.

For the assistant.
"""
function toy_offered end
toy_offered(x) = x
"""A verb that no docstring offers."""
toy_hidden() = 1
"""
    toy_on_method(x)

The generic function, with no mark.
"""
function toy_on_method end
"""
    toy_on_method(x::Int)

A method whose docstring has the mark.

For the assistant.
"""
toy_on_method(x::Int) = x
"""
    ToyOffered

A type that a model may write.

Use it to make a toy.

# Example

    ToyOffered()

See also `toy_offered`.

For the assistant.
"""
struct ToyOffered end
"""
    ToyFamily

The root of a family of types: its mark offers each member.

Use it to ask whether a value is a toy of the family.

# Example

    ToyMember() isa ToyFamily

See also `ToyMember`.

For the assistant.
"""
abstract type ToyFamily end
struct ToyMember <: ToyFamily end
struct ToyLeftOut <: ToyFamily end
export ToyFamily, ToyMember, ToyLeftOut
# A `@document` layout family keeps its docstring on a layout, such as `ACToyLayout`,
# and the mark there offers the name of the family.
struct ToyLayout end
"""
    ToyLayout

A family of layouts that a model writes by its family name.

Use it to make a toy of the family.

# Example

    ToyLayout()

See also `ToyOffered`.

For the assistant.
"""
struct ACToyLayout end
export ToyLayout, ACToyLayout
end

# A value whose `show` takes a keyword, as the `show` of a data frame takes
# `allrows`.
module ToyShown
export ToyLoud
"""A value that shows itself loud or quiet."""
struct ToyLoud end
Base.show(io::IO, ::ToyLoud; loud::Bool = false) = print(io, loud ? "LOUD" : "quiet")
end

# Two verbs whose names share words: the longer one says them more often.
module ToySpelled
export find_toy_pane, find_toy_pane_reference
"""Find the toy pane."""
find_toy_pane() = 1
"""Find the reference of the toy pane: the toy pane, the pane of the toy, any toy pane."""
find_toy_pane_reference() = 2
end

function test_declared_api()
@testset "Declared API" begin

    @testset "an empty declaration is the whole surface" begin
        set = ToolSet()
        @test isempty(set.api)
        # `Cell` is a kernel name, so it resolves through the default gathering.
        @test _is_cell_name_answer(execute_julia_code!(set, nothing, "string(Cell)"))
    end

    @testset "a call with no code answers that, rather than answering nothing" begin
        # Empty source evaluates to nothing and prints nothing. A model reads an
        # empty answer as a broken tool rather than as its own mistake, so the
        # tool says that no code was given.
        set = ToolSet()
        for blank in ("", "\n", "   \n  ")
            answer = execute_julia_code!(set, nothing, blank)
            @test occursin("No code was given", answer)
            @test occursin("`code`", answer)
        end
        # And a real call still runs.
        @test strip(execute_julia_code!(set, nothing, "1 + 1")) == "2"
        # A tool call that leaves out the argument gets the same answer.
        register_default_tools!(set)
        answer = call_tool(set, "execute_julia_code"; args = Dict{String,Any}(),
                           target = nothing)
        @test occursin("No code was given", answer)
    end

    @testset "a function answers one docstring: its generic one, else the one written for use" begin
        shape = ToolModule._binding_doc(ToyDocumented, :toy_shape)
        @test occursin("whatever the toy is", shape)
        @test !occursin("numbered", shape) && !occursin("named toy", shape)
        @test occursin("2 methods have docstrings of their own", shape)
        size = ToolModule._binding_doc(ToyDocumented, :toy_size)
        @test occursin("how large a toy is", size)
        @test occursin("1 method has a docstring of its own", size)
        # A type of an argument reads the docstring of that method.
        api = ToolModule._api_entries(Module[ToyDocumented])
        @test occursin("numbered toy", read_function_documentation("ToyDocumented", "toy_shape", "Int"; api))
        @test occursin("named toy", read_function_documentation("ToyDocumented", "toy_shape", "String"; api))
    end

    @testset "a document type whose name is an alias shows the docstring of its native struct" begin
        @test nameof(ToyAliased.ToyAliasedBox) !== :ToyAliasedBox
        doc = ToolModule._binding_doc(ToyAliased, :ToyAliasedBox)
        @test !isempty(doc)
        set = ToolSet(; api = Module[ToyAliased])
        entry = only(filter(entry -> entry.kind == "type", ToolModule._get_api_entries(set.search_index, set.api)))
        @test entry.qualname == "ToyAliased.ToyAliasedBox"
        @test entry.signature == "ToyAliasedBox(; lid)"
        @test entry.summary == "A box that a document holds under an alias."
    end

    @testset "a function's documentation is reachable as a tool" begin
        # `search_api` answers a `read_function_documentation(…)` call for every
        # function it finds, and a module or a type has a resource:// URI. A
        # function has none, so without this tool the only way to a docstring is
        # to write Julia — and a model told to "call read_function_documentation"
        # looks for a tool of that name, finds none, and sends an empty call.
        set = ToolSet(; api = Module[ToyApi])
        register_default_tools!(set)
        tool = only([t for t in set.tools if t.name == "read_function_documentation"])
        answer = tool.handler(nothing, Dict("module_name" => "ToyApi",
                                            "function_name" => "toy_verb"))
        @test occursin("Answer the word this verb is named after", answer)
    end

    # A model looks for a verb by what it does, and the words for that are in the
    # description. Scored on the signature alone, `search_api` could answer a name
    # and never a sentence: `show_layout`'s docstring said "Which panes are open"
    # and a search for "panes" answered nothing at all.
    @testset "a verb is found by its description, not only by its name" begin
        set = ToolSet(; api = Module[ToyShaped])
        register_default_tools!(set)
        search = only([t for t in set.tools if t.name == "search_api"])

        # Each of these words is in the description and nowhere else — not in the
        # verb's name, not in its module's, not in its signature.
        for word in ("pane", "person", "asked")
            @test occursin("toy_arrange", search.handler(nothing, Dict("query" => word)))
        end

        # What a hit SHOWS is still the signature. The prompt promises one, and a
        # model calls a verb off it without reading the documentation.
        @test occursin("toy_arrange(window) -> String",
                       search.handler(nothing, Dict("query" => "toy_arrange")))
    end

    # A lookup is a search for the name and a read of its documentation. A search
    # with one clear hit answers both in one call.
    @testset "a search answers in one round what took two" begin
        set = ToolSet(; api = Module[ToyShaped])
        register_default_tools!(set)
        search = only([t for t in set.tools if t.name == "search_api"])
        ask(query) = search.handler(nothing, Dict("query" => query))

        # One clear hit answers the WHOLE documentation, not the signature and a
        # locator to call next round.
        answer = ask("toy_arrange")
        @test occursin("the one API match", answer)
        @test occursin("toy_arrange(window) -> String", answer)
        # A sentence that stands below the signature is in the answer.
        @test occursin("person", answer)
        # And it does not ask for another round.
        @test !occursin("Read one in full", answer)

        # A query that matches several still lists them, one line each.
        many = ask("toy")
        @test occursin("API matches for", many)
        @test !occursin("the one API match", many)

        # A plural is the same question as its singular. The verb is named
        # `toy_arrange` and the docstring says "panes"; both spellings find it.
        @test occursin("toy_arrange", ask("pane"))
        @test occursin("toy_arrange", ask("panes"))

        # **A stem may not claim a name.** A query scores against a NAME exactly
        # as it was written, and against the prose in any of its forms. Let a
        # stem claim a name and every verb holding the stem as a substring
        # arrives first: measured, "stop runs" answered
        # `run_simulations_in_conversation` before `stop_simulations`, because
        # `run` is inside almost every verb of that module.
        both = ToolSet(; api = Any[ToyApi, ToyShaped])
        register_default_tools!(both)
        wider = only([t for t in both.tools if t.name == "search_api"])
        ask_both(query) = wider.handler(nothing, Dict("query" => query))

        # `toy_count` is the one named for counting, whatever the prose says.
        counted = ask_both("count toy")
        @test occursin("toy_count", first(l for l in split(counted, "\n")
                                          if startswith(l, "- `")))

        # **A hit shows the name a caller writes.** A declared name arrives
        # unqualified, so a hit that led with `Module.name` invited a caller to
        # copy that shape and guess the module — measured, one did, and lost the
        # turn to an `UndefVarError`. The module is context, after the name.
        @test occursin("`toy_count` — function in ToyApi", counted)
        @test !occursin("`ToyApi.toy_count`", counted)

        # A miss says what there IS, in the round that asked.
        missed = ask("xyzzy")
        @test occursin("No API matches", missed)
        @test occursin("What you may write", missed)
        @test occursin("toy_arrange", missed)
    end

    @testset "a declared module is what resolves" begin
        set = ToolSet(; api = Module[ToyApi])
        @test execute_julia_code!(set, nothing, "toy_verb()") |> strip == "\"toy\""
        @test strip(execute_julia_code!(set, nothing, "toy_count([1, 2, 3])")) == "3"
    end

    # ── A declaration of names ───────────────────────────────────────────────
    #
    # A module is the shorthand for all of its exports. A `module => names` pair
    # is what a surface wants when a module has eighty-six exported names and a
    # verb wants eight of them, and it is what lets a name arrive unqualified
    # with no module re-exporting a name it does not own.
    @testset "a pair gives the names it lists, and no others" begin
        set = ToolSet(; api = [ToyApi => (:toy_verb,)])
        @test strip(execute_julia_code!(set, nothing, "toy_verb()")) == "\"toy\""

        # `toy_count` is exported by the same module, and the declaration left it
        # out, so it is not a name this model may write.
        answer = execute_julia_code!(set, nothing, "toy_count([1, 2])")
        @test occursin("UndefVarError", answer)
        @test occursin("toy_count", answer)
    end

    # A model told which modules it has lists one of them before it writes. The
    # listing verbs are in scope with the declaration applied, so the module is
    # found, and what they list is what the code can call.
    @testset "a declared module can be listed, and lists what it gives" begin
        set = ToolSet(; api = [ToyApi => (:toy_verb,)])
        functions = execute_julia_code!(set, nothing, "list_functions(\"ToyApi\")")
        @test !occursin("not found", functions)
        @test occursin("toy_verb", functions)
        @test !occursin("toy_count", functions)
        @test !occursin("not found", execute_julia_code!(set, nothing, "list_types(\"ToyApi\")"))
        @test occursin("ToyApi", execute_julia_code!(set, nothing, "list_modules()"))
        # A module the declaration does not name is not found, as its names do not resolve.
        @test occursin("not found", execute_julia_code!(set, nothing, "list_functions(\"ToolModule\")"))
    end

    # The module's own name stays bound, and that is deliberate. The harm a wide
    # declaration does is to DISCOVERY — a search that answers thirty generated
    # schema variants instead of the verb — and narrowing the index is what fixes
    # that. Reachability is not the measure: a declaration is a focus mechanism
    # and not a security boundary, which is what `ToolSet` already says of itself.
    @testset "a narrowed module keeps its own name" begin
        set = ToolSet(; api = [ToyApi => (:toy_verb,)])
        @test strip(execute_julia_code!(set, nothing, "ToyApi.toy_count([1, 2])")) == "2"
    end

    # Two packages own the same common word often enough that a surface would
    # have to drop one of them. A rename is a declaration, not a wrapper: the
    # owning module is untouched and there is one function, not two.
    @testset "a declared name can be given another name" begin
        set = ToolSet(; api = [ToyApi => (:toy_verb => :say_toy, :toy_count)])

        # The model writes the name it was given.
        @test strip(execute_julia_code!(set, nothing, "say_toy()")) == "\"toy\""
        # And the one that was not renamed is itself.
        @test strip(execute_julia_code!(set, nothing, "toy_count([1, 2])")) == "2"
        # The module's own word is not what this model writes.
        @test occursin("UndefVarError", execute_julia_code!(set, nothing, "toy_verb()"))

        # It is findable and readable under the new name, and its documentation
        # is still its own.
        register_default_tools!(set)
        search = only([t for t in set.tools if t.name == "search_api"])
        @test occursin("say_toy", search.handler(nothing, Dict("query" => "say_toy")))
        reader = only([t for t in set.tools if t.name == "read_function_documentation"])
        answer = reader.handler(nothing, Dict("module_name" => "ToyApi",
                                              "function_name" => "say_toy"))
        @test !occursin("not found", answer)
        @test !occursin("not one of the names", answer)

        # The refusal reads the module's own name, so a rename of a name that is
        # not there is still refused.
        message = try
            declare_api!(ToolSet(), [ToyApi => (:toy_missing => :anything,)])
            ""
        catch error
            sprint(showerror, error)
        end
        @test occursin("toy_missing", message)
    end

    # Half of what a turn spends is finding out what it may call. The signature
    # lines are what a search hit shows anyway, so a prompt that carries them
    # spends no round on the lookup.
    @testset "the declaration renders as the lines a prompt carries" begin
        text = describe_api(Any[ToyApi => (:toy_verb => :say_toy, :toy_count)]; signatures = true)
        @test occursin("ToyApi", text)
        # The name the MODEL writes, with its signature on one line.
        @test occursin("say_toy", text)
        @test !occursin("toy_verb", text)
        @test occursin("toy_count", text)
        # One line each, and no prose: the paragraph under the signature stays
        # where it is, one `read_function_documentation` away.
        @test length(split(text, "\n")) == 3

        # A name the declaration left out is not in it either.
        @test !occursin("toy_count", describe_api(Any[ToyApi => (:toy_verb,)]))
    end

    # The index of a window: each part is a switch, and a preset sets the parts
    # that a caller does not set.
    @testset "the index has a part for each kind of line, and two presets" begin
        api = Any[ToyIndexed => (:toy_index_verb, :ToyIndexedBox, :ToyIndexedCrate), ToyApi => (:toy_count,)]
        full = describe_api(api)
        @test split(full, "\n") == ["ToyIndexed — Toys that an index lists.",
                                     "  toy_index_verb",
                                     "  types: ToyIndexedBox, ToyIndexedCrate",
                                     "ToyApi",
                                     "  toy_count"]
        @test describe_api(api; preset = :compact) ==
              "ToyIndexed: toy_index_verb (2 types)\nToyApi: toy_count"
        @test describe_api(api; preset = :compact, types = :names) ==
              "ToyIndexed: toy_index_verb; types: ToyIndexedBox, ToyIndexedCrate\nToyApi: toy_count"
        @test occursin("  toy_index_verb — Index a toy.", describe_api(api; function_sentences = true))
        @test describe_api(api; preset = :compact, function_names = false, types = :none) == ""
        # Two entries of one module are one group.
        @test describe_api(Any[ToyApi => (:toy_count,), ToyApi => (:toy_verb,)]; preset = :compact) ==
              "ToyApi: toy_count, toy_verb"
        @test_throws ArgumentError describe_api(api; preset = :small)
        @test_throws ArgumentError describe_api(api; types = :all)
    end

    @testset "a name its module does not have is refused" begin
        set = ToolSet()
        message = try
            declare_api!(set, [ToyApi => (:toy_verb, :toy_missing)])
            ""
        catch error
            sprint(showerror, error)
        end
        @test occursin("ToyApi", message)
        @test occursin("toy_missing", message)
        @test isempty(set.api)
    end

    @testset "a generated schema variant is not a hit" begin
        set = register_default_tools!(ToolSet(; api = Module[ToyStorage]))
        entries = ProjecturedKernel.ToolModule._get_api_entries(set.search_index, set.api)
        types = [entry.qualname for entry in entries if entry.kind == "type"]
        # The schema is a hit; the six names the macro writes beside it are not.
        @test "ToyStorage.ToyBox" in types
        @test !any(name -> occursin("ToyBox", name) && name != "ToyStorage.ToyBox", types)
        # A name that merely starts with the letter of a variant stays.
        @test "ToyStorage.Action" in types
        # A variant is no resource either, and the model may still write it.
        @test !any(resource -> occursin("ToyBox", resource.uri) &&
                               !endswith(resource.uri, "/ToyBox"), list_resources(set))
        @test occursin("ToyStorage.ToyBox",
                       execute_julia_code!(set, nothing, "string(DCToyBox)"))
    end

    @testset "the module catalogue names each module once, with its declared types" begin
        set = register_default_tools!(ToolSet(; api = [ToyStorage => (:ToyBox, :MToyBox),
                                                       ToyStorage => (:Action,)]))
        listed = read_resource(set, "resource://modules")
        @test count("**ToyStorage**", listed) == 1
        # The two declared types, and not the schema variant that the first
        # entry also names.
        @test occursin("Types: Action, ToyBox\n", listed * "\n")
        @test !occursin("MToyBox", listed)
    end

    @testset "a name two modules re-export is one hit, and one binding" begin
        set = register_default_tools!(ToolSet())
        declare_api!(set, [ToyApi, ToyEcho])
        entries = ProjecturedKernel.ToolModule._get_api_entries(set.search_index, set.api)
        # One binding is one hit, although two modules give the word.
        @test count(entry -> endswith(entry.qualname, ".toy_verb"), entries) == 1
        @test count(entry -> endswith(entry.qualname, ".toy_echo"), entries) == 1
        @test strip(execute_julia_code!(set, nothing, "toy_verb()")) == "\"toy\""
        @test strip(execute_julia_code!(set, nothing, "toy_echo()")) == "\"toytoy\""
    end

    @testset "two entries that give one name are refused" begin
        set = ToolSet()
        message = try
            declare_api!(set, [ToyApi, ToyRival])
            ""
        catch error
            sprint(showerror, error)
        end
        @test occursin("toy_verb", message)
        @test occursin("ToyApi", message)
        @test occursin("ToyRival", message)
        # Nothing was declared by the refusal.
        @test isempty(set.api)
    end

    # A wide declaration names the tool module too, which exports the helpers.
    @testset "a declared module that exports the helpers builds, and the helpers keep the declaration" begin
        set = register_default_tools!(ToolSet())
        declare_api!(set, [ToyApi, ToolModule])
        @test strip(execute_julia_code!(set, nothing, "toy_verb()")) == "\"toy\""
        listed = execute_julia_code!(set, nothing, "list_modules()")
        @test occursin("ToyApi", listed)
        @test occursin("ToolModule", listed)
        # The whole surface would list the cell module as well.
        @test !occursin("CellModule", listed)
    end

    @testset "another value under a helper name is refused, and arrives under its own" begin
        set = ToolSet()
        message = try
            declare_api!(set, [ToyApi, ToyLookalike])
            ""
        catch error
            sprint(showerror, error)
        end
        @test occursin("search_api", message)
        @test occursin("ToyLookalike", message)
        @test isempty(set.api)
        declare_api!(set, [ToyApi, ToyLookalike => (:search_api => :search_toys,)])
        @test strip(execute_julia_code!(set, nothing, "search_toys(1)")) == "\"toys\""
        @test occursin("toy_verb", execute_julia_code!(set, nothing, "search_api(\"toy\")"))
    end

    # What is discoverable is what is callable, and a pair narrows both halves.
    @testset "a name the declaration left out is not discoverable either" begin
        set = ToolSet(; api = [ToyApi => (:toy_verb,)])
        register_default_tools!(set)
        search = only([t for t in set.tools if t.name == "search_api"])
        read = only([t for t in set.tools if t.name == "read_function_documentation"])

        found = search.handler(nothing, Dict("query" => "toy"))
        @test occursin("toy_verb", found)
        @test !occursin("toy_count", found)

        @test occursin("Count what it is given",
                       read.handler(nothing, Dict("module_name" => "ToyApi",
                                                  "function_name" => "toy_verb"))) == false
        refused = read.handler(nothing, Dict("module_name" => "ToyApi",
                                             "function_name" => "toy_count"))
        @test occursin("not one of the names you may write", refused)
    end

    # "The functions of ToyApi" is false of a declaration that took one of them,
    # so the description counts the names instead of naming their module.
    @testset "the description does not claim a whole module it did not take" begin
        whole = ToolSet(; api = Module[ToyApi])
        register_default_tools!(whole)
        @test occursin("The functions of ToyApi are in scope",
                       only([t for t in whole.tools if t.name == "execute_julia_code"]).description)

        narrow = ToolSet(; api = [ToyApi => (:toy_verb,)])
        register_default_tools!(narrow)
        text = only([t for t in narrow.tools if t.name == "execute_julia_code"]).description
        @test !occursin("The functions of ToyApi", text)
        @test occursin("1 names this editor declares", text)
    end

    # A model that finds an object again in every call spends a round on each, so
    # both descriptions tell it to keep what it found in numbered variables.
    @testset "the description tells the model to keep objects in numbered variables" begin
        for set in (ToolSet(), ToolSet(; api = Module[ToyApi]))
            register_default_tools!(set)
            text = only([t for t in set.tools if t.name == "execute_julia_code"]).description
            @test occursin("still there in every later call", text)
            @test occursin("`rows_2`, and do not overwrite the first", text)
            @test occursin("as the Julia REPL shows it", text)
            @test occursin("not by a direct write", text)
        end
        whole = ToolSet()
        register_default_tools!(whole)
        @test occursin("evaluate_operation(editor, operation)",
                       only([t for t in whole.tools if t.name == "execute_julia_code"]).description)
        narrow = ToolSet(; api = Module[ToyApi])
        register_default_tools!(narrow)
        text = only([t for t in narrow.tools if t.name == "execute_julia_code"]).description
        @test !occursin("replace_referenced_value!", text)
        @test !occursin("insert_elements!", text)
        @test !occursin("evaluate_operation", text)
    end

    @testset "a name outside the declaration fails in the round that used it" begin
        set = ToolSet(; api = Module[ToyApi])
        answer = execute_julia_code!(set, nothing, "Cell(1)")
        @test occursin("UndefVarError", answer)
        @test occursin("Cell", answer)
    end

    # The declaration opens as much as it narrows. The default gathering collects
    # modules by PACKAGE name, so a module in a package not called `Projectured…`
    # — every module of every other repository — is unreachable until a `ToolSet`
    # names it. This fixture cannot show that half: it lives inside
    # `ProjecturedKernelTest`, which the default gathering does reach. What it can
    # show is the narrowing, and that a declaration is what carries a module in.
    @testset "the declaration decides, in both directions" begin
        wide = ToolSet()
        narrow = ToolSet(; api = Module[ToyApi])
        @test _is_cell_name_answer(execute_julia_code!(wide, nothing, "string(Cell)"))
        @test occursin("UndefVarError", execute_julia_code!(narrow, nothing, "string(Cell)"))
        @test strip(execute_julia_code!(narrow, nothing, "toy_verb()")) == "\"toy\""
    end

    @testset "two declared modules both arrive" begin
        set = ToolSet(; api = Module[ToyApi, ToyExtra])
        @test strip(execute_julia_code!(set, nothing, "toy_verb()")) == "\"toy\""
        @test strip(execute_julia_code!(set, nothing, "string(toy_extra())")) == "\"7\""
    end

    @testset "state still survives between calls" begin
        set = ToolSet(; api = Module[ToyApi])
        execute_julia_code!(set, nothing, "kept = toy_count([1, 2])")
        @test strip(execute_julia_code!(set, nothing, "string(kept)")) == "\"2\""
    end

    @testset "the target is still bound as editor" begin
        set = ToolSet(; api = Module[ToyApi])
        @test strip(execute_julia_code!(set, (name = "a",), "editor.name")) == "\"a\""
    end

    # Both directions of the invariant. Every name the tools offer resolves, and
    # nothing else does.
    @testset "what is discoverable is what is callable" begin
        set = ToolSet(; api = Module[ToyApi])
        found = search_api("toy"; api = set.api)
        @test occursin("toy_verb", found)
        @test occursin("toy_count", found)
        # A name of the wider surface is not offered. The answer echoes the query,
        # so the assertion is that nothing was found, not that the word is absent.
        @test occursin("No API matches", search_api("CellVector"; api = set.api))
        # And every name that IS offered resolves in the scratch module.
        for verb in ("toy_verb", "toy_count")
            @test !occursin("UndefVarError",
                            execute_julia_code!(set, nothing, "string(" * verb * ")"))
        end
    end

    @testset "a declared constant is found, and read where its hit points" begin
        set = register_default_tools!(ToolSet(; api = Module[ToyApi]))
        hits = search_api("bound a count"; api = set.api)
        @test occursin("`toy_limit` — value in ToyApi", hits)
        # A name that opens with an underscore is the module's own business.
        @test !occursin("_toy_inside", search_api("toy"; api = set.api, detail = "names"))
        @test occursin("How many toys a box holds.", hits)
        @test occursin("bound a count", read_resource(set, "resource://value/ToyApi/toy_limit"))
        @test startswith(read_resource(set, "resource://value/ToyApi/nothing_here"), "Value 'nothing_here' is not")
        @test strip(execute_julia_code!(set, nothing, "toy_limit + 1")) == "4"
    end

    @testset "a name read under the wrong module is pointed to its own" begin
        # A model guesses the module of a verb it found, and guesses wrong; the
        # answer says where the name is and the URI that reads it there.
        set = register_default_tools!(ToolSet(; api = Module[ToyApi, ToyExtra]))
        @test read_resource(set, "resource://function/ToyExtra/toy_verb") ==
              "Function 'toy_verb' is not in module 'ToyExtra'. It is declared in 'ToyApi': " *
              "read `resource://function/ToyApi/toy_verb`."
        @test read_resource(set, "resource://value/ToyExtra/toy_limit") ==
              "Value 'toy_limit' is not in module 'ToyExtra'. It is declared in 'ToyApi': " *
              "read `resource://value/ToyApi/toy_limit`."
        @test startswith(read_resource(set, "resource://function/ToyExtra/nothing_here"),
                         "Function 'nothing_here' is not one of the names you may write.")
    end

    # The resources a declared set publishes are its own modules AND the guides.
    #
    # `search_guides` prints `resource://guide/…` for every hit it finds, so
    # `read_resource` must resolve each one for a declared set too. And an
    # application gives guides of its own with `get_guide_root`: prose
    # about the window a declared surface belongs to, which is the documentation
    # such a surface most wants.
    #
    # A declaration narrows the NAMES a model may write. It is not a reason to
    # withhold the prose about how to write them.
    @testset "the resources are the declared modules and the guides" begin
        set = register_default_tools!(ToolSet(; api = Module[ToyApi]))
        uris = [r.uri for r in list_resources(set)]
        @test "resource://module/ToyApi" in uris
        @test "resource://modules" in uris
        @test occursin("ToyApi", read_resource(set, "resource://modules"))
        @test occursin("Answer the word", read_resource(set, "resource://module/ToyApi")) ||
              occursin("ToyApi", read_resource(set, "resource://module/ToyApi"))

        # Every guide a search can name, a read can fetch.
        guides = [u for u in uris if startswith(u, "resource://guide/")]
        @test !isempty(guides)
        @test !occursin("not found", read_resource(set, first(guides)))

        wide = register_default_tools!(ToolSet())
        wide_uris = [r.uri for r in list_resources(wide)]
        @test any(u -> startswith(u, "resource://guide"), wide_uris)
    end

    @testset "a guide root that an application gives is read" begin
        directory = mktempdir()
        write(joinpath(directory, "toy-guide.md"),
              "# Toy guide\n\n> **Kind:** procedure · **For:** user · **Status:** current\n\n" *
              "A toy box keeps its zephyrquartz lid shut.\n")
        @eval ProjecturedKernel.ToolModule.get_guide_root(::Val{:toyroot}) = ($directory, "toyroot/")
        try
            @test occursin("zephyrquartz", Base.invokelatest(read_guide, "toyroot/toy-guide"))
            set = Base.invokelatest(register_default_tools!, ToolSet(; api = Module[ToyApi]))
            @test occursin("zephyrquartz",
                           Base.invokelatest(read_resource, set, "resource://guide/toyroot/toy-guide"))
            @test occursin("resource://guide/toyroot/toy-guide#toy-guide",
                           Base.invokelatest(search_guides, "zephyrquartz"))
        finally
            foreach(Base.delete_method, methods(get_guide_root, Tuple{Val{:toyroot}}))
        end
        @test :toyroot ∉ collect_method_keys(get_guide_root)
    end

    # The description the model reads names the modules it may call, so it is not
    # sent to read five guides about a surface it does not have.
    @testset "the tool description follows the declaration" begin
        set = register_default_tools!(ToolSet(; api = Module[ToyApi]))
        tool = only(t for t in list_tools(set) if t.name == "execute_julia_code")
        @test occursin("ToyApi", tool.description)
        @test !occursin("resource://guide/getting-started", tool.description)

        wide = only(t for t in list_tools(register_default_tools!(ToolSet()))
                    if t.name == "execute_julia_code")
        @test occursin("Projectured", wide.description)
    end

    # A declaration that arrives after the namespace was built must still take
    # effect, so it drops the namespace.
    @testset "declaring after the first evaluation still takes effect" begin
        set = ToolSet()
        @test _is_cell_name_answer(execute_julia_code!(set, nothing, "string(Cell)"))
        declare_api!(set, Module[ToyApi])
        @test occursin("UndefVarError", execute_julia_code!(set, nothing, "string(Cell)"))
        @test strip(execute_julia_code!(set, nothing, "toy_verb()")) == "\"toy\""
        declare_api!(set, Module[])
        @test _is_cell_name_answer(execute_julia_code!(set, nothing, "string(Cell)"))
    end

    # How to look is always in scope, and it looks only at what was declared.
    @testset "the model can look things up from the code it writes" begin
        set = ToolSet(; api = Module[ToyApi])
        found = execute_julia_code!(set, nothing, "search_api(\"toy\")")
        @test occursin("toy_verb", found)
        doc = execute_julia_code!(set, nothing,
                                  "read_function_documentation(\"ToyApi\", \"toy_verb\")")
        @test occursin("Answer the word", doc)
        # It cannot widen its own view: the declaration is applied for it.
        @test occursin("No API matches", execute_julia_code!(set, nothing, "search_api(\"Cell\")"))
    end

    @testset "a docstring is the interface, and it is readable" begin
        set = ToolSet(; api = Module[ToyApi])
        doc = read_function_documentation("ToyApi", "toy_verb"; api = set.api)
        @test occursin("Answer the word", doc)
    end

    # A tool of the same name replaces the one that is there, so a registration
    # that runs again refreshes the tool and does not add a second one.
    @testset "a tool registered under a name that is there replaces it" begin
        set = ToolSet()
        register_tool!(set, Tool("toy_tool";
                                 description = "the first",
                                 parameters = NamedTuple[],
                                 handler = (target, arguments) -> "first"))
        register_tool!(set, Tool("toy_tool";
                                 description = "the second",
                                 parameters = NamedTuple[],
                                 handler = (target, arguments) -> "second"))
        @test count(tool -> tool.name == "toy_tool", list_tools(set)) == 1
        @test find_tool(set, "toy_tool").description == "the second"
        @test call_tool(set, "toy_tool"; args = Dict{String,Any}(), target = nothing) ==
              "second"
    end

    @testset "a call of a name that no tool has throws a KeyError" begin
        set = ToolSet()
        @test_throws KeyError call_tool(set, "toy_missing_tool";
                                        args = Dict{String,Any}(), target = nothing)
    end

    @testset "keywords that spell a name in words find that name first" begin
        set = declare_api!(ToolSet(), [ToySpelled])
        # The name is a clear answer, so the search answers its whole docstring.
        hits = string(search_api(set, "find toy pane"; detail = "names"))
        @test occursin("Find the toy pane.", hits)
        @test !occursin("Find the reference of the toy pane", hits)
    end

    @testset "the show of the code passes its keywords on" begin
        set = declare_api!(ToolSet(), [ToyShown])
        @test occursin("LOUD", execute_julia_code!(set, nothing, "show(ToyLoud(); loud = true)"))
        @test occursin("LOUD", execute_julia_code!(set, nothing, "show(stdout, ToyLoud(); loud = true)"))
        @test occursin("quiet", execute_julia_code!(set, nothing, "show(ToyLoud())"))
    end

    @testset "the mark in a docstring offers a name" begin
        @test has_assistant_mark("A verb.\n\n" * ASSISTANT_MARK)
        @test !has_assistant_mark("A verb for the assistant.")
        toy = only(entry for entry in collect_marked_api(; exclude = type -> type === ToyMarked.ToyLeftOut)
                   if entry.module_ === ToyMarked)
        @test sort(get_api_entry_names(toy)) == [:ToyFamily, :ToyLayout, :ToyMember, :ToyOffered, :toy_offered]
        # One mark on the root of the kernel's documents would offer every type of
        # the editor, so the root never carries it.
        @test !any(entry -> entry.module_ === parentmodule(ToolModule).DocumentModule &&
                            :Document in get_api_entry_names(entry), collect_marked_api())
        set = declare_api!(ToolSet(), [toy])
        @test strip(execute_julia_code!(set, nothing, "toy_offered(5)")) == "5"
        @test occursin("UndefVarError", execute_julia_code!(set, nothing, "toy_hidden()"))
    end

end
end # test_declared_api
