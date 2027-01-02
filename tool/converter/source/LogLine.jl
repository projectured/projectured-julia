# The lines of the log of Julia, such as `@warn "a message" name = value`. Giulia has no macro of the log. Its library has the function
# `log_message`, which calls a function without arguments for the message and the values of a line. Nobody calls this function when no logger takes
# the line, so such a line computes nothing, as in Julia.
#
# This step comes before the text of a method, so the function of a line follows the rules of each other closure.
# Without `log_message` in the library, a line of the log stays out of the program (`LOG_MACROS`).

"The macros of the log, each with the name of its level in `Base.CoreLogging`."
const LOG_LEVEL_NAMES = Dict{Symbol, Symbol}(Symbol("@debug") => :Debug, Symbol("@info") => :Info, Symbol("@warn") => :Warn, Symbol("@error") => :Error)

const LOG_LEVEL_MACRO = Symbol("@logmsg")

"The functions of the log that get the module of a line."
const LOG_PLACE_FUNCTIONS = (Base.CoreLogging.handle_message, Base.CoreLogging.shouldlog)

"The keywords of a line of the log that say where the line stands."
const LOG_PLACE_WORDS = (:_module, :_group, :_id, :_file, :_line)

const LOG_CHECK_MACRO = Symbol("@test_logs")

"The results that the library of Giulia expects from the methods of a logger."
const LOGGER_RESULTS = Dict{Any, String}(Base.CoreLogging.min_enabled_level => "LogLevel", Base.CoreLogging.shouldlog => "Bool", Base.CoreLogging.catch_exceptions => "Bool")

"The scoped value of the library that holds the global logger. A test or a start that can reach a change of the global logger gives it a value, as for a constant that changes."
const LOG_PLACE = (Base.CoreLogging, :LOG_PLACE)
const LOG_CHANGE = Need((Base.CoreLogging, :global_logger), 1)

has_log(names::ProgramNames) = haskey(names.library.functions, "log_message")

"""
The code `form` of a method of `owner` with a call of `log_message` for each line of the log, and a call of `check_logs` for each `@test_logs`. A module in a
call of the log, as in `handle_message(logger, Error, text, @__MODULE__, …)`, becomes its name, which the loggers of Giulia get. So
`nameof(Base.moduleroot(mod))`, the question of a logger for the package of a line, reads this name.
"""
function open_log_lines(names::ProgramNames, owner::Module, form)
    has_log(names) && form isa Expr && !(form.head in (:quote, :inert)) || return form
    parts = Any[open_log_lines(names, owner, part) for part in form.args]
    if form.head === :call && parts[1] isa LibraryMacro
        haskey(LOG_LEVEL_NAMES, parts[1].name) && return make_log_call(names, owner, GlobalRef(Base.CoreLogging, LOG_LEVEL_NAMES[parts[1].name]), parts[2], parts[3:end])
        parts[1].name === LOG_LEVEL_MACRO && return make_log_call(names, owner, parts[3], parts[2], parts[4:end])
        parts[1].name === LOG_CHECK_MACRO && "check_logs" in names.library.support_names && return make_log_check(form, parts[3:end])
    elseif form.head === :call && any(value -> is_function_named(names, owner, parts[1], value), LOG_PLACE_FUNCTIONS)
        return Expr(:call, parts[1], (name_log_module(names, part) for part in parts[2:end])...)
    elseif form.head === :call && length(parts) == 2 && is_function_named(names, owner, parts[1], nameof) && get_head(parts[2]) === :call && length(parts[2].args) == 2 &&
           is_function_named(names, owner, parts[2].args[1], Base.moduleroot)
        return Expr(:support, "get_root_name", name_log_module(names, parts[2].args[2]))
    end
    return all(place -> parts[place] === form.args[place], eachindex(parts)) ? form : Expr(form.head, parts...)
end

