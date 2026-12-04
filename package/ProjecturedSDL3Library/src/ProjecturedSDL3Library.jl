"""
    ProjecturedSDL3Library

The bindings of the C API of SDL 3, SDL3_ttf and SDL3_image, a package of its
own because it needs the native libraries of SDL 3. The slice is
`Sdl3LibraryModule`, in `source/adapter/sdl3library/`.
"""
module ProjecturedSDL3Library

include("../../../source/adapter/sdl3library/Sdl3LibraryModule.jl")

end # module ProjecturedSDL3Library
