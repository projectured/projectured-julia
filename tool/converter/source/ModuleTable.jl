# A module of Julia as a value of the program, with a table of its names.
#
# Giulia has no modules, and a definition of the program never belongs to one. But code can ask a module for its names, their docstrings and their values, as
# a search for a function does. So the program gets a table of each module of its packages when it asks Julia for all modules, with `Base.loaded_modules`
# or `Base.Docs.modules`. The field `module_tables` of the rules names other modules with a table. Without a table, a module as a value has a reason.
#
# The value is a `Module` of the support functions: the name of the module, and its name with the modules around it. The converter makes a constant and two
# functions for each module, from the names and the docstrings that Julia has after the load:
#
#     const NAMES_OF_Shapes_Boxes = make_module_names("\x1eBox\x1fe\x1f\x1f\x1f\x1emake_box\x1fef\x1f\x1f\x1f", "Shapes", Symbol("Shapes.Boxes"))
#
#     function read_table_of_Shapes_Boxes(part::Symbol, name::Symbol)
#         if part === :names
#             return NAMES_OF_Shapes_Boxes
#         end
#         if name === :Box
#             return Box
#         end
#         return LostValue(name)
#     end
#
#     function read_docstrings_of_Shapes_Boxes(part::Symbol, name::Symbol)
#         if part === :docstrings
#             return "\x1emake_box\x1f\x1dTuple{Int64}\x1fMake a box."
#         end
#         return ""
#     end
#
# The converter gives each question for a module the function that finds its table, as in `list_names(find_module_table, mod)`. So a program has the tables
# only when it asks such a question, and the docstrings only when it asks for a docstring. A question that names its module gets a function with only the
# tables that it can need: the one of this module, and those of the modules that it uses.
#
# A start of a program can ask for some thousand names, so no question reads the text of a table. Giulia computes the constant with the names of a module at its
# first use, and the place of each name is in a dictionary. The function that finds the table of a module looks for the place of the path in such a constant too.
# The names are code of the program. So a change of a table in a program that runs gives the constant a new value.
#
# The table has the values of the types, of the modules and of the constants with a plain value. It has only the name of a function, because the value would
# keep the function and all that it calls in each executable. A module of the field `module_tables` has the values of all its own names.
#
# Code can also ask a type for its module, as `parentmodule(typeof(shape))`. When only the run knows the type, the answer comes from one added function with
# the types of the program. A table has no value of a type, so it keeps no type in an executable. A row has the name of the type in Giulia and the path of its
# module, and the rows stand in the order of the names:
#
#     @noinline function get_module_in_julia(line::String)
#         return find_home_module("\x1eBox\x1fShapes.Boxes\x1eCircle\x1fShapes.Boxes", line)
#     end

"Stands for the value of `owner.name` in the table of the module `owner`."
struct TableValue
    owner::Module
    name::Symbol
end

"The function of `OpenTypeModule` whose name is `start` with the name of `owner`, such as `read_table_of_Shapes`."
find_table_function(owner::Module, start = "read_table_of_") = find_added_function(add_module_name(start, owner))

"The name `start` with the name of `owner` and of the modules around it."
add_module_name(start::String, owner::Module) = Symbol(start, join(filter(!=(:Main), fullname(owner)), '_'))

"Whether `thing` is the function with the table of a module."
is_table_function(thing) = thing !== nothing && thing[1] === OpenTypeModule && startswith(string(thing[2]), "read_table_of_")

"The function `name` of `OpenTypeModule`. Julia gets it without a method, so that the name has a meaning."
function find_added_function(name::Symbol)
    Base.invokelatest(isdefined, OpenTypeModule, name) || Core.eval(OpenTypeModule, Expr(:function, name))
    return GlobalRef(OpenTypeModule, name)
end

"The value in Julia of a constant that the converter adds. Only its name has a meaning there, and its code in Giulia needs no proof that it gives the same value again."
struct AddedConstant
    name::Symbol
end

