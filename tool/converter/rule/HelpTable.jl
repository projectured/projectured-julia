"""
The texts of the help of ProjecturEd as a table, for a language that has no list of its types and no
docstrings. Julia reads its loaded modules one time, when it expands [`@julia_text`](@ref) and
[`@julia_types`](@ref), and the functions here build the trees of the help and answer a question for a
docstring from the text.
"""
module HelpTable

import ProjecturedKernel, ProjecturedPlatform
using ProjecturedPlatform.CollectionModule: CellVector
using ProjecturedKernel.ToolModule: ToolModule
using ProjecturedPlatform.HelpModule: HelpModule, HelpEntry, HelpGroup, DocumentTypeList, ProjectionList

# A text has one record for each group and each entry of the tree. A record has parts, a part can have
# items, and an item can have pieces. The marks between them are the separators of ASCII.
const RECORD_END = '\x1e'
const PART_END = '\x1f'
const ITEM_END = '\x1d'
const PIECE_END = '\x1c'

# ── the text, which only Julia writes ──

"The literal text that `expression` gives in Julia when the program is written."
macro julia_text(expression)
    return Base.invokelatest(Core.eval, __module__, expression)::String
end

"The list of the types that `expression` gives in Julia when the program is written."
macro julia_types(expression)
    types = Base.invokelatest(Core.eval, __module__, expression)::Vector{Type}
    return Expr(:ref, GlobalRef(Core, :Type), (GlobalRef(parentmodule(type), nameof(type)) for type in types)...)
end

"The types in the tree of `list`, in the order of their names with the paths of their modules."
collect_listed_types(list) = sort!(Type[HelpModule._collect_help_types(list)...]; by = type -> (string(nameof(type)), string(parentmodule(type))))

"The text of the tree of `list`: a record for each group, and under it those of its groups or of its entries."
function write_help_text(list)
    HelpModule.update_help_groups!(list)
    types = collect_listed_types(list)
    records = String[]
    foreach(group -> write_help_records!(records, group, "G", types), list.children)
    return join(records, RECORD_END)
end

function write_help_records!(records, group::HelpGroup, mark, types)
    push!(records, join((mark, group.name, group.count, group.description), PART_END))
    foreach(child -> write_help_records!(records, child, "S", types), group.children)
    return nothing
end

function write_help_records!(records, entry::HelpEntry, mark, types)
    type = entry.type
    join_pieces(items) = join((join(item, PIECE_END) for item in items), ITEM_END)
    docstrings = sort!(collect(ToolModule.collect_field_docstrings(type)); by = first)
    push!(records, join(("E", entry.name, HelpModule._get_help_module_path(entry), findfirst(==(type), types),
        entry.creatable ? "yes" : "no", entry.typed, entry.supertypes, join(ToolModule._find_docstring_texts(type), ITEM_END),
        join_pieces((field.name, field.type, field.description) for field in entry.fields), join_pieces(docstrings)), PART_END))
    return nothing
end

"""
The language that runs the program, for the page About: Giulia and its commit. The variable `GIULIA_COMMIT` names the commit, because a build can take another one
than the file `giulia-commit` of the converter.
"""
get_language_text() = string("Giulia ", first(get(() -> strip(read(joinpath(@__DIR__, "..", "giulia-commit"), String)), ENV, "GIULIA_COMMIT"), 9))

const DOCUMENT_TEXT = @julia_text write_help_text(DocumentTypeList())
const PROJECTION_TEXT = @julia_text write_help_text(ProjectionList())
const PACKAGE_VERSION = @julia_text HelpModule._get_package_version()
const LANGUAGE_TEXT = @julia_text get_language_text()

"The types in the tree of the documents. A record of `DOCUMENT_TEXT` has the place of its type in this list."
list_document_types()::Vector{Type} = @julia_types collect_listed_types(DocumentTypeList())

"The types in the tree of the projections. A record of `PROJECTION_TEXT` has the place of its type in this list."
list_projection_types()::Vector{Type} = @julia_types collect_listed_types(ProjectionList())

# ── the tree and the docstrings from the text ──

"The parts of `text` between the marks `separator`. An empty text has no part."
function split_help_text(text::String, separator::Char)
    parts = String[]
    isempty(text) && return parts
    for part in split(text, separator)
        push!(parts, String(part))
    end
    return parts
end

"The groups of the packages in the tree that `text` describes. `types` has the types of the tree."
function make_help_groups(text::String, types::Vector{Type})
    packages = Any[]
    slices = Any[]
    entries = Any[]
    package = String[]
    slice = String[]
    for record in split_help_text(text, RECORD_END)
        parts = split_help_text(record, PART_END)
        if parts[1] == "E"
            push!(entries, make_help_entry(parts, types))
        else
            if !isempty(slice)
                push!(slices, make_help_group(slice, entries))
                entries = Any[]
            end
            if parts[1] == "S"
                slice = parts
            else
                isempty(package) || push!(packages, make_help_group(package, isempty(slices) ? entries : slices))
                slices = Any[]
                entries = Any[]
                package = parts
                slice = String[]
            end
        end
    end
    isempty(slice) || push!(slices, make_help_group(slice, entries))
    isempty(package) || push!(packages, make_help_group(package, isempty(slices) ? entries : slices))
    return packages
end

make_help_group(parts::Vector{String}, children::Vector{Any}) = HelpGroup(parts[2], parse(Int, parts[3]), parts[4], CellVector(children))

"The entry that a record describes: its description and its text come from the docstrings, as the help computes them."
function make_help_entry(parts::Vector{String}, types::Vector{Type})
    description = ""
    text = ""
    for docstring in split_help_text(parts[8], ITEM_END)
        if isempty(description)
            description = ToolModule._find_first_paragraph(docstring)
        end
        if isempty(text) && !isempty(strip(docstring))
            text = String(rstrip(lstrip(==('\n'), docstring)))
        end
    end
    fields = Any[]
    for item in split_help_text(parts[9], ITEM_END)
        pieces = split_help_text(item, PIECE_END)
        push!(fields, (name = pieces[1], type = pieces[2], description = pieces[3]))
    end
    return HelpEntry(parts[2], types[parse(Int, parts[4])], parts[5] == "yes", parts[6], description, text, parts[7], fields)
end

"The parts of the record of the type with the name `name`."
function find_help_record(name::String)
    for text in (DOCUMENT_TEXT, PROJECTION_TEXT)
        head = string(RECORD_END, "E", PART_END, name, PART_END)
        found = findfirst(head, text)
        if found !== nothing
            start = first(found) + 1
            stop = findnext(RECORD_END, text, start)
            return split_help_text(stop === nothing ? text[start:end] : text[start:prevind(text, stop)], PART_END)
        end
    end
    error(string("the texts of the help have no type ", name))
end

"The path of the module that defines the type with the name `name`."
find_type_module(name::String) = find_help_record(name)[3]

"The docstrings of the type with the name `name`."
find_type_docstrings(name::String) = split_help_text(find_help_record(name)[8], ITEM_END)

"The docstrings of the fields of the type with the name `name`, by the names of the fields."
function find_field_docstrings(name::String)
    found = Dict{Symbol, String}()
    for item in split_help_text(find_help_record(name)[10], ITEM_END)
        pieces = split_help_text(item, PIECE_END)
        found[Symbol(pieces[1])] = pieces[2]
    end
    return found
end

end # module
