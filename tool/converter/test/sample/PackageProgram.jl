"""
A small program with forms that packages have: a struct whose limit names another type in its braces, a macro that asks for the name of the
function around it, methods of a type for `parse`, `tryparse` and `string`, macros around a line of the log and a task, and a question for the
methods of a function in a field, the numbers of a version, values that nobody can know before, and values that belong to a task.
"""
module PackageProgram

using Logging
using Random: RandomDevice
using UUIDs: uuid4

# ── a limit that names another type of the braces ───────────────────────────

const ItemList{T} = Union{Tuple{Vararg{T}}, AbstractVector{T}}

"Names with their values, in two lists or in two tuples."
struct Pairing{K, V, L <: ItemList{K}, M <: ItemList{V}}
    names::L
    values::M

    function Pairing{K, V, L, M}(names, values) where {K, V, L, M}
        length(names) == length(values) || throw(ArgumentError("a name has no value"))
        return new{K, V, L, M}(names, values)
    end
    Pairing{K, V, <:Tuple, <:Tuple}() where {K, V} = new{K, V, Tuple{}, Tuple{}}((), ())
end

const OpenPairing{K, V} = Pairing{K, V, <:AbstractVector{K}, <:AbstractVector{V}}
const FixedPairing{K, V} = Pairing{K, V, <:Tuple, <:Tuple}

Pairing{K, V}(names::L, values::M) where {K, V, L <: ItemList, M <: ItemList} = Pairing{K, V, L, M}(names, values)
Pairing(names::L, values::M) where {L <: ItemList, M <: ItemList} = Pairing{eltype(L), eltype(M)}(names, values)

# One pair fits each of these three constructors, and the last one takes the fewest types.
function Pairing{K, V}(pairs) where {K, V}
    names = K[]; values = V[]
    for (name, value) in pairs
        push!(names, name)
        push!(values, value)
    end
    return Pairing{K, V}(names, values)
end
Pairing{K, V}(pairs...) where {K, V} = Pairing{K, V}(pairs)
Pairing{K, V}(pair::Pair) where {K, V} = Pairing{K, V}(K[first(pair)], V[last(pair)])

"The value of `name`, which goes away. Only lists can lose a value."
function take_value!(pairing::OpenPairing, name)
    place = findfirst(==(name), pairing.names)
    place === nothing && return nothing
    deleteat!(pairing.names, place)
    return popat!(pairing.values, place)
end
take_value!(::FixedPairing, name) = throw(ArgumentError("a tuple keeps its values"))

function add_value!(pairing::OpenPairing{K, V}, name, value) where {K, V}
    push!(pairing.names, convert(K, name))
    push!(pairing.values, convert(V, value))
    return pairing
end

get_name_type(::Pairing{K}) where {K} = K
get_value_type(::Pairing{K, V}) where {K, V} = V

# ── the name of the function around a macro ─────────────────────────────────

"The name of the function in which the macro stands, or `nothing` outside of a function."
make_own_name() = :($(esc(Expr(:isdefined, Symbol("#self#")))) ? nameof($(esc(Symbol("#self#")))) : nothing)

@noinline make_problem(text::String, name) = ArgumentError(string(name === nothing ? "unknown" : name, "() needs ", text))

"Throws when `condition` is false."
macro need(condition, text = string("`", condition, "`"))
    return :($(esc(condition)) || throw(make_problem($(esc(text)), $(make_own_name()))))
end

function divide_evenly(count::Int, parts::Int)
    @need parts > 0
    @need count % parts == 0 "a count without a rest"
    return count ÷ parts
end

"Julia names the body of a method with keywords with a number, as `#take_part#7`."
function take_part(items::Vector{Int}; place::Int = 1)
    @need place <= length(items)
    return items[place]
end

"Whether Julia has `errormonitor`, which older ones do not have."
has_monitor() = @isdefined(errormonitor) ? "new" : "old"

# ── methods for functions of the language ───────────────────────────────────