"The constant `name` of `OpenTypeModule`."
function find_added_constant(name::Symbol)
    Base.invokelatest(isdefined, OpenTypeModule, name) || Core.eval(OpenTypeModule, Expr(:const, Expr(:(=), name, AddedConstant(name))))
    return GlobalRef(OpenTypeModule, name)
end

# The added functions that find the names or the docstrings of a module by its path, and those that give the loaded modules and the modules with docstrings.
const MODULE_TABLES, DOCSTRING_TABLES = :find_module_table, :find_docstring_table
const LOADED_MODULES, LOADED_MODULE_LIST, DOCUMENTED_MODULES = :get_loaded_modules, :list_loaded_modules, :list_documented_modules

# The added function in place of `Base.require`. A program of Giulia loads no package while it runs, so the function gives a package that is there already.
const REQUIRED_PACKAGE = :get_required_package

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

"Whether the code loads a package, as `Base.require(package)`."
loads_package(x) = x isa Expr ? any(loads_package, x.args) : (x isa QuoteNode ? x.value : x isa GlobalRef ? x.name : nothing) === :require

"Whether the code asks Julia for all its modules."
asks_for_all_modules(x) = x isa Expr ? is_docstring_list(x) || any(asks_for_all_modules, x.args) :
    (x isa QuoteNode ? x.value : x isa GlobalRef ? x.name : x) in (:loaded_modules, :loaded_modules_array)

# A `using` line in a code that the program makes has a name with one part, `Expr(:., :name)`.
is_docstring_list(x::Expr) = has_last_name(x, :modules) && (x.args[1] === :Docs || has_last_name(x.args[1], :Docs))

has_last_name(x, name::Symbol) = get_head(x) === :. && length(x.args) == 2 && x.args[2] == QuoteNode(name)

