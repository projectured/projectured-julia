# The agent stack — tool, llm, agent

> **Kind:** reference · **For:** developer · **Status:** current · **Stands on:** [system-anatomy.md](../../design/system-anatomy.md)

Three kernel layers, not one. They are separate because they are separately
useful, and the shortest way to see that is to notice what each works without:

- an **MCP server** is useful with no LLM in the process at all;
- an **LLM** is an abstraction over providers, and has nothing to do with MCP;
- an **agent** is the glue — a model, some tools, and something to act on.

They meet at one place, and it is worth naming: **the tool surface is the pivot.**
An agent loop calls a `ToolSet`; an MCP server publishes one; a provider adapter
renders one into its own schema. Three consumers, three directions, and no
knowledge of each other.

```
tool/    the capability surface     — no LLM, no MCP
llm/     the provider abstraction   — no MCP, no agent
agent/   the glue                   — llm + tools + a target
```

The order is a real one: an LLM request carries the tools the model may call, so
`llm` sits on `tool`; the loop drives a model against a tool set, so `agent` sits
on both.

## `tool/`: what the editor can be asked to do

```
Tool.jl           Tool (an action), Resource (a read-only datum), ApiEntry, MeaningModel,
                  RelevanceModel
SearchIndex.jl    what the searches of one tool set look in: guides, API entries, meaning vectors
ToolSet.jl        ToolSet, observe_evaluations!, and register / list / find / call — all on a ToolSet
CodeExecution.jl  execute_julia_code! and execute_julia_expression!, their persistent scratch namespace,
                  and get_evaluation_editor, the editor of the evaluation
SearchQuery.jl    what a search query says: keywords with classes, a pattern, a description
Documentation.jl  guide / module / type / function docs, and search over them
MeaningSearch.jl  the rank of a description by its meaning, and the build and the files of the vectors
RelevanceSearch.jl the rank of a description by a classifier that reads it with each hit
DefaultTools.jl   register_default_tools!, which puts the above into a ToolSet
```

A `Tool` is a name, a description, abstractly-described parameters, and a handler
`(target, args) -> String`. It carries **no wire format**: rendering it into
Anthropic's `input_schema` is `ProjecturedAnthropic`'s job, rendering it into MCP's
parameter list is `ProjecturedMCP`'s, and neither is the tool's business. The
handler of a tool of a turn can answer a `Task` whose value is the text, as the
loop below describes. A handler can also answer an `LlmImage`. The MCP server gives
it to its client as an image. `run_turn!` gives the model a line of text in its
place (`_PICTURE_RESULT_TEXT`), because the result of a tool for a model is text.

A `Tool` also names the media type of the text its handler returns,
`result_mime_type`, as a `Resource` names its own with `mime_type`. It is
`"text/plain"` unless the constructor gets the keyword. The five documentation
tools (`list_resources`, `read_resource`, `search_guides`, `search_api` and
`read_function_documentation`) say `"text/markdown"`. The text is the same for
every front end: the assistant pane reads the media type to draw a Markdown
answer as a Markdown document, and the MCP server sends the text as it is,
because an MCP text content has no media type.

