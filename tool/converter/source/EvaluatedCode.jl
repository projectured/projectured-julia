# The definitions that a program makes with `@eval` while it loads. An example is
#
#     for (name, part) in ((:get_width, :width), (:get_height, :height))
#         @eval $name(box::Box) = box.$part
#     end
#
# Giulia compiles a program before its run, so its text needs each of these definitions. A second Julia process loads the
# program and runs the loop again. The converter takes the code of each `@eval` only when the methods of this run are equal to
# those of the loaded program, and when the loop did nothing else.

const EVAL_MACRO = Symbol("@eval")

"Whether `x` is an `@eval` of Julia for the module that it stands in."
is_evaluated_code(rules::ProgramRules, owner::Module, x) =
    get_head(x) === :macrocall && length(x.args) == 3 && get_macro_name(x.args[1]) === EVAL_MACRO && !is_own_macro(rules, owner, x.args[1])

"Whether the form `x` of the top level is an `@eval`, or a loop or a `let` with one. Code in quotes does not count."
function has_evaluated_code(rules::ProgramRules, owner::Module, x)
    has_part(part) = is_evaluated_code(rules, owner, part) || part isa Expr && !(part.head in (:quote, :inert)) && any(has_part, part.args)
    return is_evaluated_code(rules, owner, x) || get_head(x) in (:for, :while, :let) && has_part(x)
end

"""
Read the definitions that the form `form` makes with `@eval`. Each one has the line of its `@eval`. The result is `false` when the
second run does not prove them, and then the reader has no definition from the form, and a text about the reason.
"""
function read_evaluated_code!(reader::DefinitionReader, owner::Module, path::String, form::Expr, macro_name, line::Int)
    definitions = find_evaluated_code(reader, owner, path, form, line)
    if definitions isa String
        push!(reader.failures, string(path, ":", line, ": ", EVAL_MACRO, ": ", definitions))
        return false
    end
    foreach(((line, code),) -> read_form!(reader, owner, path, name_values(code), something(macro_name, EVAL_MACRO), line), definitions)
    return true
end

"""
The code of each `@eval` in `form` with its line, or a text that says why the second run does not prove it. The second Julia keeps what it found, so a
loop that another read had before does not run again.
"""
function find_evaluated_code(reader::DefinitionReader, owner::Module, path::String, form::Expr, line::Int)
    second = reader.second
    keep_code(x) = is_evaluated_code(reader.rules, owner, x) ? Expr(:kept_code, x.args[2] isa LineNumberNode ? x.args[2].line : line, Expr(:quote, x.args[3])) :
                   x isa Expr && !(x.head in (:quote, :inert)) ? Expr(x.head, Any[keep_code(part) for part in x.args]...) : x
    recorder = Recorder(second.roots, false)
    # In a `let`, an assignment of the loop makes a variable of its own, also when the module has a global name like it.
    question = (record_module(recorder, owner), make_record(recorder, Expr(:let, Expr(:block), Expr(:block, keep_code(form)))))
    place = (path, line, question)
    haskey(second.answers, place) || (second.answers[place] = find_proved_code(second, owner, path, find_lines!([line], form), question))
    found = second.answers[place]
    return found isa String ? found : [line => read_record(second.roots, code) for (line, code) in found]
end

"The records of the codes that the second run of a loop made, each with its line, or a text that says why the run does not prove them. `lines` has the lines of the loop."
function find_proved_code(second::SecondJulia, owner::Module, path::String, lines::Vector{Int}, question)
    failure = start_second_julia!(second)
    isempty(failure) || return failure
    answer = ask_second_julia!(second, question, SECOND_RUN_LIMITS[].loop_seconds)
    answer isa String && return answer
    answer[1] === :refused && return answer[2]
    _, codes, methods, names = answer
    difference = find_difference(second, owner, path, lines, methods, names)
    return isempty(difference) ? codes : difference
end

"The lines of the notes in the code `x`."
function find_lines!(lines::Vector{Int}, x)
    x isa LineNumberNode && push!(lines, x.line)
    x isa Expr && foreach(part -> find_lines!(lines, part), x.args)
    return lines
end

"""
What differs between the second run of a loop and the loaded program, or an empty text. `methods` has the file, the line and the
record of each method that the second run made, and `names` has the records of the other names. A method from a macro has the file of the macro.
"""
function find_difference(second::SecondJulia, owner::Module, path::String, lines::Vector{Int}, methods, names)
    try
        for name in names
            same = Base.invokelatest(isdefined, owner, name[2]) && is_same_record(name, record_definition(Recorder(second.roots, true), owner, name[2]))
            same || return string("a second run gives another `", name[2], "`")
        end
    catch exception
        exception isa NoRecord || rethrow()
        return string("its code has ", exception.text)
    end
    loaded = Dict((path, 0) => find_loaded_methods(second, path, extrema(lines)...))
    for (file, line, made) in methods
        found = file == path ? loaded[(path, 0)] : get!(() -> find_loaded_methods(second, file, line, line), loaded, (file, line))
        place = findfirst(method -> is_same_record(get_record!(second, method), made), found)
        place === nothing && return string("the program does not have the method that a second run makes at line ", line, file == path ? "" : string(" of ", basename(file)))
        deleteat!(found, place)
    end
    missed = loaded[(path, 0)]
    # A method from a macro does not show which loop made it. So a loop that has only such methods needs all of them in its module.
    if isempty(names) && !any(made -> made[1] == path, methods)
        missed = [missed; filter(method -> method.module === owner, reduce(vcat, values(loaded)))]
    end
    return isempty(missed) ? "" : string("a second run does not make the method `", missed[1].name, "` of line ", missed[1].line)
end

"The methods of the loaded program from these lines of the file `path` that count."
function find_loaded_methods(second::SecondJulia, path::String, first_line::Int, last_line::Int)
    if isempty(second.loaded_methods)
        table = isdefined(Core, :methodtable) ? Core.methodtable : Core.GlobalMethods
        Base.visit(method -> push!(get!(Vector{Method}, second.loaded_methods, normpath(string(method.file))), method), table)
    end
    return filter(method -> first_line <= method.line <= last_line && !is_made_method(method) && is_active(method) && !is_replaced(method.module), get(second.loaded_methods, path, Method[]))
end

"Whether a later load of the same file put another module in the place of `owner`. Julia keeps the methods of both."
function is_replaced(owner::Module)
    parent = parentmodule(owner)
    parent === owner && return false
    found = Base.invokelatest(isdefined, parent, nameof(owner)) ? Base.invokelatest(getglobal, parent, nameof(owner)) : owner
    return found isa Module && found !== owner || is_replaced(parent)
end

"The record of a method of the loaded program, or `nothing` for one that has no record."
function get_record!(second::SecondJulia, method::Method)
    return get!(second.records, method) do
        try
            record_method(Recorder(second.roots, true), method)
        catch exception
            exception isa NoRecord ? nothing : rethrow()
        end
    end
end

"""
The code of an `@eval` as a file has it. A function that came into the code as a value gets its name, and `Base.\$name` with a name in
its place is the form of `Base.name`.
"""
function name_values(x)
    x isa Function && Base.issingletontype(typeof(x)) && !is_made_name(nameof(x)) && return GlobalRef(parentmodule(x), nameof(x))
    x isa Expr || return x
    x.head === :quote && length(x.args) == 1 && x.args[1] isa Symbol && return QuoteNode(x.args[1])
    return Expr(x.head, map(name_values, x.args)...)
end
