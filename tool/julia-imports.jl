# usage: julia --project=environment/all tool/julia-imports.jl [--report]
#            [--root DIRECTORY --prefix PREFIX] [--owners PREFIX,...]
#            [--without MODULE,...] [--flat PACKAGE,...] [--through PACKAGE] [PACKAGE ...]
#        julia --project=environment/all tool/julia-imports.jl [--report] --script FILE ...
#        julia --project=environment/all tool/julia-imports.jl [--report] --exports PACKAGE ...
#
# Write the `using` lines that the files of the packages need, so that each file
# gets each name that it uses from a line that is written in the sources.
#
# The tool loads the packages. For each part of a file that a module evaluates,
# it reads the names that the part uses, also after its macros expand, and the
# `using` and `import` lines that the part and the file of its module hold. A
# name that resolves in the module but that no written line gives, and that a
# module of projectured owns, gets a line:
#
#     using ProjecturedKernel.CellModule: get_cell_value   # a file of a package module
#     using ..CellModule                                    # the `module` file of a submodule
#
# A relative line is bare (PAR-QUALIFIED-EXTENSION), and names a module that
# exports the name. It reaches the module `X` through the module above. When that
# module binds `X` with no written line, its file gets one, such as
# `using ProjecturedKernel: CellModule`.
#
# The reader takes a few local names for global ones, so the tool can write a
# line that the file does not need; such a line is harmless where the package
# depends on the owner. `--report` prints the lines and writes nothing. With no
# package named, the tool reads each package of the repository.
#
# `--without KernelModule,PlatformModule` names modules that leave: a line
# `using ..KernelModule` gives nothing, gets no line in the module above, and the
# tool removes it.
#
# A name that a part adds a method to gets an `import` line, because a method
# after a `using` line defines a new function of the module.
#
# Another repository: `--root` names its folder and `--prefix` the start of the
# names of its packages. `--owners` names the start of the names of more packages
# whose names get lines. `--flat ProjecturedAll,...` names packages whose export
# list leaves: a line `using ProjecturedAll` gives only the name of the package.
# A line for a module of a package that the package of the part does not depend
# on names the alias in `--through` (default `ProjecturedAll`).
#
# `--script FILE ...` reads scripts that run in `Main`. The tool runs the import
# lines of each script, and gives each name that the script uses, does not
# define, and that no line gives, a line from the module of projectured that
# exports it.
#
# `--exports PACKAGE ...` writes the export list of a package that a user loads
# by name: the names that each slice of the package exports, after the line
# `using .XxxModule` of the package file. A second run brings the list up to date.

const TOOL_ROOT = normpath(joinpath(@__DIR__, ".."))

"""The value of the option `flag` in `ARGS`, or `default`."""
function find_option(flag, default)
    k = findfirst(==(flag), ARGS)
    k === nothing ? default : ARGS[k + 1]
end

const REPOSITORY_ROOT = normpath(abspath(find_option("--root", TOOL_ROOT)))
const PACKAGE_PREFIX = find_option("--prefix", "Projectured")
const OWNER_PREFIXES = unique!([PACKAGE_PREFIX; "Projectured";
                                split(find_option("--owners", ""), ","; keepempty = false)])
const FLAT_PACKAGES = Set(Symbol.(split(find_option("--flat", ""), ","; keepempty = false)))
const THROUGH_PACKAGE = Symbol(find_option("--through", "ProjecturedAll"))

# The reader of include paths of the top-level guard: `find_static_path`,
# `get_macro_name`, `find_wrapped_form`. Its file also holds its self-test.
using Test
using TOML
include(joinpath(TOOL_ROOT, "test", "kernel", "layering", "CheckTopLevel.jl"))

"""
One part of a file that one module evaluates: the top-level `forms` of the file,
or the body of a `module` in the file. `is_header` says that the part is the body
of the `module` line of `module_path`.
"""
struct SourcePart
    file::String
    module_path::Vector{Symbol}
    forms::Vector{Any}
    is_header::Bool
end

function unwrap_documented_module(form)
    if form isa Expr && form.head === :macrocall &&
       get_macro_name(form.args[1]) in (Symbol("@doc"), Symbol("@__doc__"))
        wrapped = find_wrapped_form(form)
        wrapped isa Expr && wrapped.head === :module && return wrapped
    end
    form
end

