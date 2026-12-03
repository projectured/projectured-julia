# The probe of a program made from stored lowered forms.
#
# The claim: the lowered form of each top-level form of the packages of this
# repository can be stored as one value, and a new process that evaluates the
# stored values has the same program as a process that loads the packages from
# their text. The probe loads the packages in one of three ways:
#
#   plain    Julia evaluates the source file of each package
#   record   the probe takes each top-level form, lowers it, stores the lowered
#            form, and evaluates the lowered form
#   replay   the probe evaluates each stored lowered form: no file of a package
#            is read, and no form is parsed or lowered again
#
# A package that the repository does not hold loads from its package file, in
# each of the three ways. After the load, the probe can write a description of
# the program (`--dump`) and run the fast parts of a test suite (`--test`).
#
#   julia --project=environment/all tool/probe-lowered-forms.jl plain  FOLDER [--dump] [--test PACKAGE NAME] [--skip PART]... PACKAGE...
#   julia --project=environment/all tool/probe-lowered-forms.jl record FOLDER [--dump] [--test PACKAGE NAME] [--skip PART]... PACKAGE...
#   julia --project=environment/all tool/probe-lowered-forms.jl replay FOLDER [--dump] [--test PACKAGE NAME] [--skip PART]...
#   julia tool/probe-lowered-forms.jl compare FILE FILE [--locals | --loose]
#
# `--late PACKAGE` loads PACKAGE and each package that needs it after each
# other package. The umbrella `Projectured` needs this: when it is loaded, it
# loads each package of the environment that is not loaded, and Julia would
# then load that package by itself.
#
# FOLDER gets `forms.bin` (the store), `forms.tsv` (one line for each form),
# `<way>.dump` and `<way>.tests.tsv`.

using Serialization
using TOML
using Test

# ── The packages of the repository ──────────────────────────────────────────

struct Package
    name::String
    uuid::Base.UUID
    entry::String
    dependencies::Vector{String}
end

get_package_key(package::Package) = Base.PkgId(package.uuid, package.name)

# The packages that the manifest of the active project names by a path, less
# each one that a package with no path needs: such a package loads from its
# package file, and so must each package below it.
function read_packages()
    manifest_path = joinpath(dirname(Base.active_project()), "Manifest.toml")
    manifest = TOML.parsefile(manifest_path)
    get_names(entry) = (dependencies = get(entry, "deps", String[]);
                        dependencies isa AbstractDict ? collect(String, keys(dependencies)) : collect(String, dependencies))
    packages = Dict{String, Package}()
    needs = Dict{String, Vector{String}}()
    for (name, entries) in manifest["deps"], entry in entries
        needs[name] = get_names(entry)
        haskey(entry, "path") || continue
        file = joinpath(normpath(joinpath(dirname(manifest_path), entry["path"])), "src", name * ".jl")
        isfile(file) || continue
        packages[name] = Package(name, Base.UUID(entry["uuid"]), file, needs[name])
    end
    below_base = Set{String}()
    function mark_below(name)
        for dependency in get(needs, name, String[])
            dependency in below_base && continue
            push!(below_base, dependency)
            mark_below(dependency)
        end
    end
    for name in keys(needs)
        haskey(packages, name) || mark_below(name)
    end
    for name in below_base
        delete!(packages, name)
    end
    packages
end

# `roots` and each package of the repository below them, each one after the
# packages that it names.
function order_packages(packages::Dict{String, Package}, roots)
    ordered = Package[]
    seen = Set{String}()
    function visit_package(name)
        (name in seen || !haskey(packages, name)) && return
        push!(seen, name)
        foreach(visit_package, sort(packages[name].dependencies))
        push!(ordered, packages[name])
    end
    for root in roots
        visit_package(root)
    end
    ordered
end

# `roots` with each package that needs `late` after each package that does not.
# A package that loads other packages when it is loaded, as the umbrella does,
# then finds each of them loaded.
function order_roots(packages::Dict{String, Package}, roots, late::String)
    answers = Dict{String, Bool}()
    needs_late(name) = get!(answers, name) do
        name == late || any(needs_late, (dependency for dependency in packages[name].dependencies if haskey(packages, dependency)))
    end
    vcat([root for root in roots if !needs_late(root)], [root for root in roots if needs_late(root)])
