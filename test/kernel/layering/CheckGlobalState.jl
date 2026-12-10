# ═══════════════════════════════════════════════════════════════════════════
# layering/CheckGlobalState.jl
#
# The check at a load of PAR-PER-EDITOR-STATE: the modules of a package hold no
# global value that can change in place. `documentation/rule/architecture-invariants.md`
# holds the rule and its reason.
#
# The check reads each binding that a module of a loaded package owns, and each
# field of its value, down to the first part that can change in place. A
# `String`, a `Symbol`, a `Regex`, a scoped value, a module, a type and a
# function do not count: a `Regex` changes only its compiled form, and an image
# saves no pointer; a scoped value holds the binding of each task. A global with
# no `const` counts, because its binding can change.
#
# `process_state` lists the values that stay, each a fact of a process that its
# `__init__` sets. `known` lists the values of main that a step of the plan
# removes, as `entry => end` pairs (`KnownViolations.jl`). A listed value counts
# as broken, and an entry that names no value fails the check, so the lists can
# not go stale.
# ═══════════════════════════════════════════════════════════════════════════

"""
    collect_package_modules(package::Module) -> Vector{Module}

`package` and each module inside it, in the order of a walk from the package.
"""
function collect_package_modules(package::Module)
    modules = Module[]
    queue = Module[package]
    while !isempty(queue)
        m = popfirst!(queue)
        m in modules && continue
        push!(modules, m)
        for n in names(m; all = true)
            isdefined(m, n) || continue
            value = getglobal(m, n)
            value isa Module && value !== m && parentmodule(value) === m && push!(queue, value)
        end
    end
    modules
end

"""
    is_unchangeable_leaf(value) -> Bool

Whether `value` counts as a value that can not change, with no look at its
fields: a text, a symbol, a pattern, a scoped value, a module, a type or a
function.
"""
is_unchangeable_leaf(value) =
    value isa String || value isa Symbol || value isa Regex ||
    value isa Base.ScopedValues.ScopedValue || value isa Module || value isa Type ||
    value isa Function

"""
    find_changeable_part(value) -> Union{Nothing, Tuple{Vector{Any}, Any}}

The first part of `value` that can change in place, with the path to it: `nothing`
when no part can, `(Any[], value)` when `value` itself can. A step of the path is
the name of a field, or `[key]` for an item of a collection that can not change.
A mutable struct whose fields are all `const` can not change in place: it is
mutable only to have an identity, so the walk reads its fields. An
`ImmutableTable`, an `ImmutableList` and an `ImmutableSet` hold their items in a
collection of Julia that no code reaches, so the walk reads their items.
"""
function find_changeable_part(value, depth::Int = 0)
    depth > 8 && return nothing
    is_unchangeable_leaf(value) && return nothing
    if value isa Union{ImmutableTable, ImmutableList, ImmutableSet}
        for (index, item) in enumerate(value)
            for part in (item isa Pair ? (item.first, item.second) : (item,))
                found = find_changeable_part(part, depth + 1)
                found === nothing || return (Any["[$index]"; first(found)], last(found))
            end
        end
        return nothing
    end
    T = typeof(value)
    ismutable(value) && !(T isa DataType && all(i -> isconst(T, i), 1:fieldcount(T))) &&
        return (Any[], value)
    isbitstype(T) && return nothing
    for i in 1:nfields(value)
        isdefined(value, i) || continue
        found = find_changeable_part(getfield(value, i), depth + 1)
        found === nothing || return (Any[fieldname(T, i); first(found)], last(found))
    end
    return nothing
end

"""
    describe_changeable_kind(value) -> String

A short name of the kind of a value that can change in place.
"""
describe_changeable_kind(value) =
    value isa AbstractDict ? "a table" :
    value isa AbstractVector ? "a list" :
    value isa AbstractSet ? "a set" :
    value isa Base.RefValue ? "a reference cell" :
    value isa Threads.Atomic ? "an atomic value" :
    value isa Base.AbstractLock ? "a lock" :
    "a value of type `$(nameof(typeof(value)))`"

"""
    collect_global_state(modules) -> Vector{String}

One entry for each global value of `modules` that can change in place, or that
holds such a value in a field, sorted:
`"Package.Module.NAME is a table"`,
`"Package.Module.NAME holds a list in the field 2.1"`,
`"Package.Module.NAME is a global variable with no \`const\`"`.
"""
function collect_global_state(modules)
    entries = String[]
    for m in modules, n in names(m; all = true)
        text = string(n)
        (occursin('#', text) || n in (:eval, :include) || n === nameof(m)) && continue
        isdefined(m, n) || continue
        (try Base.binding_module(m, n) === m catch; false end) || continue
        value = getglobal(m, n)
        place = string(join(fullname(m), "."), ".", text)
        if !isconst(m, n)
            push!(entries, "$place is a global variable with no `const`")
            continue
        end
        found = find_changeable_part(value)
        found === nothing && continue
        path, inner = found
        if isempty(path)
            push!(entries, "$place is $(describe_changeable_kind(value))")
        else
            push!(entries, "$place holds $(describe_changeable_kind(inner)) in the field $(join(path, '.'))")
        end
    end
    sort!(entries)
