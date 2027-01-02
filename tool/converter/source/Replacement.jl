# The replacements: definitions that Leia has in a form of its own.
#
# A file with replacements belongs to the rules of a program. Each replacement has a line
# with the name of the Julia definition and its hash, then the reason, and then one
# definition in the language of Leia:
#
#     # replaces SampleProgram.get_label_size(label::Label) hash 5d41402abc4b2a76
#     # Leia has no `sizeof` of a text.
#     function get_label_size(label::Label)
#         return ncodeunits(label.text)
#     end
#
# The hash is that of the Julia definition without its comments, and after the macros of the
# program. When the definition changes, the replacement is old, and the converter refuses the
# definition until a person looks at both.
#
# A replacement can need a constant that the Julia program does not have, such as a scoped
# value. An added constant has a name of the program and no hash:
#
#     # adds SampleProgram._OPEN_SECTIONS
#     # Leia has no store of a task.
#     const _OPEN_SECTIONS = ScopedValue{Union{Nothing, Vector{String}}}(nothing)
#
# An added method has its arguments behind its name. The rules of the program define its function
# without a method, so each other definition can name it:
#
#     # adds SampleProgram.make_typed_slot(::Type{Slot}, ::Type{V}, value)
#     # Leia has no call of a type that only the run knows.
#     function make_typed_slot(::Type{Slot}, ::Type{V}, value) where {V}
#         return Slot{V}(value)
#     end
#
# An added method of a function of Julia has the module whose names it uses behind it:
#
#     # adds Base.write(stream::LineStream, text::String) in SampleProgram
#     # Julia writes a text with its address, and Leia has no such address.
#     function Base.write(stream::LineStream, text::String)
#         return write_line!(stream, text)
#     end

# Leia has no `methods`. So `VALUE_NAMES(find_shape)` in a text stands for the list of the symbols
# `name` for which the function `find_shape` of the same module has a method with the argument
# `::Val{name}`. The converter asks Julia for them, so the list is never old.
#
# Leia lists no types of a program too. So `TYPE_NAMES(find_shape_types, SampleProgram.Shape)` stands for
# the list of the types that the function `find_shape_types` of the same module gives in Julia for this type.
#
# Leia finds no type by its name in a run. So `NAME_TABLE(list_named_values)` stands for a list of pairs, such as
# `Pair{Symbol,Any}[Pair{Symbol,Any}(:Box, Box)]`. The function `list_named_values` of the same module gets the packages of the program and gives
# pairs of a name and a type, a function, a text, or the place `GlobalRef(Shapes, :LIMIT)` of a constant. The program can make a value of each type in the table. So a part has only the rows whose
# types and functions it has for another reason, as TestPart.jl says, unless the rules of the part ask for `whole_lists`. The row of `Page{Text}` needs
# both `Page` and `Text`.

"""
A replacement. `definition` names the Julia definition that it replaces, as
`get_definition_name` gives it, or the constant or the method that it adds. `hash` is empty for
an added definition. `owner` is the module whose names an added method of a function of Julia uses,
and empty for each other replacement.
"""
struct Replacement
    definition::String
    hash::String
    reason::String
    text::String
    file::String
    line::Int
    owner::String
end

Replacement(definition, hash, reason, text, file, line) = Replacement(definition, hash, reason, text, file, line, "")

"Whether the replacement is a constant or a method that the Julia program does not have."
is_added(replacement::Replacement) = isempty(replacement.hash)
get_place(replacement::Replacement) = string(basename(replacement.file), ":", replacement.line)

"""
What a run found about a replacement. `state` is `:used`, `:old` when the Julia definition
has another hash now, or `:unknown` when no definition of the run has the name. An added
constant is `:unknown` when the run has no module with its name. `hash` is
the hash of today, and `index` is the place of the definition in the program.
"""
struct ReplacementUse
    replacement::Replacement
    state::Symbol
    hash::String
    thing::Union{Thing, Nothing}
end

