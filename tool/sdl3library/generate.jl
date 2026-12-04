# Writes the Julia bindings of SDL 3, SDL3_ttf and SDL3_image from their C
# headers: source/adapter/sdl3library/Sdl3Api.jl, and the size and the field
# offsets of each struct, as clang lays it out, to
# test/adapter/sdl3library/Sdl3LayoutTable.jl.
#
#     julia --project=tool/sdl3library tool/sdl3library/generate.jl [include folder]
#
# The include folder holds SDL3/, SDL3_ttf/ and SDL3_image/; it is /usr/include
# when no folder is given.
using Clang
using Clang.Generators

const ROOT = normpath(joinpath(@__DIR__, "..", ".."))
const API_FILE = joinpath(ROOT, "source", "adapter", "sdl3library", "Sdl3Api.jl")
const LAYOUT_FILE = joinpath(ROOT, "test", "adapter", "sdl3library", "Sdl3LayoutTable.jl")

# The headers that declare no part of the API that a program calls: tests, the
# graphics APIs that SDL only names, the entry point, the old names of SDL 2,
# and the pieces of the build.
const SKIPPED_HEADER = r"^SDL_(test|opengl|egl|vulkan|main|oldnames|intrin|platform_defines|begin_code|close_code|copying|revision|dlopennote)"

function get_header_version(file, prefix)
    text = read(file, String)
    parts = (match(Regex("#define $(prefix)_$(part)_VERSION\\s+(\\d+)"), text).captures[1]
             for part in ("MAJOR", "MINOR", "MICRO"))
    join(parts, ".")
end

source = isempty(ARGS) ? "/usr/include" : ARGS[1]
cd(@__DIR__)
options = load_options(joinpath(@__DIR__, "generator.toml"))

# The headers go to a folder of their own, so that only they count as local and
# the C library in the same folder stays a system header.
include_dir = mktempdir()
for folder in ("SDL3", "SDL3_ttf", "SDL3_image")
    cp(joinpath(source, folder), joinpath(include_dir, folder))
end
sdl_dir = joinpath(include_dir, "SDL3")
headers = [joinpath(sdl_dir, file) for file in sort(readdir(sdl_dir))
           if endswith(file, ".h") && file != "SDL.h" && !occursin(SKIPPED_HEADER, file)]
push!(headers, joinpath(include_dir, "SDL3_ttf", "SDL_ttf.h"),
      joinpath(include_dir, "SDL3_image", "SDL_image.h"))

# Each old name of SDL 2 that SDL_oldnames.h maps to its SDL 3 name.
old_names = unique(found.captures[1] for found in
                   eachmatch(r"^#define (\w+)"m, read(joinpath(sdl_dir, "SDL_oldnames.h"), String)))
append!(options["general"]["output_ignorelist"], old_names)

# A `va_list` argument reads as a pointer: no call of the backend passes one.
args = get_default_args()
push!(args, "-I$include_dir", "-D__builtin_va_list=void*")
context = create_context(headers, args, options)
build!(context)

versions = (sdl = get_header_version(joinpath(sdl_dir, "SDL_version.h"), "SDL"),
            ttf = get_header_version(joinpath(include_dir, "SDL3_ttf", "SDL_ttf.h"), "SDL_TTF"),
            image = get_header_version(joinpath(include_dir, "SDL3_image", "SDL_image.h"), "SDL_IMAGE"))
header = """
# A fragment of Sdl3LibraryModule: the functions, the types and the constants of
# the C API of SDL $(versions.sdl), SDL3_ttf $(versions.ttf) and SDL3_image $(versions.image).
# tool/sdl3library/generate.jl writes this file from the headers; do not edit it.

"""
write(API_FILE, header * read(API_FILE, String))

# The size of each named struct, and the offset of each of its fields, in bytes.
function get_struct_layout(node)
    cursor = node.cursor
    size = Clang.getSizeOf(Clang.getCursorType(cursor))
    fields = [(Symbol(Clang.spelling(field)), Clang.getOffsetOfField(field) ÷ 8)
              for field in children(cursor) if field isa Clang.CLFieldDecl]
    (node.id, size, fields)
end

layouts = [get_struct_layout(node) for node in get_nodes(context.dag)
           if node.type isa Union{Generators.StructDefinition, Generators.StructLayout,
                                  Generators.UnionDefinition, Generators.UnionLayout} &&
              !startswith(string(node.id), "__")]
open(LAYOUT_FILE, "w") do io
    println(io, """
    # The size and the field offsets of each struct of SDL $(versions.sdl), SDL3_ttf $(versions.ttf)
    # and SDL3_image $(versions.image), in bytes, as clang lays them out on the machine that
    # ran tool/sdl3library/generate.jl. Sdl3LayoutTest.jl compares them with Julia.
    """)
    println(io, "const SDL3_STRUCT_LAYOUTS = [")
    for (name, size, fields) in sort(layouts; by = first)
        println(io, "    (:$name, $size, [", join(("(:$field, $offset)" for (field, offset) in fields), ", "), "]),")
    end
    println(io, "]")
end
println("wrote ", API_FILE, " and ", LAYOUT_FILE, ": ", length(layouts), " structs")