end

"""
    get_state_root(entry) -> String

The name of the package of an entry or of the key of an entry: its text before
the first `.` or space.
"""
get_state_root(entry) = first(split(entry, r"[. ]"; limit = 2))

"""
    check_global_state(packages; name = "package", process_state = Pair{String,String}[],
                       known = Pair{String,String}[])

Run the check of PAR-PER-EDITOR-STATE over the loaded modules `packages`, inside
a `@testset`. `process_state` and `known` may hold the entries of the whole
repository: the check keeps the entries of `packages`.
"""
function check_global_state(packages; name = "package",
                            process_state = Pair{String,String}[],
                            known = Pair{String,String}[])
    @testset "$name: no global state" begin
        roots = Set(string(nameof(package)) for package in packages)
        found = collect_global_state(reduce(vcat, collect_package_modules.(packages); init = Module[]))
        stays = Set(first(entry) for entry in process_state if get_state_root(first(entry)) in roots)
        own_known = Pair{String,String}[entry for entry in known if get_state_root(first(entry)) in roots]
        split = split_known_violations(filter(!in(stays), found), own_known;
                                       list_name = "the known global state")
        if !isempty(split.new)
            println(stderr, "\nGlobal values that can change in place (PAR-PER-EDITOR-STATE):")
            foreach(entry -> println(stderr, "  ", entry), split.new)
        end
        foreach(entry -> println(stderr, "  ", entry), split.stale)
        @test isempty(split.new)
        @test isempty(split.stale)
        for entry in split.listed
            # @broken: a global value of main that a step of the plan removes, on the known list with its end
            @test_broken entry == ""
        end
        # Each listed fact of a process is still a value of its package.
        for entry in stays
            @test entry in found
        end
    end
end

"""
    test_global_state_checker()

The check of PAR-PER-EDITOR-STATE on a small module that the test makes: each
kind of value that can change in place is found, in a field too, a value that
can not change is not, and the lists excuse a value and fail when they excuse
nothing.
"""
function test_global_state_checker()
    small = Module(:Small)
    forms = quote
        const TABLE = Dict(1 => 2)
        const NAMES = ("a", "b")
        const PATTERN = r"x"
        const SCOPE = Base.ScopedValues.ScopedValue(1)
        const HOLDER = (1, (size = 2, items = [3]))
        const COUNT = Ref(0)
        const ORIGIN = 1 => 2
        counter = 1
        area(x) = 2x
        struct Point
            x::Int
        end
        const CORNER = Point(0)
        mutable struct Named
            const name::String
        end
        const NAMED = Named("a")
        const READ_ONLY = $(ImmutableTable(:a => (1, 2), :b => ImmutableList(["c"])))
        const READ_ONLY_HOLDER = $(ImmutableList([(1,), ([2],)]))
        module Inner
            const LIST = Int[]
            const LOCK = ReentrantLock()
        end
    end
    # A `module` form must stand at the top level, so the forms are evaluated as such.
    Core.eval(small, Expr(:toplevel, forms.args...))
    # The bindings are newer than the world of this function.
    modules = Base.invokelatest(collect_package_modules, small)
    @test modules == [small, Base.invokelatest(getglobal, small, :Inner)]
    found = Base.invokelatest(collect_global_state, modules)
    place = join(fullname(small), ".")
    @test found == ["$place.COUNT is a reference cell",
                    "$place.HOLDER holds a list in the field 2.items",
                    "$place.Inner.LIST is a list",
                    "$place.Inner.LOCK is a lock",
                    "$place.READ_ONLY_HOLDER holds a list in the field [2].1",
                    "$place.TABLE is a table",
                    "$place.counter is a global variable with no `const`"]

    # The known list excuses a value by its entry, and an entry that excuses
    # nothing is stale.
    known = ["$place.TABLE is a table" => "data", "$place.GONE is a list" => "data"]
    split = split_known_violations(found, known; list_name = "the list")
    @test split.listed == ["$place.TABLE is a table"]
    @test length(split.new) == 6
    @test split.stale == ["$place.GONE is a list: is not a violation now; remove it from the list"]
    @test get_state_root("Small.Inner.LIST is a list") == "Small"
end
