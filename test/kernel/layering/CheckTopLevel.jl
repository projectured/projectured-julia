# ═══════════════════════════════════════════════════════════════════════════
# layering/CheckTopLevel.jl
#
# The static guard of PAR-TOP-LEVEL-DECLARES: a top-level form of a source file
# only declares. `documentation/rule/architecture-invariants.md` holds the rule
# and its reason.
#
# The guard reads the files that the load of a package evaluates: the include
# tree of `package/<Name>/src/<Name>.jl` inside `source/`, `package/` and
# `test/`, and the package extensions in `package/<Name>/ext/`. It parses each
# file with `Meta.parseall` and loads no package. A script that a person or Pkg
# runs, such as `runtests.jl`, is not a file of a load.
#
# A form declares when it is
#
# - a method, a type, a constant or a macro;
# - a line of the structure: `module`, `using`, `import`, `export`, `public`, or
#   `include` with a path that the guard can read;
# - a docstring of a name, or of a form that declares;
# - a call of a macro of `TOP_LEVEL_WRAPPING_MACROS` around a form that declares;
# - a call of a macro of `TOP_LEVEL_DECLARING_MACROS`, or of a macro that the
#   caller names as declaring.
#
# Each other form breaks the rule. An `__init__` function runs at each start of a
# process, so the guard reports it too, unless its file is on the list of the
# caller of `__init__` functions that hold only work of a process.
#
# `known` lists the forms of main that break the rule, as `violation => reason`
# pairs (`KnownViolations.jl`). A listed form counts as broken, and an entry that
# excuses no form fails the guard, so the list can not go stale.
# ═══════════════════════════════════════════════════════════════════════════

"""
The macros of Julia whose call wraps one form and gives it a property. The call
declares when the form that it wraps declares.
"""
const TOP_LEVEL_WRAPPING_MACROS = Set{Symbol}(Symbol.([
    "@doc", "@__doc__", "@inline", "@noinline", "@nospecialize", "@specialize",
    "@generated", "@kwdef", "@propagate_inbounds", "@assume_effects", "@constprop",
    "@nospecializeinfer", "@max_methods"]))

"""
The macros whose call is a declaration: the expansion defines methods, types and
constants, and it runs no code of the program when it loads. `@enum` is of
Julia. Each other macro is of this repository. `@compile_ahead` defines a
constant whose value compiles the recorded calls when a build loads the package
(`documentation/design/compile-ahead.md`).
"""
const TOP_LEVEL_DECLARING_MACROS = Set{Symbol}(Symbol.([
    "@enum",
    "@adapt_map_protocol", "@cell_struct", "@command", "@compile_ahead", "@content_view",
    "@document", "@document_preset", "@domain", "@forward_protocol",
    "@forward_vector_protocol", "@gesture_set", "@gestures", "@insertion",
    "@iomap", "@_printer_only", "@projection", "@projection_template",
    "@rst_flat", "@rst_indented", "@settings", "@theme"]))

"""
    get_macro_name(callee) -> Symbol

The name of the macro that a call names: `@m`, `A.@m` and `Core.@doc` all answer
the name after the last dot.
"""
function get_macro_name(callee)
    callee isa Symbol && return callee
    callee isa GlobalRef && return callee.name
    if callee isa Expr && callee.head === :. && !isempty(callee.args)
        last_part = callee.args[end]
        return get_macro_name(last_part isa QuoteNode ? last_part.value : last_part)
    end
    Symbol(string(callee))
end

"""
    find_wrapped_form(call) -> Any

The form that a macro call wraps: its last argument that is not a line number,
or `nothing` when the call has no argument.
"""
function find_wrapped_form(call::Expr)
    for argument in Iterators.reverse(call.args[2:end])
        argument isa LineNumberNode || return argument
    end
    nothing
end

"""
    is_method_signature(left) -> Bool

Whether the left side of an `=` is the signature of a method: a call, with a
`where` or a return type around it.
"""
function is_method_signature(left)
    while left isa Expr && (left.head === :where || (left.head === :(::) && length(left.args) == 2))
        left = left.args[1]
    end
    left isa Expr && left.head === :call
end