struct Edition
    major::Int
    minor::Int
end

function Base.parse(::Type{Edition}, text::AbstractString)
    edition = tryparse(Edition, text)
    edition === nothing && throw(ArgumentError(string("no edition: ", text)))
    return edition
end

function Base.tryparse(::Type{Edition}, text::AbstractString)
    parts = split(text, '.')
    length(parts) == 2 || return nothing
    major, minor = tryparse(Int, parts[1]), tryparse(Int, parts[2])
    return major === nothing || minor === nothing ? nothing : Edition(major, minor)
end

Base.string(edition::Edition) = string(edition.major, '.', edition.minor)
Base.print(io::IO, edition::Edition) = print(io, string(edition))
Base.show(io::IO, edition::Edition) = print(io, "Edition(\"", edition, "\")")

Edition(text::AbstractString) = parse(Edition, text)
name_edition(edition::Edition) = string("edition ", edition)
get_edition_text(value) = string(value)

const ByteList = Union{AbstractVector{UInt8}, NTuple{N, UInt8} where N}

"The sum of the bytes in a list or in a tuple with any count of bytes."
add_bytes(bytes::ByteList) = sum(Int, bytes; init = 0)

"The type of the keys that a dictionary with the keys of all these dictionaries needs."
function find_key_type(table::AbstractDict, others::AbstractDict...)
    type = keytype(table)
    for other in others
        type = promote_type(type, keytype(other))
    end
    return type
end

"The first word with this many letters. The line behind the loop never runs, and the packages write such a line for the reader."
function find_word(words, size::Int)
    place = 1
    while true
        length(words[place]) == size && return words[place]
        place += 1
    end
    @assert false "Unreachable!"
end

"The words of a text, which one call after the other reads."
struct WordReader <: IO
    words::Vector{String}
end

Base.read(reader::WordReader, count::Int) = splice!(reader.words, 1:count)
read_words(reader::WordReader, count::Int) = read(reader, count)

"The number in the next four bytes. `read` of the language reads it, also when the program has methods for its own reader."
read_mark(io::IO) = Int(read(io, Int32))

# ── a `rethrow` with an exception, and a task in a group of threads ─────────

"The number in the text, or -1 for a text without one. Each other error goes on."
function read_number(text)
    try
        return parse(Int, text)
    catch problem
        problem isa ArgumentError || rethrow(problem)
        return -1
    end
end

"The error of the text as an error of its own."
function read_number_or_stop(text::String)
    try
        return parse(Int, text)
    catch
        rethrow(DomainError(text, "no number"))
    end
end

count_in_group(count::Int) = fetch(Threads.@spawn :interactive sum(1:count))

"A task in the group for short work."
macro spawn_short(work)
    return esc(:(Threads.@spawn :interactive $work))
end

function count_in_own_group(count::Int)
    task = @spawn_short begin
        half = count ÷ 2
        sum(1:half) + sum(half+1:count)
    end
    return fetch(task)
end

"The end of `@sync` waits also for the tasks that a macro of the program starts."
function double_in_own_group(numbers::Vector{Int})
    doubles = zeros(Int, length(numbers))
    @sync for (place, number) in enumerate(numbers)
        @spawn_short (yield(); doubles[place] = 2 * number)
    end
    return doubles
end

# ── a macro around a line of the log ────────────────────────────────────────

"A line of the log with the level `level`. A package can count its lines before it writes them."
macro note(level, message, values...)
    return quote
        LINE_COUNT[] += 1
        $(esc(:(Base.@logmsg Logging.LogLevel($level) $message $(values...))))
    end
end

const LINE_COUNT = Ref(0)

function check_size(size::Int)
    LINE_COUNT[] = 0
    size > 10 && @note 1000 "the size $size is large" size limit = 10
    size < 0 && @note 2000 "the size is negative"
    return LINE_COUNT[]
end

