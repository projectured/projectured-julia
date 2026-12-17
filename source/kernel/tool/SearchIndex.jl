# Fragment of `ToolModule` — what the searches of one tool set look in: the
# sections of the guides, the entries of its declared API, and the meaning vectors
# of both. Each is made at its first use and kept for the searches after it.

# A section of a guide: the name of the guide, the heading and the text of the
# section, and two fields of the header line of the guide. `kind` is the kind of
# the guide, such as `procedure` or `reference`. `audiences` holds `:user`,
# `:developer` or both: a user uses the editor, and a developer changes its code.
struct _GuideSection
    guide::String
    heading::String
    body::String
    kind::String
    audiences::Vector{Symbol}
end

# A name that a search of the API can find, with the texts that the search reads
# and shows.
struct _ApiEntry
    kind::String       # "module" | "type" | "function"
    qualname::String   # "Mod" or "Mod.Name"
    signature::String  # what a hit shows first: its first signature, or nothing
    summary::String    # what a hit shows under it: the first sentence of its description
    text::String       # what a hit is SCORED on: the signature and the description
    full::String       # the whole documentation, for a search that answers one thing
    is_family_member::Bool  # a type that only the mark on a supertype offers
end

# The meaning vectors that one model computed, and the build that computes more.
mutable struct _MeaningStore
    const name::String
    const path::String
    const lock::ReentrantLock
    # The normalized vector of each text, keyed by the text itself.
    vectors::Dict{String,Vector{Float32}}
    # The texts that wait for a vector, in order, and every text that is waiting
    # or being computed.
    waiting::Vector{String}
    queued::Set{String}
    # The task that computes the waiting texts, while one runs.
    task::Union{Nothing,Task}
    # Why the last build stopped, until a new one starts.
    failure::Union{Nothing,String}
    # The length of every vector in the store, or 0 before the first.
    dimension::Int
    # Whether a search waited on the build that runs, or on the last one.
    has_waited::Bool
    is_writable::Bool
end

# The search index of a tool set. `lock` guards the build of each part, because a
# search and the task that gathers the texts for the meaning vectors both read it.
mutable struct _SearchIndex
    const lock::ReentrantLock
    # The sections of the guides, with the roots that they come from, or `nothing`
    # before the first search.
    guides::Union{Nothing,Pair{Vector{Tuple{String,String}},Vector{_GuideSection}}}
    # The entries of the declared API, with that API, or `nothing` before the first
    # search.
    api::Union{Nothing,Pair{Vector{ApiEntry},Vector{_ApiEntry}}}
    # The stores of the meaning vectors, one for each model, by the name of the model.
    const meaning_stores::Dict{String,_MeaningStore}
    # The folder of the vector files; empty is the folder that
    # `_get_default_meaning_folder` answers.
    meaning_folder::String
    # How long the first search that finds vectors missing waits for a build, in
    # seconds. A later search during the same build does not wait.
    meaning_wait_seconds::Float64
end

_SearchIndex(meaning_folder::AbstractString, meaning_wait_seconds::Real) =
    _SearchIndex(ReentrantLock(), nothing, nothing, Dict{String,_MeaningStore}(), String(meaning_folder),
                 Float64(meaning_wait_seconds))

# The sections of the guides. They are read again when the roots of the guides
# changed, so a search sees the guides of a package that loaded after the first one.
function _get_guide_sections(index::_SearchIndex)
    lock(index.lock) do
        roots = _guide_roots()
        (index.guides === nothing || first(index.guides) != roots) &&
            (index.guides = roots => _index_guide_sections())
        last(index.guides)
    end
end

# The entries of `api`, or of the whole surface when it is empty. They are made
# again when `api` is another declaration than the one before. The whole surface is
# that of the packages that were loaded when the entries were made.
function _get_api_entries(index::_SearchIndex, api::Vector{ApiEntry})
    lock(index.lock) do
        (index.api === nothing || first(index.api) != api) &&
            (index.api = copy(api) => isempty(api) ? _index_api() : _index_declared(api))
        last(index.api)
    end
end
