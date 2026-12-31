# A module of Julia as a value of the program, with a table of its names.
#
# Giulia has no modules, and a definition of the program never belongs to one. But code can ask a module for its names, their docstrings and their values, as
# a search for a function does. So the program gets a table of each module of its packages when it asks Julia for all modules, with `Base.loaded_modules`
# or `Base.Docs.modules`. The field `module_tables` of the rules names other modules with a table. Without a table, a module as a value has a reason.
#
# The value is a `Module` of the support functions: the name of the module, its name with the modules around it, and a function that gives the parts of its
# table. The converter makes this function for each module, from the names that Julia has after the load:
#
#     function read_table_of_Shapes_Boxes(part::Symbol, name::Symbol)
#         if part === :names
#             return "\x1eBox\x1fe\x1f\x1f\x1f\x1emake_box\x1fef\x1f\x1f\x1f"
#         end
#         if part === :docstrings
#             return "\x1emake_box\x1f\x1dTuple{Int64}\x1fMake a box."
#         end
#         if part === :other_docstrings
#             return ""
#         end
#         if part === :module_at
#             return find_table_module(name)
#         end
#         if name === :Box
#             return Box
#         end
#         return LostValue(name)
#     end
#
# The table has the values of the types, of the modules and of the constants with a plain value. It has only the name of a function, because the value would
# keep the function and all that it calls in each executable. A module of the field `module_tables` has all its values.
#
# Code can also ask a type for its module, as `parentmodule(typeof(shape))`. When only the run knows the type, the answer comes from one added function with
# the types of the program. A table has no value of a type, so it keeps no type in an executable. The text of a line has the name of the type in Giulia:
#
#     function get_module_in_julia(line::String)
#         if occursin(line, "\nBox\nCircle\n")
#             return Module(:Boxes, Symbol("Shapes.Boxes"))
#         end
#         error(string("the program does not know the module of", line))
#     end

"Stands for the value of `owner.name` in the table of the module `owner`."
struct TableValue
    owner::Module
    name::Symbol
end

"The function of `OpenTypeModule` that gives the parts of the table of `owner`."
function find_table_function(owner::Module)
    return find_added_function(Symbol("read_table_of_", join(filter(!=(:Main), fullname(owner)), '_')))
end

"The function `name` of `OpenTypeModule`. Julia gets it without a method, so that the name has a meaning."
function find_added_function(name::Symbol)
    Base.invokelatest(isdefined, OpenTypeModule, name) || Core.eval(OpenTypeModule, Expr(:function, name))
    return GlobalRef(OpenTypeModule, name)
end

# The added function that gives the module with a path, and those that give the loaded modules and the modules with docstrings.
const TABLE_MODULE, LOADED_MODULES, LOADED_MODULE_LIST, DOCUMENTED_MODULES = :find_table_module, :get_loaded_modules, :list_loaded_modules, :list_documented_modules

"The values of Julia that hold its modules, each with the added function that gives them."
const MODULE_LISTS = IdDict{Any, Symbol}(Base.loaded_modules => LOADED_MODULES, Base.Docs.modules => DOCUMENTED_MODULES)

"The packages of a program and each module inside them, in the order of their names with the modules around them."
function collect_own_modules(rules::ProgramRules)
    found = Module[]
    waiting = copy(rules.packages)
    while !isempty(waiting)
        owner = pop!(waiting)
        owner in found && continue
        push!(found, owner)
        for name in names(owner; all = true)
            value = Base.invokelatest(isdefined, owner, name) ? Base.invokelatest(getglobal, owner, name) : nothing
            value isa Module && value !== owner && parentmodule(value) === owner && push!(waiting, value)
        end
    end
    return sort!(found; by = owner -> join(fullname(owner), '.'))
end

"Whether the code asks Julia for all its modules."
asks_for_all_modules(x) = x isa Expr ? is_docstring_list(x) || any(asks_for_all_modules, x.args) :
    (x isa QuoteNode ? x.value : x isa GlobalRef ? x.name : x) in (:loaded_modules, :loaded_modules_array)

is_docstring_list(x::Expr) = x.head === :. && x.args[2] == QuoteNode(:modules) && (x.args[1] === :Docs || get_head(x.args[1]) === :. && x.args[1].args[2] == QuoteNode(:Docs))

