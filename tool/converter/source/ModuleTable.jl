# A module of Julia as a value of the program, with a table of its names.
#
# Giulia has no modules, and a definition of the program never belongs to one. But code can ask a module for its names, their docstrings and their values, as
# a search for a function does. The field `module_tables` of the rules names the modules that get a table, and without it a module as a value has a reason.
#
# The value is a `Module` of the support functions: the name of the module and a function that gives its table. The converter makes this function for each
# module of the rules, from the names that Julia has after the load:
#
#     function list_names_of_Shapes_Boxes()::Vector{ModuleName}
#         return ModuleName[ModuleName(:make_box, make_box, true, true, Pair{String,String}["Tuple{Int64}" => "Make a box."])]
#     end

"Stands for the table of a module in the body of the function that gives it."
struct ModuleTable
    owner::Module
end

"The function of `OpenTypeModule` that gives the table of `owner`."
function find_table_function(owner::Module)
    return find_added_function(Symbol("list_names_of_", join(filter(!=(:Main), fullname(owner)), '_')))
end

"The function `name` of `OpenTypeModule`. Julia gets it without a method, so that the name has a meaning."
function find_added_function(name::Symbol)
    Base.invokelatest(isdefined, OpenTypeModule, name) || Core.eval(OpenTypeModule, Expr(:function, name))
    return GlobalRef(OpenTypeModule, name)
end

"The functions with the tables, and the one that lists all their modules. Each one stands at the first definition of its module, or at the first one of the program."
function make_module_tables(rules::ProgramRules, definitions::Vector{Definition})
    isempty(rules.module_tables) && return Definition[]
    function make_table(owner::Module, name::GlobalRef, value)
        neighbor = definitions[something(findfirst(definition -> definition.owner === owner, definitions), 1)]
        form = Expr(:function, Expr(:call, name), Expr(:block, Expr(:return, value)))
        return Definition(:method, neighbor.owner, neighbor.file, neighbor.line, form, form, ADDED)
    end
    tables = [make_table(owner, find_table_function(owner), ModuleTable(owner)) for owner in rules.module_tables]
    whole_list = Expr(:ref, GlobalRef(Core, :Module), rules.module_tables...)
    return push!(tables, make_table(first(rules.module_tables), find_added_function(LIST_TABLE_MODULES), whole_list))
end

"The text of a module as a value: its name, and the function with its table. Without a table in the rules, a module as a value has a reason."
function write_module!(c::Conversion, owner::Module)
    if isempty(c.names.rules.module_tables)
        add_reason!(c, :module_as_value)
        return make_plain_name(nameof(owner))
    end
    name = write_quoted!(c, nameof(owner))
    return owner in c.names.rules.module_tables ? string("Module(", name, ", ", write_value!(c, find_table_function(owner)), ")") : string("Module(", name, ")")
end

"""
The text of the table of a module. It has each name that a person wrote, because code can count them. A value that the program can not have, such as a macro
or a constant that Giulia refuses, is a `LostValue`, and a read of it stops.
"""
function write_module_table!(c::Conversion, table::ModuleTable)
    rows = String[]
    for name in sort!(names(table.owner; all = true))
        '#' in string(name) && continue
        Base.invokelatest(isdefined, table.owner, name) || continue
        text = something(write_table_value!(c, table.owner, name), "LostValue()")
        docstrings = [string(write_text!(c, string(signature)), " => ", write_text!(c, documentation)) for (signature, documentation) in find_docstrings(table.owner, name)]
        push!(rows, string("ModuleName(", write_quoted!(c, name), ", ", text, ", ", Base.isexported(table.owner, name), ", ", is_at_home(table.owner, name), ", Pair{String,String}[", join(docstrings, ", "), "])"))
    end
    return string("ModuleName[", join(rows, ", "), "]")
end

