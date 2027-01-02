"A small program that calls C, for the tests of the converter. Each Linux has the two libraries."
module ForeignProgram

using ..ForeignDeclarations: ForeignDeclarations, CardAddress, ComputerAddress, FAMILY_VERSION_6, FAMILY_VERSION_4, ether_aton_r, inet_pton, fopen, fputs, fclose

const MATH_LIBRARY = "libm.so.6"

"The struct `div_t` of C."
struct Division
    quotient::Cint
    rest::Cint
end

"An address of the network, which C takes by its value."
struct NetworkAddress
    first_part::UInt8
    second_part::UInt8
    third_part::UInt8
    fourth_part::UInt8
end

mutable struct ForeignClock end

"Some numbers in the memory of C."
struct NumberMemory
    address::Ptr{UInt32}
end

Base.unsafe_convert(::Type{Ptr{UInt32}}, memory::NumberMemory) = memory.address

"A name in eight bytes. C can read it from an address or from another reference, so these two methods change no call that gives a text to C."
struct ShortName
    bytes::UInt64
end

Base.unsafe_convert(::Type{Ptr{Int8}}, name::Ptr{ShortName}) = Ptr{Int8}(name)
Base.unsafe_convert(::Type{Ptr{Int8}}, name::Ref{T}) where {T <: ShortName} = Ptr{Int8}(Base.unsafe_convert(Ptr{T}, name))

"A text in the memory of C."
struct LetterMemory
    address::Ptr{Cchar}
end

Base.unsafe_convert(::Type{Ptr{Cchar}}, memory::LetterMemory) = memory.address

"The arguments have no type, so C gets the converted values of each type."
compute_power(base, exponent) = ccall((:pow, MATH_LIBRARY), Cdouble, (Cdouble, Cdouble), base, exponent)

function split_number(number)
    exponent = Ref{Cint}(0)
    part = ccall((:frexp, "libm.so.6"), Cdouble, (Cdouble, Ref{Cint}), number, exponent)
    return (part, Int(exponent[]))
end

find_absolute(number) = Int(@ccall abs(number::Cint)::Cint)

count_bytes(text) = Int(@ccall gc_safe = true "libc.so.6".strlen(text::Cstring)::Csize_t)

"C gets the letters of each text, also of a part of another text."
count_part_bytes(text::AbstractString) = Int(ccall(:strlen, Csize_t, (Cstring,), text))

"The bytes of a text. The text is a `String` or a [`LetterMemory`](@ref)."
count_letters(text) = Int(ccall(:strlen, Csize_t, (Ptr{Cchar},), text))

function count_copied_letters(text::String)
    memory = LetterMemory(ccall(:strdup, Ptr{Cchar}, (Ptr{Cchar},), text))
    count = count_letters(memory)
    ccall(:free, Cvoid, (Ptr{Cvoid},), memory.address)
    return count
end

is_letter(text::String) = Bool(ccall(:isalpha, Cint, (Cint,), codeunit(text, 1)) == 0 ? 0 : 1)
is_one(number) = Bool(number)

get_half(count) = count ÷ 0x02
const HALF_COUNT = get_half(0x20)

describe_error(number::Int) = unsafe_string(ccall(:strerror, Cstring, (Cint,), number))

read_unknown_setting() = ccall(:getenv, Cstring, (Cstring,), "NO_SUCH_SETTING_HERE") == C_NULL

write_address(address::NetworkAddress) = unsafe_string(ccall(:inet_ntoa, Ptr{UInt8}, (NetworkAddress,), address))

"The clock takes an address for its result, or none."
read_clock(place) = ccall(:time, Clong, (Ptr{Clong},), place)

function compare_clocks()
    place = Ref{Clong}(0)
    seconds = read_clock(place)
    later = read_clock(C_NULL)
    return place[] == seconds && seconds <= later <= seconds + 5 && read_clock(Ptr{ForeignClock}(C_NULL)) >= later
end

function fill_bytes(count::Int, value::Int)
    bytes = [UInt8(1) for index in 1:count]
    GC.@preserve bytes ccall(:memset, Ptr{Cvoid}, (Ptr{UInt8}, Cint, Csize_t), pointer(bytes), value, count - 1)
    return bytes
end