end

# ── The counters of generated names ─────────────────────────────────────────
#
# The lowering takes the number of a generated name from a counter of the module
# or from the counter of `gensym`. A stored lowered form holds its names, so the
# replay of a form does not move a counter. A form that lowers code when it runs
# then takes a number that a later stored form holds. So the store keeps the two
# counters of each form, and the replay sets them before it evaluates the form.

const COUNTER_WORD = Ref(0)

# The place of the counter in a module object: the one 32-bit word that five
# calls of `jl_module_next_counter` move by five.
function find_counter_word()
    probe = Module(:CounterProbe)
    words = Ptr{UInt32}(pointer_from_objref(probe))
    before = [unsafe_load(words, i) for i in 1:128]
    for _ in 1:5
        ccall(:jl_module_next_counter, UInt32, (Any,), probe)
    end
    found = [i for i in 1:128 if unsafe_load(words, i) == before[i] + 5]
    length(found) == 1 || error("the counter of a module is not found: $found")
    only(found)
end

get_module_counter(mod::Module) = Int(unsafe_load(Ptr{UInt32}(pointer_from_objref(mod)), COUNTER_WORD[]))
set_module_counter!(mod::Module, value::Integer) =
    unsafe_store!(Ptr{UInt32}(pointer_from_objref(mod)), UInt32(value), COUNTER_WORD[])

# The next number of `gensym`. The call takes that number.
take_gensym_number() = parse(Int, last(split(String(gensym()), '#')))

# ── The run ─────────────────────────────────────────────────────────────────

mutable struct Run
    mode::Symbol
    store::Union{IO, Nothing}
    table::Union{IO, Nothing}
    packages::Dict{Base.PkgId, Package}
    open_modules::Int
    init_queue::Vector{Module}
    forms::Int
    text_forms::Int
    modules::Int
    bytes::Int
    parse_ns::UInt64
    lower_ns::UInt64
    store_ns::UInt64
    read_ns::UInt64
    forms_that_lower::Int
    attributed::Int
    kinds::Dict{String, Int}
    objects::Dict{String, Int}
    forms_with_objects::Int
    gensym_ahead::Int
    old_uuid::NTuple{2, UInt64}
end

make_run(mode::Symbol, store, table, packages) =
    Run(mode, store, table, packages, 0, Module[], 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        Dict{String, Int}(), Dict{String, Int}(), 0, 0, (UInt64(0), UInt64(0)))

const RUN = Ref{Run}()

# The lowering and the parse that Julia does by itself while code runs, such as
# the form of an `eval` call. The probe calls the stock functions directly for
# its own work, so these counts hold only what running code asked for.
const STOCK_LOWER = Core._lower
const STOCK_PARSE = Core._parse
const RUNNING_LOWERINGS = Ref(0)
const RUNNING_LOWER_NS = Ref(UInt64(0))
const RUNNING_PARSES = Ref(0)

function lower_and_count(mod, expression, world, warn, location)
    start = time_ns()
    result = STOCK_LOWER(mod, expression, world, warn, location)
    RUNNING_LOWER_NS[] += time_ns() - start
    RUNNING_LOWERINGS[] += 1
    result
end

function parse_and_count(arguments...)
    RUNNING_PARSES[] += 1
    STOCK_PARSE(arguments...)
end

is_repository_module(run::Run, mod::Module) = haskey(run.packages, Base.PkgId(Base.moduleroot(mod)))

# ── The store ───────────────────────────────────────────────────────────────
#
# The store is a list of events in the order of the load. Each event is one
# value of `Serialization`: its kind, its plain data, and the bytes of a lowered
# form that was serialized alone, so that no form shares an object with another.

function write_event!(run::Run, kind::Symbol, data, payload::Vector{UInt8} = UInt8[])
    run.store === nothing && return nothing
    serialize(run.store, (kind, data, payload))
    nothing
end

read_event(run::Run) = deserialize(run.store)::Tuple{Symbol, Any, Vector{UInt8}}