function read_replacements(files::Vector{String})
    replacements = Replacement[]
    for file in files
        lines = readlines(file)
        starts = findall(line -> startswith(line, r"# (replaces|adds) "), lines)
        # A definition above the first such line has no place in the program.
        for (place, line) in enumerate(lines[1:(isempty(starts) ? end : first(starts) - 1)])
            isempty(strip(line)) || startswith(line, "#") ||
                error(basename(file), ":", place, ": a definition needs a line `# replaces …` or `# adds …` above it")
        end
        for (position, start) in enumerate(starts)
            stop = position == length(starts) ? length(lines) : starts[position+1] - 1
            place = string(basename(file), ":", start)
            head = something(match(r"^# replaces (.+) hash (\S+)$", lines[start]), match(r"^# adds (Base\..+\))() in ([\w.]+)$", lines[start]), match(r"^# adds (.+)()$", lines[start]), Some(nothing))
            head === nothing && error(place, ": write `# replaces <definition> hash <hash>` or `# adds <definition>`")
            first_line = something(findfirst(line -> !startswith(line, "#"), lines[start+1:stop]), stop - start + 1) + start
            reason = join([strip(line[2:end]) for line in lines[start+1:first_line-1]], " ")
            last_line = something(findlast(line -> !isempty(strip(line)) && !startswith(line, "#"), lines[first_line:stop]), 0) + first_line - 1     # the title of the next section is no part of it
            text = strip(join(lines[first_line:last_line], "\n"))
            isempty(reason) && error(place, ": a replacement needs its reason")
            isempty(text) && error(place, ": a replacement needs a definition in Leia")
            push!(replacements, Replacement(head[1], head[2], reason, text, file, start, length(head) > 2 ? head[3] : ""))
        end
    end
    allunique(replacement.definition for replacement in replacements) || error("two replacements have one definition")
    return replacements
end

"The folder with the files of replacements for packages. The name of a file is the name of its package."
const PACKAGE_REPLACEMENT_FOLDER = normpath(joinpath(@__DIR__, "..", "library"))

"""
The files with replacements that the converter has for the modules `packages`, such as `library/JSON.leia` for the package JSON. The rules of a program
that uses these packages give them in `replacements`. The function defines each function that such a file adds, without a method.
"""
function define_package_replacements!(packages::Vector{Module})
    files = String[]
    for package in packages
        file = joinpath(PACKAGE_REPLACEMENT_FOLDER, string(nameof(package), ".leia"))
        isfile(file) || continue
        push!(files, file)
        for replacement in filter(replacement -> is_added(replacement) && isempty(replacement.owner), read_replacements([file]))
            path = Symbol.(eachsplit(first(eachsplit(replacement.definition, '(')), '.'))
            owner = foldl((place, name) -> Base.invokelatest(getglobal, place, name), path[2:end-1]; init = package)
            Base.invokelatest(isdefined, owner, last(path)) || Core.eval(owner, Expr(:function, last(path)))
        end
    end
    return files
end

"""
The name of a definition: its module and its name, and for a method also the arguments as the
source has them. A method without a name of its own, such as the call of a struct, has the
text in front of its arguments as its name. The name is one line, with one space between two words.
"""
function get_definition_name(names::ProgramNames, definition::Definition, thing::Union{Thing, Nothing})
    definition.kind === :method || return get_thing_key(names, thing)
    call = get_signature_call(definition.form.args[1])
    name = thing === nothing ? string(join(filter(!=(:Main), fullname(definition.owner)), "."), ".(", print_plain(call.args[1]), ")") : get_thing_key(names, thing)
    is_keywords(argument) = get_head(argument) === :parameters
    keywords = [print_plain(keyword) for argument in call.args[2:end] if is_keywords(argument) for keyword in argument.args]
    values = [print_plain(argument) for argument in call.args[2:end] if !is_keywords(argument)]
    return replace(string(name, "(", join(values, ", "), isempty(keywords) ? "" : string("; ", join(keywords, ", ")), ")"), r"\s+" => " ")
end

"The text of an argument."
print_plain(x) = get_head(x) === :kw ? string(print_plain(x.args[1]), " = ", print_plain(x.args[2])) : sprint(print, remove_lines(x))

remove_lines(x) = x isa Expr ? Expr(x.head, Any[remove_lines(part) for part in x.args if !(part isa LineNumberNode)]...) : x

"The text of a replacement for a definition of the module `owner`, with a list in the place of each `VALUE_NAMES(function)`."
fill_value_names(owner::Module, text::String) = replace(text, r"\bVALUE_NAMES\((\w+!?)\)" => part -> begin
    listed = find_value_names(Base.invokelatest(getglobal, owner, Symbol(chop(part, head = 12, tail = 1))))
    string("Symbol[", join((string(":", name) for name in listed), ", "), "]")
end)

