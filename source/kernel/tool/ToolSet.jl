# Fragment of `ToolModule` — the `ToolSet` of an editor, and how its contents are
# registered, listed, found and called. Every function takes the set explicitly;
# there is no ambient registry to fall back on.

"""
    ToolSet(; api = ApiEntry[], meaning_model = nothing, relevance_model = nothing,
            meaning_folder = "", meaning_wait_seconds = 30.0)

The tools and resources one editor exposes, plus the state its built-in tools
need to keep between calls.

Per editor, never process-global: `scratch` is the module
`execute_julia_code!` evaluates into — so a top-level assignment in one call is
still bound in the next — and `last_results` holds the
[`EvaluationResult`](@ref) of the last call that each task made, which lets a
caller embed a returned `Document` live instead of stringifying it. A task reads
its own, so two evaluations that run at the same time do not mix their results.
`exception_count` is the number of calls whose code threw. `call_values` holds
the value of a call that a caller kept under the id of the call, for a short
time, until another caller takes it; see [`keep_tool_call_value!`](@ref). `lock`
guards the state that each call writes, because calls can run at the same time:
a code unit and background work.
Two editors in one process each get their own, so neither can see the other's
tools or evaluate into the other's namespace.

`api` is **the whole of what a model may write**: the names
`execute_julia_code` can resolve, and the names the documentation tools search
and read. The two are one list on purpose — a model that finds a function it
cannot call wastes a round and learns to distrust the answer. Each line of it is
an [`ApiEntry`](@ref), and [`declare_api!`](@ref) is how one is written.

Empty, the default, means the editor's whole surface: every loaded `Projectured`
package, which is what the assistant and the MCP server want. The documentation
tools read that surface from an index that the set builds on first use, so a
package that loads after it is not in their answers. A caller that names modules
gets those and nothing else.

Naming modules **opens** as much as it narrows. The default surface is gathered by
package name, so a module outside the `Projectured` packages is unreachable until
some `ToolSet` names it.

This is a focus mechanism and **not a security boundary**. `Base` and `Core` stay
in scope, as they do in every Julia module, and code that means to reach `Main`
can. What it buys is that a name outside the list fails in the round that used it,
with an error the model reads and corrects, instead of the model choosing among
thousands of names that mean nothing to the task.

`meaning_model` is the [`MeaningModel`](@ref) a search by description ranks with,
or `nothing`, where such a search ranks by its words alone.
[`set_meaning_model!`](@ref) gives one.

`relevance_model` is the [`RelevanceModel`](@ref) that ranks a search by
description before the meaning model does, or `nothing`.
[`set_relevance_model!`](@ref) gives one.

`search_index` is what the searches of the set look in: the sections of the
guides, the entries of `api` and the meaning vectors of both. Each is made at its
first use and kept for the searches after it. The vectors go into a file for each
meaning model, in `meaning_folder`, or in the folder of the vectors of this
checkout or of this user when it is empty. `meaning_wait_seconds` is how long the
first search that finds vectors missing waits for their build.
"""
mutable struct ToolSet
    tools::Vector{Tool}
    resources::Vector{Resource}
    scratch::Union{Module,Nothing}
    last_results::WeakKeyDict{Task,EvaluationResult}
    exception_count::Int
    call_values::Vector{Pair{String,Any}}
    observers::Vector{Any}
    lock::ReentrantLock
    # What a model may write, name by name. Each entry is a module and the names
    # of it a model may use, or `nothing` for every name it exports. An empty
    # `api` is the whole surface — see `declare_api!`.
    api::Vector{ApiEntry}
    meaning_model::Union{Nothing,MeaningModel}
    relevance_model::Union{Nothing,RelevanceModel}
    const search_index::_SearchIndex
end

ToolSet(; api = ApiEntry[], meaning_model::Union{Nothing,MeaningModel} = nothing,
        relevance_model::Union{Nothing,RelevanceModel} = nothing,
        meaning_folder::AbstractString = "", meaning_wait_seconds::Real = 30.0) =
    ToolSet(Tool[], Resource[], nothing, WeakKeyDict{Task,EvaluationResult}(), 0, Pair{String,Any}[], Any[],
            ReentrantLock(), _api_entries(api), meaning_model, relevance_model,
            _SearchIndex(meaning_folder, meaning_wait_seconds))