# The place of a module as plain data: the key of its package and its names
# below the root module. `nothing` is the module that holds each root module.
function get_module_path(mod::Module)
    mod === Base.__toplevel__ && return nothing
    key = Base.PkgId(Base.moduleroot(mod))
    (string(key.uuid), key.name, collect(Symbol, Base.tail(fullname(mod))))
end

function find_module(path)
    path === nothing && return Base.__toplevel__
    mod = Base.root_module(Base.PkgId(Base.UUID(path[1]), path[2]))
    for name in path[3]
        mod = getglobal(mod, name)::Module
    end
    mod
end

function serialize_value(@nospecialize(value))
    buffer = IOBuffer()
    serialize(buffer, value)
    take!(buffer)
end

# ── What a lowered form holds beside syntax ─────────────────────────────────

is_syntax_value(@nospecialize(value)) =
    value isa Union{Symbol, Number, AbstractString, AbstractChar, Nothing, GlobalRef, Core.SSAValue,
                    Core.SlotNumber, Core.Argument, LineNumberNode, Core.NewvarNode, Core.GotoNode,
                    Core.GotoIfNot, Core.ReturnNode, Core.EnterNode}

# The kind of an object that a macro put into the code: one with a name (a
# module, a type, a function), a plain value, or an object with an identity.
function describe_object(@nospecialize(value))
    value isa Module && return "name: Module"
    if value isa Type
        body = Base.unwrap_unionall(value)
        return body isa DataType && startswith(String(body.name.name), "#") ?
            "identity: a type with a generated name" : "name: Type"
    end
    if value isa Function && Base.issingletontype(typeof(value))
        return occursin('#', String(nameof(value))) ? "identity: a function with a generated name" : "name: Function"
    end
    ismutable(value) && return "identity: $(nameof(typeof(value)))"
    value isa Function && return "identity: a closure"
    "value: $(nameof(typeof(value)))"
end

function collect_objects!(found::Vector{String}, @nospecialize(value))
    if value isa Expr
        foreach(argument -> collect_objects!(found, argument), value.args)
    elseif value isa Core.CodeInfo
        foreach(statement -> collect_objects!(found, statement), value.code)
    elseif value isa QuoteNode
        collect_objects!(found, value.value)
    elseif value isa Tuple || value isa Core.SimpleVector
        foreach(item -> collect_objects!(found, item), value)
    elseif !is_syntax_value(value)
        push!(found, describe_object(value))
    end
    found
end

describe_lowered(@nospecialize(lowered)) =
    lowered isa Expr ? (lowered.head === :thunk ? "thunk" : "expression " * String(lowered.head)) :
    "value " * String(nameof(typeof(lowered)))

# ── The load form by form ───────────────────────────────────────────────────

# Evaluate the file at `path` into `mod`, one top-level form at a time, as
# `Base.include` does.
function include_forms!(run::Run, mod::Module, given_path::AbstractString)
    path, previous = Base._include_dependency(mod, given_path)
    code = read(path, String)
    storage = task_local_storage()
    storage[:SOURCE_PATH] = path
    write_event!(run, :include_begin, (; path))
    try
        start = time_ns()
        tree = Meta.parseall(code; filename = path)
        run.parse_ns += time_ns() - start
        RUNNING_PARSES[] -= 1
        value = nothing
        location = LineNumberNode(1, Symbol(path))
        for expression in tree.args
            if expression isa LineNumberNode
                location = expression
            else
                value = Base.invokelatest(evaluate_form!, run, mod, expression, location)
            end
        end
        return value
    finally
        previous === nothing ? delete!(storage, :SOURCE_PATH) : (storage[:SOURCE_PATH] = previous)
        write_event!(run, :include_end, nothing)
    end
end