**One `ToolSet` per editor** ([PAR-PER-EDITOR-STATE](../../rule/architecture-invariants.md#par-per-editor-state)).
`Editor` owns one. The tool list, the resource list, the declared API, the scratch
module `execute_julia_code!` evaluates into, its last result and what its searches
look in live on the `ToolSet`. Two editors in one process therefore cannot see each
other's tools or evaluate code into each other's namespace.

**The search index of a tool set.** It holds the sections of the guides, the entries
of the declared API and the stores of the meaning vectors, one for each model. Each
is made at its first use and kept. The index of the guides of this repository takes
about 15 ms, and that of the whole surface about 0.7 s (2026-12-17).
`search_api(set, query)` and `search_guides(set, query)` are the searches.
`search_api(query; api)` and `search_guides(query)` make a tool set for the one call,
for a person with no tool set at hand. The keywords `meaning_folder` and
`meaning_wait_seconds` of `ToolSet` say where the vector files go and how long a
search waits for a build.

**A value under the id of a call.** `keep_tool_call_value!(set, call_id, value)`
keeps the value of a call until `take_tool_call_value!(set, call_id)` takes it,
once. It ties the caller that runs a tool to the caller that draws its result,
when the two are not the same: the MCP server keeps the document that an
evaluation returned under the id that Claude Code gives the call, and the turn
of the agent takes it when the result of that call comes. The set keeps at most
`TOOL_CALL_VALUE_CAPACITY` values, 32, and the oldest goes first, so a value
that nobody takes does not stay.

The process has two things that every tool set shares:

- The extra guide roots are the methods of `get_guide_root` that an application
  adds, which every window that it opens reads.
- A call of the code tool redirects the `stdout` and the `stderr` of the process
  while the code runs, so that the answer holds what the code printed.

### Three kinds of query

`search_api` and `search_guides` read their query in one of three modes.
The `mode` argument names the mode, and a `Regex` value is a pattern in every
mode.

| mode | the query | use it when |
| --- | --- | --- |
| `"keywords"`, the default | words, in the forms below | you know a word of the name or of its documentation |
| `"regex"` | a regular expression, matched as written; `(?i)` ignores case | you know the shape of the name |
| `"description"` | a sentence that says what you want to do | you do not know what it is called |

`parse_keyword_query` reads a keyword query into terms of three classes:

| form | the term |
| --- | --- |
| `word` | ranks a hit, and does not filter |
| `+word` | must match, or the hit is dropped |
| `-word` | must not match where a word starts, or the hit is dropped |
| `a\|b` | matches when one of its alternatives matches |
| `"two words"` | matches the words together and in order, also written with `_` |

A word matches without case, as a substring, with or without a final `s`. A
forbidden word matches only where a word starts, because a forbidden substring
removes hits that nobody sees: `-test` would drop every entry that says
`invokelatest`. The name score and the prose score of a hit count only the
required and the optional terms.

**What a hit shows.** Two lines: the signature in code, with the kind and the
module after it, and the first sentence of the description under it.

```
- `replace_referenced_value!(reference, value; editor = get_evaluation_editor()) -> String` — function in PaneModule
  Put `value` where `reference` points, and answer the window's new program.
```

The signature leads because a model copies what it reads first, and a
`Module.name` at the front made one write `Module.name` (measured 2026-09-13).
A declared name that a declaration renamed shows the name the model writes, in
the list and in the whole docstring of one clear hit. One line at the end of
the list says how to read a hit in full: a function with
`read_function_documentation(module, name)`, a type or a module with
`read_resource` and its `resource://` URI. A description search that no
meaning model ranked says so in its first line, and says what to do instead.

`search_api(set, query; …)` and `search_guides(set, query; …)` search as
the tools of `set` do, with its declaration, its meaning model and its
relevance model, so a call from the REPL answers what a model is answered.

**A query says what the step needs.** The description of `query` tells the
model that a query can be a sentence about what this step needs, and the search
reads it whole. One sentence can mean two names: "save it" is `save_document`
for a document open in a pane and `save_user_interface` for the arrangement of
the windows, and only the words of the situation tell them apart. The tools
have no separate context argument: measured on 90 questions, 2026-09-29, the
same words joined into the query ranked as well as a separate context, and a
context the model wrote beside its own queries changed no rank. The functions
`search_api` and `search_guides` keep a `context` keyword for a caller from
code.

**Two searches, two intents.** `search_api` finds the name to call, and
`search_guides` says how the parts fit together; their descriptions say so in
one sentence each, and a miss in one names the other. They rank differently on
purpose — a name by its name first, a guide section by its heading first — so
they stay two tools.

**`audience` says whose guides `search_guides` searches.** The header line of a
guide says who it is for, in its field `**For:**`. A user uses the editor, and
so does the assistant in a window of the editor; a developer changes the code
of the editor. `"user"`, the default, searches the guides for users,
`"developer"` the guides for developers, and `"all"` both. When guides of the
other audience match too, a line before the hits says how many, and the
`audience` that finds them:

```
Searched the documents for users. 3 documents for developers also match: audience = "developer".
```

A model so learns that the other guides exist, and it reads them only when the
task needs them. Each hit shows the kind of its guide as a label, such as
`[procedure]` or `[reference]`. `read_resource` reads a guide of any audience. A
guide without a header line, such as a slide deck, is for developers.

**`detail` says how much a hit shows**, the same on both: `"names"` is one line
each, up to 25; `"summary"`, the default, adds the sentence or the excerpt, up
to 8; `"full"` is the whole docstring or section, up to 3. A `limit` given
replaces the count.

**A long answer ends with what to do next.** Over 600 characters, a list of hits
ends with how to read the first one in full and how to narrow the search; a
whole guide ends with its sections. A shorter answer ends with its data. The
rules are one function, `_make_footer`, so a footer never names a tool that is
not registered.

**A section, a function, a constant and a re-exported type are read by the
shape of their URI.** A search hit for a guide carries
`resource://guide/<name>#<heading>`, a hit for a function
`resource://function/<module>/<name>`, and a hit for a constant — a declared
name that is neither a type nor a function, such as a size policy —
`resource://value/<module>/<name>`; `read_resource` resolves each, and lists
none, because one resource per section or per function would list in the
hundreds. A type has a resource when its module defines it; a type a module
re-exports, such as `Point2D` given through `WidgetModule`, is read by the same
shape, `resource://type/<module>/<type>`. `list_resources` answers the kinds,
each with its count and its shape, in six lines.

**`execute_julia_code!` answers what the code printed, whole, then the value of
the last statement on its own.** What the code prints is what the model asked
for, so it is never cut. The value comes unasked — a `DataFrame` of thousands
of rows, the text a side-effect verb answers — so a `describe_value` function
renders it: the default shows a string that has a line break as its lines,
without quotes, keeps a short value whole, limits a longer one as the
Julia REPL would, and trims one still longer than that to its start and its end
around one mark line, with a note that names `summary(value)` and how to read a
part. `nothing` with nothing printed answers "Done.", because an empty answer
reads as a broken tool. A name that is not defined answers with the nearest
declared names: a call to `plot_results` returns `make_result_plot`, the search
that starts from a guess, done where the guess fails.

**A person reads the value as the Julia REPL shows it, with no note.** The
evaluator and the chat composer call `execute_julia_code!` with `describe_value
= describe_value_for_person`, so what a person reads is `show` with
`MIME"text/plain"()`, exactly as a terminal displays it — quotes on a string, `⋮`
on a collection the display cuts short. The model's tool call, and an MCP
client, keep the default.

`execute_julia_expression!(set, target, expression)` runs code that is already an
`Expr`, as `make_julia_expression` gives it, and shares everything with
`execute_julia_code!` except the parse: the scratch module, the `editor` binding,
the editor of the evaluation, the answer and the notice to the observers. An
object that the expression holds in a `QuoteNode` is used as that very object.

**A verb takes the editor of the evaluation.** While the code of a call runs,
`target` is the editor of the evaluation, a `ScopedValue` that
`get_evaluation_editor()` reads. A verb takes it as the default of its `editor`
keyword, `focus_pane!(reference; editor = get_evaluation_editor())`, so the code
of a person or a model writes `focus_pane!(tab)`. The scope is where
PAR-PER-EDITOR-STATE puts state of one evaluation, so two editors that run code
at the same time each see their own.

- A task that the code starts, with `@async` or `Threads.@spawn`, gets the same
  editor, also after the call ends.
- Code that runs after the evaluation, such as a callback or a timer, gets none:
  the verb throws `MissingEvaluationEditorException`, whose message says to pass
  `editor = …`.
- A caller that has an editor passes it, and the verb acts on that one.

**The evaluation names who asked for it.** A second `ScopedValue`, the starter
of the evaluation, says who asked for the code: `find_evaluation_starter()` reads
it, and `run_with_evaluation_starter(function_, starter)` binds it. The kernel
does not read the value; a layer above defines its type, and the work that the
code starts records it, as the task list of the platform records who started
each row. `run_turn!` binds the starter that its keyword `call_starter` gives for
each tool call, a function of the `LlmToolUse`, around the call, also when the
call goes to the task of the editor; with no `call_starter` the call keeps the
starter of the turn. A task that the code starts keeps the starter, and so does a
call that it posts to the loop of an editor ([editor.md](editor.md)). The loop
binds none for its own frames, so an operation that it reads from a gesture has
no starter, and the platform reads that as the person.

**A description is ranked by its meaning.** When the `ToolSet` has a
`MeaningModel`, the vector of the description and the vector of each entry or
guide section rank the hits by cosine. An entry's vector is computed from its
qualified name and its whole documentation.

- **For an entry, the meaning alone decides.** Merged with the rank of the
  description's words, words such as "value" and "runs" put unrelated names
  above the verb that was meant.
- **For a guide section, the two ranks are merged**, by reciprocal rank fusion,
  and the words count twice. A heading says what its section is about in a
  person's words, so there the words are a strong ranking. A backend gives a tool set its model
through `bind_meaning_model!`. The assistant binds at every turn, and a window
that serves MCP binds when it starts, because an MCP client runs no turn.

A task per model computes the vectors of the documents and keeps them in
`build/meaning/<model>.bin`, keyed by their text, so a changed guide section
costs one new vector. The first search of a build waits for it, for at most 30
seconds; a later search during the same build does not wait.

**Three cases need a hand.** The vectors are computed without a manual step,
but not in these:

- **A docstring or a guide edited in a running process.** A tool set reads the
  index of the declared names and the index of the guide sections once, so
  Revise does not reach them. Open a new window, and its binding computes the
  new texts.
- **A model pulled again under the same name.** A vector of a new length
  empties the store, but a vector of the same length is taken as the model's.
  Delete the model's file.
- **A file that grew.** The vector of a text that is gone stays in the file.
  Delete the file, and the next binding computes every vector again.

A test gives its tool set a folder of its own, `ToolSet(; meaning_folder)`, or the
build writes into `build/meaning/`.

**A description never fails for want of a model.** When the tool set has no
meaning model, when the model throws, or when its vectors are not ready, the
words of the description rank the hits as optional keywords, and the first line
of the answer says why. For a model
that is not installed, the reason says how to install it: `Run ollama pull
nomic-embed-text`.

**A relevance model ranks a description before the meaning does, and keywords
before their words do.** A `RelevanceModel` is a classifier: it reads the query,
its context and one thing a search could find together, and answers how likely
that thing does what was asked. Keywords go to it because a model searches with
keywords far more than with a sentence; a keyword query whose words match one
name as strongly as the name itself would, and no other name so, is answered
with that name in full, as before, and the `+word` and
`-word` filters still say which entries it may rank. A pattern never goes to it. A meaning vector is made from one text alone, so it cannot weigh a
docstring against the question it is asked for. `set_relevance_model!` gives a
tool set one; the kernel holds its two functions and no client of a server.

- **`search_api`** has the model score every entry of a declaration of up to
  255. Above that, the model first chooses among the entries by their first
  sentences, in groups of 255 asked at once, keeps the best 3 of each group, and
  scores those.
- **`search_guides`** has the model score the first 50 sections by words and the
  first 50 by meaning. The meaning vectors already rank the sections of a guide
  well, so the model orders their first hits rather than choosing among all.
- **A model that throws leaves the ranking to the meaning model**, and the first
  line of the answer says why, as it does for a meaning model.

Measured on the 5,187 names of an IDE and 131 questions, 2026-09-28: the meaning
vectors put 30 of 60 questions' names in the first ten; a classifier that scores
the first fifty of words and meaning put 43; the choice and then the score, 54.
On the sections of the guides the gain is small: 10 of 13 first against 9.

## `llm/`: how the editor talks to a model

```
LlmInterface.jl  the Llm supertype; the stream_turn and render_tool_schema seams; the
                 meaning-model seams; the make_llm and get_default_llm_model factories
LlmDefaults.jl   the fallbacks: no meaning model; the factories that take a symbol
Llm.jl           a backend is opaque to the walk; bind_meaning_model!; get_llm_backend_names
LlmMessage.jl    LlmText / LlmImage / LlmThinking / LlmToolUse / LlmToolResult; LlmMessage; LlmRequest
LlmEvent.jl      LlmTextDelta, LlmToolUseStart, LlmTurnEnd, … — what streams back
```

`LlmImage(media_type, data)` holds the bytes of a picture (`data::Vector{UInt8}`) and its media type, such as `"image/png"`. An adapter writes it in the shape of its provider. An adapter whose model can not see a picture leaves it out.

**None of this is any provider's wire format.** The messages and events are the
project's own vocabulary, and an adapter translates its protocol into them. That is
the difference between an abstraction with implementations and a hook one
implementation leaks through: a second provider writes an adapter, rather than
transcoding its stream into the first provider's event names.

Provider *configuration* belongs to the provider, not to the seam:

```julia
stream_turn(llm::Llm, request::LlmRequest; on_event)
```

`LlmRequest` carries only what varies per turn — the system prompt, the messages,
the tools the model may call, and whether to ask for extended reasoning. The API
key, model name, endpoint, and token budget live on the concrete `Llm`, because
they are its identity and not parameters of "have a conversation": a local model
has no API key, and a hosted one may need a region.

A round ends in an `LlmTurnEnd`, which carries the stop reason and what the round
cost, `input_tokens` and `output_tokens`, as the provider counted them. A double
leaves the counts 0. A measurement of a turn adds the rounds up; nothing else
reads them.

A finished tool call arrives **already parsed**, in `LlmToolUseStop`. Turning
argument JSON into a `Dict` is the adapter's job and nobody else's — every adapter
necessarily has a JSON parser, because it speaks a JSON protocol, while the kernel
has no dependencies at all and so has none.

Concrete backends live outside `main`: `AnthropicLlm` in the opt-in
`ProjecturedAnthropic`, `OllamaLlm` in `ProjecturedOllama`, and the `FakeLlm` /
`ScriptedLlm` doubles in `ProjecturedKernelExample` — never in a `main` package
(PAR-NO-TEST-DOUBLES-IN-MAIN). A caller names a backend by symbol,
`make_llm(:ollama; model = …)`, so nothing in the core stack names a concrete
backend and `get_llm_backend_names()` says which packages are loaded.
[anthropic.md](../adapter/anthropic/anthropic.md) and
[ollama.md](../adapter/ollama/ollama.md) describe the two adapters.

### Choose a backend

A person says which backend they want. Nothing guesses, because a guess is only
ever right while one backend exists.

```julia
using ProjecturedOllama              # or ProjecturedAnthropic

assistant.backend = :ollama          # which provider
assistant.model   = ""               # empty means the backend's own default
```

An assistant that names no backend errors on submit, and the error lists the
backends whose packages are loaded. An explicit `assistant.llm` overrides both,
which is what a test does with a `FakeLlm`.

Each backend reads its key and its default model from its own configuration:

| backend | key | default endpoint | default model |
| --- | --- | --- | --- |
| `:anthropic` | the `ANTHROPIC_API_KEY` environment variable, read once at construction | `https://api.anthropic.com/v1/messages` | the newest model with adaptive thinking, from the Models API; `claude-opus-5` if the request fails |
| `:ollama` | none — the server runs on this machine and needs no key | `http://localhost:11434` | `qwen3.8:27b` |

The key and the model are the backend's own configuration, so a backend serves the
settings that it was made from and no others. The assistant keeps the backend that
a turn made together with those settings, and a turn after a change of one of them
makes another.

Three functions carry the whole selection. `llm/LlmInterface.jl` declares `make_llm`
and `get_default_llm_model`, and `get_llm_backend_names` is in `llm/Llm.jl`:

| function | what it answers |
| --- | --- |
| `make_llm(kind; model, api_key, context)` | build the backend registered under `kind` |
| `get_default_llm_model(kind)` | the model this backend falls back to; for an empty name a backend can choose another |
| `get_llm_backend_names()` | which backends can be built right now |

`make_llm` dispatches on `Val`, and each adapter package adds one method. **The
method table is the registry**: there is no dictionary to keep in step, nothing to
run at load time, and a backend counts as available exactly when it can be built.

Its three keywords are what a caller can hold without knowing which provider will
answer, and **a backend uses the ones that apply to it**: a server on this machine
ignores `api_key`, and a hosted provider ignores `context`, whose window comes with
the model rather than with a request. Each adapter says in its own documentation
what it ignores. That is the price of a seam a caller can use with no provider in
mind, and it is smaller than the price of a caller that must know.

### A backend's meaning model

A backend can also have a **meaning model**, which turns a text into a vector
for a search by description. Three functions carry it, and a backend that has
none keeps their defaults:

| function | what it answers |
| --- | --- |
| `has_meaning_model(llm)` | whether the backend has one; `false` by default |
| `get_meaning_model_name(llm)` | which model, as `"ollama/nomic-embed-text"` |
| `compute_meaning_vectors(llm, texts; purpose)` | one vector per text, as the columns of a `Matrix{Float32}` |

`purpose` is `:query` or `:document`, because some models need a different
prefix for each, and the adapter determines which. `OllamaLlm` has `nomic-embed-text`
unless its `meaning_model` keyword names another, and asks `/api/embed`.
Anthropic has no such API, so `AnthropicLlm` has no meaning model.

`bind_meaning_model!(set, llm)` turns the three into a `MeaningModel` on a
`ToolSet`: a name and a function, never the backend, so `tool/` stays below
`llm/`. A backend that has no meaning model leaves the tool set as it is.

### What each adapter must answer for itself

The two adapters show how far providers differ below this seam, and what a third
one would have to decide.

| question | Anthropic | Ollama |
| --- | --- | --- |
| the stream | Server-Sent Events | newline-delimited JSON |
| block framing | the provider sends it | the adapter makes it |
| a tool call's arguments | streamed fragments, parsed at the end | one parsed object |
| reasoning | a parameter chosen from the model name | asked of the server, because a wrong ask is HTTP 400 |
| the context window | comes with the model | `options.num_ctx`, and the server's own answer until a caller sets one |
| a reasoning block's signature | required back, unchanged | none exists |
| the stop reason for a tool call | the provider says `tool_use` | the provider says `stop`; the adapter counts the calls |
| meaning vectors | no API | `/api/embed`, with the prefix the model family needs |

The last row is the one that fails silently. `run_turn!` runs a tool only when the
turn ends in `:tool_use`, so an adapter that passes its provider's word through
would show a tool call and never run it.

### What a model may write

A `ToolSet` declares its API: the modules whose names the model may call.

```julia
editor.tools = ToolSet(; api = [CampaignAgent])
declare_api!(editor.tools, [CampaignAgent])   # or on a set that already exists
```

`declare_api!` is for the second case, where the editor made the `ToolSet` and a
caller says afterwards what it is for. It drops the namespace the code runs in,
because that namespace is built from the declaration on first use and kept: a
declaration that arrived after it was built would otherwise do nothing.

**One list determines two things**, and that is the point of it: what
`execute_julia_code` can resolve, and what `search_api`,
`read_function_documentation` and `resource://modules` offer. A model that finds a
function it cannot call wastes a round and learns to distrust the answer, so the
two are never allowed to differ.

Empty — the default — means the editor's whole surface: every loaded `Projectured`
package, which is what the assistant and the MCP server want. The documentation
tools read that surface from an index that the process builds on first use, so a
package that loads after it is not in their answers.

**The list opens as much as it narrows.** The default surface is gathered by
package name, so a module in a package not called `Projectured…` is unreachable
until some `ToolSet` names it. A program that embeds this editor declares its own
verbs that way, and gets both halves from one line.

A declared module is taken as it stands: its **exported** names, and not the names
of the submodules it reaches. A module that means to offer more exports more, so
the list stays a decision a person wrote down rather than a consequence of what a
module happens to import.

**How to look is always in scope.** The declaration says what a model may *do*;
finding out what that is, is not one of the things it does. So `search_api` and
`read_function_documentation` are bound in the namespace the code runs in, with
the declaration already applied — which is what makes the locator `search_api`
prints for every function, a `read_function_documentation(…)` call, name something
the model can actually reach. It cannot widen its own view by passing a different
list. `list_modules`, `list_types` and `list_functions` are bound the same way.

These five names always belong to the namespace. A declared module that exports
one of these functions, as the tool module does, gives nothing more: the name
arrives as the helper, with the declaration applied. A declaration that gives
another value under one of the names is refused, because the model would write
the word and reach the helper; the value can come under another name.

The tool description follows the declaration too. With a list it names the modules
and says that anything else is an `UndefVarError`; with none it keeps the wider
text that sends a model to the guides.

**A set that declares its API loads only the standard libraries of a list.** It
holds the code of a model, and the packages of the window of a model are fixed.
Before a statement runs, `execute_julia_code!` reads each top-level `using` and
`import` of the code, also in a `begin` block there:

- Base and Core run as they are: `import Base: show`.
- A standard library of `LOADABLE_STANDARD_LIBRARIES` (Dates, Statistics, Printf
  and Random) loads by its package id with `load_standard_library!`. The scratch
  module binds it by its name, and the statement runs in its relative form:
  `using Dates` runs as `using .Dates`. So the load path of the process does not
  matter. In a process whose load path has no `@stdlib`, a plain
  `using Statistics` fails with "Package Statistics not found in current path",
  and this one runs.
- A load of any other package stops the whole code with a
  `PackageLoadRefusedException` before a statement runs, and its message names
  the libraries of the list. A
  module of the editor, such as `PaneModule`, and the module of a registered entry,
  such as `DataFrames`, are no packages that the code loads: the declaration gives
  their names.

A set that declares nothing, such as the set of the evaluator of a person, runs a
`using` as the Julia prompt does.

**This is a focus mechanism and not a security boundary.** `Base` and `Core` stay
in scope, as in every Julia module, and code that means to reach `Main` can. What
it buys is that a name outside the list fails in the round that used it, with an
error the model reads and corrects, instead of the model choosing among thousands
of names that mean nothing to its task.

## `agent/`: the three directions

```
AgentModule.jl               (AgentModule)  the module: all three halves share its namespace
AgentInterface.jl            inbound  — make/start/stop_agent_server!, get_agent_server_access, run_on_editor_task!, declared
AgentDefaults.jl             inbound  — the fallbacks, when no server package is loaded
Agent.jl                     outbound — the Agent, and AgentToolResult
AgentLoop.jl                 outbound — run_turn!
AgentConnectionInterface.jl  external — the seven generics of a connection, declared
AgentConnectionDefaults.jl   external — the Symbol entry, the error for a missing package, get_agent_connection_names
AgentConnectionEvent.jl      external — the events an agent reports
```

**Inbound** is something outside the process driving *this* editor. The editor loop
reaches it only through `make_agent_server(:mcp, editor)` and never names a concrete
server type — which is exactly what lets the MCP transport live in an optional
package whose types cannot be referenced at load time.

**Outbound** is this editor driving a model:

```julia
run_turn!(agent, target; messages, on_event, tools = Tool[]) -> stop_reason
```

The loop owns a turn's **control flow** and nothing else: stream a round, collect the
tool calls the model made, dispatch them through the `ToolSet`, decide from the stop
reason whether to go again, and stop at the round cap, `max_rounds` of the `Agent`.
A turn that the cap ends while the model still asks for tools answers
`:round_limit`, so the caller can say so. It owns nothing about
*conversations* — how a transcript is stored, how a message is built from one, and
how an answer is rendered are all the caller's, because they are the caller's domain
and not an agent's.

`messages` is a **callback**, called at the start of every round, rather than a list
the loop mutates. The caller already has the conversation, and each round's prompt is
simply that conversation as it now stands — including the tool results the previous
round appended to it. A message list inside the agent would be a second copy of the
transcript, free to drift from the real one.

`on_event` receives every `LlmEvent` as it streams, plus an `AgentToolResult` for
each tool that runs. The assistant turns those into live conversation
parts; something else might simply print them.

A round whose stream ends with no `LlmTurnEnd` and no `LlmFailure` ends the turn
with `:error`, and its tool calls do not run. A tool that throws gives an
`AgentToolResult` with `is_error = true`. An exception that is not a fault
(`is_fault_exception`) goes through the loop, and `run_turn!` throws it.

`tools` are tools of this turn beside the `ToolSet` of the agent, such as a tool that
asks the person of the caller, which no other client of the tool set, such as the MCP
server, may see. Each tool call runs on the task of the editor. A handler can answer
a `Task` in place of its text, as a tool that waits for a person does: the loop then
waits for the task on its own task, so no frame of the editor waits with it, and the
value of the task is the text of the tool; a task that throws gives the text of its
error.

**External** is this editor driving an agent that runs its own loop in another process. The agent owns its model, its tools and its history. The editor sends it a prompt, shows what it reports, and answers what it asks. It is not an `Llm`: `run_turn!` would run the tool calls of the agent a second time. [acp.md](../adapter/acp/acp.md) describes the one package that implements it.

### The external direction

A caller names a connection by a symbol and never names its type, as it does for a server and for a backend:

```julia
connection = make_agent_connection(:acp)   # the built-in agent; `command` names another
start_agent_connection!(connection)
events = AgentEventQueue()
session_id = open_agent_session!(connection; directory = pwd(), mcp_servers = [access], instructions, on_event, events)
set_agent_option!(connection, session_id, "effort", "max"; on_event)
stop_reason = send_agent_prompt!(connection, session_id, prompt; on_event)
```

With a `session_id`, `open_agent_session!` resumes that session, with the history that the agent keeps, when the agent can, and else opens a new session. The id that it returns says which: a new id means a session without the old history.

`fork_agent_session!(connection; session_id, directory, mcp_servers, instructions, on_event, events)` opens a new session that starts with the history of the session `session_id`, as the agent keeps it at the call, in `directory`, the folder of that session. The old session goes on, and a later answer of it does not reach the new one. It answers the id of the new session, or `nothing` when the agent can not fork that session. A new session and a fork both have a new id, so a caller that must know whether the agent has the history calls this verb, and opens a new session with `open_agent_session!` when it answers `nothing`. The default answers `nothing`.

`list_agent_sessions(connection; directory = nothing)` answers the sessions that the agent keeps, the one with the newest change first, as `AgentSessionInfo` values: the `id`, the `directory` of the session, its `title`, its `last_prompt`, `updated_at` in seconds after 1970, and `holder`, the name of the program that holds the session now, empty for none. The list includes sessions that other programs made with the same agent, such as Claude Code in VS Code. `directory` keeps only the sessions of that folder. The default answers an empty vector.

`load_agent_session!(connection; session_id, directory, mcp_servers, instructions, on_event, events)` opens a session of that list and puts its history on `events` before it answers: each message of the person as an `LlmMessage` of the role `:user`, and each answer as the events that a prompt gives. It answers the id, or `nothing` when the agent can not load the session; the caller then resumes it with `open_agent_session!`, and has no history to show. A load is a verb of its own, and no keyword of `open_agent_session!`, because the caller must know whether the history came, as for a fork. The default answers `nothing`.

An agent can refuse a prompt because another program writes the same session. `send_agent_prompt!` then throws an `AgentSessionConflictException` with the name of the `program`, `is_open`, and a `message` for a person. With `is_open`, the program holds the session now. Without, the program added turns that the caller did not see, and the caller loads the session again before it sends.

The generics are `make_agent_connection(kind; kwargs...)`, `start_agent_connection!`, `open_agent_session!`, `fork_agent_session!`, `list_agent_sessions`, `load_agent_session!`, `set_agent_option!`, `send_agent_prompt!`, `cancel_agent_prompt!`, `cancel_agent_subagent!`, `stop_agent_background_task!`, `close_agent_session!`, `stop_agent_connection!`, `has_agent_steering`, `steer_agent_prompt!`, `sign_in_agent!`, `has_agent_sign_out` and `sign_out_agent!`. A package adds the methods for its kind. `has_agent_steering` says whether the agent takes a prompt into a turn that runs, and `steer_agent_prompt!` sends it. The two generics of the work of an agent are `cancel_agent_subagent!(connection, session_id, subagent_id)`, which asks the agent to stop the work of a subagent and answers `nothing`, and `stop_agent_background_task!(connection, session_id, task_id)`, which asks the agent to stop a background task and answers whether it did. The defaults do nothing and answer `nothing` and `false`, so a connection that can not do either needs no method. The `Symbol` entry dispatches to `make_agent_connection(::Val{kind})`. When no package answers, the entry throws an error that lists the loaded kinds. `get_agent_connection_names()` reads those kinds from the method table, as `get_llm_backend_names()` does. `get_agent_server_names()` does the same for the servers of the inbound direction.

`send_agent_prompt!` takes a prompt, a vector of `LlmContent`, and waits until the turn of the agent ends. It answers why the turn ended: `:end_turn`, `:max_tokens`, `:max_turn_requests`, `:refusal` or `:cancelled`. It calls `on_event` on a task that is not the editor task, so the caller posts its writes through `run_on_editor_task!`. `on_event` gets these events:

- `LlmTextStart`, `LlmTextDelta` and `LlmTextStop` for the text of the answer, and the three `LlmThinking…` events for its reasoning. They are the events that `stream_turn` sends, so the code that draws a model answer draws an agent answer.
- `AgentToolCallUpdate` for a tool call that the agent runs itself. The event reports the call. The editor does not run it. A field that is `nothing` keeps the value of the last update with the same `id`. When the agent gives the output as the content of a file, such as a file that a tool read, `output_mime_type` is its media type and `output_uri` is the uri of the file.
- `AgentPlanUpdate` for a plan of the agent. A session can have several plans, and each update replaces the plan with its `id`; the one plan of an agent that names none has the empty `id`. The content of a plan is its `entries`, a Markdown `markdown` or the `uri` of a file. An update with `is_removed` removes the plan. An `AgentPlanEntry` has a `content`, a `priority`, a `status`, and the `id`, the `description`, the `active_title` and the `blocked_by` of the step; `AgentPlanEntry(content, priority, status)` builds an entry with an empty id, an empty description, an empty active title and no blockers.
- `AgentOptionsUpdate` for all the options of the session, when the agent changes one during the prompt, such as its mode.
- `AgentUsageUpdate` for how much of its context window the session uses (`used` of `size` tokens), and its `cost` and `currency` when the agent says.
- `AgentSessionInfoUpdate` for the `title` of the session and its `process_id`, the id of the system process that does the work of the session. `nothing` keeps the value, and an empty title clears the title.
- `AgentSubagentUpdate` for a subagent, an agent that the agent starts for a part of its work, with a session of its own. Its `id` names the subagent. It has a `title`, a `description`, a `state` (`:running`, `:idle`, `:requires_action` or `:unknown`), a `stop_reason`, `token_count`, `tool_call_count`, `duration` in seconds, `last_tool`, `summary` and `can_cancel`. A field that is `nothing` keeps the value of the last update with the same `id`. Its `event` is one event of the subagent as the agent reports it: its text, its reasoning, a tool call, a plan, a question, or its prompt, which is an `LlmMessage` of the role `:user`. The update of a subagent of a subagent is the `event` of the update of its parent, one level for each parent.
- `AgentBackgroundTaskUpdate` for a background task: work that the agent starts and that runs after the call that started it, such as a command in the background. Its `id` names the task. It has a `kind`, a `title`, a `status` (`:running`, `:completed`, `:failed` or `:stopped`), the `tool_call_id` that started it, the `subagent_id` of the subagent that started it, an `output_uri`, a `summary`, a `start_time` and an `end_time` in seconds since 1970, and `can_stop`. A field that is `nothing` keeps its value.
- `AgentNoticeUpdate` for a note of the agent that needs no answer: its `severity` (`:info`, `:warning` or `:error`), its `title` and its `description`.
- `AgentCompactionUpdate` for a compaction of the context of the session: its `id`, its `status` (`:in_progress`, `:completed`, `:failed` or `:cancelled`) and its `summary`. `nothing` keeps the summary, and an empty one clears it.
- `AgentCommandsUpdate` for the commands that the session offers, each an `AgentCommand` with its `name`, its `description` and an `input_hint` that says what it takes after its name.
- `AgentSignInException`, thrown and not sent to `on_event`, when the agent needs a sign-in before it opens a session or runs a prompt. It holds the title of the agent, a sentence that says how to sign in, and one `AgentSignInMethod` for each way that this editor can run: its `id`, its `name`, its `description` and its `command`. The `command` is a `Cmd` that the person answers in a terminal and that ends with the status 0 when the sign-in worked, or `nothing` for a sign-in that the agent runs itself, such as in the browser. `sign_in_agent!(connection, method_id)` asks the agent to run such a sign-in and waits until it ends; it answers whether the agent signed in, and it throws when the sign-in did not complete. `sign_out_agent!` asks the agent to forget the sign-in, when `has_agent_sign_out` says that it can; the defaults answer `false`.
- `AgentPermissionRequest` for a question that waits for a person. Its `reply` takes the id of the chosen option, or `nothing`. The first call answers the agent and answers `true`; a later call does nothing and answers `false`. `cancel_agent_prompt!` answers each request that waits as `nothing`.
- `AgentTerminalRequest` for a command that the agent asks the client to run in a terminal, or for a terminal that it started: its `session_id`, its `method` (`:create`, `:output`, `:wait_for_exit`, `:kill` or `:release`, `AGENT_TERMINAL_METHODS`), its `terminal_id`, and for `:create` the `command`, its `arguments`, its `directory` (`nothing` for the folder of the session), its added `environment` and its `output_byte_limit`. Its `reply` takes the id of a new terminal, the output `(output, truncated, exit_code, signal)`, the end `(exit_code, signal)`, or `true` for a kill and a release; an exception when the client can not do it, and `nothing` for a cancel. The first call answers the agent and answers `true`; a later call answers `false`. The client answers it on a task of its own, so a wait for the end of a command holds no frame. `cancel_agent_prompt!` answers each request that waits as cancelled. The `terminal_ids` of an `AgentToolCallUpdate` name the terminals that the content of the call shows.
- `AgentQuestionRequest` for a question of the agent that a person answers in a form: its `message`, its `fields`, each an `AgentQuestionField` with a `name`, a `title`, a `description`, a `kind` (`:choice`, `:choices`, `:text`, `:number`, `:integer` or `:boolean`), the `options` of a choice, each an `AgentOptionValue`, and `is_required`. Its `reply` takes a `Dict{String,Any}` of the values that the person filled, or `nothing` for a decline. The first call answers the agent and answers `true`; a later call does nothing and answers `false`. `cancel_agent_prompt!` answers each request that waits as cancelled.

**The options of a session.** An `AgentOption` is one option, such as the model, with its `category` (`:mode`, `:model`, `:thought_level`, `:model_config` or `:other`), its `current_value`, and its `values`, each an `AgentOptionValue` with a `value` for the agent and a `name` for a person. `open_agent_session!` gives the options of the new session to its `on_event` as an `AgentOptionsUpdate`. `set_agent_option!` sets one option, and gives all the options that the agent answers to its `on_event`. **A connection keeps no `on_event` after the call that took it.** A caller captures the editor in it to post its writes, and a document must not hold the editor, even through the connection that it holds.

**Where an event goes.** An event of a session goes to one of two places:

- **During a prompt**, it goes to the `on_event` of `send_agent_prompt!`.
- **Between two prompts**, it goes to the `AgentEventQueue` that `open_agent_session!` took as `events`, in the order that the agent sent it. This holds for every event: the options, the usage, the title and the commands of the session, and the work of a subagent or of a background task that goes on after a prompt, such as a command that ends when no prompt runs. A session that opened with no queue drops these events.

`AgentEventQueue` is a list, a lock and the wake of its reader. A connection puts an event with `put_agent_event!(queue, event)` on a task of its own, and the caller takes them all with `take_agent_events!(queue)`, which leaves the queue empty. The caller gives the queue a wake with `attach_agent_event_wake!(queue, wake)`: a function with no argument that does not wait, which `put_agent_event!` calls after each event, outside the lock, so a reader that sleeps takes an event between two prompts at once. The wake runs at once when events wait already, and `nothing` takes it back. The feed of a window gives the wake of its editor to each queue that joins it, and takes it back when the queue leaves the feed and when the window ends, so a document that holds the queue holds the editor only while that window applies its events. The caller drains the queue on the editor task, where it applies each event; [assistant.md](../platform/assistant/assistant.md) says how the assistant does it. The two places have no order between them. A caller that must keep the order, as the assistant does, puts the events of `on_event` into the same queue.

An agent can name its session just after a prompt ends, and the queue keeps the name. An agent can also start a turn of its own when a background task ends, and the events of that turn come through the queue too.

A message of the person that the caller did not send is an `LlmMessage` of the role `:user` in the queue: a message that the person wrote in another place, such as on a phone through Remote Control, and each message of the history of a load. A message that the caller sends with `send_agent_prompt!` gives no event.

`instructions` is text that the agent adds to its system prompt: what its host is, and how to use the tools of the host. An agent that has no way to take it ignores it.

The agent reaches the tools of the editor through the inbound direction. `get_agent_server_access(server)` answers `(name, url, headers)` for a server, and the tuple has the shape that `open_agent_session!` takes for an entry of `mcp_servers`. So the caller hands the MCP server of its editor to the agent without the type of the server. The inbound direction also gives the server a free port and a secret; see [mcp.md](../adapter/mcp/mcp.md).

### All directions call from another task

An MCP server calls a tool on the task of the server, and a turn runs on a task
of its own. The events of an external agent also arrive on a task of its own. A tool can write what the editor shows, and a frame of the editor
reads it on the editor task. So every direction calls through one door:

```julia
run_on_editor_task!(function_, target; wait = true) -> value
```

It runs `function_()` in the drain of the next frame of `target`, as a code unit
that owns the documents of the editor, and the calling task waits for the value.
The loop runs held frames meanwhile, so the window answers. `run_turn!` runs each
tool call through it, with its fault barrier inside the call, and the MCP server
runs the call of a client the same way. So a tool runs as the owner of the
documents for the assistant in the window and for an MCP client. A tool that
reads no document (`reads_documents = false`) runs on the calling task instead.
With `wait = false` the call only posts, and the answer is `nothing`. The
assistant posts each streamed part in this way. A call with `wait = true` from
work that the running unit started throws, and a call that does not start within
`timeout` seconds throws `EditorCallTimeoutException`.

The agent layer declares the function, and its default runs `function_()` at
once, because a target that is not an editor has no loop to wait for. The editor
layer answers it for an `Editor` whose loop runs on another task;
[editor.md](editor.md) says how.

## Who implements what

| Seam | Declared in | Implemented by |
| --- | --- | --- |
| `make_agent_server(:mcp, …)` | `agent/AgentInterface.jl` | `ProjecturedMCP` (`package/ProjecturedMCP`, source in `source/adapter/mcp/`) |
| `get_agent_server_access` | `agent/AgentInterface.jl` | `ProjecturedMCP` |
| `make_agent_connection(:acp, …)` and the other generics of a connection | `agent/AgentConnectionInterface.jl` | `ProjecturedACP` (`package/ProjecturedACP`, source in `source/adapter/acp/`); `ScriptedAgentConnection` in `ProjecturedKernelExample`, which keeps the queue of each session in `sessions[k].events`, so a test puts an event between two prompts with `put_agent_event!(connection.sessions[k].events, event)`, and records `cancel_agent_subagent!` in `subagent_cancels` and `stop_agent_background_task!` in `background_task_stops` |
| `run_on_editor_task!` | `agent/AgentInterface.jl` | the editor layer (`editor/Inbox.jl`) for an `Editor`; the default in `agent/AgentDefaults.jl` runs every other target at once |
| `stream_turn`, `render_tool_schema`, `make_llm` | `llm/LlmInterface.jl` | `ProjecturedAnthropic`, `ProjecturedOllama`; `FakeLlm` / `ScriptedLlm` in `ProjecturedKernelExample` |
| a `Tool`'s handler | `tool/Tool.jl` | `register_default_tools!`, and anyone else who registers one |
