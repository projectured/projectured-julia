# Fragment of `SerializationModule` — loading a set of files without a storage
# node in the document.
#
# Loading is two phases. Every file in the set is parsed by its own format, and
# a reference leaf is an ordinary leaf of the domain at that point: a `JsonString`
# that happens to hold a marker. Then every tree is walked, and each leaf the
# domain recognises as a reference is replaced, in its slot, by the node it
# names. After that no reference leaf remains; two leaves naming one node hold
# the same object, and a cycle is a cycle, because every tree existed before
# any splice.
#
# A reference to a file outside the set stays a leaf. A `JsonString` holding a
# marker is legal JSON: it renders as text and saves back as the same text, so
# a project can be opened one file at a time and lose nothing.

# One file of the set of `project`, read in `format`: a file that a person edits from
# its text, any other from what its format reads. A `.pred` file has a method of its
# own (`PredFile.jl`), which finds its types in the names of the project.
function _read_set_file(project::FileProject, format::FileFormat, name::AbstractString)
    path = joinpath(project.base_dir, name)
    is_editable_file_format(format) ? make_file(format, name, read(path, String)) :
                                      get_file_type(format)(String(name), read_file_content(format, path))
end

# The format that the extension of `name` names, or an error that says which
# extension no format has.
function _get_path_format(name::AbstractString)
    format = find_file_format(name)
    format === nothing &&
        error("no file format of the session has the extension ", repr(lowercase(splitext(name)[2])),
              " of ", repr(name))
    format
end

"""
    load_project(base_dir, filenames; follow = false, tolerant = false) -> FileProject

Parse every file named, in order, then splice each reference leaf into the node
it names. A marker naming a file outside the set stays a leaf.

`follow = true` opens the files the set reaches as well, and the files those
reach, until nothing is left unopened. That is how one page is opened without
opening every page beside it: name the page, and what the page embeds comes
with it.

`tolerant = true` opens what it can: a file that cannot be read stays unopened
and the markers naming it stay the text they are, each with the reason logged.
A page embedding a document of a package this session never loaded still opens,
with its prose and every other embed — losing one embed must not cost a page
the rest. Leave it off wherever a file that will not open is a fault to hear
about.
"""
function load_project(base_dir::AbstractString, filenames::AbstractVector{<:AbstractString};
                      follow::Bool = false, tolerant::Bool = false)
    project = FileProject(base_dir, Any[])
    queue = String[String(name) for name in filenames]
    opened = Set{String}()
    while !isempty(queue)
        name = popfirst!(queue)
        normpath(name) in opened && continue
        push!(opened, normpath(name))
        file = try
            _read_set_file(project, _get_path_format(name), name)
        catch e
            tolerant || rethrow()
            @warn "a file of this set did not open" file = name reason =
                first(split(sprint(showerror, e), "\n"))
            continue
        end
        push!(project.files, file)
        follow && append!(queue, _referenced_filenames(file))
    end
    _splice!(project; tolerant = tolerant)
    project
end

"""
    load_file(base_dir, filename) -> file document

One file, parsed and spliced as a set of one file. A marker that names the file
itself gets the node that it names, so a node that the file holds at two places
is one object, and a cycle is a cycle. A marker that names another file stays a
leaf, because there is nothing in the set to splice it to.
"""
load_file(base_dir::AbstractString, filename::AbstractString) =
    load_project(base_dir, [filename]).files[1]

# ── What a file reaches ──────────────────────────────────────────────────────

# Every file a marker in `file` names. `file("a.json")` is the only thing that
# names one, and it names one wherever it stands: on its own, as the first
# argument of `node`, or as an argument of a verb that a package offers.
_referenced_filenames(file) =
    _collect_references!(String[], get_file_content(file), IdDict{Any,Bool}())

function _collect_references!(names::Vector{String}, node, visited::IdDict)
    if node isa Union{Tuple,NamedTuple}
        foreach(element -> _collect_references!(names, element, visited), node)
        return names
    end
    node isa Document || return names
    haskey(visited, node) && return names
    visited[node] = true
    marker = find_reference_marker(node)
    if marker !== nothing
        expression = _parse_marker_expression(marker)
        expression === nothing || _collect_file_names!(names, expression)
        return names
    end
    for name in fieldnames(typeof(node))
        is_view_state_field(typeof(node), name) && continue
        raw = getfield(node, name)
        value = raw isa AbstractCell ? raw[] : raw
        if is_element_collection(value) || value isa AbstractVector
            for element in value
                _collect_references!(names, element, visited)
            end
        else
            _collect_references!(names, value, visited)
        end
    end
    names
