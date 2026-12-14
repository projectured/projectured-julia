"""
    Sdl3LibraryModule

The C API of SDL 3, SDL3_ttf and SDL3_image, as Julia functions, types and
constants with the names of the C headers.

`tool/sdl3library/generate.jl` writes `Sdl3Api.jl` from the headers with
Clang.jl. A C `bool` is a `Bool`, a C enum is its integer type with one
constant for each value, and a union is a struct of its bytes with a
`getproperty` for each member of a pointer to it.

Each call names its library as a constant, so a binary that `juliac --trim`
builds keeps the calls that it makes. The constant is the file name of the
library, and the JLLs `SDL3_jll`, `SDL3_ttf_jll` and `SDL3_image_jll` give the
libraries: the module loads them, and each one opens its library from its
artifact when it loads, so a call by the file name finds that library and not
one of the system.
"""
module Sdl3LibraryModule

import SDL3_jll, SDL3_ttf_jll, SDL3_image_jll

"The file name of the SDL 3 library on this platform."
const libsdl3 = Sys.iswindows() ? "SDL3.dll" : Sys.isapple() ? "libSDL3.0.dylib" : "libSDL3.so.0"
"The file name of the SDL3_ttf library on this platform."
const libsdl3_ttf = Sys.iswindows() ? "SDL3_ttf.dll" : Sys.isapple() ? "libSDL3_ttf.0.dylib" : "libSDL3_ttf.so.0"
"The file name of the SDL3_image library on this platform."
const libsdl3_image = Sys.iswindows() ? "SDL3_image.dll" : Sys.isapple() ? "libSDL3_image.0.dylib" : "libSDL3_image.so.0"

include("Sdl3Api.jl")

# The three libraries, for a call that the generated functions can not make, such
# as one that must not stop the collector of another thread.
export libsdl3, libsdl3_ttf, libsdl3_image

# Each name of the C API, as the headers spell it: the functions, the types and
# the constants, the key codes `SDLK_…`, and the integer types `Uint8` to `Sint64`.
for name in names(@__MODULE__; all = true)
    occursin(r"^(SDL_|SDLK_|TTF_|IMG_|[SU]int(8|16|32|64)$)", string(name)) && @eval export $name
end

end # module Sdl3LibraryModule