"""
    observe_evaluations!(f, set) -> f

Be told what each `execute_julia_code!` call produced. `f(value)` is called with
the value the code evaluated to — `nothing` when it errored or answered nothing.

A host registers one when a value MEANS something to it beyond being a result,
such as a value that goes on running and that the host must watch. The tool set
gives each value to every observer and does nothing else with it.

Every registration is called, in order, and a failure in one is reported and
does not stop the others or the evaluation. An observer is a side effect on a
result, never a step of producing it.
"""
observe_evaluations!(f, set::ToolSet) = (push!(set.observers, f); f)

"""
    declare_api!(set, declaration) -> set

Say what a model may write on this `ToolSet`: the names `execute_julia_code` can
resolve, and the names the documentation tools search and read.

An entry of `declaration` is a **module**, which gives every name it exports, or
a **`module => names` pair**, which gives those names and no others:

```julia
declare_api!(set, [DocumentModule,
                   ToolModule => (:list_tools, :find_tool),
                   ReferenceModule => (Symbol("@reference"),)])
```

A name a pair gives arrives unqualified, exactly as an exported one does, and no
module re-exports it — see [`ApiEntry`](@ref).

Call it before the first evaluation. The namespace the code runs in is built on
first use and then kept, so this drops it — a declaration that arrived after the
namespace was built would otherwise be a declaration that did nothing.

Declaring nothing restores the whole surface.

**A name its module does not have is refused**, and so is **a name two entries
both give**. The first fails when the namespace is built, and the second is an
ambiguity Julia reports only when the model writes the name — both far from the
line a person can fix. The declaration is that line.

**A name a model looks the API up with**, such as `search_api`, is always the
helper of the namespace, with the declaration applied. A declared module that
exports the helper function itself gives nothing more, and one that gives another
value under that name is refused: give that value under another name.
"""
function declare_api!(set::ToolSet, declaration)
    entries = _api_entries(declaration)
    _refuse_missing_names(entries)
    _refuse_declared_twice(entries)
    _refuse_helper_names(entries)
    set.api = entries
    # The namespace is built from the declaration, so a new declaration needs a
    # new namespace. What the model had assigned in it goes with it, which is
    # right: those bindings were made against names that may no longer resolve.
    set.scratch = nothing
    set
end

"""
    set_meaning_model!(set, model) -> set

Give `set` the [`MeaningModel`](@ref) its searches by description rank with,
and start computing the vectors of what those searches look in: the entries of
its API and the sections of the guides. `nothing` takes the model away, and such
a search then ranks by its words.
"""
function set_meaning_model!(set::ToolSet, model::Union{Nothing,MeaningModel})
    set.meaning_model = model
    _start_meaning_vectors!(set)
    set
end

"""
    set_relevance_model!(set, model) -> set

Give `set` the [`RelevanceModel`](@ref) its searches by description rank with.
`nothing` takes the model away, and such a search then ranks by meaning, or by
its words.
"""
function set_relevance_model!(set::ToolSet, model::Union{Nothing,RelevanceModel})
    set.relevance_model = model
    set
end

"""
    register_tool!(set, tool) -> tool

Add `tool` to `set`, replacing any tool already registered under the same name.
Idempotent, so a `register_default_tools!` on an editor that already has them
refreshes rather than duplicates.
"""
function register_tool!(set::ToolSet, t::Tool)
    i = findfirst(x -> x.name == t.name, set.tools)
    i === nothing ? push!(set.tools, t) : (set.tools[i] = t)
    t
end

# A pair names what it wants, and a typo in one is a name nothing answers to.
# `using M: x` would fail on it when the namespace is built, which is a round the
# model spends on a fault the declaration already had.
function _refuse_missing_names(entries::Vector{ApiEntry})
    for entry in entries
        entry.names === nothing && continue
        # The name in the module, not the name the model writes: a renamed entry
        # is given as `describe => summarize_frame`, and it is `describe` that
        # has to be there.
        for (name, _) in entry.names
            isdefined(entry.module_, name) && continue
            error("The module " * String(nameof(entry.module_)) * " has no name " *
                  repr(name) * " to give.")
        end
    end
    entries