function collect_parts!(parts, file, forms, module_path, path_constants, is_header)
    part = SourcePart(file, copy(module_path), Any[], is_header)
    push!(parts, part)
    for form in forms
        push!(part.forms, form)
        form = unwrap_documented_module(form)
        form isa Expr || continue
        if form.head === :module
            collect_parts!(parts, file, form.args[3].args, [module_path; form.args[2]],
                           path_constants, true)
        elseif form.head === :call && form.args[1] === :include
            path = find_static_path(form.args[end], file, path_constants)
            path === nothing && error("$file includes $(form.args[end]), a path that the tool can not compute")
            collect_parts!(parts, path, Meta.parseall(read(path, String); filename = path).args,
                           module_path, path_constants, false)
        elseif form.head === :const && form.args[1] isa Expr && form.args[1].head === :(=) &&
               form.args[1].args[1] isa Symbol
            path = find_static_path(form.args[1].args[2], file, path_constants)
            path === nothing || (path_constants[form.args[1].args[1]] = path)
        end
    end
    parts
end

"""The parts of the files that a load of the package `name` evaluates."""
function collect_package_parts(name::AbstractString)
    entry = joinpath(REPOSITORY_ROOT, "package", name, "src", "$name.jl")
    collect_parts!(SourcePart[], entry, Meta.parseall(read(entry, String); filename = entry).args,
                   Symbol[], Dict{Symbol,String}(), false)
end

# ── What a part names and what its written lines give ────────────────────────

is_import_form(form) = form isa Expr && form.head in (:using, :import)

"""Each name that the forms use, as a function, a type, a value or a macro."""
function collect_used_names!(names, x)
    x isa Symbol && return push!(names, x)
    x isa Expr || return names
    # A name in a quoted expression counts: with no `esc`, it resolves in this module.
    x.head in (:using, :import, :export, :public, :inert, :module, :line) && return names
    if x.head === :. && length(x.args) == 2 && x.args[2] isa QuoteNode
        collect_used_names!(names, x.args[1])     # `a.b`: only `a` is a name of the scope
        return names
    end
    if x.head === :kw
        # `x::T = d` in a signature: the type and the value; `key = value` in a call: the value.
        x.args[1] isa Expr && x.args[1].head === :(::) &&
            collect_used_names!(names, x.args[1].args[end])
        collect_used_names!(names, x.args[2])
        return names
    end
    foreach(a -> collect_used_names!(names, a), x.args)
    names
end

"""
The names that `form` uses in `scope`, also after its macros expand: a name that a
macro emits with `esc` resolves in `scope`, as `Reference` in the field that
`@document` adds.
"""
function collect_form_names!(names, scope::Module, form)
    collect_used_names!(names, form)
    unwrapped = unwrap_documented_module(form)
    unwrapped isa Expr && unwrapped.head === :module && return names
    expanded = try
        macroexpand(scope, form; recursive = true)
    catch
        return names
    end
    collect_used_names!(names, expanded)
end

"""The names that the written `const X = …` lines of `forms` bind."""
function collect_constant_names(forms)
    bound = Set{Symbol}()
    for form in forms
        form isa Expr && form.head === :const && form.args[1] isa Expr &&
            form.args[1].head === :(=) && form.args[1].args[1] isa Symbol &&
            push!(bound, form.args[1].args[1])
    end
    bound
end

"""
The names that one `using` or `import` form gives to its module. A line of a
module of `leaving` gives nothing.
"""
function collect_given_names(form::Expr, scope::Module, exports_of, leaving = Set{Symbol}())
    given = Set{Symbol}()
    for argument in form.args
        import_path(argument isa Expr && argument.head === :(:) ? argument.args[1] : argument)[end] in
            leaving && continue
        if argument isa Expr && argument.head === :(:)
            for item in argument.args[2:end]
                push!(given, imported_name(item))
            end
        else
            local_name = imported_name(argument)
            push!(given, local_name)
            # A package of `FLAT_PACKAGES` gives only its name.
            if form.head === :using && !(import_path(argument) == [local_name] &&
                                         local_name in FLAT_PACKAGES)
                target = find_path_module(scope, import_path(argument))
                target === nothing || union!(given, exports_of(target))
            end
        end
    end
    given
end

# `a.b`, `a.b as c`, `@m` in an import line.
import_path(item) = item isa Expr && item.head === :as ? import_path(item.args[1]) : item.args
imported_name(item) = item isa Expr && item.head === :as ? item.args[2] : item.args[end]

"""The module that an import path names from `scope`, or `nothing`."""
function find_path_module(scope::Module, path)
    steps = collect(Symbol, path)
    dots = count(==(:.), steps)
    if dots > 0
        # `.X` is a name of the scope, `..X` a name of the module above, and so on.
        current = scope
        for _ in 2:dots
            current = parentmodule(current)
        end
        steps = steps[(dots + 1):end]
    else
        root = popfirst!(steps)
        if isdefined(scope, root)
            current = getglobal(scope, root)
        else
            id = Base.identify_package(scope, String(root))
            current = id !== nothing && Base.root_module_exists(id) ? Base.root_module(id) : nothing
        end
    end
    for step in steps
        current isa Module && isdefined(current, step) || return nothing
        current = getglobal(current, step)
    end
    current isa Module ? current : nothing