"Writes four numbers into the memory of C, and reads them as numbers and as structs."
function use_memory()
    memory = NumberMemory(Ptr{UInt32}(ccall(:calloc, Ptr{Cvoid}, (Csize_t, Csize_t), 4, 4)))
    unsafe_store!(memory.address, UInt32(1))
    address = unsafe_store!(memory.address, UInt32(7))
    unsafe_store!(address + 4, UInt32(3))
    unsafe_store!(address, UInt32(9), 3)
    ccall(:memcpy, Ptr{Cvoid}, (Ptr{UInt32}, Ptr{UInt32}, Csize_t), memory, address + 8, 4)
    division = unsafe_load(Ptr{Division}(address))
    last_division = unsafe_load(Ptr{Division}(address), 2)
    ccall(:free, Cvoid, (Ptr{UInt32},), memory)
    return (Int(division.quotient), Int(division.rest), Int(last_division.quotient), Int(last_division.rest))
end

function draw_number(seed::Int)
    ccall(:srand, Cvoid, (Cuint,), seed)
    return ccall(:rand, Cint, ())
end

"The memory of C gets the divisions of a list, and gives one back into a `Ref`."
function copy_divisions(divisions::Vector{Division})
    bytes = 8 * length(divisions)
    memory = Ptr{Division}(ccall(:malloc, Ptr{Cvoid}, (Csize_t,), bytes))
    ccall(:memcpy, Ptr{Cvoid}, (Ptr{Division}, Ptr{Division}, Csize_t), memory, divisions, bytes)
    found = Ref(Division(0, 0))
    ccall(:memcpy, Ptr{Cvoid}, (Ref{Division}, Ptr{Division}, Csize_t), found, memory + 8, 8)
    ccall(:free, Cvoid, (Ptr{Cvoid},), memory)
    return Int(found[].quotient) * 10 + Int(found[].rest)
end

count_signs(text::String, most::Integer) = Int(ccall(:strnlen, Csize_t, (Ptr{Cchar}, Csize_t), text, most))

"A form that Giulia does not have: a variable number of arguments."
print_number(number::Int) = @ccall printf("%d\n"::Cstring; number::Cint)::Cint

"An address of a value of the program outside of a call of C, which Giulia does not have."
read_own_memory(values::Vector{Int}) = GC.@preserve values unsafe_load(pointer(values))

"The numbers in the memory of a list of bytes, from two places on, and the address behind them."
read_byte_parts(bytes::Vector{UInt8}) = GC.@preserve bytes begin
    (unsafe_load(Ptr{Int32}(pointer(bytes, 2))), unsafe_load(Ptr{UInt64}(pointer(bytes))), unsafe_load(Ptr{Ptr{Cvoid}}(pointer(bytes, 9))) == C_NULL)
end

"Two rows of `width` bytes that C has with a gap of one byte between them, in one list without the gap, as the pixels of a picture."
function read_rows(width::Int)
    memory = Ptr{UInt8}(ccall(:calloc, Ptr{Cvoid}, (Csize_t, Csize_t), 2, width + 1))
    foreach(place -> unsafe_store!(memory, UInt8(place), place), 1:2 * (width + 1))
    bytes = Vector{UInt8}(undef, 2 * width)
    for row in 0:1
        unsafe_copyto!(pointer(bytes, row * width + 1), memory + row * (width + 1), width)
    end
    ccall(:free, Cvoid, (Ptr{UInt8},), memory)
    return bytes
end

function fill_places(count::Int)
    bytes = zeros(UInt8, count)
    bytes[2], bytes[3], bytes[8] = 0x02, 0x01, 0x80
    return bytes
end

# ── the state of the process, and questions to Julia itself ──

"No library has this function, because it belongs to Julia itself."
is_compiling() = ccall(:jl_generating_output, Cint, ()) != 0 || Base.generating_output()

"Whether a package is loaded, one that no program has and the program itself."
has_lost_package() = any(id -> id.name == "LostPackage", keys(Base.loaded_modules))
has_own_package() = any(id -> id.name == "ForeignProgram", keys(Base.loaded_modules))

const CALL_COUNT = Ref(0)
const LAST_NAME = Ref{Union{Nothing, String}}(nothing)
const LAST_BYTES = Ref(UInt8[])

function count_call(name::String)
    CALL_COUNT[] += 1
    LAST_NAME[] = name
    @debug "the call $(CALL_COUNT[])" name
    return CALL_COUNT[]
end

function forget_calls()
    CALL_COUNT[] = 0
    LAST_NAME[] = nothing
    return nothing
