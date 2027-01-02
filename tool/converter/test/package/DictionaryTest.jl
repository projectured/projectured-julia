# Tests the dictionaries of two packages: the answers and the order of the keys after many deletes, with keys of each kind.
#
# The converter takes only a function with `@test` in itself as a test. So each helper gives the steps with a wrong answer, and the test compares this list.
module DictionaryTest
using Test
using OrderedCollections: OrderedDict, OrderedSet
using DataStructures: RobinDict

# A key that has only bits, and a key that holds an address.
struct Place
    row::Int
    column::Int
end

struct Label
    text::String
    number::Int
end

"Put 1,000 keys into an empty dictionary, take half of them out of the middle, and put 100 of these in again. Each key keeps the place of its last insert."
function find_order_faults(dictionary, names)
    faults = String[]
    for place in 1:1000
        dictionary[names[place]] = place
    end
    length(dictionary) == 1000 && collect(keys(dictionary)) == names && collect(values(dictionary)) == collect(1:1000) || push!(faults, "1,000 keys")
    all(place -> dictionary[names[place]] == place, 1:1000) || push!(faults, "the values of 1,000 keys")
    for place in 251:750
        delete!(dictionary, names[place])
    end
    delete!(dictionary, names[300])
    length(dictionary) == 500 && !haskey(dictionary, names[300]) && haskey(dictionary, names[250]) && get(dictionary, names[300], -1) == -1 || push!(faults, "500 keys less")
    for place in 500:-1:401
        dictionary[names[place]] = -place
    end
    order = [collect(1:250); collect(751:1000); collect(500:-1:401)]
    length(dictionary) == 600 && collect(keys(dictionary)) == [names[place] for place in order] || push!(faults, "100 keys again")
    all(place -> dictionary[names[place]] == (400 < place <= 500 ? -place : place), order) || push!(faults, "the values of 100 keys again")
    [value for (_, value) in dictionary] == [400 < place <= 500 ? -place : place for place in order] || push!(faults, "a loop over the entries")
    pop!(dictionary, names[1]) == 1 && first(keys(dictionary)) == names[2] && length(dictionary) == 599 || push!(faults, "`pop!`")
    empty!(dictionary)
    isempty(dictionary) && !haskey(dictionary, names[2]) || push!(faults, "`empty!`")
    dictionary[names[5]] = 5
    collect(keys(dictionary)) == [names[5]] || push!(faults, "a key after `empty!`")
    return faults
end

function test_numbers_and_texts_as_keys()
    @test find_order_faults(OrderedDict{Int,Int}(), [7 * place for place in 1:1000]) == String[]
    @test find_order_faults(OrderedDict{String,Int}(), [string("key ", place) for place in 1:1000]) == String[]
end

function test_keys_of_other_types()
    @test find_order_faults(OrderedDict{Symbol,Int}(), [Symbol("key", place) for place in 1:1000]) == String[]
    @test find_order_faults(OrderedDict{Place,Int}(), [Place(place, -place) for place in 1:1000]) == String[]
    @test find_order_faults(OrderedDict{Label,Int}(), [Label(string(place), place) for place in 1:1000]) == String[]
    @test find_order_faults(OrderedDict{Any,Any}(), Any[isodd(place) ? place : string(place) for place in 1:1000]) == String[]
end

"A dictionary that grows while old keys go: it has the last 100 keys."
function has_last_keys(dictionary, make_key)
    for place in 1:3000
        dictionary[make_key(place)] = place
        place > 100 && delete!(dictionary, make_key(place - 100))
    end
    return length(dictionary) == 100 && collect(values(dictionary)) == collect(2901:3000) && collect(keys(dictionary)) == [make_key(place) for place in 2901:3000]
end

function test_growing_dictionaries()
    @test has_last_keys(OrderedDict{Int,Int}(), identity)
    @test has_last_keys(OrderedDict{String,Int}(), place -> string("key ", place))
    sized = sizehint!(OrderedDict{String,Int}(), 500)
    @test has_last_keys(sized, place -> string("key ", place))
    other = copy(sized)
    delete!(other, "key 2950")
    @test length(other) == 99 && length(sized) == 100 && !haskey(other, "key 2950") && sized["key 2950"] == 2950
end

"The same steps as for a dictionary, with the members of a set."
function find_set_faults(set, names)
    faults = String[]
    for name in names
        push!(set, name)
    end
    push!(set, names[1])
    length(set) == 1000 && collect(set) == names || push!(faults, "1,000 members")
    for place in 251:750
        delete!(set, names[place])
    end
    length(set) == 500 && !(names[300] in set) && names[250] in set || push!(faults, "500 members less")
    push!(set, names[500])
    push!(set, names[400])
    collect(set) == [names[1:250]; names[751:1000]; names[500]; names[400]] || push!(faults, "two members again")
    pop!(set, names[1]) == names[1] && length(set) == 501 || push!(faults, "`pop!`")
    return faults
end

function test_ordered_sets()
    @test find_set_faults(OrderedSet{Int}(), [7 * place for place in 1:1000]) == String[]
    @test find_set_faults(OrderedSet{String}(), [string("key ", place) for place in 1:1000]) == String[]
    @test find_set_faults(OrderedSet{Symbol}(), [Symbol("key", place) for place in 1:1000]) == String[]
    @test find_set_faults(OrderedSet{Label}(), [Label(string(place), place) for place in 1:1000]) == String[]
end

"The order of the keys in this table comes from their hashes, so the test compares it with a `Dict`."
function find_table_faults(table, model, names)
    faults = String[]
    for place in 1:1000
        table[names[place]] = place
        model[names[place]] = place
    end
    for place in 251:750
        delete!(table, names[place])
        delete!(model, names[place])
    end
    length(table) == 500 && !haskey(table, names[300]) && get(table, names[300], -1) == -1 || push!(faults, "500 keys less")
    for place in 500:-1:401
        table[names[place]] = -place
        model[names[place]] = -place
    end
    length(table) == 600 && all(name -> get(table, name, 0) == get(model, name, 0), names) || push!(faults, "100 keys again")
    sort!(collect(values(table))) == sort!(collect(values(model))) && length(unique(collect(keys(table)))) == 600 || push!(faults, "all keys and values")
    for place in 1001:4000
        table[names[1]] = place
        delete!(table, names[1])
    end
    length(table) == 599 && !haskey(table, names[1]) && table[names[2]] == 2 || push!(faults, "one key that comes and goes")
    return faults
end

function test_hash_tables()
    @test find_table_faults(RobinDict{Int,Int}(), Dict{Int,Int}(), [7 * place for place in 1:1000]) == String[]
    @test find_table_faults(RobinDict{String,Int}(), Dict{String,Int}(), [string("key ", place) for place in 1:1000]) == String[]
    @test find_table_faults(RobinDict{Symbol,Int}(), Dict{Symbol,Int}(), [Symbol("key", place) for place in 1:1000]) == String[]
    @test find_table_faults(RobinDict{Label,Int}(), Dict{Label,Int}(), [Label(string(place), place) for place in 1:1000]) == String[]
end

# A deleted key does not come back when the dictionary closes its gaps.
function test_deleted_keys()
    dictionary = OrderedDict{String,String}("a" => "1", "b" => "2", "c" => "3")
    delete!(dictionary, "b")
    @test collect(keys(dictionary)) == ["a", "c"]
    @test collect(values(dictionary)) == ["1", "3"] && length(dictionary) == 2
    @test !haskey(dictionary, "b")
    @test_throws KeyError dictionary["b"]
end

end # module