end

"""Whether a package of `OWNER_PREFIXES` owns `m`: its names get written lines."""
is_owned_module(m::Module) = any(p -> startswith(String(fullname(m)[1]), p), OWNER_PREFIXES)

"""Whether a package of the repository that the tool reads owns `m`."""
is_repository_module(m::Module) = startswith(String(fullname(m)[1]), PACKAGE_PREFIX)

# ── The lines that a part needs ──────────────────────────────────────────────

"""
The module whose line gives `name` to `scope`, and the name to import, when a
module of projectured owns it and the binding is not the scope's own; else
`nothing`. A module that the scope binds as an alias of a module of another
module is given by the module above it.
"""
function find_import_source(scope::Module, name::Symbol)
    isdefined(scope, name) || return nothing
    # A module binds its own name, and a fragment of it can name it or a module above it.
    value = getglobal(scope, name)
    if value isa Module
        above = scope
        while true
            value === above && return nothing
            parentmodule(above) === above && break
            above = parentmodule(above)
        end
    end
    owner = try
        Base.binding_module(scope, name)
    catch
        return nothing
    end
    if owner === scope
        # A constant that a loop binds to a module, a function or a type of another
        # module of ours stands for that module's binding.
        value isa Union{Module,Function,DataType,UnionAll} || return nothing
        source, value_name = try
            parentmodule(value), nameof(value)
        catch
            return nothing
        end
        (source !== scope && value_name === name && is_owned_module(source)) || return nothing
        return value isa Module ? parentmodule(value) : source
    end
    is_owned_module(owner) ? owner : nothing
end

"""
The module that a bare `using` line names to give `name` to `scope`: `owner` if
it exports the name, else a module of `modules` that exports the same binding,
else `nothing`.
"""
function find_exporting_module(scope::Module, name::Symbol, owner::Module, modules)
    Base.isexported(owner, name) && return owner
    value = getglobal(scope, name)
    for m in modules
        Base.isexported(m, name) && isdefined(m, name) && getglobal(m, name) === value &&
            return m
    end
    nothing
end

"""
Whether a part in `scope` names `target` with a relative path: the target is a
module right below a package root, and the scope is a submodule of a package or
the root of the package of the target.
"""
is_relative_target(scope::Module, target::Module) =
    length(fullname(target)) == 2 &&
    (length(fullname(scope)) >= 2 || fullname(target)[1] === fullname(scope)[1])

"""
The path that a line of the package `package_root` writes for `target`: the path
of `target` when the package depends on the package of `target`, else the path
through the alias that `THROUGH_PACKAGE` binds, else `nothing`.
"""
function find_reachable_path(package_root::Module, target::Module)
    path = fullname(target)
    (path[1] === nameof(package_root) ||
     Base.identify_package(package_root, String(path[1])) !== nothing) && return path
    length(path) >= 2 || return nothing
    through = Base.identify_package(package_root, String(THROUGH_PACKAGE))
    (through !== nothing && Base.root_module_exists(through)) || return nothing
    alias = Base.root_module(through)
    top = target
    while length(fullname(top)) > 2
        top = parentmodule(top)
    end
    (isdefined(alias, path[2]) && getglobal(alias, path[2]) === top) || return nothing
    (THROUGH_PACKAGE, path[2:end]...)
end

"""The path of `target` as an import line of a part in `scope` writes it."""
function format_import_path(scope::Module, target::Module)
    if fullname(target)[1] === fullname(scope)[1]
        # A module of the same package: `.X` from the root, `..X` from a module right
        # below the root, and so on.
        return repeat(".", length(fullname(scope))) * join(String.(fullname(target)[2:end]), ".")
    end
    if is_relative_target(scope, target)
        return repeat(".", length(fullname(scope))) * String(nameof(target))
    end
    path = find_reachable_path(Base.moduleroot(scope), target)
    join(String.(path === nothing ? fullname(target) : path), ".")
end

function format_using_lines(path::AbstractString, names, indentation; keyword = "using")
    words = sort!(collect(String.(names)))
    lines = String[]
    current = "$(indentation)$keyword $path: "
    first_on_line = true
    for (i, word) in enumerate(words)
        piece = word * (i < length(words) ? "," : "")
        if !first_on_line && length(current) + 1 + length(piece) > 92
            push!(lines, rstrip(current))
            current = indentation * "    "
            first_on_line = true
        end
        current *= (first_on_line ? "" : " ") * piece
        first_on_line = false
    end
    push!(lines, current)
    lines
end