end

get_last_name() = LAST_NAME[]
keep_bytes(bytes::Vector{UInt8}) = (LAST_BYTES[] = bytes; nothing)

const CALL_LOCK = ReentrantLock()

"The value of `work`, which runs while this task has the lock."
run_guarded(work) = @lock CALL_LOCK work()
is_call_running() = islocked(CALL_LOCK)

# The folder and the preference have the value of the load of the program.
const PROGRAM_FOLDER = basename(@__DIR__)
const IS_CHECKED = get(ENV, "FOREIGN_PROGRAM_CHECK", "no") == "yes"

name_key(code::Int32) = Int32(97) <= code <= Int32(122) ? Symbol(Char(code)) : :other
make_text(count::Int) = String(UInt8[UInt8(96 + place) for place in 1:count])

"The whole device pixels that the numbers touch, and the largest number that stands in one."
touch_pixels(first::Float64, last::Float64) = (floor(Int32, first), ceil(Int32, last), typemax(UInt32))

"The value of `work`, and whether no count of Julia about it fell."
function measure_work(work)
    Base.cumulative_compile_timing(true)
    collected, bytes = Base.gc_time_ns(), Base.gc_bytes()
    compiled, _ = Base.cumulative_compile_time_ns()
    value = work()
    Base.cumulative_compile_timing(false)
    newly_compiled, _ = Base.cumulative_compile_time_ns()
    return value, Base.gc_time_ns() >= collected && Base.gc_bytes() >= bytes && newly_compiled >= compiled, Base.Experimental.task_running_time_ns(current_task())
end

"The count of the tasks that run together."
count_workers() = max(1, Sys.CPU_THREADS)

"The folder of the program that runs."
get_program_folder() = Sys.BINDIR

"The name of the system. No library has the function for another system."
function name_system()
    Sys.iswindows() && ccall((:GetVersion, "kernel32"), Cint, ())
    is_apple = Sys.isapple() && ccall((:objc_getClass, "libobjc"), Cint, ()) == 0
    return is_apple || Sys.iswindows() ? "another" : Sys.islinux() || error("no system") ? "Linux" : "none"
end

function check_size(size::Int)
    @assert size > 0 "the size is $size"
    @assert size < 100 string("too large: ", size)
    size > 50 && @warn "a large size" size
    return size
end

"The message of the exception, or an empty text."
get_size_fault(size::Int) = try check_size(size); "" catch exception; exception isa AssertionError ? exception.msg : "another" end

count_corners(::Val) = 0
count_corners(::Val{:square}) = 4
count_corners(::Union{Val{:circle}, Nothing}) = 0
count_corners(::Val{:line}, scale::Int = 1) = 2 * scale

"A table that no code changes, so a constant can compute it again for each use."
struct FixedTable{K,V} <: AbstractDict{K,V}
    entries::Dict{K,V}
end

Base.length(table::FixedTable) = length(table.entries)
Base.iterate(table::FixedTable) = iterate(table.entries)
Base.iterate(table::FixedTable, state) = iterate(table.entries, state)
Base.haskey(table::FixedTable, key) = haskey(table.entries, key)
Base.get(table::FixedTable, key, default) = get(table.entries, key, default)

const CORNER_COUNTS = FixedTable{Symbol,Int}(Dict{Symbol,Int}(:triangle => 3, :square => 4))
get_corner_count(name::Symbol) = get(CORNER_COUNTS, name, 0)
get_known_count(name::Symbol) = CORNER_COUNTS[name]

"A list that no code changes."
struct FixedList{T} <: AbstractVector{T}
    items::Vector{T}
end

Base.size(list::FixedList) = size(list.items)
Base.getindex(list::FixedList, place::Int) = list.items[place]

const SIDE_LENGTHS = FixedList{Int}([3, 4, 5])
add_side_places() = (total = 0; for (index, side) in pairs(SIDE_LENGTHS); total += index * side; end; total)
count_all_corners() = (total = 0; for (_, count) in CORNER_COUNTS; total += count; end; total)