"""
The functions with the tables of the modules, and those that find a module. Each table stands at the first definition of its module, and each other function
at the first definition of the program.
"""
function make_module_tables(rules::ProgramRules, definitions::Vector{Definition})
    has_all = any(definition -> asks_for_all_modules(definition.form), definitions)
    owners = has_all ? union(rules.module_tables, collect_own_modules(rules)) : rules.module_tables
    isempty(owners) && return Definition[]
    function make_function(call, body, owner = nothing)
        neighbor = definitions[something(findfirst(definition -> definition.owner === owner, definitions), 1)]
        form = Expr(:function, call, Expr(:block, body...))
        return Definition(:method, neighbor.owner, neighbor.file, neighbor.line, form, form, ADDED)
    end
    make_answer(test, value) = Expr(:if, test, Expr(:block, Expr(:return, value)))
    is_same(name, value) = Expr(:call, GlobalRef(Core, :(===)), name, QuoteNode(value))
    symbol = GlobalRef(Core, :Symbol)
    tables = map(owners) do owner
        own, other = write_docstring_rows(owner)
        parts = [make_answer(is_same(:part, part), text) for (part, text) in (:names => write_name_rows(rules, owner), :docstrings => own, :other_docstrings => other)]
        push!(parts, make_answer(is_same(:part, :module_at), Expr(:call, find_added_function(TABLE_MODULE), :name)))
        values = [make_answer(is_same(:name, name), TableValue(owner, name)) for name in list_table_names(owner) if is_table_value(rules, owner, name)]
        call = Expr(:call, find_table_function(owner), Expr(:(::), :part, symbol), Expr(:(::), :name, symbol))
        return make_function(call, [parts; values; Expr(:return, Expr(:support, "LostValue", :name))], owner)
    end
    get_path(owner) = Symbol(join(fullname(owner), '.'))
    rows = [make_answer(is_same(:path, get_path(owner)), owner) for owner in owners]
    push!(tables, make_function(Expr(:call, find_added_function(TABLE_MODULE), Expr(:(::), :path, symbol)), [rows; Expr(:return, Expr(:support, "make_library_module", :path))]))
    has_all || return tables
    make_list(list) = Expr(:ref, GlobalRef(Core, :Module), list...)
    make_number(owner) = (uuid = Base.PkgId(owner).uuid; Expr(:call, Base.PkgId, (uuid === nothing ? () : (Expr(:call, Base.UUID, string(uuid)),))..., string(nameof(owner))))
    loaded = Expr(:call, Expr(:curly, GlobalRef(Base, :Dict), Base.PkgId, GlobalRef(Core, :Module)), (Expr(:call, GlobalRef(Base, :(=>)), make_number(owner), owner) for owner in rules.packages)...)
    lists = (LOADED_MODULE_LIST => make_list(rules.packages), LOADED_MODULES => loaded, DOCUMENTED_MODULES => make_list(filter(owner -> any(!isempty, write_docstring_rows(owner)), owners)))
    return append!(tables, [make_function(Expr(:call, find_added_function(name)), [Expr(:return, value)]) for (name, value) in lists])
end

"""
The text of a module as a value: its name, its name with the modules around it, and the function with its table. A program that has no table of a module and
asks no type for its module has no use for the value, so it gets a reason.
"""
function write_module!(c::Conversion, owner::Module)
    if !has_module_values(c.names)
        add_reason!(c, :module_as_value)
        return make_plain_name(nameof(owner))
    end
    parts = [write_quoted!(c, nameof(owner))]
    length(fullname(owner)) == 1 || push!(parts, write_quoted!(c, Symbol(join(fullname(owner), '.'))))
    has_module_table(c.names, owner) && push!(parts, write_value!(c, find_table_function(owner)))
    return string("Module(", join(parts, ", "), ")")
end

"Whether a module can be a value of the program: the program has a table of a module, or it asks a type for its module."
has_module_values(names::ProgramNames) = has_module_tables(names) || has_home_answer(names)

has_module_tables(names::ProgramNames) = haskey(names.names, (OpenTypeModule, TABLE_MODULE))
has_module_table(names::ProgramNames, owner::Module) = has_module_tables(names) && haskey(names.names, (OpenTypeModule, find_table_function(owner).name))

"The added function that gives the module of a type of the program, or of a module, for its line in the table."
const MODULE_IN_JULIA = :get_module_in_julia