# ── The run ──────────────────────────────────────────────────────────────────

function collect_repository_packages()
    sort!([name for name in readdir(joinpath(REPOSITORY_ROOT, "package"))
           if startswith(name, PACKAGE_PREFIX) &&
              isfile(joinpath(REPOSITORY_ROOT, "package", name, "src", "$name.jl"))])
end

"""
Load the package `name`, also one that the environment holds only as a dependency
of another package, as a test package holds an example package.
"""
function load_package(name::AbstractString)
    id = Base.identify_package(name)
    if id === nothing
        manifest = TOML.parsefile(joinpath(dirname(Base.active_project()), "Manifest.toml"))
        entries = get(get(manifest, "deps", Dict()), name, nothing)
        entries === nothing && error("the environment does not hold $name")
        id = Base.PkgId(Base.UUID(entries[1]["uuid"]), name)
    end
    Base.require(id)
end

function resolve_module(path::Vector{Symbol})
    current = only(m for (id, m) in Base.loaded_modules if id.name == String(path[1]))
    for step in path[2:end]
        current = getglobal(current, step)
    end
    current
end

"""The first line of the first form of `forms` that is not an import line."""
function find_first_code_line(forms)
    line = nothing
    for form in forms
        if form isa LineNumberNode
            line = form.line
            continue
        end
        is_import_form(form) || return line
    end
    nothing
end