"""
    is_name_of_docstring(target) -> Bool

Whether a docstring documents a name and defines nothing: `f`, `A.f`, `f(x)`,
`T{S}` or `@m`.
"""
function is_name_of_docstring(target)
    target isa Symbol && return true
    target isa Expr || return false
    target.head in (:., :call, :where, :curly, :(::)) && return true
    target.head === :macrocall && return all(a -> a isa LineNumberNode, target.args[2:end])
    false
end

"""
    find_top_level_break(form, declaring_macros) -> Union{String, Nothing}

What the top-level `form` does that is not a declaration, in a few words, or
`nothing` when it declares. `declaring_macros` holds the names of the macros
whose call is a declaration.
"""
function find_top_level_break(form, declaring_macros)
    form isa AbstractString && return "a docstring that documents nothing"
    form isa Expr || return "a value"
    head = form.head
    head in (:module, :using, :import, :export, :public, :struct, :abstract,
             :primitive, :const, :macro, :function) && return nothing
    if head === :(=)
        left = form.args[1]
        is_method_signature(left) && return nothing
        if left isa Symbol || (left isa Expr && left.head in (:tuple, :(::)))
            return "a global variable with no `const`"
        end
        return "an assignment"
    end
    if head === :call
        form.args[1] === :include && return nothing
        return "a call of `$(form.args[1])`"
    end
    if head === :macrocall
        name = get_macro_name(form.args[1])
        name in declaring_macros && return nothing
        name === Symbol("@static") && return find_static_condition_break(form, declaring_macros)
        if name in TOP_LEVEL_WRAPPING_MACROS
            wrapped = find_wrapped_form(form)
            wrapped === nothing && return "a call of the macro `$name`"
            name in (Symbol("@doc"), Symbol("@__doc__")) && is_name_of_docstring(wrapped) &&
                return nothing
            return find_top_level_break(wrapped, declaring_macros)
        end
        return "a call of the macro `$name`"
    end
    head === :for && return "a `for` loop"
    head === :while && return "a `while` loop"
    head === :if && return "a condition"
    head === :let && return "a `let` block"
    head === :block && return "a block"
    head === :try && return "a `try` block"
    head === :global && return "a global variable with no `const`"
    head in (:error, :incomplete) && return "a form that does not parse"
    "a form of the kind `$head`"
end

"""
    find_static_condition_break(call, declaring_macros) -> Union{String, Nothing}

What a `@static if` does that is not a declaration. The condition picks one
branch when the code loads, so the call declares when each form of each branch
declares.
"""
function find_static_condition_break(call::Expr, declaring_macros)
    condition = find_wrapped_form(call)
    while condition isa Expr && condition.head in (:if, :elseif)
        for branch in condition.args[2:min(end, 3)]
            branch isa Expr && branch.head in (:if, :elseif) && continue
            for form in (branch isa Expr && branch.head === :block ? branch.args : Any[branch])
                form isa LineNumberNode && continue
                found = find_top_level_break(form, declaring_macros)
                found === nothing || return found
            end
        end
        condition = length(condition.args) == 3 ? condition.args[3] : nothing
    end
    condition isa Expr && condition.head === :block && return nothing
    condition === nothing ? nothing : "a call of the macro `@static`"
end

"""
    is_init_definition(form) -> Bool

Whether `form` defines a method of `__init__`, also inside a docstring or a
macro of `TOP_LEVEL_WRAPPING_MACROS`.
"""
function is_init_definition(form)
    form isa Expr || return false
    if form.head === :macrocall
        get_macro_name(form.args[1]) in TOP_LEVEL_WRAPPING_MACROS || return false
        return is_init_definition(find_wrapped_form(form))
    end
    form.head in (:function, :(=)) || return false
    signature = form.args[1]
    while signature isa Expr && signature.head in (:where, :(::))
        signature = signature.args[1]
    end
    signature isa Expr && signature.head === :call && signature.args[1] === :__init__
end

