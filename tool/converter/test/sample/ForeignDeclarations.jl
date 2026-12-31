"Some declarations of the library of C on Linux, in the form in which the package Clang writes them."
module ForeignDeclarations

using ..SmallEnumeration

const C_LIBRARY = "libc.so.6"

@cenum AddressFamily::UInt32 begin
    FAMILY_VERSION_4 = 2
    FAMILY_VERSION_6 = 10
end

"The address of a network card. C has an array of six bytes there."
struct CardAddress
    octets::NTuple{6, UInt8}
end

"The last eight bytes of an address, as two other numbers."
struct AddressEnd
    number::Cint
    share::Cfloat
end

"The address of a computer in version 6, which is a union of arrays in C."
struct ComputerAddress
    data::NTuple{16, UInt8}
end

function Base.getproperty(x::Ptr{ComputerAddress}, f::Symbol)
    f === :halves && return Ptr{NTuple{8, UInt16}}(x + 0)
    f === :numbers && return Ptr{NTuple{4, UInt32}}(x + 0)
    f === :first_letter && return Ptr{Cchar}(x + 1)
    f === :whole && return Ptr{Int64}(x + 0)
    f === :family && return Ptr{AddressFamily}(x + 0)
    f === :last_part && return Ptr{AddressEnd}(x + 8)
    f === :target && return Ptr{Ptr{Cvoid}}(x + 0)
    return getfield(x, f)
end

function Base.getproperty(x::ComputerAddress, f::Symbol)
    r = Ref{ComputerAddress}(x)
    ptr = Base.unsafe_convert(Ptr{ComputerAddress}, r)
    fptr = getproperty(ptr, f)
    GC.@preserve r unsafe_load(fptr)
end

function inet_pton(family, text, address)
    ccall((:inet_pton, C_LIBRARY), Cint, (Cint, Ptr{Cchar}, Ptr{ComputerAddress}), family, text, address)
end

function ether_aton_r(text, address)
    ccall((:ether_aton_r, C_LIBRARY), Ptr{CardAddress}, (Ptr{Cchar}, Ptr{CardAddress}), text, address)
end

function memcmp(first, second, count)
    ccall((:memcmp, C_LIBRARY), Cint, (Ptr{CardAddress}, Ptr{CardAddress}, Csize_t), first, second, count)
end

"A file of C. The declaration does not name its parts."
mutable struct LetterFile end

function fopen(path, mode)
    ccall((:fopen, C_LIBRARY), Ptr{LetterFile}, (Ptr{Cchar}, Ptr{Cchar}), path, mode)
end

function fputs(text, file)
    ccall((:fputs, C_LIBRARY), Cint, (Ptr{Cchar}, Ptr{LetterFile}), text, file)
end

function fclose(file)
    ccall((:fclose, C_LIBRARY), Cint, (Ptr{LetterFile},), file)
end

# The program names none of these.
struct UnusedPart
    letters::NTuple{4, UInt8}
end

function unused_function(part)
    ccall((:unused_function, C_LIBRARY), Cint, (Ptr{UnusedPart},), part)
end

end # module