function run_imports(arguments)
    report = "--report" in arguments
    k = findfirst(==("--script"), arguments)
    k === nothing || return run_script_imports(arguments[(k + 1):end], report)
    k = findfirst(==("--exports"), arguments)
    k === nothing || return run_package_exports(arguments[(k + 1):end], report)
    leaving = Set{Symbol}()
    package_names = String[]
    i = 1
    while i <= length(arguments)
        if arguments[i] == "--without"
            union!(leaving, Symbol.(split(arguments[i + 1], ",")))
            i += 2
            continue
        end
        if arguments[i] in ("--root", "--prefix", "--owners", "--flat", "--through")
            i += 2
            continue
        end
        startswith(arguments[i], "--") || push!(package_names, arguments[i])
        i += 1
    end
    isempty(package_names) && (package_names = collect_repository_packages())

    parts = SourcePart[]
    for name in package_names
        try
            load_package(name)
        catch exception
            println(stderr, "the package $name does not load: ", sprint(showerror, exception))
            continue
        end
        append!(parts, collect_package_parts(name))
    end

    # The names that the written export lines of each module give, from the files
    # of each package of the repository.
    written_exports = Dict{Vector{Symbol},Set{Symbol}}()
    every_part = SourcePart[]
    for name in collect_repository_packages()
        append!(every_part, collect_package_parts(name))
    end
    for part in every_part, form in part.forms
        form isa Expr && form.head in (:export, :public) || continue
        form.head === :export || continue
        union!(get!(Set{Symbol}, written_exports, part.module_path), form.args)
    end
    # A module of another repository gives what it exports when it loads.
    exports_of(m::Module) = is_repository_module(m) ?
        union(get(written_exports, collect(Symbol, fullname(m)), Set{Symbol}()), (nameof(m),)) :
        Set{Symbol}(names(m))

    headers = Dict(part.module_path => part for part in parts if part.is_header)
    edits = Dict{String,Vector{Tuple{Int,Vector{String}}}}()       # file => (line, new lines)
    alias_needs = Dict{Vector{Symbol},Dict{Module,Set{Symbol}}}()  # module => source => names
    bare_needs = Dict{Vector{Symbol},Set{Module}}()                # module => sources

    # The modules right below the root of each loaded package of projectured, which a
    # bare relative line can name.
    modules = Module[]
    for root in Base.loaded_modules_array()
        (is_owned_module(root) && parentmodule(root) === root) || continue
        for n in names(root; all = true)
            isdefined(root, n) || continue
            m = getglobal(root, n)
            m isa Module && parentmodule(m) === root && m !== root && push!(modules, m)
        end
    end
    sort!(unique!(modules); by = m -> join(String.(fullname(m)), "."))

    # The forms of each module, from each of its files: a `using` line in one file
    # gives its names to each file of the module.
    module_forms = Dict{Vector{Symbol},Vector{Any}}()
    for part in parts
        append!(get!(Vector{Any}, module_forms, part.module_path), part.forms)
    end

    for part in parts
        isempty(part.module_path) && continue
        scope = resolve_module(part.module_path)
        header = get(headers, part.module_path, nothing)
        written = [form for form in module_forms[part.module_path] if is_import_form(form)]
        # A written `const` line binds its name in the module; a loop binds no written name.
        given = collect_constant_names(module_forms[part.module_path])
        for form in written
            union!(given, collect_given_names(form, scope, exports_of, leaving))
        end
        used = Set{Symbol}()
        foreach(form -> is_import_form(form) || collect_form_names!(used, scope, form), part.forms)
        # A name that the part adds a method to needs an `import` line: after a `using`
        # line, the method would define a new function of the module.
        extended = Set{Symbol}()
        foreach(form -> collect_method_names!(extended, form), part.forms)
        imported = Set{Symbol}()
        for form in written
            form.head === :import &&
                union!(imported, collect_given_names(form, scope, exports_of, leaving))
        end
        needs = Dict{Module,Set{Symbol}}()
        extensions = Dict{Module,Set{Symbol}}()
        bare = Set{Module}()
        constants = collect_constant_names(module_forms[part.module_path])
        for name in used
            if name in extended && !(name in imported) && !(name in constants)
                source = find_import_source(scope, name)
                if source !== nothing
                    push!(get!(Set{Symbol}, extensions, source), name)
                    continue
                end
            end
            name in given && continue
            source = find_import_source(scope, name)
            source === nothing && continue
            # A relative line is a bare `using ..X` (PAR-QUALIFIED-EXTENSION): it names a
            # module right below a package root, which binds the name of the module and
            # gives what it exports.
            if length(fullname(scope)) >= 2 || fullname(source)[1] === fullname(scope)[1]
                value = getglobal(scope, name)
                if value isa Module && nameof(value) === name && length(fullname(value)) == 2
                    push!(bare, value)
                    continue
                end
                if is_relative_target(scope, source)
                    exporter = find_exporting_module(scope, name, source, modules)
                    if exporter !== nothing
                        push!(bare, exporter)
                        continue
                    end
                    println(stderr, "$(relpath(part.file, REPOSITORY_ROOT)): no module ",
                            "exports $name of $(nameof(source)), so its line lists it")
                end
            end
            push!(get!(Set{Symbol}, needs, source), name)
        end
        isempty(bare) || union!(get!(Set{Module}, bare_needs, part.module_path), bare)
        # A written line that takes a name from a package, which gets it from a loop or
        # from a module that leaves.
        for form in part.forms
            is_import_form(form) || continue
            for argument in form.args
                (argument isa Expr && argument.head === :(:)) || continue
                package = find_path_module(scope, import_path(argument.args[1]))
                (package isa Module && parentmodule(package) === package &&
                 is_owned_module(package)) || continue
                package_header = get(headers, [nameof(package)], nothing)
                package_given = package_header === nothing ? Set{Symbol}() :
                    collect_constant_names(package_header.forms)
                if package_header !== nothing
                    for f in package_header.forms
                        is_import_form(f) &&
                            union!(package_given, collect_given_names(f, package, exports_of, leaving))
                    end
                end
                for item in argument.args[2:end]
                    name = imported_name(item)
                    # A package of `FLAT_PACKAGES` loses its export list.
                    name in exports_of(package) && !(nameof(package) in FLAT_PACKAGES) && continue
                    name in package_given && continue
                    isdefined(package, name) || continue
                    value = getglobal(package, name)
                    value isa Module && parentmodule(value) === package && continue
                    Base.binding_module(package, name) === package && !(value isa Module) && continue
                    println(stderr, "$(relpath(part.file, REPOSITORY_ROOT)): a written line takes ",
                            "$name from $(nameof(package)), which gets it from a loop; its owner is ",
                            value isa Module ? parentmodule(value) : Base.binding_module(package, name))
                end
            end
        end
        package_root = resolve_module(part.module_path[1:1])
        # A line can name only a package that the package of the part depends on.
        for source in union(keys(needs), keys(extensions), bare)
            find_reachable_path(package_root, source) === nothing &&
                println(stderr, "$(relpath(part.file, REPOSITORY_ROOT)): $(nameof(package_root)) ",
                        "does not depend on $(fullname(source)[1]), which owns a name that it uses")
        end
        # A relative line that the tool writes reaches a module of a lower package
        # through the package, which must bind it with a written line.
        for source in union(keys(needs), keys(extensions), bare)
            is_relative_target(scope, source) || continue
            fullname(source)[1] === nameof(package_root) && continue
            push!(get!(Set{Symbol}, get!(Dict{Module,Set{Symbol}}, alias_needs,
                                         part.module_path[1:1]), parentmodule(source)),
                  nameof(source))
        end
        # A relative line reaches a module through the module above, which must bind it
        # with a written line.
        for form in written, argument in form.args
            path = argument isa Expr && argument.head === :(:) ? import_path(argument.args[1]) :
                   import_path(argument)
            dots = count(==(:.), path)
            dots >= 2 || continue
            above = scope
            for _ in 2:dots
                above = parentmodule(above)
            end
            step = path[dots + 1]
            step in leaving && continue
            source = find_import_source(above, step)
            source === nothing && continue
            push!(get!(Set{Symbol}, get!(Dict{Module,Set{Symbol}}, alias_needs,
                                         collect(Symbol, fullname(above))), source), step)
        end
        isempty(needs) && isempty(extensions) && continue
        line = find_first_code_line(part.forms)
        if line === nothing
            println(stderr, "$(relpath(part.file, REPOSITORY_ROOT)): no line of code to ",
                    "write the lines above")
            continue
        end
        lines = String[]
        for (source, names) in sort!(collect(needs); by = p -> join(String.(fullname(p[1])), "."))
            append!(lines, format_using_lines(format_import_path(scope, source), names, ""))
        end
        for (source, names) in sort!(collect(extensions); by = p -> join(String.(fullname(p[1])), "."))
            append!(lines, format_using_lines(format_import_path(scope, source), names, "";
                                              keyword = "import"))
        end
        push!(get!(Vector{Tuple{Int,Vector{String}}}, edits, part.file), (line, lines))
    end
    # The bare lines of a module go into the file of its `module` line, beside its
    # other lines, because each one gives its names to each file of the module.
    for (module_path, sources) in bare_needs
        header = headers[module_path]
        scope = resolve_module(module_path)
        # A module of the package itself is defined by an `include` of the package
        # file, so its line belongs after that `include`, which the tool does not place.
        if length(module_path) == 1
            for source in sources
                fullname(source)[1] === module_path[1] || continue
                println(stderr, "$(relpath(header.file, REPOSITORY_ROOT)): needs `using ",
                        format_import_path(scope, source), "` after the include of ",
                        nameof(source))
            end
            sources = Set(m for m in sources if fullname(m)[1] !== module_path[1])
        end
        present = Set{Module}()
        for form in header.forms
            (form isa Expr && form.head === :using) || continue
            for argument in form.args
                argument isa Expr && argument.head === :(:) && continue
                target = find_path_module(scope, import_path(argument))
                target === nothing || push!(present, target)
            end
        end
        lines = ["using " * format_import_path(scope, source)
                 for source in sort!(collect(setdiff(sources, present));
                                     by = m -> String(nameof(m)))]
        isempty(lines) && continue
        line = find_first_code_line(header.forms)
        if line === nothing
            println(stderr, "$(relpath(header.file, REPOSITORY_ROOT)): no line of code to ",
                    "write the lines above")
            continue
        end
        push!(get!(Vector{Tuple{Int,Vector{String}}}, edits, header.file), (line, lines))
    end
    for (module_path, needs) in alias_needs
        header = headers[module_path]
        above = resolve_module(module_path)
        # A name that a written line of the module already gives needs no line.
        written = collect_constant_names(header.forms)
        for form in header.forms
            is_import_form(form) &&
                union!(written, collect_given_names(form, above, exports_of, leaving))
        end
        line = find_first_code_line(header.forms)
        line === nothing && continue
        # A module of a package that the package does not depend on comes through the
        # alias of `THROUGH_PACKAGE`.
        by_path = Dict{String,Set{Symbol}}()
        for (source, names) in needs, name in setdiff(names, written)
            path = find_reachable_path(Base.moduleroot(above), getglobal(source, name))
            path = path === nothing ? fullname(source) : path[1:(end - 1)]
            push!(get!(Set{Symbol}, by_path, join(String.(path), ".")), name)
        end
        lines = String[]
        for (path, names) in sort!(collect(by_path); by = first)
            append!(lines, format_using_lines(path, names, ""))
        end
        isempty(lines) && continue
        push!(get!(Vector{Tuple{Int,Vector{String}}}, edits, header.file), (line, lines))
    end

    total = 0
    for file in sort!(collect(keys(edits)))
        label = relpath(file, REPOSITORY_ROOT)
        for (_, lines) in edits[file]
            total += length(lines)
        end
        if report
            println(label)
            for (line, lines) in sort(edits[file]; by = first), text in lines
                println("  $line: ", text)
            end
        else
            write_lines!(file, edits[file])
        end
    end
    # The lines that name a module that leaves, in each file of the packages.
    if !isempty(leaving) && !report
        pattern = Regex("^\\s*using \\.+(" * join(String.(collect(leaving)), "|") * ")\\s*\$")
        for file in unique(part.file for part in parts)
            text = readlines(file; keep = false)
            kept = String[]
            removed = false
            for line in text
                if occursin(pattern, line)
                    removed = true
                    continue
                end
                # A removed line leaves no second empty line in a row.
                removed && isempty(strip(line)) && !isempty(kept) && isempty(strip(kept[end])) &&
                    continue
                removed = false
                push!(kept, line)
            end
            length(kept) == length(text) && continue
            write(file, join(kept, "\n") * "\n")
        end
    end
    println(stderr, "$(length(edits)) files, $total lines", report ? " (report, nothing written)" : "")