# Evaluate one top-level form of `mod` as the evaluation of Julia does: a list
# of forms and a module go part by part, and each other form is lowered, stored
# and evaluated. Each call is in the newest world, so that the lowering, the
# store and the evaluation of a form see each name that an earlier form made.
function evaluate_form!(run::Run, mod::Module, @nospecialize(expression), location::LineNumberNode)
    if expression isa Expr && expression.head === :toplevel
        value = nothing
        for part in expression.args
            if part isa LineNumberNode
                location = part
            else
                value = Base.invokelatest(evaluate_form!, run, mod, part, location)
            end
        end
        return value
    elseif expression isa Expr && expression.head === :module
        return evaluate_module!(run, mod, expression, location)
    end
    start = time_ns()
    lowered = STOCK_LOWER(mod, expression, Base.get_world_counter(), false, location)[1]
    lower_ns = time_ns() - start
    run.lower_ns += lower_ns
    if lowered isa Expr && (lowered.head === :toplevel || lowered.head === :module)
        return evaluate_form!(run, mod, lowered, location)
    end
    counters = (module_counter = get_module_counter(mod), gensym_number = take_gensym_number())
    data = (; path = get_module_path(mod), file = String(location.file), line = location.line, counters...)
    start = time_ns()
    kind = :form
    payload = try
        serialize_value(lowered)
    catch
        # A lowered form that can not be stored goes as its text.
        kind = :text_form
        run.text_forms += 1
        serialize_value(expression)
    end
    write_event!(run, kind, data, payload)
    run.store_ns += time_ns() - start
    run.forms += 1
    run.bytes += length(payload)
    description = describe_lowered(lowered)
    run.kinds[description] = get(run.kinds, description, 0) + 1
    objects = collect_objects!(String[], lowered)
    for object in objects
        run.objects[object] = get(run.objects, object, 0) + 1
    end
    any(startswith("identity"), objects) && (run.forms_with_objects += 1)
    lowerings, attributed = RUNNING_LOWERINGS[], run.attributed
    start = time_ns()
    value = Core.eval(mod, lowered)
    eval_ns = time_ns() - start
    own = (RUNNING_LOWERINGS[] - lowerings) - (run.attributed - attributed)
    own > 0 && (run.forms_that_lower += 1; run.attributed += own)
    if run.table !== nothing
        println(run.table, join((run.forms, join(fullname(mod), '.'), relpath(String(location.file)), location.line, kind,
                                 description, length(payload), round(lower_ns / 1e6; digits = 3), own,
                                 join(unique(objects), "; "), round(eval_ns / 1e6; digits = 3)), '\t'))
    end
    value
end

# Make the module of `expression` empty, as Julia makes it, and evaluate each
# form of its body. Julia runs `__init__` of each module when the outermost
# module ends, in the order in which the modules ended.
function evaluate_module!(run::Run, parent::Module, expression::Expr, location::LineNumberNode)
    body = expression.args[end]::Expr
    head = Expr(:module, expression.args[1:end-1]..., Expr(:block))
    write_event!(run, :module, (; parent = get_module_path(parent)), serialize_value(head))
    mod = Core.eval(parent, head)::Module
    run.modules += 1
    run.open_modules += 1
    for part in body.args
        if part isa LineNumberNode
            location = part
        else
            Base.invokelatest(evaluate_form!, run, mod, part, location)
        end
    end
    run.open_modules -= 1
    push!(run.init_queue, mod)
    if run.open_modules == 0
        for ended in run.init_queue
            data = (; path = get_module_path(ended), module_counter = get_module_counter(ended),
                    gensym_number = take_gensym_number())
            write_event!(run, :init, data)
            run_initializer(ended)
        end
        empty!(run.init_queue)
    end
    mod
end

# The loader runs in the world of its start, where a name of a loaded module
# does not exist yet: each read of such a name asks in the newest world.
run_initializer(mod::Module) =
    Base.invokelatest(isdefined, mod, :__init__) ?
        Base.invokelatest(Base.invokelatest(getglobal, mod, :__init__)) : nothing

# ── The load of a package ───────────────────────────────────────────────────

# What the load of Julia does before the source file of a package: the module
# that holds each root module gets the identity of the package, and the package
# gets its path.
function begin_package!(run::Run, name::String, uuid::Base.UUID, entry::String)
    run.old_uuid = ccall(:jl_module_uuid, NTuple{2, UInt64}, (Any,), Base.__toplevel__)
    @lock Base.require_lock Base.set_pkgorigin_version_path(Base.PkgId(uuid, name), entry)
    ccall(:jl_set_module_uuid, Cvoid, (Any, NTuple{2, UInt64}), Base.__toplevel__, convert(NTuple{2, UInt64}, uuid))
    nothing
end