"""
The functions with the tables of the modules, and those that find a table. Each table stands at the first definition of its module, and each other function
at the first definition of the program.
"""
function make_module_tables(rules::ProgramRules, definitions::Vector{Definition})
    has_all = any(definition -> asks_for_all_modules(definition.form), definitions)
    owners = has_all ? union(rules.module_tables, collect_own_modules(rules)) : rules.module_tables
    isempty(owners) && return Definition[]
    find_neighbor(owner) = definitions[something(findfirst(definition -> definition.owner === owner, definitions), 1)]
    function make_function(call, body, owner = nothing)
        neighbor = find_neighbor(owner)
        form = Expr(:function, call, Expr(:block, body...))
        return Definition(:method, neighbor.owner, neighbor.file, neighbor.line, form, form, ADDED)
    end
    function make_constant(constant::GlobalRef, value, owner = nothing)
        neighbor = find_neighbor(owner)
        form = Expr(:const, Expr(:(=), constant.name, value))
        return Definition(:constant, constant.mod, neighbor.file, neighbor.line, form, form, ADDED)
    end
    make_answer(test, value) = Expr(:if, test, Expr(:block, Expr(:return, value)))
    is_same(name, value) = Expr(:call, GlobalRef(Core, :(===)), name, QuoteNode(value))
    symbol = GlobalRef(Core, :Symbol)
    get_path(owner) = Symbol(join(fullname(owner), '.'))
    function make_finder(name, owners, start)
        rows = [make_answer(is_same(:path, get_path(owner)), find_table_function(owner, start)) for owner in owners]
        return make_function(Expr(:call, name, Expr(:(::), :path, symbol)), [rows; Expr(:return, Expr(:support_name, "read_no_table"))])
    end
    # The function with the tables of all modules finds the place of a path first, because some hundred comparisons for each question take too long.
    function make_large_finder(name, places_name, owners, start)
        places = find_added_constant(places_name)
        rows = [make_answer(is_same(:place, place), find_table_function(owner, start)) for (place, owner) in enumerate(owners)]
        find_place = Expr(:(=), :place, Expr(:call, GlobalRef(Base, :get), places, :path, 0))
        return [make_constant(places, Expr(:support, "make_path_places", join(map(get_path, owners), PART_START))),
            make_function(Expr(:call, find_added_function(name), Expr(:(::), :path, symbol)), [find_place; rows; Expr(:return, Expr(:support_name, "read_no_table"))])]
    end
    # A table has values of all types, and a constant in it can need the table. So its head says the type of the result.
    make_table(owner, start, parts, ending) = make_function(Expr(:(::), Expr(:call, find_table_function(owner, start), Expr(:(::), :part, symbol), Expr(:(::), :name, symbol)), GlobalRef(Core, :Any)),
        [[make_answer(is_same(:part, part), text) for (part, text) in parts]; ending], owner)
    has_load = any(definition -> loads_package(definition.form), definitions)
    neighbors = find_neighbors(owners, has_load ? setdiff(LIBRARY_PACKAGES, owners) : ())
    tables = Definition[make_large_finder(MODULE_TABLES, :MODULE_TABLE_PLACES, [owners; map(first, neighbors)], "read_table_of_"); make_large_finder(DOCSTRING_TABLES, :DOCSTRING_TABLE_PLACES, owners, "read_docstrings_of_")]
    for owner in owners
        own, other = write_docstring_rows(owner)
        used = filter(in(owners), list_used_modules(owner)); listed = list_table_names(owner)
        values = [make_answer(is_same(:name, name), TableValue(owner, name)) for name in listed if is_table_value(rules, owner, name)]
        table_names = find_added_constant(add_module_name("NAMES_OF_", owner))
        push!(tables, make_constant(table_names, Expr(:support, "make_module_names", write_name_rows(rules, owner, listed), join(map(get_path, used), PART_START), QuoteNode(get_path(owner))), owner))
        push!(tables, make_table(owner, "read_table_of_", (:names => table_names,), [values; Expr(:return, Expr(:support, "LostValue", :name))]))
        push!(tables, make_table(owner, "read_docstrings_of_", (:docstrings => own, :other_docstrings => other), [Expr(:return, "")]))
        push!(tables, make_finder(find_table_function(owner, "find_table_near_"), [owner; used], "read_table_of_"))
    end
    for (owner, known) in neighbors
        rows = [make_answer(Expr(:(&&), is_same(:part, :names), is_same(:name, name)), write_name_rows(rules, owner, [name])) for name in known]
        values = [make_answer(is_same(:name, name), TableValue(owner, name)) for name in known if is_table_value(rules, owner, name)]
        push!(tables, make_table(owner, "read_table_of_", (), [rows; values; Expr(:return, Expr(:support, "read_no_table", :part, :name))]))
    end
    if has_load
        packages = union(filter(owner -> Base.moduleroot(owner) === owner, owners), LIBRARY_PACKAGES)
        rows = [make_answer(Expr(:call, GlobalRef(Base, :(==)), :package, make_package_number(owner)), owner) for owner in packages]
        stop = Expr(:support, MISSING_FORM_STOP, Expr(:call, GlobalRef(Base, :string), "the program does not have the package ", :package))
        push!(tables, make_function(Expr(:call, find_added_function(REQUIRED_PACKAGE), Expr(:(::), :package, Base.PkgId)), [rows; stop]))
    end
    has_all || return tables
    make_list(list) = Expr(:ref, GlobalRef(Core, :Module), list...)
    loaded = Expr(:call, Expr(:curly, GlobalRef(Base, :Dict), Base.PkgId, GlobalRef(Core, :Module)), (Expr(:call, GlobalRef(Base, :(=>)), make_package_number(owner), owner) for owner in rules.packages)...)
    lists = (LOADED_MODULE_LIST => make_list(rules.packages), LOADED_MODULES => loaded, DOCUMENTED_MODULES => make_list(filter(owner -> any(!isempty, write_docstring_rows(owner)), owners)))
    return append!(tables, [make_function(Expr(:call, find_added_function(name)), [Expr(:return, value)]) for (name, value) in lists])
end