end

"""
Put each block of `lines` before the given line of `file`, above the comment
lines that stand directly over that line, with an empty line after the block.
"""
function write_lines!(file, blocks)
    text = readlines(file; keep = false)
    for (line, lines) in sort(blocks; by = first, rev = true)
        at = line
        while at > 1 && startswith(lstrip(text[at - 1]), "#")
            at -= 1
        end
        indentation = match(r"^\s*", text[line]).match
        splice!(text, at:at - 1, [[indentation * l for l in lines]; ""])
    end
    write(file, join(text, "\n") * "\n")
end

# ── The export list of a package ─────────────────────────────────────────────

"""An `export` statement of `words`, wrapped at 92 columns under the first name."""
function format_export_lines(words)
    lines = String[]
    current = "export "
    for (i, word) in enumerate(words)
        piece = word * (i < length(words) ? "," : "")
        if length(current) > 7 && length(current) + 1 + length(piece) > 92
            push!(lines, rstrip(current))
            current = "       "
        end
        current *= (length(current) > 7 ? " " : "") * piece
    end
    push!(lines, current)
    lines
end

"""
Write the export list of each package of `package_names`: after each line
`using .XxxModule` of the package file that loads a slice of the package, an
`export` statement with the names that the slice exports, sorted. An `export`
statement that stands directly after the line is replaced, so a second run
brings the list up to date.
"""
function run_package_exports(package_names, report)
    for name in package_names
        load_package(name)
        package = Base.invokelatest(resolve_module, [Symbol(name)])
        file = joinpath(REPOSITORY_ROOT, "package", name, "src", "$name.jl")
        text = readlines(file; keep = false)
        out = String[]
        i = 1
        written = 0
        while i <= length(text)
            line = text[i]
            push!(out, line)
            i += 1
            m = match(r"^using \.([A-Za-z0-9_]+)\s*$", line)
            m === nothing && continue
            slice_name = Symbol(m.captures[1])
            slice = Base.invokelatest(isdefined, package, slice_name) ?
                Base.invokelatest(getglobal, package, slice_name) : nothing
            (slice isa Module && parentmodule(slice) === package) || continue
            # The export statement that stands directly after the line leaves.
            if i <= length(text) && startswith(text[i], "export ")
                i += 1
                while i <= length(text) && startswith(text[i], "       ")
                    i += 1
                end
            end
            exported = sort!([String(n) for n in Base.invokelatest(names, slice)
                              if n !== slice_name])
            isempty(exported) && continue
            append!(out, format_export_lines(exported))
            written += length(exported)
        end
        if report
            println("$name: $written names")
        else
            write(file, join(out, "\n") * "\n")
        end
    end