function end_package!(run::Run, name::String, uuid::Base.UUID)
    ccall(:jl_set_module_uuid, Cvoid, (Any, NTuple{2, UInt64}), Base.__toplevel__, run.old_uuid)
    @lock Base.require_lock Base.run_package_callbacks(Base.PkgId(uuid, name))
    nothing
end

function load_package!(run::Run, package::Package)
    Base.root_module_exists(get_package_key(package)) &&
        error("Julia loaded $(package.name) by itself before the probe loads it")
    write_event!(run, :root_begin, (; package.name, uuid = string(package.uuid), package.entry))
    begin_package!(run, package.name, package.uuid, package.entry)
    try
        if run.mode === :plain
            Base.include(Base.__toplevel__, package.entry)
        else
            include_forms!(run, Base.__toplevel__, package.entry)
        end
    finally
        end_package!(run, package.name, package.uuid)
    end
    write_event!(run, :root_end, (; package.name, uuid = string(package.uuid)))
    nothing
end

# ── The replay ──────────────────────────────────────────────────────────────

function set_counters!(run::Run, mod::Module, data)
    set_module_counter!(mod, data.module_counter)
    number = take_gensym_number()
    number > data.gensym_number && (run.gensym_ahead += 1)
    while number < data.gensym_number
        number = take_gensym_number()
    end
    nothing
end

function replay_event!(run::Run, event)
    kind, data, payload = event
    if kind === :root_begin
        begin_package!(run, data.name, Base.UUID(data.uuid), data.entry)
    elseif kind === :root_end
        end_package!(run, data.name, Base.UUID(data.uuid))
    elseif kind === :module
        start = time_ns()
        head = deserialize(IOBuffer(payload))
        run.read_ns += time_ns() - start
        run.modules += 1
        return Core.eval(find_module(data.parent), head)
    elseif kind === :form || kind === :text_form
        mod = find_module(data.path)
        set_counters!(run, mod, data)
        start = time_ns()
        lowered = deserialize(IOBuffer(payload))
        if kind === :text_form
            lowered = STOCK_LOWER(mod, lowered, Base.get_world_counter(), false,
                                  LineNumberNode(data.line, Symbol(data.file)))[1]
            run.text_forms += 1
        end
        run.read_ns += time_ns() - start
        run.forms += 1
        run.bytes += length(payload)
        return try
            Core.eval(mod, lowered)
        catch
            println(stderr, "The form of ", data.file, ":", data.line, " failed in the replay.")
            rethrow()
        end
    elseif kind === :init
        mod = find_module(data.path)
        set_counters!(run, mod, data)
        run_initializer(mod)
    elseif kind === :include_begin
        return replay_file!(run, data.path)
    else
        error("the store has the event $kind out of its place")
    end
    nothing
end

# Evaluate the events of one file, to the end of the file.
function replay_file!(run::Run, path::String)
    storage = task_local_storage()
    previous = get(storage, :SOURCE_PATH, nothing)
    storage[:SOURCE_PATH] = path
    try
        value = nothing
        while true
            event = read_event(run)
            event[1] === :include_end && return value
            value = Base.invokelatest(replay_event!, run, event)
        end
    finally
        previous === nothing ? delete!(storage, :SOURCE_PATH) : (storage[:SOURCE_PATH] = previous)
    end
end

# The `include` of a module of the repository: the load form by form in a
# record, and the next file of the store in a replay.
function include_into(mod::Module, path::AbstractString)
    run = RUN[]
    (run.mode === :plain || !is_repository_module(run, mod)) && return Base.include(identity, mod, path)
    run.mode === :record && return include_forms!(run, mod, path)
    event = read_event(run)
    event[1] === :include_begin || error("the store has the event $(event[1]) where a form includes $path")
    replay_file!(run, event[2].path)
end

# ── The description of the program ──────────────────────────────────────────

