# The program of the second Julia process. It loads the packages of the program again, and then it runs loops with `@eval`
# a second time, as `EvaluatedCode.jl` asks on the standard input. `SystemLock.jl` says what the process can not do.

module SecondRun

using Base.CoreLogging: NullLogger, with_logger
using Serialization: serialize, deserialize

include("PlainRecord.jl")
include("LoopSearch.jl")
include("SystemLock.jl")

"What the loop does that no system call shows, such as a question for the time, or an empty text."
const DEED = Ref("")

"The codes that the `@eval` calls of the loop got, each with its line."
const MADE_CODE = Pair{Int, Any}[]

keep_code!(owner::Module, line::Int, code) = (push!(MADE_CODE, line => code); Core.eval(owner, code))

"The code of a loop, where each part with the head `kept_code` keeps its code and evaluates it."
fill_kept_code(owner::Module, x) = x isa Expr ? x.head === :kept_code ? Expr(:call, keep_code!, owner, x.args...) : Expr(x.head, Any[fill_kept_code(owner, part) for part in x.args]...) : x

"""
Load the root modules of the program: a package by its name, and each other module by its first file. A module that does not load is
`nothing`, and a loop in it has no second run. The dictionary `failures` gets the reason for its place in the list. A module from a file
loads only when it or a later one from a file can have an `@eval`. Nothing else can name it, and its load can take longer than that of all packages.
"""
function load_roots(places, failures::Dict{Int, String})
    last_needed = something(findlast(((identifier, _, entry),) -> isempty(identifier) && can_have_evaluated_code(entry), places), 0)
    return map(enumerate(places)) do (place, (identifier, name, entry))
        try
            isempty(identifier) || return Base.require(Base.PkgId(Base.UUID(identifier), name))
            place <= last_needed || error("its file has no `@eval`")
            Base.include(Main, entry)
            Base.invokelatest(getglobal, Main, Symbol(name))::Module
        catch exception
            failures[place] = string("the second Julia can not load `", name, "`: ", first(sprint(showerror, exception isa LoadError ? exception.error : exception), 200))
            nothing
        end
    end
end

"""
Give the questions for the time and for a variable of the environment a note in `DEED`, and also a file and the start of a task. The variables about the computer get other
values, so a loop that reads them makes other methods. Each line of the log of Julia asks for `JULIA_DEBUG`.
"""
function watch_questions()
    note(text) = :($DEED[] = $text)
    Core.eval(Base, quote
        time_ns() = ($(note("asks for the time")); ccall(:jl_hrtime, UInt64, ()))
        _getenv(name::AbstractString) = (name == "JULIA_DEBUG" || $(note("asks for a variable of the environment")); ccall(:getenv, Cstring, (Cstring,), name))
        iterate(::EnvDict, place = 0) = ($(note("asks for the variables of the environment")); nothing)
        _setenv(name::AbstractString, value::AbstractString, overwrite::Bool = true) = ($(note("changes the environment")); nothing)
        _unsetenv(name::AbstractString) = ($(note("changes the environment")); nothing)
        open(name::String; options...) = ($(note("opens a file")); throw(SystemError(string("opening file ", repr(name)), Libc.EACCES)))
        uv_error(prefix::AbstractString, code::Integer) = code < 0 ? ($(note("asks the system for something, such as a file")); throw(_UVError(prefix, code))) : nothing
        schedule(task::Task) = ($(note("starts a task")); enq_work(task))
    end)
    Core.eval(Libc, quote
        time() = ($(note("asks for the time")); ccall(:jl_clock_now, Float64, ()))
        TimeVal() = ($(note("asks for the time")); TimeVal(0, 0))
    end)
    Core.eval(Sys, :(BINDIR = "/another/folder"; STDLIB = "/another/library"; CPU_NAME = "another processor"))
    return nothing
end

"Each module of the program with the modules inside of it, and each other package that is not in the image of Julia."
function find_watched_modules(roots)
    modules = Module[]
    function add!(owner::Module)
        owner in modules && return nothing
        push!(modules, owner)
        for name in names(owner; all = true)
            isdefined(owner, name) && !Base.isdeprecated(owner, name) || continue
            inner = getglobal(owner, name)
            inner isa Module && inner !== owner && parentmodule(inner) === owner && add!(inner)
        end
    end
    foreach(root -> root === nothing || add!(root), roots)
    foreach(package -> package === Main || package === SecondRun || Base.in_sysimage(Base.PkgId(package)) || add!(package), Base.loaded_modules_array())
    return modules
end

"The number that stands for each value that `modules` keep in a global name, and for the lists of Julia about the process."
function measure_values(modules)
    values = Dict{Any, UInt}()
    for owner in modules, name in names(owner; all = true)
        is_made_name(name) || Base.isdeprecated(owner, name) || !isdefined(owner, name) || Base.binding_module(owner, name) !== owner || (values[(owner, name)] = measure_value(getglobal(owner, name)))
    end
    for (name, value) in (:LOAD_PATH => LOAD_PATH, :DEPOT_PATH => DEPOT_PATH, :ARGS => ARGS, :atexit_hooks => Base.atexit_hooks, :global_logger => Base.global_logger())
        values[(Base, name)] = measure_value(value)
    end
    foreach(name -> is_made_name(name) || get!(values, (Main, name), UInt(0)), names(Main; all = true))
    return values
end