end

# ── Scripts ──────────────────────────────────────────────────────────────────

"""The name that a signature defines, or `nothing` for a qualified one."""
function find_definition_name(signature)
    while signature isa Expr && signature.head in (:where, :(::))
        signature = signature.args[1]
    end
    signature isa Expr && signature.head === :call || return nothing
    name = signature.args[1]
    name isa Expr && name.head === :curly && (name = name.args[1])
    name isa Symbol ? name : nothing
end

"""
The names that a form adds a method to with no module before the name:
`f(…) = …`, `function f(…)`, `function f end`, also under a macro or in a block.
"""
function collect_method_names!(names, x)
    x isa Expr || return names
    if x.head === :function && x.args[1] isa Symbol
        push!(names, x.args[1])
    elseif x.head === :function ||
           (x.head === :(=) && x.args[1] isa Expr && x.args[1].head in (:call, :where, :(::)))
        name = find_definition_name(x.args[1])
        name === nothing || push!(names, name)
    elseif x.head in (:block, :toplevel, :macrocall)
        foreach(a -> collect_method_names!(names, a), x.args)
    end
    names
end

"""Each name that the top-level `forms` of a script define."""
function collect_defined_names!(names, x)
    x isa Expr || return names
    if x.head in (:function, :macro)
        name = find_definition_name(x.args[1])
        name === nothing || push!(names, x.head === :macro ? Symbol("@", name) : name)
    elseif x.head === :(=)
        target = x.args[1]
        if target isa Symbol
            push!(names, target)
        elseif target isa Expr && target.head === :tuple
            foreach(a -> a isa Symbol && push!(names, a), target.args)
        else
            name = find_definition_name(target)
            name === nothing || push!(names, name)
        end
    elseif x.head === :struct
        name = x.args[2]
        name isa Expr && name.head === :<: && (name = name.args[1])
        name isa Expr && name.head === :curly && (name = name.args[1])
        name isa Symbol && push!(names, name)
    elseif x.head in (:abstract, :primitive)
        name = x.args[1]
        name isa Expr && name.head === :<: && (name = name.args[1])
        name isa Expr && name.head === :curly && (name = name.args[1])
        name isa Symbol && push!(names, name)
    elseif x.head in (:const, :global, :block, :toplevel, :macrocall)
        foreach(a -> collect_defined_names!(names, a), x.args)
    end
    names
