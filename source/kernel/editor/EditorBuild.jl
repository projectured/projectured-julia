# Fragment of `EditorModule` — the wrappers of an editor, and `build_editor`,
# which chooses the backend, applies the wrappers and makes the editor.
#
# **A wrapper is a keyword of `build_editor`.** A package declares one with a
# method of each wrapper seam for `Val{keyword}`: what the wrapper does to the
# parts of an editor, the layers it acts in, the keywords it excludes, and
# whether it is on when the caller does not name it. The loaded packages are
# the list of the wrappers, and no table names them. `make_editor` applies no
# wrapper, so a test or a program that wants exact control calls it.

"""
    EditorParts

What a wrapper can change before the editor exists:

- `document` and `projection` — what the editor edits, and how it shows it;
- `backend` — the backend the editor runs on, which a wrapper reads and does not
  replace, or `nothing` for parts that [`make_editor_parts`](@ref) makes with no
  backend;
- `feeds` — the feeds of the editor;
- `start_steps` — the functions `editor -> nothing` that run once the editor
  exists, such as the attachment of a log to the fault store of the editor;
- `stop_steps` — the functions `editor -> nothing` that run when the loop of the
  editor ends, such as the removal of a log capture that a start step installed;
- `opened_window_projections` — the rows `type => projection` for the documents that a
  wrapper opens later in a window of their own;
- `window_wrappers` — the functions `(document, projection) -> (document,
  projection)` that a wrapper gives the wrapper of the window, which puts them
  around the screen, inside the trackers, the first innermost, such as the
  wrapper that keeps the window of a tooltip;
- `arguments` — the argument of each wrapper that is on, by its keyword, as
  [`make_wrapper_argument`](@ref) made it. A wrapper gets its own argument in
  [`wrap_editor!`](@ref), and can read the argument of another wrapper here, such
  as an object that the projection of the editor shares with that wrapper. The
  kernel holds the arguments and never reads them;
- `editor_parts` — the parts that the editor keeps, at most one of each type,
  which [`add_editor_part!`](@ref) adds, such as the log that a wrapper fills.
"""
mutable struct EditorParts
    document::Document
    projection::Projection
    backend::Union{Backend,Nothing}
    feeds::Vector{Feed}
    start_steps::Vector{Any}
    stop_steps::Vector{Any}
    opened_window_projections::Vector{Pair{Type,Any}}
    window_wrappers::Vector{Any}
    arguments::Dict{Symbol,Any}
    editor_parts::Vector{Any}
end

"""
    add_editor_part!(parts::EditorParts, part) -> part

Give the editor `part`: code that has only the editor finds it by its type with
[`get_editor_part`](@ref). A wrapper calls it in
[`wrap_editor!`](@ref) for each object that it makes for the editor, and captures
the same object in its feeds, its start steps and its stop steps. Two parts of the
same type are an error.
"""
function add_editor_part!(parts::EditorParts, part)
    _has_part_of_type(parts.editor_parts, part) &&
        error("The editor has a part of type $(typeof(part)) already.")
    push!(parts.editor_parts, part)
    part
end

# The part of type `type` that a wrapper of an inner layer, or of a smaller number,
# added, for a wrapper that holds it too; `nothing` when none did.
find_editor_part(parts::EditorParts, type::Type) = _find_part(parts.editor_parts, type)

"""
The layers of the wrappers, from the inside out:

- `:document` — acts on each document;
- `:container` — holds the documents, such as tabs;
- `:window` — puts the root in a window of a screen;
- `:screen` — acts once, on the root.
"""
const EDITOR_WRAPPER_LAYERS = (:document, :container, :window, :screen)

"""
    wrap_editor!(::Val{keyword}, layer::Symbol, argument, parts::EditorParts) -> EditorParts

Apply the wrapper of `keyword` in `layer` to `parts`, and give `parts` back.
`argument` is the value of the keyword, as [`make_wrapper_argument`](@ref) made
it: `true` for the defaults, a `NamedTuple` of options, or an object of the
wrapper. The package that declares the wrapper adds the method.
"""
function wrap_editor! end

"""
    get_wrapper_layers(::Val{keyword}) -> Tuple of Pair{Symbol,Int}

The layers that the wrapper of `keyword` acts in, each with a number that orders
it among the wrappers of its layer, as `(:document => 70,)`. A method of this
seam is what makes `keyword` a wrapper of [`build_editor`](@ref).
"""
function get_wrapper_layers end

"""
    get_excluded_wrappers(::Val{keyword}) -> Tuple of Symbol

The keywords that can not be on together with `keyword`. None by default.
"""
get_excluded_wrappers(::Val) = ()

"""
    is_wrapper_default(::Val{keyword}) -> Bool

Whether the wrapper of `keyword` is on when the caller of
[`build_editor`](@ref) does not name it. A caller turns it off with
`keyword = false`. Off by default.
"""
is_wrapper_default(::Val) = false

