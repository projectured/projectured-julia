"A small program that calls C, for the tests of the converter. Each Linux has the two libraries."
module ForeignProgram

using ..ForeignDeclarations: ForeignDeclarations, CardAddress, ComputerAddress, FAMILY_VERSION_6, FAMILY_VERSION_4, ether_aton_r, inet_pton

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

"The arguments have no type, so C gets the converted values of each type."
compute_power(base, exponent) = ccall((:pow, MATH_LIBRARY), Cdouble, (Cdouble, Cdouble), base, exponent)

function split_number(number)
    exponent = Ref{Cint}(0)
    part = ccall((:frexp, "libm.so.6"), Cdouble, (Cdouble, Ref{Cint}), number, exponent)
    return (part, Int(exponent[]))
end

find_absolute(number) = Int(@ccall abs(number::Cint)::Cint)

count_bytes(text) = Int(@ccall gc_safe = true "libc.so.6".strlen(text::Cstring)::Csize_t)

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

"No library has this function, because it belongs to Julia itself."
is_compiling() = ccall(:jl_generating_output, Cint, ()) != 0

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
compare_cards(cards::Vector{CardAddress}, others::Vector{CardAddress}) = Int(ForeignDeclarations.memcmp(pointer(cards), pointer(others), length(cards) * sizeof(CardAddress)))

end # module
