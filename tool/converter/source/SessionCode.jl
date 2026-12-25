# Writes the sessions of a program as code.
#
# A session is a constant list of texts. A function of the program runs each text as a person
# types it in Julia, and prints it with its value. Giulia has no `eval`, but the converter knows
# the texts. So it writes them as the code of the method that starts the session. This method
#
#     print_label_session(io::IO = stdout) = print_session(io, LabelModule, LABEL_SESSION)
#
# becomes a method with one call for each text, and the variables of the session are its own:
#
#     function print_label_session(io::IO)
#         print_session(io, "LabelModule", 1, "# A label has a size.", nothing)
#         label = Label(3)
#         print_session(io, "LabelModule", 2, "label = Label(3); label.size", label.size)
#         ...
#     end
#
# The rules name the function, here `print_session`, and a replacement of this function prints
# one text with its value. A type of a session, and a method that it gives a function of a
# module, are definitions of the program.

"Put the code of each session into the definitions of `reader`, in place of the method that starts it."
function write_sessions!(reader::DefinitionReader)
    reader.rules.session_function === nothing && return reader
    definitions = copy(reader.definitions)
    empty!(reader.definitions)
    for definition in definitions
        call = find_session_call(reader.rules, definition)
        call === nothing || uses_argument_name(definition, call) ? push!(reader.definitions, definition) : write_session!(reader, definition, call)
    end
    return reader
end

"The call `print_session(io, module, texts)` that is the whole body of a method without keywords and type parameters, or `nothing`."
function find_session_call(rules::ProgramRules, definition::Definition)
    definition.kind === :method && length(definition.form.args) == 2 || return nothing
    signature = definition.form.args[1]
    get_head(signature) === :call && !any(argument -> get_head(argument) === :parameters, signature.args) || return nothing
    statements = get_statements(definition.form.args[2])
    length(statements) == 1 && get_head(statements[1]) === :call && length(statements[1].args) == 4 || return nothing
    return statements[1].args[1] === rules.session_function ? statements[1] : nothing
end

"The texts of a session, each one with its number and its statements. A text that starts with `#` has none."
function read_session_texts(definition::Definition, call::Expr)
    texts = Base.invokelatest(Core.eval, definition.owner, call.args[4])
    return [(number, String(text), startswith(text, "#") ? Any[] : flatten_code(Meta.parseall(String(text)))) for (number, text) in enumerate(texts)]
end

flatten_code(x) = get_head(x) === :toplevel ? reduce(vcat, map(flatten_code, x.args); init = Any[]) : x isa LineNumberNode ? Any[] : Any[x]

"Whether a session has a variable with the name of an argument of its method. In Julia these are two variables."
uses_argument_name(definition::Definition, call::Expr) =
    any(((_, _, statements),) -> mentions_name(Expr(:block, statements...), find_argument_names(definition.form.args[1])), read_session_texts(definition, call))

"""
Whether a statement of a session defines a thing of the program: a type, or a method of a
function of a module. A method with a plain name is a local function, because its code can use
the variables of the session.
"""
is_session_definition(x) = get_head(x) in (:struct, :abstract, :const, :macro, :using, :import) ||
    get_head(x) === :macrocall && any(is_session_definition, x.args[3:end]) ||
    is_local_function(x) && get_head(get_signature_call(x.args[1]).args[1]) === :.

function write_session!(reader::DefinitionReader, definition::Definition, call::Expr)
    owner, signature = definition.owner, definition.form.args[1]
    layer = Base.invokelatest(Core.eval, owner, call.args[3])::Module
    session, is_new = find_session_module(owner, Symbol(signature.args[1], :_session), layer)
    layer_name = join(filter(!=(:Main), fullname(layer)), ".")
    body = Any[]
    for (number, text, statements) in read_session_texts(definition, call)
        value = nothing
        for (index, statement) in enumerate(statements)
            if is_session_definition(statement)
                is_new && Base.invokelatest(Core.eval, session, statement)
                read_form!(reader, session, definition.file, statement, nothing, definition.line)
            elseif index < length(statements)
                push!(body, statement)
            elseif get_head(statement) === :(=) && statement.args[1] isa Symbol
                push!(body, statement); value = statement.args[1]
            else
                value = statement
            end
        end
        push!(body, Expr(:call, GlobalRef(owner, call.args[1]), call.args[2], layer_name, number, text, value))
    end
    methods = split_default_values(owner, signature)
    form = Expr(:function, first(methods).args[1], Expr(:block, body..., nothing))
    push!(reader.definitions, make_definition(reader, session, definition.file, form, nothing, definition.line))
    for method in methods[2:end]
        push!(reader.definitions, make_definition(reader, owner, definition.file, method, nothing, definition.line))
    end
    return nothing
end

"""
The module with the names that a session has: those that `using layer` gives, and its own types. It
is a module of the program, which `owner` gets at the first use. The result also says whether it is new.
"""
function find_session_module(owner::Module, name::Symbol, layer::Module)
    Base.invokelatest(isdefined, owner, name) && return Base.invokelatest(getglobal, owner, name), false
    session = Core.eval(owner, Expr(:module, true, name, Expr(:block)))
    foreach(form -> Core.eval(session, form), (:(const $(nameof(layer)) = $layer), :(const Layer = $layer), :(using .Layer)))
    return session, true
end

"""
The methods that Julia makes for a signature with default values. The first one takes all arguments and has no
body. Each other one leaves out one argument more, and calls the one before it with the default value. So a
default value that Giulia refuses, such as `stdout`, does not refuse the first one.
"""
function split_default_values(owner::Module, signature)
    arguments = signature.args[2:end]
    get_plain(argument) = get_head(argument) === :kw ? argument.args[1] : argument
    name = GlobalRef(owner, signature.args[1])
    make_method(count, body) = Expr(:function, Expr(:call, name, map(get_plain, arguments[1:count])...), body)
    methods = Expr[make_method(length(arguments), nothing)]
    for count in length(arguments)-1:-1:0
        get_head(arguments[count+1]) === :kw || break
        values = Any[only(find_names_of_argument(argument)) for argument in arguments[1:count]]
        push!(methods, make_method(count, Expr(:block, Expr(:call, name, values..., arguments[count+1].args[2]))))
    end
    return methods
end