"""
    find_static_path(expr, file, path_constants) -> Union{String, Nothing}

The path that `expr` in `file` names, when the guard can compute it with no load:
a literal string, `@__DIR__`, `joinpath`, `normpath` or `abspath` of such
paths, or a constant of `path_constants` (a name ⇒ path table of the constants
that hold such a path). A relative path is read against the folder of `file`.
`nothing` for each other form.
"""
function find_static_path(expr, file, path_constants)
    expr isa AbstractString && return normpath(joinpath(dirname(file), expr))
    expr isa Symbol && return get(path_constants, expr, nothing)
    expr isa Expr || return nothing
    if expr.head === :macrocall && expr.args[1] === Symbol("@__DIR__")
        return dirname(file)
    end
    if expr.head === :call && expr.args[1] in (:joinpath, :normpath, :abspath)
        parts = String[]
        for argument in expr.args[2:end]
            if argument isa AbstractString
                push!(parts, argument)
            else
                part = find_static_path(argument, file, path_constants)
                part === nothing && return nothing
                push!(parts, part)
            end
        end
        isempty(parts) && return nothing
        return normpath(joinpath(dirname(file), parts...))
    end
    nothing
end

"""
    collect_top_level_breaks!(violations, included, path_constants, forms, label, file,
                              declaring_macros, line)

Walk the top-level `forms` of `file`, whose path relative to the repository is
`label`. Push each form that breaks the rule to `violations` as
`"<label>:<line> <what it does>"`, and the path of each `include` to
`included`. Each constant that holds a path goes into `path_constants`, for the
`include` lines after it. The body of a `module` is walked as top-level forms.
"""
function collect_top_level_breaks!(violations, included, path_constants, forms, label, file,
                                   declaring_macros, line = 0)
    for form in forms
        if form isa LineNumberNode
            line = form.line
            continue
        end
        if form isa Expr && form.head === :macrocall &&
           get_macro_name(form.args[1]) in (Symbol("@doc"), Symbol("@__doc__"))
            wrapped = find_wrapped_form(form)
            wrapped isa Expr && wrapped.head === :module && (form = wrapped)
        end
        if form isa Expr && form.head === :module
            collect_top_level_breaks!(violations, included, path_constants, form.args[3].args,
                                      label, file, declaring_macros, line)
            continue
        end
        if form isa Expr && form.head === :call && form.args[1] === :include
            path = find_static_path(form.args[end], file, path_constants)
            path === nothing &&
                error("$label:$line includes $(form.args[end]), a path that the guard can not compute")
            push!(included, path)
            continue
        end
        if form isa Expr && form.head === :const && form.args[1] isa Expr &&
           form.args[1].head === :(=) && form.args[1].args[1] isa Symbol
            path = find_static_path(form.args[1].args[2], file, path_constants)
            path === nothing || (path_constants[form.args[1].args[1]] = path)
        end
        if is_init_definition(form)
            push!(violations, "$label:$line defines `__init__`")
            continue
        end
        found = find_top_level_break(form, declaring_macros)
        found === nothing || push!(violations, "$label:$line $found")
    end
    violations
end

"""
    is_source_label(label) -> Bool

Whether a path relative to the repository is in `source/`, in `package/` or in
`test/`.
"""
is_source_label(label) =
    any(folder -> startswith(label, folder * Base.Filesystem.path_separator),
        ("source", "package", "test"))

"""
    collect_package_top_level(repository_root, package_name, declaring_macros) -> (; files, violations)

The files that a load of the package `package_name` evaluates, as paths relative
to `repository_root`, and each form of them that breaks the rule.
"""
function collect_package_top_level(repository_root, package_name, declaring_macros)
    files = String[]
    violations = String[]
    entry = joinpath(repository_root, "package", package_name, "src", "$package_name.jl")
    isfile(entry) || error("the package $package_name has no file $entry")
    starts = [entry]
    extensions = joinpath(repository_root, "package", package_name, "ext")
    if isdir(extensions)
        append!(starts, joinpath(extensions, file)
                        for file in sort(readdir(extensions)) if endswith(file, ".jl"))
    end
    pending = reverse(starts)
    path_constants = Dict{Symbol,String}()
    while !isempty(pending)
        file = pop!(pending)
        label = relpath(file, repository_root)
        (is_source_label(label) && !(label in files)) || continue
        push!(files, label)
        included = String[]
        collect_top_level_breaks!(violations, included, path_constants,
                                  Meta.parseall(read(file, String); filename = file).args,
                                  label, file, declaring_macros)
        append!(pending, reverse(included))
    end
    (; files, violations)
