# The calls that talk to Julia itself: the lines of its log, the questions about its compiler and about its
# search for free memory, and the questions about the system and about a package that is there or not.
#
# Giulia compiles a program before its run, so the compiler takes no time in a run and no package compiles.
# The run process gives a program no count of the memory. So the answers to these questions are plain values.

"The macros that write a line into the log of Julia. Giulia has no error output for a program yet, so the line stays out, and the report counts it."
const LOG_MACROS = Set{Symbol}(Symbol.(("@debug", "@info", "@warn", "@error", "@logmsg")))

"The questions about the operating system. The converted program runs on the system that converted it."
const SYSTEM_QUESTIONS = (Sys.isapple, Sys.iswindows, Sys.islinux, Sys.isunix, Sys.isbsd)

"The functions of Julia about its own process, with the answer that a program of Giulia gets."
const PROCESS_ANSWERS = Dict{Any, String}(
    Base.generating_output => "false",                              # whether Julia compiles a package
    Base.cumulative_compile_timing => "nothing",                    # starts or stops the clock of the compiler
    Base.cumulative_compile_time_ns => "(UInt64(0), UInt64(0))",    # the times of the compiler
    Base.gc_time_ns => "UInt64(0)", Base.gc_bytes => "0",           # the time of the search for free memory, and the bytes of all values
    Base.Experimental.task_running_time_ns => "nothing",            # the time of a task, which Julia gives only when its user asks for it
    (question => string(question()) for question in SYSTEM_QUESTIONS)...)

"""
The part of `Sys.isapple() && draw_dock()` that this system runs, which is `draw_dock()` or `false`. The other part can
call a library that is not there. Each other code stays as it is.
"""
function choose_system_part(c::Conversion, x)
    get_head(x) in (:&&, :||) && get_head(x.args[1]) === :call && length(x.args[1].args) == 1 || return x
    meaning = find_global(c, x.args[1].args[1])
    meaning !== nothing && any(question -> question === meaning.value, SYSTEM_QUESTIONS) || return x
    answer = meaning.value()
    return answer == (x.head === :&&) ? x.args[2] : answer
end

"The answer for a function of the library of Julia that is written in C, by its name in a `ccall`."
const RUNTIME_ANSWERS = Dict{Symbol, String}(:jl_generating_output => "Int32(0)")

"The answer to a question about the process of Julia, or `nothing` for another call and for one whose arguments do some work."
function find_process_answer(c::Conversion, value, arguments)
    is_task(x) = get_head(x) === :call && length(x.args) == 1 && has_meaning(c, x.args[1], current_task)
    return all(argument -> is_simple(argument) || is_task(argument), arguments) ? get(PROCESS_ANSWERS, value, nothing) : nothing
end

"The answer to a `ccall` of a function of Julia itself, or `nothing`."
find_runtime_answer(callee, arguments) =
    callee === :ccall && length(arguments) == 3 && arguments[1] isa QuoteNode ? get(RUNTIME_ANSWERS, arguments[1].value, nothing) : nothing

"""
The call of `Base._unsetindex!` for `ccall(:jl_arrayunset, Cvoid, (Any, UInt), items, place - 1)`, or `nothing` for another call. Both take the
item out of a place of an array. The function in C counts the places from 0.
"""
make_emptied_place(callee, arguments) =
    callee === :ccall && length(arguments) == 5 && arguments[1] == QuoteNode(:jl_arrayunset) ?
    Expr(:call, GlobalRef(Base, :_unsetindex!), arguments[4], Expr(:call, GlobalRef(Base, :+), arguments[5], 1)) : nothing

"""
The answer to `any(id -> id.name == "Tools", keys(Base.loaded_modules))`, or `nothing` for another call. A program of Giulia loads no package in
its run, so the answer is whether the program has this package.
"""
function find_package_answer(c::Conversion, callee, arguments)
    length(arguments) == 2 && get_head(arguments[1]) === :-> && get_head(arguments[2]) === :call && has_meaning(c, callee, any) || return nothing
    list = arguments[2].args
    length(list) == 2 && has_meaning(c, list[1], keys) && has_meaning(c, list[2], Base.loaded_modules) || return nothing
    name, body = remove_lines(arguments[1]).args
    get_head(body) === :block && length(body.args) == 1 && (body = body.args[1])
    is_name(part) = part == Expr(:., name, QuoteNode(:name))
    get_head(body) === :call && length(body.args) == 3 && body.args[1] === :(==) && is_name(body.args[2]) && body.args[3] isa String || return nothing
    return string(any(owner -> string(nameof(owner)) == body.args[3], [c.names.rules.packages; map(first, c.names.rules.foreign_packages)]))
end

"""
The version of a package in `string(something(pkgversion(owner), other))` as a text, or `nothing` for another call. Julia reads the version from
the files of the package, which a program of Giulia does not have in its run. So the program keeps the version that it had at the conversion.
"""
function find_version_text(c::Conversion, callee, arguments)
    length(arguments) == 1 && get_head(arguments[1]) === :call && length(arguments[1].args) == 3 && has_meaning(c, callee, string) || return nothing
    choice, question = arguments[1].args[1:2]
    has_meaning(c, choice, something) && get_head(question) === :call && has_meaning(c, question.args[1], pkgversion) || return nothing
    version = mentions_name(question, keys(c.locals)) ? nothing : compute_type(c, question)
    return version === nothing ? nothing : string(version)
end

"Whether a function is `is_available` of a package that holds a library of C. Its answer depends only on the machine."
is_library_question(value, thing::Thing) = thing[2] === :is_available && value isa Function && endswith(string(find_root_module(thing[1])), "_jll")

"The lines of the log in the code `x`, which a program of Giulia does not write."
count_log_lines(x)::Int = !(x isa Expr) ? 0 : sum(count_log_lines, x.args; init = 0) + (x.head === :call && x.args[1] isa LibraryMacro && x.args[1].name in LOG_MACROS)

"The lines of the log in a definition that get no text, as far as the library of Giulia has the log."
count_log_lines(names::ProgramNames, definition::Definition) = count_log_lines(open_log_lines(names, definition.owner, definition.form))

"Write `@assert condition` or `@assert condition message`."
function write_assertion!(c::Conversion, condition, message)
    write_line!(c, string("if !", write_value!(c, condition)))
    c.depth += 1
    text = message === nothing ? write_text!(c, get_code_text(condition)) :
        write_value!(c, message isa String || get_head(message) === :string ? message : Expr(:call, GlobalRef(Base, :string), message))
    write_line!(c, string("throw(AssertionError(", text, "))"))
    c.depth -= 1
    write_line!(c, "end")
    return "nothing"
end