"""
    make_wrapper_argument(::Val{keyword}, argument) -> argument

The argument of the wrapper `keyword`, made from the value of its keyword before
anything of the editor is built: by default `argument` as it is. The package that
declares a wrapper can answer another value, such as a new object for `true`, so
the projection that [`build_editor`](@ref) makes and the wrapper share that
object. The kernel passes the value on and never reads it.
"""
make_wrapper_argument(::Val, argument) = argument

"""
    wrap_window_content(::Val{keyword}, argument, content; arguments, backend) -> content

The layer that the wrapper of `keyword` puts around `content`, the content of a
window of the screen, such as an undo history or the bands of a window. By default
`content` as it is: a wrapper that only changes the projection puts no layer.

A wrapper of the layer `:container` that puts a document around the root adds a
method, and its [`wrap_editor!`](@ref) calls it for the first window. A window
that opens later gets the same layers in the same order from
[`make_window_content`](@ref). `argument` is the argument of the wrapper,
`arguments` holds the argument of each wrapper that is on, by its keyword, and
`backend` is the backend of the editor, or `nothing`. The method changes nothing
but what it answers.
"""
wrap_window_content(::Val, argument, content; arguments, backend) = content

"""
    make_window_content(editor, content) -> content
    make_window_content(layers::WindowLayers, content) -> content

`content` with the layers that the first window of `editor` has around its root:
the [`wrap_window_content`](@ref) of each wrapper of the layer `:container` that is
on, from the inside out, as [`build_editor`](@ref) applied them. A window that opens
later with a root of the same kind, such as a tree of tabs, gets them, so it reads
and draws as the first window does.
"""
function make_window_content(layers::WindowLayers, content)
    for (keyword, layer) in _order_wrapper_steps(layers.arguments)
        layer === :container || continue
        content = wrap_window_content(Val(keyword), layers.arguments[keyword], content;
                                      arguments = layers.arguments, backend = layers.backend)
    end
    content
end

make_window_content(editor::Editor, content) = make_window_content(editor.window_layers, content)

"""
    make_document_projection(document; arguments...) -> Projection

The projection of an editor on `document` when the caller names none.
`arguments` are the arguments of the wrappers that are on, each by its keyword,
as [`make_wrapper_argument`](@ref) made them, so the projection can share an
object with a wrapper. The kernel declares the function with no method; a
package that can draw any document adds the one method, which takes every
keyword.
"""
function make_document_projection end

"""
    build_editor(document, projection; backend = nothing, devices, feeds,
                 fault_policy, clock, wrappers...) -> Editor
    build_editor(document; ...) -> Editor

Make an editor on `document` with its wrappers:

1. With no `backend`, choose it with [`make_default_backend`](@ref).
2. Collect the wrappers that are on: each keyword whose value is not `false` or
   `nothing`, and each wrapper that is on by default unless its keyword is
   `false`. A keyword that no loaded package declares is an error when it is on,
   and is ignored when it is off. Two wrappers that exclude each other are an
   error. Each argument is made with [`make_wrapper_argument`](@ref).
3. Apply them with [`wrap_editor!`](@ref), layer by layer from the inside out,
   and in the order of their numbers inside a layer.
4. Make the editor with [`make_editor`](@ref), give it the stop steps of the
   wrappers, which its loop runs when it ends, and the parts that the wrappers
   added with [`add_editor_part!`](@ref), keep the arguments of the wrappers as
   its [`WindowLayers`](@ref), and run the start steps of the wrappers.

`devices`, `feeds`, `fault_policy` and `clock` go to `make_editor` as they are, so a
document that animates with a clock of its own gets an editor with that clock.

With no `projection`, the projection is
[`make_document_projection`](@ref)`(document; arguments...)`, with the arguments
of the wrappers made first, and the wrappers get the same arguments.
"""
function build_editor(document::Document, projection;
                      backend::Union{Backend,Nothing} = nothing,
                      devices::Vector{Device} = _make_default_devices(),
                      feeds::Vector{Feed} = Feed[],
                      fault_policy::FaultPolicy = make_strict_fault_policy(),
                      clock::Clock = Clock(),
                      wrappers...)
    backend === nothing && (backend = make_default_backend(:windows))
    parts = make_editor_parts(document, projection; backend, feeds, wrappers...)
    editor = make_editor(parts.document, parts.projection; backend,
                         devices = devices, feeds = parts.feeds,
                         fault_policy = fault_policy, clock = clock,
                         parts = parts.editor_parts)
    append!(editor.stop_steps, parts.stop_steps)
    editor.window_layers = WindowLayers(parts.arguments, backend)
    for step in parts.start_steps
        step(editor)
    end
    editor