end

"""
    collect_top_level_violations(repository_root, package_names;
                                 declaring_macros = Symbol[], process_inits = Pair{String,String}[])
        -> (; files, violations)

The files that the loads of the packages `package_names` evaluate, and each form
of them that breaks the rule. `declaring_macros` adds macros of the caller to
`TOP_LEVEL_DECLARING_MACROS`. `process_inits` lists the files whose `__init__`
holds only work of a process, as `file => reason`; their `__init__` is no
violation.
"""
function collect_top_level_violations(repository_root, package_names;
                                      declaring_macros = Symbol[],
                                      process_inits = Pair{String,String}[])
    macros = union(TOP_LEVEL_DECLARING_MACROS, Set{Symbol}(declaring_macros))
    files = String[]
    violations = String[]
    for name in package_names
        found = collect_package_top_level(repository_root, name, macros)
        for file in found.files
            file in files || push!(files, file)
        end
        append!(violations, found.violations)
    end
    allowed = Set(first(entry) for entry in process_inits)
    kept = String[violation for violation in unique(violations)
                  if !(is_init_violation(violation) && get_violation_file(violation) in allowed)]
    (; files, violations = kept)
end

"""
    is_init_violation(violation) -> Bool

Whether a violation is the definition of an `__init__`.
"""
is_init_violation(violation) = endswith(violation, " defines `__init__`")

"""
    get_violation_file(violation) -> String

The file that a violation or the key of a violation names: the text before its
first `:` or space.
"""
get_violation_file(violation) = first(split(known_violation_key(violation), ' '))

"""
    check_top_level(repository_root, package_names; name = "package",
                    declaring_macros = Symbol[], process_inits = Pair{String,String}[],
                    known = Pair{String,String}[])

Run the guard of PAR-TOP-LEVEL-DECLARES over the files that the loads of
`package_names` evaluate, inside a `@testset`. `known` may hold the entries of
the whole repository: the guard keeps the entries whose file it read. Each entry
of `process_inits` whose file the guard read must name a file with an
`__init__`.
"""
function check_top_level(repository_root, package_names; name = "package",
                         declaring_macros = Symbol[],
                         process_inits = Pair{String,String}[],
                         known = Pair{String,String}[])
    @testset "$name: the top level only declares" begin
        found = collect_top_level_violations(repository_root, package_names; declaring_macros)
        read_files = Set(found.files)
        allowed = Set(first(entry) for entry in process_inits)
        violations = String[violation for violation in found.violations
                            if !(is_init_violation(violation) &&
                                 get_violation_file(violation) in allowed)]
        own_known = Pair{String,String}[entry for entry in known
                                        if get_violation_file(first(entry)) in read_files]
        split = split_known_violations(violations, own_known;
                                       list_name = "the known forms of PAR-TOP-LEVEL-DECLARES")
        if !isempty(split.new)
            println(stderr, "\nTop-level forms that do not declare (PAR-TOP-LEVEL-DECLARES):")
            foreach(violation -> println(stderr, "  ", violation), split.new)
        end
        foreach(entry -> println(stderr, "  ", entry), split.stale)
        @test isempty(split.new)
        @test isempty(split.stale)
        for violation in split.listed
            # @broken: a form of main that breaks PAR-TOP-LEVEL-DECLARES, on the known list with its reason
            @test_broken violation == ""
        end
        # Each listed file of a process `__init__` that the guard read still has one.
        initialized = Set(get_violation_file(violation) for violation in found.violations
                          if is_init_violation(violation))
        for (file, _) in process_inits
            file in read_files || continue
            @test file in initialized
        end
    end
end

