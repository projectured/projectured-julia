# Fragment of `AssistantModule` — the sentences that the loaded packages give the
# model of an assistant about their domains, and the names of the foreign packages
# that an adapter offers.

"""
    get_assistant_api_description(::Val{key}) -> String

The sentence that the package `key` gives the model of an assistant about its
domain, such as how a graph is made of its names. The system text of a window says
it, so the system text names a domain only while the domain is loaded. A package
adds a method for its key.
"""
function get_assistant_api_description end

"""
    get_assistant_api_declaration(::Val{key}) -> entry or vector of entries

The names of a foreign package that the adapter `key` offers the model of an
assistant, such as those of `DataFrames`, whose docstrings no mark can reach. An
entry is a module, which offers every name it exports, or `module => (names...)`,
which offers those names; the value is one entry or a vector of them, the form
that `declare_api!` takes. An adapter adds a method for its key. A name of the
editor's own packages needs no method: the line `For the assistant.` in its
docstring offers it.

A host takes the entries with [`get_registered_assistant_api`](@ref) and declares
them beside the marked names, and it takes the sentences with
[`describe_registered_assistant_api`](@ref).
"""
function get_assistant_api_declaration end

# An entry as a host takes it: a module offers every name it exports, and a pair
# offers the names it gives.
_make_registered_entry(entry::ApiEntry) = entry
_make_registered_entry(mod::Module) = ApiEntry(mod, nothing)
_make_registered_entry(pair::Pair{Module}) = ApiEntry(first(pair), last(pair))

"""
    get_registered_assistant_api() -> Vector{ApiEntry}

Every entry that a loaded package gives with a method of
[`get_assistant_api_declaration`](@ref), each once, in the order of the keys.
"""
function get_registered_assistant_api()
    entries = ApiEntry[]
    for key in collect_method_keys(get_assistant_api_declaration)
        declaration = get_assistant_api_declaration(Val(key))
        for entry in (declaration isa AbstractVector ? declaration : Any[declaration])
            stored = _make_registered_entry(entry)
            stored in entries || push!(entries, stored)
        end
    end
    entries
end

"""
    describe_registered_assistant_api() -> String

The sentences that the loaded packages give with a method of
[`get_assistant_api_description`](@ref), each once, in the order of the keys, as
one paragraph of the system text of a window. Empty when no loaded package gives
a sentence.
"""
function describe_registered_assistant_api()
    sentences = String[]
    for key in collect_method_keys(get_assistant_api_description)
        sentence = String(strip(get_assistant_api_description(Val(key))))
        isempty(sentence) || sentence in sentences || push!(sentences, sentence)
    end
    join(sentences, " ")
end
