# A text that Julia computes from the loaded packages, such as the table of the help, stays from the last conversion. This file uses only `Base` and `SHA`, so a
# small process can test it.

using SHA: sha256

"The folder of the kept texts: in the depot, beside the compiled files of the packages that the texts come from."
get_kept_text_folder() = joinpath(first(DEPOT_PATH), "converter", "text")

"""
All that can change a text from the loaded packages, as lines: the version of Julia, the content of each file of `files`, and the build of each loaded package.
A package gets a new build when its source, its preferences or a package that it uses changes. A package that loads without a compiled file has another build in
each process, so its text never stays.
"""
function describe_build(files::Vector{String})
    lines = [string("julia ", VERSION, " ", Base.GIT_VERSION_INFO.commit)]
    foreach(file -> push!(lines, string("file ", basename(file), " ", bytes2hex(sha256(read(file))))), files)
    packages = filter(!=(Main), Base.loaded_modules_array())
    append!(lines, sort!([string("package ", nameof(package), " ", Base.PkgId(package).uuid, " ", string(Base.module_build_id(package); base = 16)) for package in packages]))
    return lines
end

"Whether each type of `types` is from a package. The build of the packages says nothing about a type of `Main`."
are_package_types(types) = all(type -> Base.moduleroot(parentmodule(type)) !== Main, types)

"""
The text that `make()` gives. It comes from the file that an older conversion wrote when nothing of [`describe_build`](@ref) changed, and else from
`make()`, and then the file gets it. `name` is the name of the text, `files` has the files with the code that makes it, and `types` has the types that it
is about. Each name has one file for each set of packages, and a new text takes the place of the old one.
"""
function get_kept_text(make::Function, name::String, files::Vector{String}, types)::String
    are_package_types(types) || return make()
    lines = describe_build(files)
    key = bytes2hex(sha256(join(lines, '\n')))
    packages = bytes2hex(sha256(join((first(split(line, ' '; limit = 4), 3) for line in lines if startswith(line, "package ")), '\n')))
    file = joinpath(get_kept_text_folder(), string(name, "-", first(packages, 16), ".txt"))
    if isfile(file)
        content = read(file, String)
        startswith(content, string(key, "\n")) && return content[length(key) + 2:end]
    end
    text = make()
    mkpath(dirname(file))
    path, io = mktemp(dirname(file); cleanup = false)
    print(io, key, "\n", text)
    close(io)
    mv(path, file; force = true)
    return text
end