end

# The path `p` when `expression` is a whole `file("p")`, or `nothing`.
function _find_file_expression_path(expression)
    (expression isa _MarkerCall && expression.module_name === nothing && expression.name === :file &&
     isempty(expression.keywords) && length(expression.positional) == 1) || return nothing
    path = only(expression.positional)
    path isa AbstractString ? String(path) : nothing
end

# The path of each `file("p")` in the tree of a marker.
_collect_file_names!(names::Vector{String}, literal) = names

function _collect_file_names!(names::Vector{String}, group::Union{_MarkerList,_MarkerTuple})
    foreach(element -> _collect_file_names!(names, element), group.elements)
    names
end

function _collect_file_names!(names::Vector{String}, mapping::_MarkerNamedTuple)
    foreach(field -> _collect_file_names!(names, last(field)), mapping.fields)
    names
end

function _collect_file_names!(names::Vector{String}, call::_MarkerCall)
    path = _find_file_expression_path(call)
    path === nothing || return push!(names, path)
    foreach(argument -> _collect_file_names!(names, argument), call.positional)
    foreach(keyword -> _collect_file_names!(names, last(keyword)), call.keywords)
    names
end

# ── The splice ───────────────────────────────────────────────────────────────

function _splice!(project::FileProject; tolerant::Bool = false)
    index = Dict{String,Any}(normpath(get_filename(file)) => file for file in project.files)
    resolve = leaf -> _splice_target(project, index, leaf, tolerant)
    visited = IdDict{Any,Bool}()
    for file in project.files
        # A file whose whole content is a reference: the save cut at its root, and
        # a one-statement file parses to the statement itself.
        target = resolve(get_file_content(file))
        if target !== nothing
            getfield(file, :content)[] = target
        else
            _splice_walk!(resolve, get_file_content(file), visited)
        end
    end
    project
end

# Every child slot of `node` whose leaf is a reference gets the node it names,
# written into the slot's cell. `resolve` answers the node that a leaf names, or
# `nothing` for a leaf it leaves. With `find_named_file`, each document gets the
# files that it names by a path (`splice_named_file!`). The walk visits each object
# once, so a graph the splice closes into a cycle still terminates.
function _splice_walk!(resolve, node, visited::IdDict, find_named_file = nothing)
    node isa Document || return
    haskey(visited, node) && return
    visited[node] = true
    find_named_file === nothing || splice_named_file!(node, find_named_file)
    for name in fieldnames(typeof(node))
        is_view_state_field(typeof(node), name) && continue
        raw = getfield(node, name)
        value = raw isa AbstractCell ? raw[] : raw
        # A plain vector in a cell holds references the same way a collection of
        # cells does: a document read from a file lists its children that way.
        if is_element_collection(value) || value isa AbstractVector
            for index_in in eachindex(value)
                element = value[index_in]
                target = element isa Union{Tuple,NamedTuple} ?
                         _splice_tuple(resolve, element, visited, find_named_file) :
                         resolve(element)
                if target !== nothing
                    value[index_in] = target
                else
                    _splice_walk!(resolve, element, visited, find_named_file)
                end
            end
        elseif value isa Union{Tuple,NamedTuple}
            target = _splice_tuple(resolve, value, visited, find_named_file)
            if target !== nothing
                raw isa AbstractCell || _throw_unspliceable_field(name, node)
                raw[] = target
            end
        elseif value isa Document
            target = resolve(value)
            if target !== nothing
                raw isa AbstractCell || _throw_unspliceable_field(name, node)
                raw[] = target
            else
                _splice_walk!(resolve, value, visited, find_named_file)
            end
        end
    end
end

# A reference leaf in a plain field, which holds no cell to take the node that it names.
_throw_unspliceable_field(name, node) =
    error("a reference sits in a plain field, ", name, " of ", typeof(node),
          ", which cannot be spliced")

# A tuple or a named tuple built again with each reference leaf in it, at any
# depth, replaced by the node that it names, or `nothing` when no leaf in it
# names a node of the set. A document in it is walked as any other.
function _splice_tuple(resolve, value::Union{Tuple,NamedTuple}, visited::IdDict, find_named_file = nothing)
    changed = false
    spliced = map(value) do element
        target = element isa Union{Tuple,NamedTuple} ?
                 _splice_tuple(resolve, element, visited, find_named_file) :
                 resolve(element)
        target === nothing || (changed = true; return target)
        _splice_walk!(resolve, element, visited, find_named_file)
        element
    end
    changed ? spliced : nothing