"A line of the log without a macro. The logger gets the module, the file and the number of the line."
function report_problem(logger::AbstractLogger, problem::String)
    Logging.handle_message(logger, Logging.Error, problem, @__MODULE__, nothing, nothing, @__FILE__, @__LINE__)
    return basename(@__FILE__)
end

"A part of the program that writes a line of the log."
module Workers

report_end(name::String) = (@info "a worker ends" name; name)

end

"The whole name of the module of a line, and whether the program itself wrote the line."
describe_origin(mod) = (string(mod), mod !== nothing && nameof(Base.moduleroot(mod)) in (:PackageProgram, nameof(Base.moduleroot(@__MODULE__))))

# ── a question for the methods of a function in a field ─────────────────────

"A tool of a server. Its action gets the words of the call. It can also take the name of the user."
struct Tool
    action::Function
end

run_tool(tool::Tool, words::Vector{String}, user::String) = applicable(tool.action, words, user) ? tool.action(words, user) : tool.action(words)

"Whether the value is a list, as each part of a text of JSON can be."
is_list(value) = value isa Array || value isa Tuple

# ── a stream that gets the address of the bytes ─────────────────────────────

"A stream that keeps its bytes and counts the calls that wrote them."
mutable struct CountedStream <: IO
    bytes::Vector{UInt8}
    calls::Int
end

function Base.unsafe_write(stream::CountedStream, bytes::Ptr{UInt8}, count::UInt)
    foreach(place -> push!(stream.bytes, unsafe_load(bytes, place)), 1:Int(count))
    stream.calls += 1
    return Int(count)
end

"Writes the two texts with one call for each."
write_texts(stream::CountedStream, one::String, other::String) = (write(stream, one) + write(stream, other), String(copy(stream.bytes)), stream.calls)

# ── the numbers of a version ────────────────────────────────────────────────

"The version of a protocol has two digits, and Julia has a type with more numbers."
struct ProtocolVersion
    major::UInt8
    minor::UInt8
end

Base.convert(::Type{ProtocolVersion}, version::VersionNumber) = ProtocolVersion(version.major, version.minor)
Base.VersionNumber(version::ProtocolVersion) = VersionNumber(version.major, version.minor)
Base.isless(one::ProtocolVersion, other::VersionNumber) = isless(VersionNumber(one), other)
Base.:(==)(one::ProtocolVersion, other::VersionNumber) = VersionNumber(one) == other

"A message of a protocol, whose field takes a version of Julia too."
mutable struct Message
    version::ProtocolVersion
end

make_message() = (message = Message(ProtocolVersion(1, 0)); message.version = v"1.1"; message)
keeps_connection(message::Message) = !(message.version < v"1.1") && message.version != v"2"
read_major_number(text::String) = parse(UInt8, text[1])
describe_version(version::VersionNumber) = string("version ", version, " is ", repr(version))

# ── functions in the body of a struct ───────────────────────────────────────

"A dictionary that makes the value of a key that it does not have. Two functions in its body are no constructors."
struct FilledDict{K, V, F}
    start::F
    items::Dict{K, V}

    check_start(start, K) = start !== nothing || throw(ArgumentError("no start for a key of the type $K"))
    FilledDict{K, V, F}(start::F, items::Dict{K, V}) where {K, V, F} = (check_start(start, K); new{K, V, F}(start, items))
    Base.length(filled::FilledDict) = length(filled.items)
end

FilledDict{K, V}(start::F, pairs::Pair...; limit = 10) where {K, V, F} =
    length(pairs) <= limit ? FilledDict{K, V, F}(start, Dict{K, V}(pairs...)) : throw(ArgumentError("too many pairs"))

get_item!(filled::FilledDict, key) = get!(filled.start, filled.items, key)

"A dictionary around another one. Its constructors do not write the type of the first value, and the braces of the inner call give it."
struct NamedDict{K, V, F}
    name::String
    filled::FilledDict{K, V, F}

    NamedDict{K, V, F}(start, items::Dict; name = "none") where {K, V, F} = new{K, V, F}(name, FilledDict{K, V, F}(start, items))
    NamedDict{K, V, F}(start, pairs::Pair{K, V}...; options...) where {K, V, F} = NamedDict{K, V, F}(start, Dict{K, V}(pairs...); options...)