function describe_value(@nospecialize(value))
    value isa Module && return "module " * join(fullname(value), '.')
    value isa Type && return "type " * string(value)
    value isa Function && Base.issingletontype(typeof(value)) && return "function " * string(value)
    value isa Union{Number, Symbol, AbstractString, AbstractChar, Nothing, Missing, VersionNumber} &&
        return string(typeof(value), " ", first(repr(value), 200))
    if value isa AbstractDict
        keys_text = try sort!([string(key) for key in keys(value)]) catch; String[] end
        return string(typeof(value), " with ", length(value), " entries, keys ", string(hash(keys_text); base = 16))
    elseif value isa Union{AbstractArray, AbstractSet, Tuple}
        types_text = try [string(typeof(item)) for item in value] catch; String[] end
        value isa AbstractSet && sort!(types_text)
        return string(typeof(value), " with ", length(value), " items, types ", string(hash(types_text); base = 16))
    end
    string(typeof(value))
end

function describe_type(io::IO, place::String, type::DataType)
    body = Base.unwrap_unionall(type.name.wrapper)::DataType
    kind = isabstracttype(type) ? "abstract" : isprimitivetype(type) ? "primitive" : ismutabletype(type) ? "mutable" : "struct"
    fields = isabstracttype(type) || isprimitivetype(type) ? "" :
        join((string(name, "::", fieldtype(body, name)) for name in fieldnames(body)), ", ")
    println(io, "type\t", place, "\t", kind, "\t", type.name.wrapper, " <: ", supertype(body), "\t", fields)
end

function describe_module(io::IO, mod::Module, seen::Base.IdSet{Module})
    mod in seen && return
    push!(seen, mod)
    path = join(fullname(mod), '.')
    println(io, "module\t", path)
    for name in sort!(names(mod; all = true, imported = false))
        isdefined(mod, name) || continue
        value = getglobal(mod, name)
        place = string(path, ".", name)
        marks = string(isconst(mod, name) ? "const" : "global", Base.isexported(mod, name) ? " exported" : "",
                       Base.ispublic(mod, name) && !Base.isexported(mod, name) ? " public" : "")
        println(io, "binding\t", place, "\t", marks, "\t", describe_value(value))
        if value isa Module && parentmodule(value) === mod && nameof(value) === name && value !== mod
            describe_module(io, value, seen)
        elseif value isa Type
            body = Base.unwrap_unionall(value)
            body isa DataType && parentmodule(body) === mod && nameof(body) === name && describe_type(io, place, body)
        end
    end
    documents = try Base.Docs.meta(mod; autoinit = false) catch; nothing end
    if documents !== nothing
        for (binding, multiple) in documents
            texts = sort!([string(signature, " ", hash(string(text.text)))
                           for (signature, text) in multiple.docs if text isa Base.Docs.DocStr])
            println(io, "document\t", path, "\t", binding, "\t", join(texts, "; "))
        end
    end
end

const SHOWN_METHODS = Ref("")

function describe_method(io::IO, method::Method)
    source = isdefined(method, :source) && method.source !== nothing ? Base.uncompressed_ast(method) : nothing
    text = source === nothing ? "no source" : string(source.code, source.slotnames, source.slotflags, source.ssaflags)
    isempty(SHOWN_METHODS[]) || !occursin(SHOWN_METHODS[], string(method.sig)) ||
        println("METHOD ", method.sig, " at line ", method.line, "\n", text)
    # Three hashes of the code: as it is; with no number in the name that the
    # macro expansion gives a local variable (`#12#name`); with no number in any
    # generated name.
    code = join((string(hash(variant); base = 16)
                 for variant in (text, replace(text, r"#\d+#(?=[A-Za-z_])" => "#L#"), replace(text, r"#\d+" => "#N"))), '\t')
    println(io, "method\t", join(fullname(method.module), '.'), "\t", method.sig, "\t",
            relpath(String(method.file)), ":", method.line, "\tnargs ", method.nargs, method.isva ? " isva" : "",
            " nospecialize ", method.nospecialize, " nkw ", method.nkw,
            isdefined(method, :generator) ? " generated" : "", "\t", code)
end

# Write the description of the modules of the repository and of each method
# that one of them defines, as sorted lines.
function write_description(run::Run, file::String)
    buffer = IOBuffer()
    seen = Base.IdSet{Module}()
    roots = [Base.root_module(key) for key in keys(run.packages) if Base.root_module_exists(key)]
    for root in roots
        describe_module(buffer, root, seen)
    end
    Base.visit(Core.methodtable) do method
        Base.moduleroot(method.module) in roots && describe_method(buffer, method)
    end
    lines = sort!(split(String(take!(buffer)), '\n'; keepempty = false))
    write(file, join(lines, '\n'), '\n')
    length(lines)