end

# The node a reference leaf names, or `nothing` when the leaf is not a reference
# or names a file outside the set. `file(…)` names the file document, in a slot
# as well as in the argument of another verb; `node(file(…), "")` names its root.
function _splice_target(project, index, leaf, tolerant::Bool = false)
    marker = find_reference_marker(leaf)
    marker === nothing && return nothing
    expression = _parse_marker_expression(marker)
    expression === nothing &&
        error("load_project: not a marker expression: ", repr(marker))
    target = try
        _evaluate_splice(project, index, expression)
    catch e
        tolerant || rethrow()
        @warn "a marker of this set was left as it is" marker = marker reason =
            first(split(sprint(showerror, e), "\n"))
        nothing
    end
    target
end

"""
    splice_held_files!(content, base_dir, find_file) -> content

Replace each reference leaf of `content` whose marker is a whole `file("p")` with
what `find_file(path)` answers for the absolute path of `p` against `base_dir`, and
answer the content: `content` itself, or the file that it is when the whole content
is such a leaf. `find_file` is asked once for each path, so two slots of one file
get one answer. An answer `nothing` keeps the leaf. A `node(…)`, a `section(…)` and
any other verb stay leaves. The walk goes into a tuple and a named tuple. Each
document of `content` that names a file by a path, such as an image of a page, gets
the answer of `find_file` for that path too ([`splice_named_file!`](@ref)). It reads
no disk and changes nothing outside `content`; a `find_file` can change state, as the
one of each caller does when it adds a file to the open files of an editor.

Use it where a file enters an editor, to give each file that it names the file
document that the editor holds for it.

# Example

    splice_held_files!(content, "/work", path -> get(opened_files, path, nothing))

See also `load_project` and `find_held_file`.
"""
function splice_held_files!(content, base_dir::AbstractString, find_file)
    answers = Dict{String,Any}()
    resolve = leaf -> _find_held_file_answer!(answers, leaf, base_dir, find_file)
    find_named_file = relative -> _find_named_file_answer!(answers, relative, base_dir, find_file)
    visited = IdDict{Any,Bool}()
    target = content isa Union{Tuple,NamedTuple} ?
             _splice_tuple(resolve, content, visited, find_named_file) : resolve(content)
    target !== nothing && return target
    _splice_walk!(resolve, content, visited, find_named_file)
    content
end

"""
    splice_named_file!(node, find_file) -> nothing

Give `node` the file document of each file that it names by a path, such as the
picture of an image of a page. `find_file(path)` answers the file document for
`path` as `node` writes it, against the folder of the file that holds `node`.
[`splice_held_files!`](@ref) calls it for each document of a content that enters an
editor, at the open of a file and at each load, so the answer is the editor's one file
document of that path. The default does nothing. A domain adds a method for a type
that names a file, and keeps the answer in a field of view state, which no save
writes, so the text of the file still names only the path.
"""
splice_named_file!(node, find_file) = nothing

# What `find_file` answers for the file that `leaf` names as a whole `file("p")`, or
# `nothing` for any other leaf.
function _find_held_file_answer!(answers::Dict{String,Any}, leaf, base_dir::AbstractString, find_file)
    marker = find_reference_marker(leaf)
    marker === nothing && return nothing
    expression = _parse_marker_expression(marker)
    relative = _find_file_expression_path(expression)
    relative === nothing && return nothing
    _find_named_file_answer!(answers, relative, base_dir, find_file)
end

# What `find_file` answers for the file at `relative` against `base_dir`. `answers`
# keeps one answer for each path.
function _find_named_file_answer!(answers::Dict{String,Any}, relative::AbstractString,
                                  base_dir::AbstractString, find_file)
    path = abspath(joinpath(base_dir, relative))
    haskey(answers, path) || (answers[path] = find_file(path))
    answers[path]
end