end

"The words with the same first letter, in lists that a closure of this method makes."
function group_words(words::Vector{String}, first_word::String)
    lists = FilledDict{Char, Vector{String}}(() -> [first_word])
    foreach(word -> push!(get_item!(lists, first(word)), word), words)
    return lists
end

# ── types that only the run knows ───────────────────────────────────────────

is_dictionary_of(type::Type, K, V) = type <: AbstractDict{K, V}
get_entry_type(items::AbstractDict) = Tuple{Int, keytype(items)}
get_open_type(value) = Union{Nothing, typeof(value)}
get_list_types(value) = (Vector{typeof(value)}, Tuple{Vararg{Vector{typeof(value)}}})
make_empty_list(value) = Vector{typeof(value)}()

function repeat_value(value, count::Int)
    list = Vector{typeof(value)}(undef, count)
    for place in 1:count
        list[place] = value
    end
    return list
end

"A list with any count of dimensions has the type of its items in the braces."
count_entries(entries::AbstractArray{Tuple{K, V}}) where {K, V} = (length(entries), K)
count_entries(entries::AbstractArray) = (length(entries), Nothing)

# ── values that nobody can know before ──────────────────────────────────────

make_ticket() = string(uuid4())
make_secret_ticket() = string(uuid4(RandomDevice()))
make_key(count::Int) = rand(RandomDevice(), UInt8, count)

# ── a list of tests with one test, and an event that only the run knows ─────

"Runs the code, and gives `nothing` for an error of these types, as the macro `@try` of a package."
macro ignore(code, types...)
    tests = [:(problem isa $type) for type in types]
    return esc(:(try $code catch problem; |($(tests...)) || rethrow(); nothing end))
end

read_or_ignore(text::String) = @ignore parse(Int, text) ArgumentError
take_or_ignore(items::Vector{Int}, place::Int) = @ignore items[place] BoundsError ArgumentError
join_bits(number::Int) = |(number)

"Tells the event or the condition from another task, and waits for it. Only the run knows what `event` is."
function tell_and_wait(event)
    task = @async (notify(event); 5)
    wait(event)
    return fetch(task)
end

# ── a value that belongs to a task ──────────────────────────────────────────

"Answers each word for the user, whose name stands in the store of the task."
function answer_words(user::String, words::Vector{String})
    task_local_storage(:user, user)
    task_local_storage(:count, 0)
    answers = [answer_word(word) for word in words]
    return string(join(answers, ", "), " (", task_local_storage(:count), ")")
end

function answer_word(word::String)
    count = task_local_storage(:count, get(task_local_storage(), :count, 0) + 1)
    return string(task_local_storage(:user), " ", word, " ", count)
end

"Two tasks that answer at the same time, and each one has its own user. The task around them has another store."
function answer_two_users(words::Vector{String})
    task_local_storage(:user, "nobody")
    tasks = [@async(answer_words(user, words)) for user in ["ann", "bob"]]
    return [fetch(task) for task in tasks], task_local_storage(:user), haskey(task_local_storage(), :count)
end

"A count of permits with a limit. The condition has a lock, as in the struct `Pool` of the package ConcurrentUtilities."
mutable struct PermitPool
    lock::Threads.Condition
    limit::Int
    taken::Int
    PermitPool(limit::Int) = new(Threads.Condition(), limit, 0)
end

function take_permit!(pool::PermitPool)
    lock(pool.lock) do
        while pool.taken >= pool.limit
            wait(pool.lock)
        end
        pool.taken += 1
    end
    return pool.taken
end

"Give a permit back. Only one of the tasks that wait goes on."
function give_permit!(pool::PermitPool)
    return lock(pool.lock) do
        pool.taken -= 1
        notify(pool.lock; all = false)
    end
end

end
