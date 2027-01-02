# Which files of a program can have a loop with `@eval`. Both Julia processes include this file, so it uses only `Base`.

"Whether the code of a module with the first file `entry` can have an `@eval`: the file has one, or it takes another file."
can_have_evaluated_code(entry::String) = isfile(entry) && occursin(r"@eval\b|\binclude\(", read(entry, String))

"""
Whether a package of the program can have a loop with `@eval`: its folder has a file with one. The process loads all packages, and it needs about the time
in which Julia compiles the converter. So its start comes first when a loop is sure to need it.
"""
function has_package_loop(roots, entries)
    has_code(folder) = any(((place, _, files),) -> any(file -> endswith(file, ".jl") && contains(read(joinpath(place, file), String), "@eval"), files), walkdir(folder))
    return any(((root, entry),) -> Base.PkgId(root).uuid !== nothing && isfile(entry) && has_code(dirname(entry)), zip(roots, entries))
end