"""
The name of a module in a line of the log, with the names of the modules of the program around it: `Symbol("HTTP.Servers")`. Its text is that
of the module in Julia.
"""
function get_log_module_name(names::ProgramNames, owner::Module)
    parts = [nameof(owner)]
    while parentmodule(owner) !== owner && is_own_module(names, parentmodule(owner))
        owner = parentmodule(owner)
        pushfirst!(parts, nameof(owner))
    end
    return Symbol(join(parts, '.'))
end

"The name of a module for the code `x` that names one, and `x` for each other code."
function name_log_module(names::ProgramNames, x)
    meaning = x isa GlobalRef ? find_meaning(names, x.mod, x.name) : nothing
    return meaning !== nothing && meaning.kind === :module ? QuoteNode(get_log_module_name(names, meaning.value)) : x
end

"""
The call of `log_message` for a line of the log. Julia makes the group from the name of the file. The name of the line has the file and the number of
the line, and the logger counts with it for `maxlog`. A keyword of `LOG_PLACE_WORDS` says one of these facts itself and is no value of the line. A value
with the calls of an exception gets a variable before the call, because only the `catch` around the line has them.
"""
function make_log_call(names::ProgramNames, owner::Module, level, line::LineNumberNode, arguments)
    kept = Expr[]; values = Any[]; words = Dict{Symbol, Any}()
    for argument in arguments[2:end]
        get_head(argument) === :... && (push!(values, argument); continue)
        is_named = get_head(argument) in (:(=), :kw)
        value = is_named ? argument.args[2] : argument
        is_named && argument.args[1] in LOG_PLACE_WORDS && (words[argument.args[1]] = value; continue)
        if mentions_name(value, (:catch_backtrace,))
            name = find_free_name(:exception_record, value, [part.args[1] for part in kept])
            push!(kept, Expr(:(=), name, value))
            value = name
        end
        push!(values, Expr(:kw, is_named ? argument.args[1] : make_value_name(argument), value))
    end
    record = Expr(:->, Expr(:tuple), Expr(:block, Expr(:tuple, arguments[1], Expr(:tuple, Expr(:parameters, values...)))))
    file = get(words, :_file, relpath(string(line.file), names.rules.root))
    file_name = first(splitext(basename(string(line.file))))
    group = get(() -> make_log_group(file), words, :_group)
    call = Expr(:support, "log_message", record, level, get(words, :_module, QuoteNode(get_log_module_name(names, owner))), group,
        get(words, :_id, QuoteNode(Symbol(file_name, "_", line.line))), file, get(words, :_line, line.line))
    return isempty(kept) ? call : Expr(:let, Expr(:block, kept...), Expr(:block, call))
end

"The group of a line of the log, which Julia makes from the name of the file. A line can say `_file = nothing`."
make_log_group(file) = file isa String ? QuoteNode(Symbol(first(splitext(basename(file))))) : file === :nothing ? QuoteNode(Symbol("")) :
    :(Symbol(first(splitext(basename(something($file, ""))))))

"The name of a value without a written name in a line of the log. Julia takes the code of the value, and Giulia takes a word: `store_path` for `store.path`."
make_value_name(code) = code isa Symbol ? code : Symbol(replace(string(remove_lines(code)), r"\W+" => "_"))

"""
The call of `check_logs` for `@test_logs patterns... options... code`. A pattern becomes a list with its parts, because Giulia compares a part whose
type only the run knows, and no tuple with such a part.
"""
function make_log_check(form::Expr, arguments)
    options = Dict{Symbol, Any}(argument.args[1] => argument.args[2] for argument in arguments[1:end-1] if get_head(argument) in (:(=), :kw))
    patterns = [Expr(:ref, GlobalRef(Core, :Any), argument.args...) for argument in arguments[1:end-1] if get_head(argument) === :tuple]
    is_any = get(options, :match_mode, QuoteNode(:all)) == QuoteNode(:any)
    level = get(options, :min_level, GlobalRef(Base.CoreLogging, :Info))
    text = first(get_code_text(form), 100)
    return Expr(:support, "check_logs", Expr(:->, Expr(:tuple), Expr(:block, arguments[end])), Expr(:ref, GlobalRef(Core, :Any), patterns...), is_any, level, text)
end
