# The bindings of SDL 3

> **Kind:** design · **For:** developer · **Status:** current · **Stands on:** [package-rules.md](../../../rule/package-rules.md)

`ProjecturedSDL3Library` holds the C API of SDL 3, SDL3_ttf and SDL3_image as
Julia functions, types and constants, with the names of the C headers. The SDL
backend moves to SDL 3 on it, by the plan "The SDL backend runs on SDL 3". No package of the
registry binds SDL 3, so this repository generates its own.

## How it works

### What the bindings hold

The slice is `Sdl3LibraryModule`, in `source/adapter/sdl3library/`. Its module
file sets the three libraries and includes `Sdl3Api.jl`, which the generator
writes. The module exports each name that starts with `SDL_`, `TTF_` or `IMG_`.

- **A function** is a Julia function of the same name around one `@ccall`. The
  library of the call is the constant `libsdl3`, `libsdl3_ttf` or
  `libsdl3_image`, so `juliac --trim` keeps each call that a binary makes.
- **A C `bool`** is a Julia `Bool`. SDL 3 answers `true` on success, and a
  `Cint` in its place reads bytes that the call did not write.
- **A C enum** is its integer type, with one constant for each value:
  `SDL_EventType` is `UInt32`, and `SDL_EVENT_WINDOW_SHOWN` is `0x00000202`.
  Julia's `@enum` refuses two names for one value, and SDL has such names, such
  as `SDL_EVENT_WINDOW_FIRST`.
- **A flag** has the width of C: `SDL_WINDOW_POPUP_MENU` is a `UInt64`.
- **An opaque type**, such as `SDL_Window` or `SDL_Renderer`, is an empty
  mutable struct of its own, so `Ptr{SDL_Window}` and `Ptr{SDL_Renderer}` are
  two types, and a method can take one and not the other.
- **A union**, such as `SDL_Event`, is a struct of its 128 bytes. A pointer to
  it has a property for each member: `event_pointer.wheel` is a
  `Ptr{SDL_MouseWheelEvent}`.

The headers also hold what C needs and Julia does not: the format strings, the
byte order, the aliases of `memset`, and the old names of SDL 2 that
`SDL_oldnames.h` maps to the new ones. The generator leaves them out.

### Where the libraries come from

The libraries are those of the system, found by their file names:
`libSDL3.so.0` on Linux, `libSDL3.0.dylib` on macOS and `SDL3.dll` on Windows,
and the same for `SDL3_ttf` and `SDL3_image`. A JLL of SDL 3 takes their place
when Yggdrasil has one.

### How the bindings are made

```bash
julia --project=tool/sdl3library tool/sdl3library/generate.jl [include folder]
```

The include folder holds `SDL3/`, `SDL3_ttf/` and `SDL3_image/`, and it is
`/usr/include` when none is given. The generator runs Clang.jl with
`tool/sdl3library/generator.toml`:

1. It copies the three folders to a folder of their own. Clang.jl counts each
   header in the folder of a given header as part of the API, and in
   `/usr/include` that would bring in the C library.
2. It reads every header of `SDL3/` but the tests, the graphics APIs that SDL
   only names, the entry point, the old names and the pieces of the build, and
   it reads `SDL_ttf.h` and `SDL_image.h`.
3. It prints `prologue.jl` first: the function-like macros that the constants
   use, such as `SDL_UINT64_C`, and the constants that C writes as a cast of a
   negative number, such as `SDL_TOUCH_MOUSEID`.
4. It writes `Sdl3Api.jl`, with the versions of the three headers in its first
   lines.
5. It writes `test/adapter/sdl3library/Sdl3LayoutTable.jl`: the size of each
   named struct and the offset of each of its fields, as clang lays them out.

Clang.jl and its LLVM stay in the environment of the tool, so no package and no
developer environment depends on them.

### The test

`test_sdl3library()` compares each struct of the bindings with the table: its
size, and the offset of each field where Julia gives the fields one by one. It
loads no SDL 3 library, so it runs where SDL 3 is missing, as in CI. A struct
that SDL fills through a pointer is only right when Julia puts each field where
C does.

## Why it is built so

- **The whole API, not the calls of the backend.** The generator has no list of
  the names to keep: a list would be one more thing to change at each step of
  the port. A function that no code calls costs a line of the file and nothing
  in a binary.
- **A package of its own.** The SDL backend binds SDL 2 by the same C names
  until the port moves it, so the two sets of names can not share a module.
- **The bindings are checked in.** A build and CI then need neither the headers
  nor Clang.jl.
