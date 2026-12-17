# Fragment of `ToolModule` — the three types the capability surface is made of.

"""
    Tool(name; description, parameters, handler, result_mime_type = "text/plain",
         reads_documents = true)

An action the editor can be asked to perform. The name stands first; the other parts
take a name at the call, as the parts of a `Resource` do.

- `parameters` is a vector of `NamedTuple`s with fields `name::String`,
  `type::String` ("string", "number", …), `description::String`, `required::Bool`.
  They describe the arguments abstractly; rendering them into a provider's schema
  (Anthropic's `input_schema`, MCP's parameter list) is the *adapter's* job, so no
  wire format appears here.
- `handler(target, args::Dict) -> String` performs the work and returns a textual
  result. A handler of a tool that waits, such as for a person, can return a
  `Task` whose value is that text; the loop of a turn waits for it off the task
  of the editor. Such a tool is a tool of a turn (`run_turn!(…; tools)`), not of
  a `ToolSet`, whose other clients take the text at once. A handler can return
  a `BackgroundWork` whose value is an `EvaluationResult`, as the code tool does
  with `background`: each client of a `ToolSet` waits for it off the task of the
  editor and takes the output of the result. A handler can also
  return an `LlmImage`, a picture: the MCP server gives it to its client as an
  image, and the loop of a turn gives the model a line of text in its place,
  because the result of a tool for a model is text. `args` keys are
  strings matching the parameter names; `target` is whatever the caller is
  acting on (the `Editor`, in practice) and is passed through untouched.
- `result_mime_type` is the media type of the text the handler returns, as a
  `Resource` names its own: `"text/markdown"` for a page of documentation. A
  front end that shows a result reads it to choose how to draw the text; the
  text itself is the same for every front end.
- `reads_documents` says whether the handler reads or writes a document of the
  editor. A tool that does not, such as a search of the documentation, runs on
  the task that calls it, so its caller waits for it while the editor goes on. A
  tool that does runs on the task that owns the documents of the editor.
"""
struct Tool
    name::String
    description::String
    parameters::Vector{NamedTuple}
    handler::Function
    result_mime_type::String
    reads_documents::Bool
end

Tool(name; description, parameters, handler,
     result_mime_type::AbstractString = "text/plain", reads_documents::Bool = true) =
    Tool(name, description, parameters, handler, result_mime_type, reads_documents)

"""
    Resource(uri, name; description, provider, mime_type = "text/markdown")

A read-only piece of data identified by `uri`. `provider()` returns the resource
body as a `String`, lazily — so registering a resource costs nothing until it is
read. A provider reads no document of the editor: a resource is read on the task
that asks for it, not on the task that owns the documents.
"""
struct Resource
    uri::String
    name::String
    description::String
    mime_type::String
    provider::Function
end

Resource(uri, name; description, provider, mime_type::AbstractString = "text/markdown") =
    Resource(String(uri), String(name), String(description), String(mime_type), provider)

"""
    ApiEntry(module, names)

One line of a declaration: a module, and which of its names a model may write.
`names` is `nothing` for every name the module exports, which is what a bare
module in a declaration means.

**A name here is not an export.** A module goes on exporting exactly what it
owns; this says which of those names *this* model is given, and a name listed
here arrives in the model's namespace unqualified. So a declaration can give a
name that no other module re-exports.

**A name can be given another name.** An entry of `:describe => :describe_table`
gives the `describe` of its module to the model as `describe_table`. Two packages
own the same common word often enough that the surface would otherwise have to
drop one of them. A rename is a declaration, not a wrapper —
`using M: describe as describe_table` is what the scratch module writes — so the
owning module is untouched and there is one function, not two.
"""
struct ApiEntry
    module_::Module
    names::Union{Nothing,Vector{Pair{Symbol,Symbol}}}
end

# A name given as itself, which is what most of them are.
_api_name(name::Symbol) = name => name
_api_name(pair::Pair) = Symbol(first(pair)) => Symbol(last(pair))
_api_name(other) = error("A declared name is a symbol or a `name => alias` pair, and " *
                         repr(other) * " is neither.")

ApiEntry(module_::Module, names) =
    ApiEntry(module_, names === nothing ? nothing :
                      Pair{Symbol,Symbol}[_api_name(one) for one in names])

# A declaration is a cache key — one search index per declared list — so two
# entries that say the same thing must be the same key.
Base.:(==)(a::ApiEntry, b::ApiEntry) = a.module_ === b.module_ && a.names == b.names
Base.hash(entry::ApiEntry, h::UInt) = hash(entry.names, hash(objectid(entry.module_), h))