"The rules let the start of the program compute these three lists. The second one and the third one need the first one."
const CORNER_NAMES = FixedList{String}(["top", "left", "right"])
const CORNER_LABELS = FixedList{String}([string("corner ", name) for name in CORNER_NAMES])
get_corner_label(place::Int) = CORNER_LABELS[place]
"The converter has no text for this rule with two loops, so the constant gets the value of Julia."
const CORNER_KEYS = FixedList{String}(vec([string(name, " ", place) for place in 1:2, name in CORNER_NAMES]))
get_corner_key(place::Int) = CORNER_KEYS[place]
"Whether two uses of the constant give one list. A constant that each use computes gives two lists."
is_same_label_list() = CORNER_LABELS.items === CORNER_LABELS.items && CORNER_NAMES.items === CORNER_NAMES.items
is_same_key_list() = CORNER_KEYS.items === CORNER_KEYS.items
"A list that the program changes. The rules let the start of the program make it."
const CORNER_VISITS = String[]
visit_corner!(place::Int) = (push!(CORNER_VISITS, get_corner_label(place)); length(CORNER_VISITS))
rename_visit!(place::Int, name::String) = (CORNER_VISITS[place] = name; nothing)

"The code of the load fills this list, and nothing changes it after the load."
const SIDE_SIZES = UInt16[]
foreach(size -> push!(SIDE_SIZES, size), (30, 40, 50))
get_side_size(place::Int) = Int(SIDE_SIZES[place])

"A function that a run of the program starts with, and that is no test."
function start_labels(place::Int)
    is_same_label_list() || return "two lists"
    return get_corner_label(place)
end

"A rule with two functions. No code changes a list of them."
struct SizeRule
    name::Symbol
    fits::Function
    describe::Union{Function, Nothing}
end

const SIZE_RULES = let limit = 3
    SizeRule[SizeRule(:small, size -> size < limit, nothing), SizeRule(:large, size -> size >= limit, size -> string("more than ", size - limit))]
end

function describe_size(size::Int)
    for rule in SIZE_RULES
        rule.fits(size) && return rule.describe === nothing ? string(rule.name) : rule.describe(size)
    end
    return "none"
end

"A mark at a place of a grid."
struct GridMark
    name::Symbol
    place::Int
end

# The inner rule reads the variable of the outer loop, so only the whole rule gives the type of its values.
const GRID_MARKS = [GridMark(name, place) for name in (:left, :right) for place in (1, 2)]
name_grid_marks() = join([string(mark.name, mark.place) for mark in GRID_MARKS], " ")

"The share of a level, with values of other types beside it."
struct LevelMark{T}
    share::T
    name::String
    place::Tuple{Int, Symbol}
    before::Union{Nothing, Int}
end

"Giulia has no `cumsum`, so the converter writes the table that Julia computed."
read_levels(steps) = [LevelMark(level / 7, name, (level, :level), nothing) for (name, level) in zip(("low", "top"), cumsum(steps))]
const LEVEL_MARKS = FixedList{LevelMark{Float64}}(read_levels([1, 5]))
get_level_mark(place::Int) = LEVEL_MARKS[place]

function add_rounded(count::Int)
    total = 0.0
    for number in 1:count
        total += round(number / 7; digits = 3) + round(-number * 1.005; digits = 2) + round(number * 77.7; digits = -2)
    end
    return total
end

# ── the declarations of a package ──

function read_computer_address(text::String)
    address = Ref{ComputerAddress}()
    inet_pton(FAMILY_VERSION_6, text, address) == 1 || error("no address: ", text)
    return address[]
end

"The parts of a union: arrays, numbers with a sign, a struct and a value of an enumeration."
get_address_parts(address::ComputerAddress) = (address.halves[2], address.numbers[4], address.first_letter, address.whole, address.last_part.number, address.last_part.share, address.family == FAMILY_VERSION_4)

"Giulia makes no address from the bytes of a union."
get_address_target(address::ComputerAddress) = address.target

function read_card_address(text::String)
    address = Ref{CardAddress}()
    ether_aton_r(text, address) == C_NULL && error("no address: ", text)
    return address[]
end

make_card_address(first::Int) = CardAddress((first, 2, 3, 4, 5, 6))
compare_cards(cards::Vector{CardAddress}, others::Vector{CardAddress}) = GC.@preserve cards others Int(ForeignDeclarations.memcmp(pointer(cards), pointer(others), length(cards) * sizeof(CardAddress)))

"A file of C and a text for it. Only the run knows the types of both."
struct LetterRow
    file::Any
    text::Any
end

function write_letter_row(name::String, text)
    row = LetterRow(fopen(name, "w"), text)
    result = fputs(row.text, row.file)
    fclose(row.file)
    return result >= 0
end

end # module