# The marker vocabulary, evaluated against the set: `file` and `node` here, a
# capitalised name as a constructor, a text of a format as the document it reads
# to, any other verb through the registry, with the arguments evaluated the same
# way. A `file` naming a file outside the set
# answers `nothing`, and so does anything built on it.
function _evaluate_splice(project, index, call::_MarkerCall)
    call.module_name === nothing || return _build_text_value(call)
    verb = call.name
    positional = Any[_evaluate_splice(project, index, a) for a in call.positional]
    keywords = Pair{Symbol,Any}[name => _evaluate_splice(project, index, a) for (name, a) in call.keywords]
    any(a -> a === nothing, positional) && return nothing
    if verb === :file
        length(positional) == 1 && positional[1] isa AbstractString ||
            error("file(…): expected one path string, got ", join(repr.(positional), ", "))
        return get(index, normpath(String(positional[1])), nothing)
    elseif verb === :node
        length(positional) == 2 && positional[2] isa AbstractString ||
            error("node(…): expected a file and a path string")
        file, text = positional
        return _evaluate_path_text(get_file_content(file), String(text))
    elseif _is_type_name(verb)
        # A capitalised name constructs the document type it names: a document
        # is a data structure, and its constructor is how one is written down.
        T = _find_pred_type(project.names, verb)
        T === nothing &&
            error("marker: ", verb, " names no loaded type that a file may build")
        return make_pred_document(T, positional, keywords)
    end
    f = get_marker_function(verb)
    f === nothing &&
        error("marker: unknown function ", verb, " in ", _canonical_marker(call),
              " — the vocabulary is (", join(marker_function_names(), ", "), ")")
    isempty(keywords) ? f(project, positional...) : f(project, positional...; keywords...)
end

_evaluate_splice(project, index, list::_MarkerList) =
    Any[_evaluate_splice(project, index, element) for element in list.elements]
_evaluate_splice(project, index, tuple::_MarkerTuple) =
    Tuple(Any[_evaluate_splice(project, index, element) for element in tuple.elements])
_evaluate_splice(project, index, mapping::_MarkerNamedTuple) =
    _make_marker_mapping(mapping, value -> _evaluate_splice(project, index, value))
_evaluate_splice(project, index, text::_MarkerText) = _read_inline_text(project.names, text.tag, text.text)
_evaluate_splice(project, index, symbol::_MarkerSymbol) = symbol.value
_evaluate_splice(project, index, name::_MarkerName) = _evaluate_marker_name(project.names, name.name)
# A literal stands for itself.
_evaluate_splice(project, index, literal) = literal

# The named tuple of `mapping`, whose values `evaluate` gives.
_make_marker_mapping(mapping::_MarkerNamedTuple, evaluate) =
    NamedTuple{Tuple(first.(mapping.fields))}(Tuple(Any[evaluate(value) for (_, value) in mapping.fields]))

"""
    parse_path_text(text::AbstractString) -> Reference

The path that `text` names, in the form that [`print_path_text`](@ref) writes:
field steps and element indices, such as `entries[2].value`. The empty text is
the empty path. Any other kind of step raises an `ArgumentError`.
"""
function parse_path_text(text::AbstractString)
    steps = ReferenceStep[]
    cursor = _MarkerCursor(strip(text))
    try
        while !_is_at_marker_end(cursor)
            push!(steps, _parse_path_step!(cursor, isempty(steps)))
        end
    catch exception
        exception isa _MarkerTextException || rethrow()
        throw(ArgumentError("a path may hold field and index steps only, got " * repr(text)))
    end
    extend_reference(EmptyReference(), steps...)
end

# The step at the cursor: `[2]`, or a name, with a `.` in front of it behind another step.
function _parse_path_step!(cursor::_MarkerCursor, is_first::Bool)
    if _peek_marker(cursor) == '['
        cursor.place += 1
        index = _parse_marker_number!(cursor)
        _expect_marker!(cursor, ']')
        index isa Int || _refuse_marker_text()
        return ElementReferenceStep(index)
    end
    is_first || _expect_marker!(cursor, '.')
    FieldReferenceStep(String(_read_marker_word!(cursor)))
end

# The empty path names the root of the file. The save writes a field step and an
# element index and nothing else, so any other step kind in a marker is an error,
# not a path.
function _evaluate_path_text(root, text::AbstractString)
    path = try
        parse_path_text(text)
    catch exception
        exception isa ArgumentError || rethrow()
        error("node(…): ", exception.msg)
    end
    evaluate_reference(root, path)
end

"""
    evaluate_marker(source::AbstractString, project::FileProject) -> Any

The value a marker body stands for, against `project`: a `file(…)` in it names
one of the project's files, and the whole is what its verb returns. What the
splice does for every reference leaf, offered to a test and to a verb's caller.
"""
function evaluate_marker(source::AbstractString, project::FileProject)
    expression = _parse_marker_expression(source)
    expression === nothing &&
        error("evaluate_marker: not a marker expression: ", repr(source))
    index = Dict{String,Any}(normpath(get_filename(file)) => file for file in project.files)
    _evaluate_splice(project, index, expression)
end