end

function _refuse_declared_twice(entries::Vector{ApiEntry})
    # The module and the value that each name got first. The values go into a
    # `Dict{Symbol,Any}`, whose `setindex!` does not specialize on the value: a
    # declaration gives hundreds of functions, each of a type of its own.
    modules = Dict{Symbol,Module}()
    values = Dict{Symbol,Any}()
    # The name the MODEL writes is what can collide. Two modules may both own a
    # `describe`; only one of them may arrive under that word.
    #
    # **A name re-exported is not a collision.** A module that says `using` of
    # another and exports what it took gives the very same binding, and a model
    # that writes the word reaches one function either way. A declaration of
    # twenty-five modules holds a dozen of those, so refusing them would refuse
    # every wide declaration.
    for entry in entries, (name, alias) in get_api_entry_bindings(entry)
        value = isdefined(entry.module_, name) ? getfield(entry.module_, name) : nothing
        first_module = get(modules, alias, nothing)
        if first_module === nothing
            modules[alias] = entry.module_
            values[alias] = value
            continue
        end
        values[alias] === value && continue
        error("Two modules give the name " * repr(alias) * " to one model: " *
              String(nameof(first_module)) * " and " * String(nameof(entry.module_)) *
              ". Declare the name from one of them.")
    end
    entries
end

# The namespace defines each helper name itself (`_SCRATCH_HELPER_NAMES`). A
# declared binding under one of them is the helper function itself, which the
# namespace then gives with the declaration applied, or it is refused: the
# model would write the word and reach the helper, not the value declared.
function _refuse_helper_names(entries::Vector{ApiEntry})
    for entry in entries, (name, alias) in get_api_entry_bindings(entry)
        alias in _SCRATCH_HELPER_NAMES || continue
        getfield(entry.module_, name) === getfield(@__MODULE__, alias) && continue
        error("The name " * repr(alias) * " is how a model looks the API up, and " *
              String(nameof(entry.module_)) * " gives another value under it. " *
              "Give that value under another name.")
    end
    entries
end

"""
    list_tools(set) -> Vector{Tool}
"""
list_tools(set::ToolSet) = copy(set.tools)

"""
    find_tool(set, name) -> Tool | nothing
"""
function find_tool(set::ToolSet, name::AbstractString)
    i = findfirst(t -> t.name == name, set.tools)
    i === nothing ? nothing : set.tools[i]
end

"""
    call_tool(set, name; args, target)

Invoke a registered tool against `target`, and answer what its handler answers:
its text, or a picture (`Tool`). Throws `KeyError` if `set` has no tool of that
name.
"""
function call_tool(set::ToolSet, name::AbstractString; args, target)
    t = find_tool(set, name)
    t === nothing && throw(KeyError(name))
    t.handler(target, args)
end

"""
    register_resource!(set, resource) -> resource

Add `resource` to `set`, replacing any resource already registered under the same
URI.
"""
function register_resource!(set::ToolSet, r::Resource)
    i = findfirst(x -> x.uri == r.uri, set.resources)
    i === nothing ? push!(set.resources, r) : (set.resources[i] = r)
    r
end

"""
    list_resources(set) -> Vector{Resource}
"""
list_resources(set::ToolSet) = copy(set.resources)

"""
    find_resource(set, uri) -> Resource | nothing
"""
function find_resource(set::ToolSet, uri::AbstractString)
    i = findfirst(r -> r.uri == uri, set.resources)
    i === nothing ? nothing : set.resources[i]
end

"""
    read_resource(set, uri) -> String

Read a resource's body: a registered one by its URI, or one section of a guide
by `resource://guide/<name>#<heading>` and one function by
`resource://function/<module>/<name>`, which are read by the shape of the URI
and never listed. Returns an error *message* rather than throwing: a caller is
usually an LLM that guessed a URI, and a sentence it can read and retry from
beats an exception it cannot.
"""
function read_resource(set::ToolSet, uri::AbstractString)
    r = find_resource(set, uri)
    r === nothing || return r.provider()
    addressed = _read_addressed_resource(set, uri)
    addressed === nothing ? "Resource '$uri' not found." : addressed
end
