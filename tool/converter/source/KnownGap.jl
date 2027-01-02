# The definitions whose form Giulia does not have yet, as the rules of a program name them:
#
#     known_gaps = ["706" => ["DataStructures.set_item!(list, item)"]]
#
# Without a row, such a method gets its stop only after an answer of Giulia, and its callers show their next errors in the next
# round. A row names the gap, so it goes away when Giulia takes the form. A run without stops asks Giulia for the own text of
# each refused method, and its report then has each row that Giulia does not need.

"""
Refuse each method and each struct that the `known_gaps` of the rules name, with its gap as the reason. So a method stops and a struct stays out before Giulia gets the program.
A name without a definition is an error, because the row then hides that the definition changed.
"""
function refuse_known_gaps!(program::ConvertedProgram)
    gaps = Dict(name => gap for (gap, names) in program.names.rules.known_gaps for name in names)
    isempty(gaps) && return nothing
    found = Set{String}()
    for converted in program.definitions
        converted.definition.kind in (:method, :struct) || continue
        name = get_definition_name(program.names, converted.definition, converted.thing)
        haskey(gaps, name) || continue
        push!(found, name)
        converted.reasons[Reason(:known_gap, gaps[name])] = 1
    end
    lost = sort!(collect(setdiff(keys(gaps), found)))
    isempty(lost) || error("the rules name a known gap of these definitions, and the program does not have them: ", join(lost, "; "))
    return nothing
end

"Whether the rules name a gap of this definition. Its text has no reason of its own, so no form of it works in Giulia."
has_known_gap(converted::ConvertedDefinition) = any(reason -> reason.kind === :known_gap, keys(converted.reasons))
