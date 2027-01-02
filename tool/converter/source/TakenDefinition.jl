# The definitions that a program takes from the source files of Julia, because the library of Giulia does not have them. An example is
#
#     taken_definitions = ["meta.jl" => [:parseall, :_parse_string], "show.jl" => [:alignment, "summary(io::IO, t::AbstractSet)"]]
#
# For a name, the program gets each method of the function that stands in the file, with the text of Julia. As soon as the library of Giulia has a
# function or a type with the name, the program does not take it, and its calls go to the library.
#
# A text is the signature of one method, as the file writes it. The program gets this method also when the library of Giulia has the function.
# So a function of the library can get a method that only Julia has.

"""
Add the definitions of the `taken_definitions` to those of `reader`. A name or a signature that the file does not define is a failure. The other parts of the
file are no part of the program, so what the reader can not read there is no failure.
"""
function take_julia_definitions!(reader::DefinitionReader, library::GiuliaLibrary)
    names = ProgramNames(reader.rules, library)
    for (file, wanted) in reader.rules.taken_definitions
        path = joinpath(BASE_FOLDER, file)
        all_parts = DefinitionReader(reader.rules)
        read_forms!(all_parts, Base, path, Meta.parseall(read(path, String); filename = path).args, nothing, 1)
        found = [(definition, find_defined_thing(names, definition)) for definition in all_parts.definitions]
        filter!(((definition, thing),) -> thing !== nothing, found)
        # A name takes each method of a function that only Julia has. A signature takes its method always.
        entries = Union{Symbol, Expr}[entry isa Symbol ? entry : read_signature(entry) for entry in wanted]
        is_taken(definition, thing) = any(entry -> is_entry(entry, definition, thing) && (entry isa Expr || !has_library_thing(names, thing)), entries)
        lost = [text for (text, entry) in zip(wanted, entries) if !any(((definition, thing),) -> is_entry(entry, definition, thing), found)]
        append!(reader.failures, [string("julia/", file, ": the file has no definition of ", text) for text in lost])
        append!(reader.definitions, [definition for (definition, thing) in found if is_taken(definition, thing)])
    end
    return reader
end

"The signature of a method in the text of the rules, without the numbers of the lines. A text with a syntax error stops the conversion."
read_signature(text::String) = remove_lines(Meta.parse(text))

"Whether an entry of the rules means the definition of `thing`: by the name, or by the signature of one method as the file writes it."
is_entry(name::Symbol, definition::Definition, thing::Thing) = thing[2] === name
is_entry(signature::Expr, definition::Definition, thing::Thing) =
    definition.kind === :method && remove_lines(definition.written.args[1]) == signature

"Whether the library of Giulia has the function, the type or the constant `thing` of Julia."
function has_library_thing(names::ProgramNames, thing::Thing)
    meaning = find_meaning(names, thing...)
    return is_library_function(names, meaning) || haskey(INNER_FUNCTIONS, meaning.value) || meaning.value isa Type && find_library_type(names, meaning.value) !== nothing
end