end

# ── The fast parts of a test suite ──────────────────────────────────────────

# A test set that keeps what its parts give and reports nothing itself.
struct QuietTestSet <: Test.AbstractTestSet
    results::Vector{Any}
    QuietTestSet(description; options...) = new(Any[])
end
Test.record(set::QuietTestSet, result) = (push!(set.results, result); result)
Test.finish(set::QuietTestSet) = set

# Run the fast parts of the suite `suite_name` of the package `package_name`, less
# each part that `skipped` names. When `selected` is not empty, run a part only
# when its name holds one of the texts of `selected`.
function run_fast_parts(run::Run, package_name::String, suite_name::String, file::String, skipped::Vector{String};
                        selected::Vector{String} = String[])
    find_root(name) = Base.root_module(only(key for key in keys(run.packages) if key.name == name))
    runner = find_root("ProjecturedKernelTest")
    suite = getglobal(find_root(package_name), Symbol(suite_name))
    suite isa runner.TestSuite || (suite = runner.TestSuite(suite_name, [runner.TestPart(suite)]))
    parts = [listed for listed in runner.list_parts(suite; level = :fast)
             if !(listed.part.name in skipped) && (isempty(selected) || any(text -> occursin(text, listed.part.name), selected))]
    open(file, "w") do io
        println(io, "suite\tpart\tpass\tfail\terror\tbroken\tseconds\tcompile_seconds")
        for listed in parts
            holder = Ref{Any}(nothing)
            Test.@testset QuietTestSet "probe" begin
                holder[] = runner.run_part(listed.part; suite = listed.suite)
            end
            record = holder[]
            println(io, join((record.suite, record.part, record.pass, record.fail, record.error, record.broken,
                              round(record.seconds; digits = 3), round(record.compile_seconds; digits = 3)), '\t'))
            flush(io)
        end
    end
    length(parts)
end

# ── Compare two descriptions or two test tables ─────────────────────────────

# With `locals`, the number in the name of a local variable of a macro counts as
# equal to each other one: the macro expansion takes it from a counter of its
# own, which no process can set. With `loose`, the number in each generated name
# counts as equal: two processes that lower the same text can take different
# numbers.
function compare_files(first_file::String, second_file::String; loose::Bool = false, locals::Bool = false)
    normalize(line) = loose ? replace(line, r"\t[0-9a-f]+\t[0-9a-f]+\t([0-9a-f]+)$" => s"\t\1", r"#\d+" => "#N") :
                      locals ? replace(line, r"\t[0-9a-f]+\t([0-9a-f]+\t[0-9a-f]+)$" => s"\t\1") : line
    first_lines = Set(normalize(line) for line in eachline(first_file))
    second_lines = Set(normalize(line) for line in eachline(second_file))
    only_first = sort!(collect(setdiff(first_lines, second_lines)))
    only_second = sort!(collect(setdiff(second_lines, first_lines)))
    println(length(first_lines), " lines in ", first_file, ", ", length(second_lines), " lines in ", second_file,
            loose ? " (the number in each generated name is left out)" :
            locals ? " (the number in the name of a local variable of a macro is left out)" : "")
    println(length(only_first), " lines only in the first, ", length(only_second), " lines only in the second")
    for (name, lines) in (("first", only_first), ("second", only_second)), line in first(lines, 40)
        println("  only in the ", name, ": ", first(line, 400))
    end
    isempty(only_first) && isempty(only_second)
end

# ── The command ─────────────────────────────────────────────────────────────