"""
    test_top_level_checker()

The guard of PAR-TOP-LEVEL-DECLARES on a small repository that the test writes:
each kind of declaration passes, each other form breaks the rule, an `__init__`
of a process passes when its file is listed, and the known list excuses a form
and fails when it excuses nothing.
"""
function test_top_level_checker()
    mktempdir() do root
        mkpath(joinpath(root, "package", "Small", "src"))
        mkpath(joinpath(root, "package", "Small", "ext"))
        mkpath(joinpath(root, "source", "small"))
        mkpath(joinpath(root, "test", "small"))
        mkpath(joinpath(root, "tool"))
        write(joinpath(root, "package", "Small", "src", "Small.jl"), """
            \"\"\"
                Small

            A package of the test.
            \"\"\"
            module Small
            using Base: Fix1
            import Base: show
            export area
            include("../../../source/small/Shapes.jl")
            include("../../../test/small/AreaTest.jl")
            include("../../../tool/Script.jl")
            end
            """)
        write(joinpath(root, "package", "Small", "ext", "SmallExt.jl"), """
            module SmallExt
            __init__() = nothing
            end
            """)
        write(joinpath(root, "test", "small", "AreaTest.jl"), "for name in 1:2; end\n")
        write(joinpath(root, "tool", "Script.jl"), "for name in 1:2; end\n")
        write(joinpath(root, "source", "small", "Shapes.jl"), """
            const _HERE = normpath(joinpath(@__DIR__, "."))
            include(joinpath(_HERE, "Kinds.jl"))
            struct Point
                x::Int
            end
            abstract type Shape end
            "The area of a point."
            area(p::Point) = p.x * 2
            area(p::Point, scale)::Int = p.x * scale
            function perimeter end
            @inline double(x) = 2x
            Base.@kwdef struct Options
                size::Int = 1
            end
            @enum Color red green
            macro twice(x)
                esc(:(2 * \$x))
            end
            "A name."
            perimeter
            @static if VERSION >= v"1.0"
                newer() = 1
            else
                older() = 1
            end
            Base.Experimental.@max_methods 1 function circumference end
            """)
        write(joinpath(root, "source", "small", "Kinds.jl"), """
            for name in (:a, :b)
                @eval \$name() = 1
            end
            push!(TABLE, 1)
            counter = 0
            __init__() = nothing
            @twice 3
            @static if VERSION >= v"1.0"
                push!(TABLE, 2)
            end
            \"\"\"
            A docstring that a comment separates from its definition.
            \"\"\"
            # a comment

            const TABLE = Int[]
            """)

        found = collect_top_level_violations(root, ["Small"])
        @test found.files == ["package/Small/src/Small.jl", "source/small/Shapes.jl",
                              "source/small/Kinds.jl", "test/small/AreaTest.jl",
                              "package/Small/ext/SmallExt.jl"]
        @test found.violations == ["source/small/Kinds.jl:1 a `for` loop",
                                   "source/small/Kinds.jl:4 a call of `push!`",
                                   "source/small/Kinds.jl:5 a global variable with no `const`",
                                   "source/small/Kinds.jl:6 defines `__init__`",
                                   "source/small/Kinds.jl:7 a call of the macro `@twice`",
                                   "source/small/Kinds.jl:8 a call of `push!`",
                                   "source/small/Kinds.jl:11 a docstring that documents nothing",
                                   "test/small/AreaTest.jl:1 a `for` loop",
                                   "package/Small/ext/SmallExt.jl:2 defines `__init__`"]

        # A macro that the caller names as declaring, and an `__init__` of a process.
        named = collect_top_level_violations(root, ["Small"];
                                             declaring_macros = [Symbol("@twice")],
                                             process_inits = ["package/Small/ext/SmallExt.jl" =>
                                                              "reads a fact of the machine"])
        @test !any(contains("@twice"), named.violations)
        @test !any(startswith("package/Small/ext/SmallExt.jl"), named.violations)
        @test length(named.violations) == 7

        # The known list excuses a form by its text without the line, and an entry
        # that excuses nothing is stale.
        known = ["source/small/Kinds.jl a `for` loop" => "a reason",
                 "source/small/Kinds.jl a `while` loop" => "a reason"]
        split = split_known_violations(found.violations, known; list_name = "the list")
        @test split.listed == ["source/small/Kinds.jl:1 a `for` loop"]
        @test length(split.new) == 8
        @test split.stale == ["source/small/Kinds.jl a `while` loop: is not a violation now; " *
                              "remove it from the list"]

        # An include whose path the guard can not compute is an error, not a guess.
        write(joinpath(root, "source", "small", "Kinds.jl"), "include(get_path())\n")
        @test_throws ErrorException collect_top_level_violations(root, ["Small"])
    end
end