"The text of the value of a name, or `nothing` when the program can not have the value. The value has a conversion of its own, so its reasons do not refuse the table."
function write_table_value!(c::Conversion, owner::Module, name::Symbol)
    # Julia gives each module its own `eval` and `include`.
    ('@' in string(name) || name in (:eval, :include)) && return nothing
    value = Base.invokelatest(getglobal, owner, name)
    value isa Module && return write_module!(c, value)
    # Giulia reads a scoped value only in the place of its value, as in `LEVEL[]`, and a table holds no such place.
    value isa ScopedValue && return nothing
    own = Conversion(c.names, owner)
    text = write_value!(own, GlobalRef(owner, name))
    isempty(own.reasons) && isempty(own.lines) || return nothing
    union!(c.needs, own.needs)
    return text
end

"Whether the value of a name of a module is at home there. A type and a function know their module, and each other value is where its name is."
function is_at_home(owner::Module, name::Symbol)
    value = Base.invokelatest(getglobal, owner, name)
    return has_home(value) ? parentmodule(value) === owner : which(owner, name) === owner
end

"Whether a value knows its module: a function, or a type that is no union."
has_home(value) = value isa Function || value isa Type && Base.unwrap_unionall(value) isa DataType

"The function that gives all modules with a table, for a replacement that looks for the module of a value."
const LIST_TABLE_MODULES = :list_table_modules

"The docstrings of a name of a module, each with the signature that it documents. A name that is an alias has those of the name that its value has."
function find_docstrings(owner::Module, name::Symbol)
    found = read_docstrings(Base.Docs.Binding(owner, name))
    isempty(found) && !(name in (:eval, :include)) || return found
    value = Base.invokelatest(getglobal, owner, name)
    value isa Module && return read_docstrings(Base.Docs.Binding(parentmodule(value), nameof(value)))
    return has_home(value) ? read_docstrings(Base.Docs.Binding(parentmodule(value), nameof(value))) : found
end

function read_docstrings(binding::Base.Docs.Binding)
    found = Pair{Any, String}[]
    for owner in Base.Docs.modules
        table = Base.Docs.meta(owner; autoinit = false)
        documents = table === nothing ? nothing : get(table, binding, nothing)
        documents === nothing && continue
        append!(found, [signature => join(string(part) for part in documents.docs[signature].text) for signature in documents.order])
    end
    return found
end

"The support functions that read a name of a module or a field of another value, in place of the functions that read only a field."
const MODULE_FUNCTIONS = Dict{Any, String}(isdefined => "has_named_value", getfield => "get_named_value", getglobal => "get_named_value", Base.isexported => "exports_name")

"""
The code for a call that can read a name of a module, or `nothing` for another call. The converter knows the type of a value only when the head of the
method gives it. So the support function decides in the run, because the text for a field would give a wrong answer for a module.
"""
function make_module_call(c::Conversion, value, arguments)
    !isempty(c.names.rules.module_tables) && length(arguments) == 2 || return nothing
    # An own `getproperty` of the program can take a value, so only the name of a module gives this code.
    if value === getproperty
        meaning = find_global(c, arguments[1])
        return meaning !== nothing && meaning.value isa Module ? Expr(:support, "get_named_value", arguments...) : nothing
    end
    haskey(MODULE_FUNCTIONS, value) && can_be_module(c, arguments[1]) || return nothing
    return Expr(:support, MODULE_FUNCTIONS[value], arguments...)
end

"Whether the value `x` can be a module: the head of the method gives no other type to its name."
function can_be_module(c::Conversion, x)
    x isa Symbol && get_head(c.code) in (:function, :(=)) || return true
    signature = get_signature_call(c.code.args[1])
    get_head(signature) === :call || return true
    is_argument(part) = get_head(part) === :(::) && length(part.args) == 2 && part.args[1] === x
    place = findfirst(is_argument, signature.args)
    type = place === nothing ? nothing : compute_type(c, signature.args[place].args[2])
    return !(type isa Type) || Module <: type
end