"""
The text of a module as a value: its name, and its name with the modules around it. A program that has no table of a module and
asks no type for its module has no use for the value, so it gets a reason.
"""
function write_module!(c::Conversion, owner::Module)
    if !has_module_values(c.names)
        add_reason!(c, :module_as_value)
        return make_plain_name(nameof(owner))
    end
    parts = [write_quoted!(c, nameof(owner))]
    length(fullname(owner)) == 1 || push!(parts, write_quoted!(c, Symbol(join(fullname(owner), '.'))))
    return string("Module(", join(parts, ", "), ")")
end

"Whether a module can be a value of the program: the program has a table of a module, or it asks a type for its module."
has_module_values(names::ProgramNames) = has_module_tables(names) || has_home_answer(names)

has_module_tables(names::ProgramNames) = haskey(names.names, (OpenTypeModule, MODULE_TABLES))

# The added functions that give the module of a type of the program, or of a module, for its line in the table, and the number of a package for its name.
const MODULE_IN_JULIA, PACKAGE_NUMBER = :get_module_in_julia, :find_package_number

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
    # A table has the names of functions and modules that the program only uses, such as `Logging`, and the code can ask each of them for its module.
    homes = Set{Module}()
    for owner in (has_module_tables(names) ? own_modules : ()), name in list_table_names(owner)
        value = Base.invokelatest(getglobal, owner, name)
        value isa Union{Function, Module} && push!(homes, value isa Module ? value : parentmodule(value))
    end
    owners = union(keys(lines), own_modules, homes)
    while !isempty(owners)
        owner = pop!(owners); home = parentmodule(owner)
        home in owners || haskey(lines, home) || push!(owners, home)
        add_line!(home, string("module ", join(fullname(owner), '.')))
        # The line of a function that has only its name in a table.
        has_module_tables(names) && add_line!(owner, string("home ", join(fullname(owner), '.')))
        Base.moduleroot(owner) === owner && add_line!(owner, string("root ", nameof(owner)))
    end
    # Two modules can have a type of Julia with one name. The first module in the order of the names has the line.
    homes_of_lines = Dict{String, String}()
    for owner in sort!(collect(keys(lines)); by = owner -> join(fullname(owner), '.')), line in lines[owner]
        get!(homes_of_lines, line, join(fullname(owner), '.'))
    end
    rows = join(string(ROW_START, line, PART_START, homes_of_lines[line]) for line in sort!(collect(keys(homes_of_lines))))
    signature = Expr(:call, find_added_function(MODULE_IN_JULIA), Expr(:(::), :line, GlobalRef(Core, :String)))
    # Giulia copies a short function into its callers, and each copy would have the text of all rows.
    form = Expr(:function, signature, Expr(:block, Expr(:meta, :noinline), Expr(:return, Expr(:support, "find_home_module", rows, :line))))
    neighbor = first(definitions)
    make_definition(form) = Definition(:method, neighbor.owner, neighbor.file, neighbor.line, form, form, ADDED)
    foreach(name -> get_name(names, (OpenTypeModule, name)), (MODULE_IN_JULIA, PACKAGE_NUMBER))
    return [make_definition(form), make_definition(make_package_answer(names.rules))]
end

"The code for the number of a package, as `Base.PkgId` of Julia gives it."
function make_package_number(owner::Module)
    uuid = Base.PkgId(owner).uuid
    return Expr(:call, Base.PkgId, (uuid === nothing ? () : (Expr(:call, Base.UUID, string(uuid)),))..., string(nameof(owner)))
end

"The added function `find_package_number`, which has the number of each package of the program and of the libraries of Julia that Giulia has."
function make_package_answer(rules::ProgramRules)
    rows = [Expr(:if, Expr(:call, GlobalRef(Core, :(===)), :name, QuoteNode(nameof(owner))), Expr(:block, Expr(:return, make_package_number(owner))))
        for owner in unique([rules.packages; collect(Module, LIBRARY_PACKAGES)]) if Base.moduleroot(owner) === owner]
    other = Expr(:return, Expr(:call, Base.PkgId, Expr(:call, GlobalRef(Core, :String), :name)))
    return Expr(:function, Expr(:call, find_added_function(PACKAGE_NUMBER), Expr(:(::), :name, GlobalRef(Core, :Symbol))), Expr(:block, rows..., other))