has_home_answer(names::ProgramNames) = haskey(names.names, (OpenTypeModule, MODULE_IN_JULIA))

"The functions of Julia that give the module of a value, each with the support function that makes the line of the value."
const HOME_FUNCTIONS = Dict{Any, String}(parentmodule => "get_home_line", Base.moduleroot => "get_root_line")

"""
The added function `get_module_in_julia`, or no definition for a program that asks no value for its module. It has the types of the program, and the types
of Julia that Giulia has too. A value of another type stops the run, because a wrong module would look like an answer.
"""
function make_home_answer(names::ProgramNames, definitions::Vector{Definition})
    any(definition -> asks_for_module(definition.form), definitions) || return Definition[]
    lines = Dict{Module, Set{String}}()
    add_line!(owner, line) = push!(get!(Set{String}, lines, owner), line)
    for ((owner, name), text) in names.names
        is_type_at_home(owner, name) && add_line!(owner, text)
    end
    # The language has these types, and the library has the others. A number has the name of Julia in a line, as `Int64`.
    for type in Any[collect(keys(GIULIA_TYPES)); Array; Tuple; NamedTuple]
        type isa Type && Base.unwrap_unionall(type) isa DataType || continue
        name = string(nameof(type))
        foreach(line -> add_line!(parentmodule(type), line), (get(GIULIA_TYPES, type, name), name))
    end
    for owner in (Core, Base, LIBRARY_PACKAGES...), name in Base.names(owner)
        type = Base.invokelatest(isdefined, owner, name) ? Base.invokelatest(getglobal, owner, name) : nothing
        type isa Type && Base.unwrap_unionall(type) isa DataType || continue
        text = find_library_type(names, type)
        text === nothing || add_line!(parentmodule(type), text)
    end
    # A value of a module with all its values can be a function, which knows its module too.
    for owner in names.rules.module_tables, name in list_table_names(owner)
        value = Base.invokelatest(getglobal, owner, name)
        text = value isa Function && is_table_value(names.rules, owner, name) ? get(names.names, (parentmodule(value), nameof(value)), nothing) : nothing
        text === nothing || add_line!(parentmodule(value), string("function ", text))
    end
    own_modules = collect_own_modules(names.rules)
    homes = has_module_tables(names) ? Set{Module}(parentmodule(value) for owner in own_modules for name in list_table_names(owner)
        for value in (Base.invokelatest(getglobal, owner, name),) if value isa Function) : Set{Module}()
    owners = union(keys(lines), own_modules, homes)
    while !isempty(owners)
        owner = pop!(owners); home = parentmodule(owner)
        home in owners || haskey(lines, home) || push!(owners, home)
        add_line!(home, string("module ", join(fullname(owner), '.')))
        add_line!(owner, string("home ", join(fullname(owner), '.')))
        Base.moduleroot(owner) === owner && add_line!(owner, string("root ", nameof(owner)))
    end
    make_row(owner) = Expr(:if, Expr(:call, GlobalRef(Base, :occursin), :line, string('\n', join(sort!(collect(lines[owner])), '\n'), '\n')), Expr(:block, Expr(:return, owner)))
    rows = map(make_row, sort!(collect(keys(lines)); by = owner -> join(fullname(owner), '.')))
    stop = Expr(:call, GlobalRef(Base, :error), Expr(:call, GlobalRef(Base, :string), "the program does not know the module of", :line))
    form = Expr(:function, Expr(:call, find_added_function(MODULE_IN_JULIA), Expr(:(::), :line, GlobalRef(Core, :String))), Expr(:block, rows..., stop))
    get_name(names, (OpenTypeModule, MODULE_IN_JULIA))
    neighbor = first(definitions)
    return [Definition(:method, neighbor.owner, neighbor.file, neighbor.line, form, form, ADDED)]
end

"Whether the code asks for the module of a value: it names one of the functions that give it, or it reads `T.name.module`."
asks_for_module(x) = x isa Expr ? x.head === :. && x.args[2:end] == [QuoteNode(:module)] || any(asks_for_module, x.args) :
    (x isa Symbol ? x : x isa QuoteNode ? x.value : x isa GlobalRef ? x.name : nothing) in (:parentmodule, :moduleroot)