"""
    get_api_entry_names(entry) -> Vector{Symbol}

The names one entry gives, whether it named them or took the module's exports.
"""
get_api_entry_names(entry::ApiEntry) =
    Symbol[last(pair) for pair in get_api_entry_bindings(entry)]

"""
    get_api_entry_bindings(entry) -> Vector{Pair{Symbol,Symbol}}

The name each binding has in its own module, and the name the model writes. They
differ only where a declaration renamed one.
"""
get_api_entry_bindings(entry::ApiEntry) =
    entry.names === nothing ?
        Pair{Symbol,Symbol}[n => n for n in names(entry.module_)
                            if n !== nameof(entry.module_) && isdefined(entry.module_, n)] :
        entry.names

# A declaration is written as modules and `module => names` pairs, and stored as
# entries. Every other reader sees one shape.
_api_entries(declaration) = ApiEntry[_api_entry(one) for one in declaration]

_api_entry(entry::ApiEntry) = entry
_api_entry(mod::Module) = ApiEntry(mod, nothing)
_api_entry(pair::Pair{Module}) = ApiEntry(first(pair), collect(last(pair)))
_api_entry(other) = error("A declared API is a module or a `module => names` pair, and " *
                          repr(other) * " is neither.")

"""
    get_api_source_name(api, module, name) -> Symbol

The name `module` knows a model-facing `name` by. They are the same word unless a
declaration renamed it, and a caller that looks a value up in the module needs
this one rather than the word the model wrote.
"""
function get_api_source_name(api, mod::Module, name::Symbol)
    for entry in api
        entry.module_ === mod || continue
        for (source, model) in get_api_entry_bindings(entry)
            model === name && return source
        end
    end
    name
end

"""
    MeaningModel(name, compute)

What turns a text into a **meaning vector**: a list of numbers that lies close to
the list of another text when the two texts mean nearly the same thing. A search
by description ranks what it finds by these vectors.

- `name` says which model computes them, as `"ollama/nomic-embed-text"`. The
  vectors of two models can not be compared, so the name keeps them apart, and it
  names the file they are kept in.
- `compute(texts, purpose)` answers a `Matrix{Float32}` with one column per text.
  `purpose` is `:query` for the text a search looks for, and `:document` for the
  texts it looks in.

A `ToolSet` holds one or none. `bind_meaning_model!` makes one from a language
model backend that has one, so the tool layer holds a function and never the
backend.
"""
struct MeaningModel
    name::String
    compute::Function
end

"""
    RelevanceModel(name, score, choose)

What reads a search and each thing it could find **together**, and says how
likely each thing is what the search wants: a classifier, where a
[`MeaningModel`](@ref) compares two vectors made apart.

- `name` says which model, as `"openrouter/typesafe/jev-1.13"`.
- `score(query, context, texts)` answers a `Vector{Float64}`, one probability per
  text that the thing it describes does what `query` asks, or a step of it.
  `context` is what the search is asked in, such as the request of the person,
  and it is empty when there is none.
- `choose(query, context, options)` answers a `Vector{Float64}`, one probability
  per option, which add up to one: which option holds what `query` asks. An
  option is an identifier and one short line; a call holds at most 255.

A `ToolSet` holds one or none; [`set_relevance_model!`](@ref) gives one. A
search by description ranks with it when it has one, and a model that throws
leaves the ranking to the meaning model.
"""
struct RelevanceModel
    name::String
    score::Function
    choose::Function
end

"""
    EvaluationResult(output, value, exception)

What one call of the code tool gave: `output`, the answer text, which holds what
the code printed and then its value or the message of its error; `value`, the
value of its last statement, or `nothing` when the code threw; and `exception`,
the exception that the code threw, or `nothing`. A caller that keeps the result
of its own call reads what that call gave, also when other calls run at the same
time. [`run_julia_code!`](@ref) answers it.
"""
struct EvaluationResult
    output::String
    value::Any
    exception::Any
end

"""
    get_model_image(value) -> image or nothing

The picture that a model sees for `value`, the value of code that the model ran,
such as the file of a picture that a verb wrote, or `nothing` for a value that is
no picture, which the model reads as text. The code tool answers the picture in
place of the text, and a client of the tools that shows images, such as the MCP
server, gives it as an image. A package whose type is a picture adds a method that
answers its `LlmImage`.
"""
function get_model_image end

get_model_image(value) = nothing

# What the code tool answers for `result`: the picture of its value when the value
# is a picture, else its text.
function _answer_evaluation_result(result::EvaluationResult)
    image = get_model_image(result.value)
    image === nothing ? result.output : image
end