end

"Whether the code asks for the module of a value: it names one of the functions that give it, or it reads `T.name.module`."
asks_for_module(x) = x isa Expr ? x.head === :. && x.args[2:end] == [QuoteNode(:module)] || any(asks_for_module, x.args) :
    (x isa Symbol ? x : x isa QuoteNode ? x.value : x isa GlobalRef ? x.name : nothing) in (:parentmodule, :moduleroot)

"Whether `name` is the name of a type in the module that has the type, and not a second name of it."
function is_type_at_home(owner::Module, name::Symbol)
    type = Base.invokelatest(isdefined, owner, name) ? Base.unwrap_unionall(Base.invokelatest(getglobal, owner, name)) : nothing
    return type isa DataType && (type.name.module, type.name.name) == (owner, name)
end

"Whether `name` is the name of a function in the module that has the function, and not a second name of it."
function is_function_at_home(owner::Module, name::Symbol)
    value = Base.invokelatest(isdefined, owner, name) ? Base.invokelatest(getglobal, owner, name) : nothing
    return value isa Function && (parentmodule(value), nameof(value)) == (owner, name)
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
    haskey(HOME_FUNCTIONS, value) || value === fullname || value === Base.PkgId || return nothing
    has_home_answer(c.names) && length(arguments) == 1 && !(get_head(arguments[1]) in (:..., :parameters, :kw)) || return nothing
    if value === Base.PkgId
        return arguments[1] isa AbstractString || arguments[1] isa Expr && has_meaning(c, arguments[1].args[1], String) ? nothing :
            Expr(:support, "make_package_number", GlobalRef(OpenTypeModule, PACKAGE_NUMBER), arguments[1])
    end
    value === fullname && return Expr(:support, "get_full_name", arguments[1])
    known = find_known_home(c, value, arguments[1])
    known === nothing || return known
    return Expr(:call, GlobalRef(OpenTypeModule, MODULE_IN_JULIA), Expr(:support, HOME_FUNCTIONS[value], arguments[1]))
end

# The signs before a row of a table, between its parts, and before each docstring of a row. No name and no docstring has one of them.
const ROW_START, PART_START, DOCSTRING_START = '\x1e', '\x1f', '\x1d'

"""
The names of a module that a person wrote and that have a value, in the order that a search in the text of the table needs. A line such as
`using .Round: Circle` gives the module a name too, and a line `using .Round` does not, because the table names the modules that the module uses.
"""
function list_table_names(owner::Module)
    own = names(owner; all = true)
    imported = filter(name -> is_imported_name(owner, name), setdiff(names(owner; all = true, imported = true, usings = true), own))
    return sort!(filter!(name -> !('#' in string(name)) && Base.invokelatest(isdefined, owner, name), [own; imported]); by = string)
end

"Whether a line of the module names this import, as in `using .Round: Circle` or `import .Round: Circle`."
is_imported_name(owner::Module, name::Symbol) = Base.is_some_explicit_imported(Base.invokelatest(Base.binding_kind, owner, name))

"The modules that a module uses with a line such as `using .Round`, in the order of their names."
list_used_modules(owner::Module) = sort!(unique(filter(!=(owner), ccall(:jl_module_usings, Any, (Any,), owner))); by = used -> join(fullname(used), '.'))

"""
Whether the table of a module has the value of a name, and not only the name: a type, a module, and a constant with a plain value. A module that the rules
name has each value of its own names that the program can have. A macro has none, and Julia gives each module its own `eval` and `include`.
"""
function is_table_value(rules::ProgramRules, owner::Module, name::Symbol)
    ('@' in string(name) || name in (:eval, :include)) && return false
    value = Base.invokelatest(getglobal, owner, name)
    # Giulia reads a scoped value only in the place of its value, as in `LEVEL[]`, and a table holds no such place.
    value isa ScopedValue && return false
    return owner in rules.module_tables && !(value isa Function && is_imported_name(owner, name)) || value isa Union{Type, Module} || isconst(owner, name) && value isa Union{Bool, Int64, Float64, Symbol, Nothing}