function report_run(run::Run, seconds::Float64, compile_seconds::Float64)
    resident = parse(Int, split(only(line for line in eachline("/proc/self/status") if startswith(line, "VmRSS:")))[2]) / 1024
    println("RESULT mode=", run.mode, " seconds=", round(seconds; digits = 2),
            " compile_s=", round(compile_seconds; digits = 2), " forms=", run.forms,
            " text_forms=", run.text_forms, " modules=", run.modules, " bytes=", run.bytes,
            " parse_s=", round(run.parse_ns / 1e9; digits = 2), " lower_s=", round(run.lower_ns / 1e9; digits = 2),
            " store_s=", round(run.store_ns / 1e9; digits = 2), " read_s=", round(run.read_ns / 1e9; digits = 2),
            " running_lowerings=", RUNNING_LOWERINGS[], " running_lower_s=", round(RUNNING_LOWER_NS[] / 1e9; digits = 2),
            " running_parses=", RUNNING_PARSES[], " forms_that_lower=", run.forms_that_lower,
            " forms_with_identity_objects=", run.forms_with_objects, " gensym_ahead=", run.gensym_ahead,
            " resident_mb=", round(Int, resident))
    for (title, counts) in (("KIND", run.kinds), ("OBJECT", run.objects)), (name, count) in sort!(collect(counts); by = last, rev = true)
        println(title, " ", count, " ", name)
    end
end

function run_command(arguments::Vector{String})
    mode = Symbol(arguments[1])
    if mode === :compare
        return compare_files(arguments[2], arguments[3]; loose = "--loose" in arguments, locals = "--locals" in arguments) ? 0 : 1
    end
    folder = abspath(arguments[2])
    mkpath(folder)
    rest = arguments[3:end]
    dump = "--dump" in rest
    test = findfirst(==("--test"), rest)
    tested = test === nothing ? nothing : (rest[test + 1], rest[test + 2])
    skipped = [rest[index + 1] for index in findall(==("--skip"), rest)]
    taken = Set{Int}(index + 1 for index in findall(==("--skip"), rest))
    late = findfirst(==("--late"), rest)
    late === nothing || push!(taken, late + 1)
    shown = findfirst(==("--show"), rest)
    shown === nothing || (push!(taken, shown + 1); SHOWN_METHODS[] = rest[shown + 1])
    test === nothing || union!(taken, (test + 1, test + 2))
    roots = [argument for (index, argument) in enumerate(rest) if !startswith(argument, "--") && !(index in taken)]
    all_packages = read_packages()
    COUNTER_WORD[] = find_counter_word()
    store = mode === :record ? open(joinpath(folder, "forms.bin"), "w") :
            mode === :replay ? open(joinpath(folder, "forms.bin"), "r") : nothing
    table = mode === :record ? open(joinpath(folder, "forms.tsv"), "w") : nothing
    table === nothing || println(table, "form\tmodule\tfile\tline\tkind\tlowered\tbytes\tlower_ms\tlowerings_when_it_runs\tobjects\teval_ms")
    keys_of_all = Dict(get_package_key(package) => package for package in values(all_packages))
    run = make_run(mode, store, table, keys_of_all)
    RUN[] = run
    Core._setlowerer!(lower_and_count)
    Core._setparser!(parse_and_count)
    Base.cumulative_compile_timing(true)
    compile_start = Base.cumulative_compile_time_ns()[1]
    start = time()
    if mode === :replay
        while !eof(store)
            Base.invokelatest(replay_event!, run, read_event(run))
        end
    else
        roots = [root for root in roots if haskey(all_packages, root)]
        late === nothing || (roots = order_roots(all_packages, roots, rest[late + 1]))
        for package in order_packages(all_packages, roots)
            load_package!(run, package)
        end
    end
    seconds = time() - start
    compile_seconds = (Base.cumulative_compile_time_ns()[1] - compile_start) / 1e9
    store === nothing || close(store)
    table === nothing || close(table)
    report_run(run, seconds, compile_seconds)
    if dump
        lines = Base.invokelatest(write_description, run, joinpath(folder, "$mode.dump"))
        println("DESCRIPTION ", lines, " lines in ", joinpath(folder, "$mode.dump"))
    end
    if tested !== nothing
        start = time()
        count = Base.invokelatest(run_fast_parts, run, tested[1], tested[2], joinpath(folder, "$mode.tests.tsv"), skipped)
        println("TESTS ", count, " parts in ", round(time() - start; digits = 1), " s, in ", joinpath(folder, "$mode.tests.tsv"))
    end
    0
end

# The `include` of each module goes through the probe.
(into::Base.IncludeInto)(path::AbstractString) = include_into(into.m, path)

# A script that includes this file takes the load and the test run from it.
abspath(PROGRAM_FILE) == (@__FILE__) && exit(run_command(ARGS))
