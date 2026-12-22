# The replacements: definitions that Giulia has in a form of its own.
#
# A file with replacements belongs to the rules of a program. Each replacement has a line
# with the name of the Julia definition and its hash, then the reason, and then one
# definition in the language of Giulia:
#
#     # replaces SampleProgram.get_label_size(label::Label) hash 5d41402abc4b2a76
#     # Giulia has no `sizeof` of a text.
#     function get_label_size(label::Label)
#         return ncodeunits(label.text)
#     end
#
# The hash is that of the Julia definition without its comments, and after the macros of the
# program. When the definition changes, the replacement is old, and the converter refuses the
# definition until a person looks at both.

"""
A replacement. `definition` names the Julia definition that it replaces, as
`get_definition_name` gives it, and `place` is its file with the line.
"""
struct Replacement
    definition::String
    hash::String
    reason::String
    text::String
    place::String
end

"""
What a run found about a replacement. `state` is `:used`, `:old` when the Julia definition
has another hash now, or `:unknown` when no definition of the run has the name. `hash` is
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
        starts = findall(line -> startswith(line, "# replaces "), lines)
        for (position, start) in enumerate(starts)
            stop = position == length(starts) ? length(lines) : starts[position+1] - 1
            place = string(basename(file), ":", start)
            head = match(r"^# replaces (.+) hash (\S+)$", lines[start])
            head === nothing && error(place, ": write `# replaces <definition> hash <hash>`")
            first_line = something(findfirst(line -> !startswith(line, "#"), lines[start+1:stop]), stop - start + 1) + start
            reason = join([strip(line[2:end]) for line in lines[start+1:first_line-1]], " ")
            text = strip(join(lines[first_line:stop], "\n"))
            isempty(reason) && error(place, ": a replacement needs its reason")
            isempty(text) && error(place, ": a replacement needs a definition in Giulia")
            push!(replacements, Replacement(head[1], head[2], reason, text, place))
        end
    end
    allunique(replacement.definition for replacement in replacements) || error("two replacements have one definition")
    return replacements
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

"The replacement of each definition that has one, by the place of the definition, and what the run found about each replacement."
function match_replacements(names::ProgramNames, definitions::Vector{Definition}, replacements::Vector{Replacement})
    found = Dict{Int, ReplacementUse}(); uses = ReplacementUse[]
    isempty(replacements) && return found, uses
    places = Dict{String, Vector{Int}}()
    for (index, definition) in enumerate(definitions)
        definition.kind in (:method, :struct, :abstract_type, :constant) || continue
        thing = find_defined_thing(names, definition)
        thing === nothing || push!(get!(places, get_definition_name(names, definition, thing), Int[]), index)
    end
    for replacement in replacements
        indices = get(places, replacement.definition, Int[])
        length(indices) > 1 && error(replacement.place, ": ", length(indices), " definitions have the name ", replacement.definition)
        if isempty(indices)
            push!(uses, ReplacementUse(replacement, :unknown, "", nothing))
            continue
        end
        definition = definitions[only(indices)]
        hash = compute_definition_hash(definition)
        use = ReplacementUse(replacement, hash == replacement.hash ? :used : :old, hash, find_defined_thing(names, definition))
        found[only(indices)] = use
        push!(uses, use)
    end
    return found, uses
end

"The things of the program that a text in the language of Giulia names."
function find_named_things(names::ProgramNames, text::String)
    words = Set(found.match for found in eachmatch(r"\w+!?", text))
    return Set{Need}(Need(thing, -1) for (thing, name) in names.names if name in words)
end