end

function build_editor(document::Document; keywords...)
    hasmethod(make_document_projection, Tuple{typeof(document)}) ||
        error("No projection is given for a document of type $(typeof(document)), and no ",
              "loaded package makes one. Pass a projection, or load a package that adds a ",
              "method of `make_document_projection`, such as ProjecturedPlatform.")
    wrappers = Dict{Symbol,Any}(k => v for (k, v) in keywords if !(k in _BUILD_KEYWORDS))
    arguments = _make_wrapper_arguments(_collect_wrapper_arguments(wrappers))
    projection = make_document_projection(document; arguments...)
    build_editor(document, projection; keywords..., arguments...)
end

"""
    make_editor_parts(document, projection; backend = nothing, feeds = Feed[],
                      wrappers...) -> EditorParts

The parts of an editor on `document` with its wrappers, and no editor: steps 2
and 3 of [`build_editor`](@ref). A caller that draws the parts itself, such as a
test or a warm-up that prints a window scene of its own, takes the document and
the projection that the wrappers made. With no `backend`, a wrapper that needs
one, such as the window, does nothing. Nothing runs the start steps and the stop
steps of the parts.
"""
function make_editor_parts(document::Document, projection;
                           backend::Union{Backend,Nothing} = nothing,
                           feeds::Vector{Feed} = Feed[], wrappers...)
    arguments = _make_wrapper_arguments(_collect_wrapper_arguments(wrappers))
    _check_excluded_wrappers(arguments)
    parts = EditorParts(document, projection, backend, copy(feeds), Any[], Any[], Pair{Type,Any}[],
                        Any[], arguments, Any[])
    for (keyword, layer) in _order_wrapper_steps(arguments)
        wrap_editor!(Val(keyword), layer, arguments[keyword], parts)
    end
    parts
end

# The keywords of `build_editor` that name no wrapper.
const _BUILD_KEYWORDS = (:backend, :devices, :feeds, :fault_policy, :clock)

# Each argument as the package of its wrapper makes it.
_make_wrapper_arguments(arguments::Dict{Symbol,Any}) =
    Dict{Symbol,Any}(keyword => make_wrapper_argument(Val(keyword), argument)
                     for (keyword, argument) in arguments)

# Whether a loaded package declares the wrapper `keyword`.
_is_wrapper(keyword::Symbol) = hasmethod(get_wrapper_layers, Tuple{Val{keyword}})

# The keywords of the method table of `seam`, one for each method for a
# `Val{keyword}` of one keyword.
function _collect_wrapper_keywords(seam)
    keywords = Symbol[]
    for method in methods(seam)
        signature = Base.unwrap_unionall(method.sig)
        length(signature.parameters) >= 2 || continue
        argument = signature.parameters[2]
        (argument isa DataType && argument <: Val && length(argument.parameters) == 1) ||
            continue
        keyword = argument.parameters[1]
        keyword isa Symbol && push!(keywords, keyword)
    end
    sort!(unique!(keywords))
end

# The value of the keyword of each wrapper that is on, by its keyword.
function _collect_wrapper_arguments(wrappers)
    arguments = Dict{Symbol,Any}()
    for (keyword, argument) in wrappers
        (argument === false || argument === nothing) && continue
        _is_wrapper(keyword) ||
            error("No loaded package declares the wrapper `$(keyword)`. The loaded wrappers: ",
                  join(_collect_wrapper_keywords(get_wrapper_layers), ", "), ".")
        arguments[keyword] = argument
    end
    for keyword in _collect_wrapper_keywords(is_wrapper_default)
        haskey(wrappers, keyword) && continue
        is_wrapper_default(Val(keyword)) && (arguments[keyword] = true)
    end
    arguments
end

function _check_excluded_wrappers(arguments::Dict{Symbol,Any})
    for keyword in sort!(collect(keys(arguments)))
        for excluded in get_excluded_wrappers(Val(keyword))
            haskey(arguments, excluded) &&
                error("The wrappers `$(keyword)` and `$(excluded)` can not be on together.")
        end
    end
end

# Each step `(keyword, layer)` of the wrappers that are on, from the inside out.
function _order_wrapper_steps(arguments::Dict{Symbol,Any})
    steps = Tuple{Int,Int,Symbol,Symbol}[]
    for keyword in keys(arguments)
        for (layer, order) in get_wrapper_layers(Val(keyword))
            position = findfirst(==(layer), EDITOR_WRAPPER_LAYERS)
            position === nothing &&
                error("The wrapper `$(keyword)` names the layer `$(layer)`, which is not one of ",
                      join(EDITOR_WRAPPER_LAYERS, ", "), ".")
            push!(steps, (position, order, keyword, layer))
        end
    end
    sort!(steps)
    [(keyword, layer) for (_, _, keyword, layer) in steps]
end