"Whether `name` is the name of a type in the module that has the type, and not a second name of it."
function is_type_at_home(owner::Module, name::Symbol)
    type = Base.invokelatest(isdefined, owner, name) ? Base.unwrap_unionall(Base.invokelatest(getglobal, owner, name)) : nothing
    return type isa DataType && (type.name.module, type.name.name) == (owner, name)
end

"The module that `parentmodule(x)` or `Base.moduleroot(x)` gives when the text of `x` names a type or a module, or `nothing`."
function find_known_home(c::Conversion, value, x)
    if get_head(x) === :call && length(x.args) == 2
        callee = find_global(c, x.args[1])
        known = callee !== nothing && haskey(HOME_FUNCTIONS, callee.value) ? find_known_home(c, callee.value, x.args[2]) : nothing
    else
        meaning = find_global(c, x)
        known = meaning === nothing ? nothing : meaning.value
    end
    return known isa Module || value === parentmodule && has_home(known) ? value(known) : nothing
end

"""
The code for a call that asks a value for its module, or `nothing` for another call. The converter writes the module itself when it knows the value.
"""
function make_home_call(c::Conversion, value, arguments)
    haskey(HOME_FUNCTIONS, value) || value === fullname || return nothing
    has_home_answer(c.names) && length(arguments) == 1 && !(get_head(arguments[1]) in (:..., :parameters, :kw)) || return nothing
    value === fullname && return Expr(:support, "get_full_name", arguments[1])
    known = find_known_home(c, value, arguments[1])
    known === nothing || return known
    return Expr(:call, GlobalRef(OpenTypeModule, MODULE_IN_JULIA), Expr(:support, HOME_FUNCTIONS[value], arguments[1]))
end

# The signs before a row of a table, between its parts, and before each docstring of a row. No name and no docstring has one of them.
const ROW_START, PART_START, DOCSTRING_START = '\x1e', '\x1f', '\x1d'

"The names of a module that a person wrote and that have a value, in the order that a search in the text of the table needs."
list_table_names(owner::Module) = sort!(filter(name -> !('#' in string(name)) && Base.invokelatest(isdefined, owner, name), names(owner; all = true)); by = string)

"""
Whether the table of a module has the value of a name, and not only the name: a type, a module, and a constant with a plain value. A module that the rules
name has each value that the program can have. A macro has none, and Julia gives each module its own `eval` and `include`.
"""
function is_table_value(rules::ProgramRules, owner::Module, name::Symbol)
    ('@' in string(name) || name in (:eval, :include)) && return false
    value = Base.invokelatest(getglobal, owner, name)
    # Giulia reads a scoped value only in the place of its value, as in `LEVEL[]`, and a table holds no such place.
    value isa ScopedValue && return false
    return owner in rules.module_tables || value isa Union{Type, Module} || isconst(owner, name) && value isa Union{Bool, Int64, Float64, Symbol, Nothing}
end

"The module that a name of `owner` comes from."
find_name_owner(owner::Module, name::Symbol) = try
    which(owner, name)
catch
    owner
end

"The part `:names` of a table. The support functions of a module say what the parts of a row are."
function write_name_rows(rules::ProgramRules, owner::Module)
    get_path(other) = other === owner ? "" : join(fullname(other), '.')
    rows = map(list_table_names(owner)) do name
        value = Base.invokelatest(getglobal, owner, name)
        is_named = value isa Function && !is_table_value(rules, owner, name)
        marks = string(Base.isexported(owner, name) ? "e" : "", Base.isdeprecated(owner, name) ? "d" : "", is_named ? "f" : "")
        home, home_name = is_named ? (get_path(parentmodule(value)), nameof(value) === name ? "" : nameof(value)) : ("", "")
        return string(ROW_START, join((name, marks, home, home_name, get_path(find_name_owner(owner, name))), PART_START))
    end
    return join(rows)
end