end

"""
The names that a script uses in `scope`, does not define, and that no line gives,
each under the module of projectured that exports it: the module that owns the
name when it exports it, else the first one. The name of a package gets no line:
a script loads a package by its name.
"""
function find_script_needs(scope::Module, forms, defined)
    modules = Module[]
    for root in Base.loaded_modules_array()
        (is_owned_module(root) && parentmodule(root) === root) || continue
        push!(modules, root)
        for n in names(root; all = true)
            isdefined(root, n) || continue
            m = getglobal(root, n)
            m isa Module && parentmodule(m) === root && m !== root && push!(modules, m)
        end
    end
    used = Set{Symbol}()
    foreach(form -> is_import_form(form) || collect_form_names!(used, scope, form), forms)
    found = Dict{Module,Set{Symbol}}()
    for name in used
        (name in defined || isdefined(scope, name)) && continue
        exporters = [m for m in modules if Base.isexported(m, name) && isdefined(m, name) &&
                                           !(parentmodule(m) === m && nameof(m) === name)]
        isempty(exporters) && continue
        owners = [m for m in exporters if Base.binding_module(m, name) === m]
        source = isempty(owners) ? first(exporters) : first(owners)
        push!(get!(Set{Symbol}, found, source), name)
    end
    found
end

"""
The lines that give the names of a script. The script runs its import lines in a
module of its own, so a name of one script does not count for another. The lines
that a first pass finds run too, so a second pass reads what their macros emit.
"""
function run_script_imports(files, report)
    roots = Module[]
    edits = Dict{String,Tuple{Int,Vector{String}}}()
    for file in files
        file = abspath(file)
        forms = Meta.parseall(read(file, String); filename = file).args
        # A script that wraps its code in a `module` gets its lines in the module.
        wrapped = [unwrap_documented_module(form) for form in forms
                   if unwrap_documented_module(form) isa Expr &&
                      unwrap_documented_module(form).head === :module]
        length(wrapped) == 1 && (forms = wrapped[1].args[3].args)
        scope = Module(:ScriptScope)
        for form in forms
            is_import_form(form) || continue
            try
                Core.eval(scope, form)
            catch exception
                println(stderr, "$(relpath(file, REPOSITORY_ROOT)): $form fails: ",
                        sprint(showerror, exception))
            end
        end
        defined = Set{Symbol}()
        foreach(form -> collect_defined_names!(defined, form), forms)
        needs = Dict{Module,Set{Symbol}}()
        for _ in 1:3
            # The import lines ran after this function started, so the reads of the
            # new bindings run in the latest world.
            found = Base.invokelatest(find_script_needs, scope, forms, defined)
            isempty(found) && break
            for (source, names) in found
                union!(get!(Set{Symbol}, needs, source), names)
                Core.eval(scope, Expr(:using, Expr(:(:), Expr(:., fullname(source)...),
                                                   (Expr(:., n) for n in names)...)))
            end
        end
        isempty(needs) && continue
        # The lines go after the last import line of the head of the script.
        line = nothing
        last_import = 0
        for (i, form) in enumerate(forms)
            is_import_form(form) && (last_import = i)
        end
        for form in forms[(last_import + 1):end]
            form isa LineNumberNode && (line = form.line; break)
        end
        if line === nothing
            println(stderr, "$(relpath(file, REPOSITORY_ROOT)): no line of code after the imports")
            continue
        end
        lines = String[]
        for (source, names) in sort!(collect(needs); by = p -> join(String.(fullname(p[1])), "."))
            append!(lines, format_using_lines(join(String.(fullname(source)), "."), names, ""))
        end
        edits[file] = (line, lines)
    end
    total = 0
    for file in sort!(collect(keys(edits)))
        line, lines = edits[file]
        total += length(lines)
        if report
            println(relpath(file, REPOSITORY_ROOT))
            foreach(text -> println("  $line: ", text), lines)
        else
            write_lines!(file, [(line, lines)])
        end
    end
    println(stderr, "$(length(edits)) files, $total lines", report ? " (report, nothing written)" : "")
end

run_imports(ARGS)