"""
The words of a text of Leia that can be a name of the program, and the parts of the text that have no names: a character, a text, a comment and
a mark such as `TYPE_NAMES(function, type)`.
Such a word begins with a capital letter, or stands before a bracket as the name of a function. The names of modules can stand before it, as in `Shapes.draw(`.
`Base.parse(` names the function of the library, also when the program has a function with this name. A method of the library begins with `function Base.`.
Leia has the name `Base.Condition` for the type with this name in Julia, so this word stays.
"""
const PROGRAM_WORDS = r"'(?:[^'\\]|\\.)+'|function Base\.|(?:VALUE_NAMES|TYPE_NAMES|NAME_TABLE)\([^)]*\)|\"(?:[^\"\\]++|\\.)*+\"|#[^\n]*|(?<![\w.])(?<![^:]:)(?:[A-Z]\w*+\.)*+(?:[A-Z]\w*+(?!!)|[a-z_]\w*+!?+(?=\())"

"The name that Leia has for the thing with the name `name` in the module `Base` of Julia."
function find_library_name(name::Symbol)
    value = isdefined(Base, name) ? getglobal(Base, name) : nothing
    return value isa Type ? get(LEIA_TYPES, value, get(LIBRARY_TYPE_NAMES, value, String(name))) : String(name)
end

"""
The text of a replacement for a definition of the module `owner`. A replacement names a type, a constant and a function of the program as Julia
does. Such a thing can have another name in Leia, because the library of Leia or another package has its name too. This name takes its place.
The name of a module of the program goes away, because Leia has no modules. A constant whose name begins with a small letter needs its name
of Leia in the text.
"""
fill_program_names(names::ProgramNames, owner::Module, text::String) = replace(text, PROGRAM_WORDS => word -> begin
    (isletter(first(word)) || first(word) == '_') && !occursin(r"[ (]", word) || return word
    path = Symbol.(eachsplit(word, '.'))
    path[1] === :Base && return find_library_name(last(path))
    place = owner
    for name in path[1:end-1]
        meaning = find_meaning(names, place, name)
        meaning.kind === :module && is_own_module(names, meaning.value) || return word
        place = meaning.value
    end
    meaning = find_meaning(names, place, last(path))
    meaning.kind in (:type, :function, :constant, :global) ? get(names.names, meaning.thing, String(last(path))) : word
end)

"The mark in a replacement that stands for the types that a function gives for a type."
const TYPE_NAMES_MARK = r"\bTYPE_NAMES\((\w+), ([\w.]+)\)"

"The text of a replacement for a definition of the module `owner`, with a list in the place of each `TYPE_NAMES(function, type)`."
fill_type_names(names::ProgramNames, owner::Module, text::String) = replace(text, TYPE_NAMES_MARK => part -> begin
    asked, path = match(r"\((\w+), ([\w.]+)\)", part)
    type = foldl((place, name) -> Base.invokelatest(getglobal, place, Symbol(name)), eachsplit(path, '.'); init = Main)
    types = Base.invokelatest(Base.invokelatest(getglobal, owner, Symbol(asked)), type)
    string("Type[", join((get_name(names, (parentmodule(listed), nameof(listed))) for listed in types), ", "), "]")
end)

"The mark in a replacement that stands for the pairs of a name and a value that a function gives."
const NAME_TABLE_MARK = r"\bNAME_TABLE\((\w+)\)"

"The text of a replacement for a definition of the module `owner`, with a list of pairs in the place of each `NAME_TABLE(function)`."
fill_name_tables(names::ProgramNames, owner::Module, text::String) = replace(text, NAME_TABLE_MARK => part -> begin
    asked = Base.invokelatest(getglobal, owner, Symbol(match(NAME_TABLE_MARK, part)[1]))
    c = Conversion(names, owner)
    find_thing(value) = value isa GlobalRef ? (value.mod, value.name) : (parentmodule(value), nameof(value))
    write_named_value(value) = value isa String ? write_text!(c, value) : value isa Type ? write_type_value!(c, value) : get_name(names, find_thing(value))
    function is_there(value)
        value isa String && return true
        thing = find_thing(value)
        return haskey(names.names, thing) && keeps_listed_things!(names, value isa Type ? collect_type_things!(Thing[], names, value) : Thing[thing])
    end
    rows = filter(row -> is_there(last(row)), Base.invokelatest(asked, names.rules.packages))
    string("Pair{Symbol,Any}[", join((string("Pair{Symbol,Any}(", write_quoted!(c, name), ", ", write_named_value(value), ")") for (name, value) in rows), ", "), "]")
end)

"The symbols `name` for which the function `value` has a method whose first argument has the type `Val{name}`, in the order of their letters."
function find_value_names(value)
    names = Symbol[]
    for method in Base.invokelatest(methods, value)
        types = Base.unwrap_unionall(method.sig).parameters
        type = length(types) > 1 ? types[2] : nothing
        type isa DataType && type <: Val && type.parameters[1] isa Symbol && push!(names, type.parameters[1])
    end
    return sort!(unique!(names))