"A number for `value` with all that it reaches. A value that did not change gives the same number in one process."
function measure_value(@nospecialize(value))
    found, open, number = IdDict{Any, Int}(), Any[value], UInt(0)
    while !isempty(open)
        item = pop!(open)
        type = typeof(item)
        number = hash(objectid(type), number)
        if item isa Union{String, BigInt, BigFloat}
            number = hash(item, number)
        elseif item isa Union{Module, Type, Symbol, Method, Core.MethodInstance, Task, WeakRef} || isbitstype(type)
            number = hash(objectid(item), number)
        elseif haskey(found, item)
            number = hash(found[item], number)
        else
            ismutabletype(type) && (found[item] = length(found))
            if item isa Union{Array, Memory}
                number = hash(size(item), number)
                if isbitstype(eltype(type))
                    foreach(part -> number = hash(objectid(part), number), item)
                else
                    foreach(place -> isassigned(item, place) ? push!(open, item[place]) : (number = hash(place, number)), eachindex(item))
                end
            else
                item isa Core.SimpleVector && append!(open, item)
                foreach(place -> isdefined(item, place) ? push!(open, getfield(item, place)) : (number = hash(place, number)), 1:nfields(item))
            end
        end
    end
    return number
end

"The methods that the process got after the world `world`, and whether all of them still count."
function find_new_methods(world)
    table = isdefined(Core, :methodtable) ? Core.methodtable : Core.GlobalMethods
    found = Method[]
    Base.visit(method -> method.primary_world > world && push!(found, method), table)
    return found, all(is_active, found)
end

"The names of types and constants in the code of an `@eval`."
function find_made_names!(names::Vector{Symbol}, x)
    x isa Expr || return names
    if x.head in (:block, :toplevel, :const, :global)
        foreach(part -> find_made_names!(names, part), x.args)
    elseif x.head in (:struct, :abstract, :primitive, :(=))
        name = x.args[x.head === :struct ? 2 : 1]
        while name isa Expr && name.head in (:<:, :curly)
            name = name.args[1]
        end
        name isa Symbol && push!(names, name)
    end
    return names
end

"""
Run the loop `code` a second time. The answer is `(:made, codes, methods, names)`: the codes with their lines, and the records of
the methods and of the names that they make. Each method has its file and its line. When this run shows that the loop does more than that, the answer is `(:refused, why)`.
"""
function run_loop(recorder::Recorder, modules, owner::Module, code, output::IOStream)
    empty!(MADE_CODE)
    DEED[] = ""
    before, world, printed = measure_values(modules), Base.get_world_counter(), filesize(output)
    try
        # Julia warns about a docstring that it replaces.
        with_logger(() -> Core.eval(owner, fill_kept_code(owner, code)), NullLogger())
    catch exception
        isempty(DEED[]) || return (:refused, string("it ", DEED[]))
        return (:refused, string("it throws: ", first(sprint(showerror, exception isa LoadError ? exception.error : exception), 200)))
    end
    isempty(DEED[]) || return (:refused, string("it ", DEED[]))
    flush(stdout)
    flush(stderr)
    filesize(output) == printed || return (:refused, "it prints a text")
    after = Base.invokelatest(measure_values, modules)
    changed = sort!([string(name) for (_, name) in filter(key -> get(before, key, nothing) !== get(after, key, nothing), union(keys(before), keys(after)))])
    isempty(changed) || return (:refused, string("it changes ", join(first(changed, 3), ", ")))
    methods, are_active = Base.invokelatest(find_new_methods, world)
    are_active || return (:refused, "it makes a method and replaces it")
    plain = Recorder(recorder.roots, false)
    try
        codes = Any[Any[line, make_record(plain, made)] for (line, made) in MADE_CODE]
        records = Any[(normpath(string(method.file)), Int(method.line), record_method(recorder, method)) for method in methods if !is_made_method(method)]
        names = foldl((names, (_, made)) -> find_made_names!(names, Base.invokelatest(macroexpand, owner, made)), MADE_CODE; init = Symbol[])
        return (:made, codes, records, Any[record_definition(recorder, owner, name) for name in unique(names)])
    catch exception
        exception isa NoRecord || rethrow()
        return (:refused, string("its code has ", exception.text))
    end
end

"Answer the questions on the standard input until its end."
function answer_questions()
    questions, answers = stdin, stdout
    path, output = mktemp(; cleanup = false)
    rm(path)
    redirect_stdin(devnull)
    redirect_stdout(output)
    forbid_writes()
    failures = Dict{Int, String}()
    roots = load_roots(deserialize(questions), failures)
    modules = Base.invokelatest(find_watched_modules, roots)
    recorder = Recorder(Module[something(root, Module(:NotLoaded)) for root in roots], true)
    watch_questions()
    redirect_stderr(output)
    # The first run of each function compiles it, and the system lock comes after the files that this needs.
    warm_loop = Expr(:let, Expr(:block), Expr(:block, Expr(:kept_code, 1, Expr(:quote, :(length(items; more = 1) = map(item -> item + more, items))))))
    Base.invokelatest(run_loop, recorder, modules, Module(:Warm), warm_loop, output)
    allow_only_work()
    serialize(answers, :ready)
    flush(answers)
    while !eof(questions)
        place, record = deserialize(questions)
        answer = try
            root = place[2]
            haskey(failures, root) ? (:refused, failures[root]) :
                Base.invokelatest(run_loop, recorder, modules, read_module(roots, place), read_record(roots, record), output)
        catch exception
            (:refused, string("it has no second run: ", first(sprint(showerror, exception), 200)))
        end
        serialize(answers, answer)
        flush(answers)
    end
end

end

SecondRun.answer_questions()