end

"""
The names of other modules that the program can ask for: a name with a docstring in one of `owners`, such as `show` of `Base` for a method of the program
with a docstring, and each type of `packages`, because code can load such a package and read a type of it. The table of such a module has these names only,
and each other question for it stops.
"""
function find_neighbors(owners, packages)
    found = Dict{Module, Vector{Symbol}}()
    for owner in owners, binding in keys(something(Base.Docs.meta(owner; autoinit = false), ()))
        (binding.mod in owners || binding.mod === Main || '#' in string(binding.var) || !Base.invokelatest(isdefined, binding.mod, binding.var)) && continue
        push!(get!(found, binding.mod, Symbol[]), binding.var)
    end
    for owner in packages
        append!(get!(found, owner, Symbol[]), filter(name -> getglobal(owner, name) isa Type, names(owner)))
    end
    return sort!([owner => sort!(unique(known); by = string) for (owner, known) in found]; by = pair -> join(fullname(first(pair)), '.'))
end

"The module that a name of `owner` comes from."
find_name_owner(owner::Module, name::Symbol) = try
    which(owner, name)
catch
    owner
end

"The part `:names` of a table. The support functions of a module say what the parts of a row are."
function write_name_rows(rules::ProgramRules, owner::Module, listed)
    get_path(other) = other === owner ? "" : join(fullname(other), '.')
    own = Set(names(owner; all = true)); shown = Set(names(owner; all = true, imported = true))
    rows = map(listed) do name
        value = Base.invokelatest(getglobal, owner, name)
        is_named = value isa Function && !is_table_value(rules, owner, name)
        marks = string(Base.isexported(owner, name) ? "e" : "", Base.isdeprecated(owner, name) ? "d" : "", is_named ? "f" : "",
            name in own ? "" : name in shown ? "i" : "u")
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
The text of the value of a name in a table, which is a `LostValue` when the program can not have the value, or when Giulia refused it. A type with
an open part is no value in Giulia yet, also when a constant of the program names this type. The value has a conversion of its own, so its reasons do not refuse the table. A test part has the type of a table only when
the tests make a value of it.
"""
function write_table_value!(c::Conversion, table::TableValue)
    name = write_quoted!(c, table.name); lost = string("LostValue(", name, ")")
    make_lost_form(name) in c.forms && return lost
    value = Base.invokelatest(getglobal, table.owner, table.name)
    value isa Module && return write_module!(c, value)
    own = Conversion(c.names, table.owner)
    code = value isa Union{Bool, Int64, Float64, Symbol, Nothing} ? wrap_literal(value) : GlobalRef(table.owner, table.name)
    write_text() = write_value!(own, code)
    text = table.owner in c.names.rules.module_tables ? write_text() : name_types_only!(write_text, own, LISTED_TYPE)
    # The text of a named type is its name, so the type itself shows whether it has an open part.
    is_open = value isa Type && (has_open_part(text) || has_open_part(write_type_value!(Conversion(c.names, table.owner), value)))
    isempty(own.reasons) && isempty(own.lines) && !is_open || return lost
    union!(c.needs, own.needs)
    return text
end

"Whether a value knows its module: a function, or a type that is no union."
has_home(value) = value isa Function || value isa Type && Base.unwrap_unionall(value) isa DataType

"The support functions that read the table of a module. The first two read a field of another value too, in place of the functions that read only a field."
const MODULE_FUNCTIONS = Dict{Any, String}(isdefined => "has_named_value", isdefinedglobal => "has_named_value", getfield => "get_named_value",
    getglobal => "get_named_value", Base.isexported => "exports_name", which => "find_name_owner", names => "list_names", Base.unsorted_names => "list_names",
    Base.isdeprecated => "is_deprecated_name", Base.Docs.Binding => "make_binding", Base.Docs.meta => "get_docstrings")

"""
The function that finds the table for a question about the module `x`. When the text names the module, the function knows only the tables that the answer
can need. A docstring belongs to a name in the module that defines it, so the questions for it get a function with all tables.
"""
function find_module_finder(c::Conversion, value, x)
    value === Base.Docs.meta && return find_added_function(DOCSTRING_TABLES)
    meaning = value === Base.Docs.Binding ? nothing : find_global(c, x)
    owner = meaning === nothing ? nothing : meaning.value
    near = owner isa Module ? find_table_function(owner, "find_table_near_") : nothing
    return near !== nothing && haskey(c.names.names, (OpenTypeModule, near.name)) ? near : find_added_function(MODULE_TABLES)
end

"""
The code for a call that can read a name of a module, or `nothing` for another call. The converter knows the type of a value only when the head of the
method gives it. So the support function decides in the run, because the text for a field would give a wrong answer for a module.
"""
function make_module_call(c::Conversion, value, arguments)
    evaluated = make_evaluation(c, value, arguments)
    evaluated === nothing || return evaluated
    has_module_tables(c.names) || return nothing
    value === Base.loaded_modules_array && isempty(arguments) && return Expr(:call, GlobalRef(OpenTypeModule, LOADED_MODULE_LIST))
    value === Base.root_module_exists && length(arguments) == 1 && return Expr(:call, GlobalRef(Base, :haskey), GlobalRef(Base, :loaded_modules), arguments[1])
    value === Base.root_module && length(arguments) == 1 && return Expr(:ref, GlobalRef(Base, :loaded_modules), arguments[1])
    value === Base.require && length(arguments) == 1 && haskey(c.names.names, (OpenTypeModule, REQUIRED_PACKAGE)) &&
        return Expr(:call, GlobalRef(OpenTypeModule, REQUIRED_PACKAGE), arguments[1])
    is_option(argument) = get_head(argument) in (:parameters, :kw)
    options, arguments = filter(is_option, arguments), filter(!is_option, arguments)
    is_list = value in (names, Base.unsorted_names, Base.Docs.meta)
    length(arguments) == (is_list ? 1 : 2) && (is_list || isempty(options)) && !any(argument -> get_head(argument) === :..., arguments) || return nothing
    meaning = find_global(c, arguments[1])
    is_module = meaning !== nothing && meaning.value isa Module
    # An own `getproperty` of the program can take a value, so only the name of a module gives this code.
    value === getproperty && return is_module ? Expr(:support, "get_named_value", find_module_finder(c, value, arguments[1]), arguments...) : nothing
    haskey(MODULE_FUNCTIONS, value) && can_be_module(c, arguments[1]) || return nothing
    value === which && names_type(c, arguments[2]) && return nothing
    # A module has no value with the name of a field, so the read of a field of a struct stays as it is.
    !is_module && value in (isdefined, getfield) && arguments[2] isa QuoteNode && arguments[2].value isa Symbol && is_field_name(c.names, arguments[2].value) && return nothing
    return Expr(:support, MODULE_FUNCTIONS[value], options..., find_module_finder(c, value, arguments[1]), arguments...)
end

"""
The code for `Core.eval(mod, code)`, for `Meta.parseall(text)` and for a new module `Module(:Scratch)`, or `nothing` for another call. Only a program with the function of Giulia
that runs new code evaluates code, and only there a module that the program makes gets names.
"""
function make_evaluation(c::Conversion, value, arguments)
    has_support(c, "evaluate_in_module") && !any(argument -> get_head(argument) in (:parameters, :kw, :...), arguments) || return nothing
    value === Module && length(arguments) <= 1 && return Expr(:support, "make_empty_module", arguments...)
    value === Meta.parseall && length(arguments) == 1 && return Expr(:support, "parse_all_code", arguments...)
    value in (Core.eval, Base.eval) && length(arguments) == 2 || return nothing
    finder = has_module_tables(c.names) ? find_added_function(MODULE_TABLES) : Expr(:support_name, "find_no_table")
    return Expr(:support, "evaluate_in_module", finder, arguments...)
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