end

"The hash of a definition without its comments, its docstrings and the places of its lines."
compute_definition_hash(definition::Definition) = bytes2hex(sha256(sprint(print_code, definition.form)))[1:16]

"Print code with one text for equal code. A name that a macro made loses its number, which differs from run to run."
function print_code(io::IO, x)
    if x isa Expr
        parts = filter(part -> !(part isa LineNumberNode), x.args)
        x.head === :struct && (parts = Any[parts[1:end-1]; Expr(:block, filter(part -> !(part isa String), parts[end].args)...)])
        print(io, "(", x.head)
        foreach(part -> (print(io, " "); print_code(io, part)), parts)
        print(io, ")")
    elseif x isa Union{Symbol, GlobalRef}
        print(io, replace(string(x), r"#\d+(?=#|$)" => ""))
    elseif x isa Union{LibraryMacro, UnexpandedMacro}
        print(io, x.name)
    elseif x isa QuoteNode
        print_code(io, Expr(:quote, x.value))
    else
        show(io, x)
    end
end

"""
The added definitions. Each one has the module of a definition of the program, and a value or a
body that `use_replacement` puts its text in place of. So the definition gets its name in Leia
as each other one does.
"""
function make_added_definitions(definitions::Vector{Definition}, replacements::Vector{Replacement})
    owners = Dict(join(filter(!=(:Main), fullname(owner)), ".") => owner for owner in unique(definition.owner for definition in definitions))
    added = Definition[]
    for replacement in filter(is_added, replacements)
        path, name, arguments = match(r"^(?:([^(]*)\.)?([^.(]+)(\(.*)?$", replacement.definition)
        is_of_julia = !isempty(replacement.owner)
        owner = get(owners, is_of_julia ? replacement.owner : path, nothing)
        owner === nothing && continue
        kind = arguments === nothing ? :constant : :method
        is_there = isdefined(owner, Symbol(name))
        kind === :constant && is_there && error(get_place(replacement), ": the program has ", replacement.definition, " already")
        kind === :method && !is_of_julia && !(is_there && isempty(methods(getglobal(owner, Symbol(name))))) &&
            error(get_place(replacement), ": the rules must define the function ", path, ".", name, " without a method")
        form = kind === :constant ? Expr(:const, Expr(:(=), Symbol(name), nothing)) : Expr(:function, Meta.parse(is_of_julia ? replacement.definition : string(name, arguments)), Expr(:block, nothing))
        push!(added, Definition(kind, owner, replacement.file, replacement.line, form, form, kind === :method ? ADDED : nothing))
    end
    return added
end

"The name of the definition of a replacement, as [`get_definition_name`](@ref) gives it. The line of an added method can have a `where` behind its arguments, which the name does not have."
get_replaced_name(replacement::Replacement) = is_added(replacement) ? replace(replacement.definition, r"(?<=\)) where .*$" => "") : replacement.definition

"The replacement of each definition that has one, by the place of the definition, and what the run found about each replacement."
function match_replacements(names::ProgramNames, definitions::Vector{Definition}, replacements::Vector{Replacement})
    found = Dict{Int, ReplacementUse}(); uses = ReplacementUse[]
    isempty(replacements) && return found, uses
    places = Dict{String, Vector{Int}}()
    for (index, definition) in enumerate(definitions)
        definition.kind in (:method, :constant) || makes_type(definition) || continue
        thing = find_defined_thing(names, definition)
        thing === nothing && definition.kind !== :method || push!(get!(places, get_definition_name(names, definition, thing), Int[]), index)
    end
    for replacement in replacements
        indices = get(places, get_replaced_name(replacement), Int[])
        length(indices) > 1 && error(get_place(replacement), ": ", length(indices), " definitions have the name ", replacement.definition)
        if isempty(indices)
            push!(uses, ReplacementUse(replacement, :unknown, "", nothing))
            continue
        end
        definition = definitions[only(indices)]
        hash = is_added(replacement) ? "" : compute_definition_hash(definition)
        use = ReplacementUse(replacement, hash == replacement.hash ? :used : :old, hash, find_defined_thing(names, definition))
        found[only(indices)] = use
        push!(uses, use)
    end
    return found, uses
end

"The things of the program that a text in the language of Leia names. A symbol such as `:name` names nothing, and the end of a range such as `1:count` does."
function find_named_things(names::ProgramNames, text::String)
    words = Set(found.match for found in eachmatch(r"\w+!?", replace(text, r"(?<![:\w)\]]):\w+!?" => "")))
    return Set{Need}(Need(thing, -1) for (thing, name) in names.names if name in words)
end