"The parts `:docstrings` and `:other_docstrings` of a table: the docstrings that a module has for its own names, and those for the names of other modules."
function write_docstring_rows(owner::Module)
    table = Base.Docs.meta(owner; autoinit = false)
    own, other = Pair{String, String}[], Pair{String, String}[]
    for (binding, documents) in (table === nothing ? () : table)
        '#' in string(binding.var) && continue
        docstrings = map(documents.order) do signature
            document = documents.docs[signature]
            fields = sort!(collect(Pair{Symbol, Any}, get(document.data, :fields, ())); by = first)
            parts = String[signature === Union{} ? "" : string(signature), join(string(part) for part in document.text)]
            foreach(((field, text),) -> push!(parts, string(field), string(text)), fields)
            any(part -> any(in((ROW_START, PART_START, DOCSTRING_START)), part), parts) && error("a docstring of ", binding, " has a sign of the table of the modules")
            return string(DOCSTRING_START, join(parts, PART_START))
        end
        path = join(fullname(binding.mod), '.')
        rows, key, place = binding.mod === owner ? (own, string(binding.var), "") : (other, string(path, '.', binding.var), path)
        push!(rows, key => string(ROW_START, key, PART_START, place, join(docstrings)))
    end
    return join(map(last, sort!(own; by = first))), join(map(last, sort!(other; by = first)))
end

"""
The text of the value of a name in a table, which is a `LostValue` when the program can not have the value. The value has a conversion of its own, so its
reasons do not refuse the table. A test part has the type of a table only when the tests make a value of it.
"""
function write_table_value!(c::Conversion, table::TableValue)
    lost = string("LostValue(", write_quoted!(c, table.name), ")")
    value = Base.invokelatest(getglobal, table.owner, table.name)
    value isa Module && return write_module!(c, value)
    own = Conversion(c.names, table.owner)
    write_text() = write_value!(own, value isa Union{Bool, Int64, Float64, Symbol, Nothing} ? wrap_literal(value) : GlobalRef(table.owner, table.name))
    text = table.owner in c.names.rules.module_tables ? write_text() : name_types_only!(write_text, own, LISTED_TYPE)
    isempty(own.reasons) && isempty(own.lines) || return lost
    union!(c.needs, own.needs)
    return text
end

"Whether a value knows its module: a function, or a type that is no union."
has_home(value) = value isa Function || value isa Type && Base.unwrap_unionall(value) isa DataType

"The support functions that read a name of a module or a field of another value, in place of the functions that read only a field."
const MODULE_FUNCTIONS = Dict{Any, String}(isdefined => "has_named_value", isdefinedglobal => "has_named_value", getfield => "get_named_value",
    getglobal => "get_named_value", Base.isexported => "exports_name", which => "find_name_owner")

"""
The code for a call that can read a name of a module, or `nothing` for another call. The converter knows the type of a value only when the head of the
method gives it. So the support function decides in the run, because the text for a field would give a wrong answer for a module.
"""
function make_module_call(c::Conversion, value, arguments)
    has_module_tables(c.names) || return nothing
    value === Base.loaded_modules_array && isempty(arguments) && return Expr(:call, GlobalRef(OpenTypeModule, LOADED_MODULE_LIST))
    value === Base.root_module_exists && length(arguments) == 1 && return Expr(:call, GlobalRef(Base, :haskey), Base.loaded_modules, arguments[1])
    value === Base.root_module && length(arguments) == 1 && return Expr(:ref, Base.loaded_modules, arguments[1])
    length(arguments) == 2 && !any(argument -> get_head(argument) in (:..., :parameters, :kw), arguments) || return nothing
    meaning = find_global(c, arguments[1])
    is_module = meaning !== nothing && meaning.value isa Module
    # An own `getproperty` of the program can take a value, so only the name of a module gives this code.
    value === getproperty && return is_module ? Expr(:support, "get_named_value", arguments...) : nothing
    haskey(MODULE_FUNCTIONS, value) && can_be_module(c, arguments[1]) || return nothing
    value === which && names_type(c, arguments[2]) && return nothing
    # A module has no value with the name of a field, so the read of a field of a struct stays as it is.
    !is_module && value in (isdefined, getfield) && arguments[2] isa QuoteNode && arguments[2].value isa Symbol && is_field_name(c.names, arguments[2].value) && return nothing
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

"Whether a struct of the program has a field with this name."
is_field_name(names::ProgramNames, field::Symbol) = any(keys(names.names)) do (owner, name)
    type = Base.invokelatest(isdefined, owner, name) ? Base.unwrap_unionall(Base.invokelatest(getglobal, owner, name)) : nothing
    return type isa DataType && isstructtype(type) && Base.datatype_fieldcount(type) !== nothing && field in fieldnames(type)
end
