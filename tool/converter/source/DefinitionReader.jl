# Reads the files of the packages in the order of a load, and gives each definition
# with the module that evaluates it.

"""
A thing of the program or of a library: the module that defines it and its name there.
Two modules that import one function give the same thing.
"""
const Thing = Tuple{Module, Symbol}

"""
A part of a program, which its tests choose: the converter takes the tests and each
definition that they reach.

- `tests`: the names of the test functions.
- `packages`, `entries`: the packages with the tests, as in `ProgramRules`. The program
  does not have them in its own list.
- `julia_tests`: the names of the test functions that ask about Julia itself. The converter does not
  take them, and the report names them.
- `run_list`: the name of a list in `method_lists` of the rules, or `nothing`. With a list, each other method of the
  part only stops, as [`StoppingMethod.jl`](StoppingMethod.jl) says. So Giulia checks only what the runs of the list need.
- `whole_modules`: with a list, the modules whose methods all stay: those that are written in them, and those that another
  module adds to their functions. It holds for the modules inside of them too. A person can reach a method that no run of
  the list called.
- `stops`: whether a method that Giulia does not take gets a body that only stops, as
  [`StoppingMethod.jl`](StoppingMethod.jl) says. Then a test runs that can reach such a method and does not call it.
- `must_run`: whether each test of the part must run in Giulia. A test that waits then needs a person, and so does a
  test that the run before had and that this run does not have.
- `whole_lists`: whether the list of a list function and a table of names have the same values as in the whole program. Else they have only
  the values whose types have a value in the part for another reason, as [`TestPart.jl`](TestPart.jl) says.
"""
struct ProgramPart
    tests::Vector{Symbol}
    packages::Vector{Module}
    entries::Vector{String}
    julia_tests::Vector{Symbol}
    run_list::Union{String, Nothing}
    whole_modules::Vector{Module}
    stops::Bool
    must_run::Bool
    whole_lists::Bool
end

ProgramPart(tests, packages, entries; julia_tests = Symbol[], run_list = nothing, whole_modules = Module[], stops = false, must_run = false, whole_lists = false) =
    ProgramPart(tests, packages, entries, julia_tests, run_list, whole_modules, stops, must_run, whole_lists)

"""
A question of a program whether a function of Julia has a method for some values, for
[`MethodQuestion.jl`](MethodQuestion.jl).

- `owner`, `name`: the function that has the answer in Giulia. The rules define it without a method, because the program does not have it.
- `asked`: the function of Julia that the question is about. It is `nothing` for a function that only the run knows, as in `applicable(tool.handler, value)`.
  Giulia can not ask such a function, so a replacement adds the function `name` with the answer. It gets the asked function first, and then the values.
- `types`: the types of its arguments. The question gets a value for each `nothing` among them.
- `default`: the types of a method that does not count, as `Tuple{IO, Any}` for `show`, or `nothing`.
"""
struct MethodQuestion
    owner::Module
    name::Symbol
    asked::Union{Function, Nothing}
    types::Vector{Union{Type, Nothing}}
    default::Union{Type, Nothing}
end

MethodQuestion(owner, name, asked, types) = MethodQuestion(owner, name, asked, types, nothing)

"""
What the converter must know about one program.

- `packages`: the root modules of the program. They are loaded.
- `entries`: the first file of each package, in the order of `packages`.
- `root`: the folder of the program. A file outside of it is a source of the program only when it is in the folder of a
  package of `packages`.
- `area_of`: gives the part of the report for the path of a file, relative to `root`.
- `branch`: the branch of a store that gets the program.
- `parts`: the parts of the program that a run can take, by their names.
- `replacements`: the files with the replacements.
- `has_one_thread`: whether the program takes a task of `Threads.@spawn`, and `Threads.threadid()` and `Threads.nthreads()` become 1. This gives the
  same results only when the program does not need more than one thread.
- `task_store_functions`: the functions of the program with a store for `task_local_storage`, each with the module of its methods.
  [`TaskStore.jl`](TaskStore.jl) says what it is. Without such a function, `task_local_storage` has a reason.
- `session_function`: the function `f(io, module, texts)` that runs and prints the texts of a session,
  or `nothing` when the program has none. [`SessionCode.jl`](SessionCode.jl) says what it becomes.
- `method_lists`: the files with the lists of methods, by the names of the lists. A list has the
  methods that one use of the program runs. [`MethodList.jl`](MethodList.jl) reads and writes it.
- `type_functions`: the functions that compute a type from types and read nothing else. A call with
  types that the code names becomes its value, because a run of Giulia makes no new type.
- `list_functions`: the functions that read the methods of a function and give a list. A call whose arguments are functions
  or types that the code names becomes the list that Julia gives, because a program of Giulia can not ask for methods.
- `foreign_packages`: the packages with the declarations of a library of C, each with its first file. The
  converter takes only the declarations that the program names.
- `method_questions`: the questions whether a function of Julia has a method for some values.
- `fixed_types`: the types whose values never change after the load, and whose constructors change nothing else. A constant
  with such a value stays a constant, as in [`ComputedConstant.jl`](ComputedConstant.jl).
- `generated_types`: the types that the program gives to a method with `@generated` that does not name its types itself. The method gets a code
  for each of them, as in [`GeneratedMethod.jl`](GeneratedMethod.jl), and it stops for each other type.
- `start_constants`: the constants whose list or table the program changes, or that hold a cell, each made by
  `make_start_constant`. Each test and each start of a program has a new value, as in [`StartConstant.jl`](StartConstant.jl).
- `macro_questions`: the functions of the program that a macro asks while it expands, and that get methods
  while the program loads. A macro in a file before such a method does not know its answer. A macro in a package knows only the
  methods of the packages that this package loads.
- `build_macros`: the macros of the program whose code only the build of the packages runs. The program in Giulia has
  no such code.
- `whole_program_limit`: why the run of a day does not give the whole program to Giulia, or `nothing` when it does.
  With a limit, the run counts only what the converter has a text for, and Giulia gets each part.
- `branch_functions`: the functions that Giulia has in a branch of its own, by the name of this branch. An example is
  `"giulia-parser" => ["parse_code"]`. The program gets them and all that they use, as in [`LibraryBranch.jl`](LibraryBranch.jl).
- `module_tables`: the modules that code of the program reads as values. Each one gets a table of its names, as in
  [`ModuleTable.jl`](ModuleTable.jl). Without such a module, a module as a value has a reason.
- `taken_definitions`: the functions, the structs and the constants that the program takes from the source files of Julia, by the file in
  the folder `base`. An example is `"meta.jl" => [:parseall]`. A text names one method by its signature.
  [`TakenDefinition.jl`](TakenDefinition.jl) reads them.
- `known_gaps`: the methods, the structs and the constants whose form Giulia does not have yet, by the number or the plan of the gap. They stop before Giulia gets the program,
  and a constant gets its exact type,
  as [`KnownGap.jl`](KnownGap.jl) says. A definition has the name that `get_definition_name` gives it.
- `second_julia`: the second Julia that the rules made with `make_second_julia`, because they read packages before the program. With `nothing`, the
  conversion makes its own.
"""
struct ProgramRules
    name::String
    root::String
    packages::Vector{Module}
    entries::Vector{String}
    area_of::Function
    branch::String
    parts::Dict{String, ProgramPart}
    replacements::Vector{String}
    has_one_thread::Bool
    session_function::Union{Symbol, Nothing}
    method_lists::Dict{String, String}
    type_functions::Vector{Function}
    list_functions::Vector{Function}
    foreign_packages::Vector{Pair{Module, String}}
    method_questions::Vector{MethodQuestion}
    fixed_types::Vector{Type}
    generated_types::Vector{Type}
    macro_questions::Vector{Function}
    start_constants::Vector{Tuple{Module, Symbol}}
    build_macros::Vector{Symbol}
    whole_program_limit::Union{String, Nothing}
    branch_functions::Vector{Pair{String, Vector{String}}}
    module_tables::Vector{Module}
    task_store_functions::Vector{Tuple{Module, Symbol}}
    taken_definitions::Vector{Pair{String, Vector{Union{Symbol, String}}}}
    known_gaps::Vector{Pair{String, Vector{String}}}
    second_julia::Union{SecondJulia, Nothing}
end

ProgramRules(name, root, packages, entries, area_of; branch = "program", parts = Dict{String, ProgramPart}(), replacements = String[], has_one_thread = false, session_function = nothing, method_lists = Dict{String, String}(), type_functions = Function[], list_functions = Function[], foreign_packages = Pair{Module, String}[], method_questions = MethodQuestion[], fixed_types = Type[], generated_types = Type[], macro_questions = Function[], start_constants = Tuple{Module, Symbol}[], build_macros = Symbol[], whole_program_limit = nothing, branch_functions = Pair{String, Vector{String}}[], module_tables = Module[], task_store_functions = Tuple{Module, Symbol}[], taken_definitions = Pair{String, Vector{Union{Symbol, String}}}[], known_gaps = Pair{String, Vector{String}}[], second_julia = nothing) =
    ProgramRules(name, root, packages, entries, area_of, branch, parts, replacements, has_one_thread, session_function, method_lists, type_functions, list_functions, foreign_packages, method_questions, fixed_types, generated_types, macro_questions, start_constants, build_macros, whole_program_limit, branch_functions, module_tables, task_store_functions, taken_definitions, known_gaps, second_julia)

"The rules for the program together with the packages of the tests of one part."
add_test_packages(rules::ProgramRules, part::ProgramPart) =
    ProgramRules(rules.name, rules.root, [rules.packages; part.packages], [rules.entries; part.entries], rules.area_of, rules.branch, rules.parts, rules.replacements, rules.has_one_thread, rules.session_function, rules.method_lists, rules.type_functions, rules.list_functions, rules.foreign_packages, rules.method_questions, rules.fixed_types, rules.generated_types, rules.macro_questions, rules.start_constants, rules.build_macros, rules.whole_program_limit, rules.branch_functions, rules.module_tables, rules.task_store_functions, rules.taken_definitions, rules.known_gaps, rules.second_julia)

"The first file of the package outside of the folder of the program that has the file `file`, or `nothing`. The rules name such a package in `packages`."
function find_outer_entry(rules::ProgramRules, file::String)
    startswith(file, rules.root) && return nothing
    place = findfirst(entry -> startswith(file, joinpath(dirname(dirname(entry)), "")), rules.entries)
    return place === nothing ? nothing : rules.entries[place]
end

"""
The path of a file relative to the folder of the program. A file of another package has a path such as
`package/JSON/src/parse.jl`, a file of Julia has one such as `julia/meta.jl`, and the file of a package with declarations of C is in a
folder `declaration`.
"""
function get_source_path(rules::ProgramRules, file::String)
    startswith(file, rules.root) && return relpath(file, rules.root)
    is_taken_file(file) && return joinpath("julia", relpath(file, BASE_FOLDER))
    entry = find_outer_entry(rules, file)
    entry === nothing && return joinpath("declaration", basename(file))
    return joinpath("package", first(splitext(basename(entry))), relpath(file, dirname(dirname(entry))))
end

"The folder with the source files of the module `Base` of Julia."
const BASE_FOLDER = joinpath(dirname(Base.find_source_file("meta.jl")), "")
is_taken_file(file::String) = startswith(file, BASE_FOLDER)

"The origin of a method that the converter adds: that of an added replacement, or of no file."
const ADDED = Symbol("the converter")

"""
One definition of the program. `kind` is `:method`, `:function_name`, `:struct`,
`:abstract_type`, `:primitive_type`, `:constant` or `:other`. `written` is the form of the source, and
`form` is the form without macros of the program. `macro_name` names the macro that
made the definition, and it is `nothing` for a definition that a person wrote. It is
`ADDED` for a method that the program does not have in Julia.
"""
struct Definition
    kind::Symbol
    owner::Module
    file::String
    line::Int
    written::Any
    form::Any
    macro_name::Union{Symbol, Nothing}
end

"Whether a definition makes a type."
makes_type(definition::Definition) = definition.kind in (:struct, :abstract_type, :primitive_type)

get_head(x) = x isa Expr ? x.head : nothing

"The name of the macro that a call names, such as `@doc` for `Core.@doc`."
function get_macro_name(callee)
    callee isa Symbol && return callee
    callee isa GlobalRef && return callee.name
    get_head(callee) === :. && return get_macro_name(callee.args[end])
    callee isa QuoteNode && return get_macro_name(callee.value)
    return Symbol(string(callee))
end

function is_signature(x)
    while get_head(x) === :where || get_head(x) === :(::) && length(x.args) == 2
        x = x.args[1]
    end
    return get_head(x) === :call
end

is_short_method(x) = get_head(x) === :(=) && is_signature(x.args[1])

"The names behind `global` in the text of a struct. They are functions of the program, and a method of them in the struct can call `new`."
function list_struct_functions(form)
    get_head(form) === :struct || return Symbol[]
    names = Symbol[]
    visit(x) = get_head(x) === :block ? foreach(visit, x.args) : get_head(x) === :global ? append!(names, Iterators.map(find_method_name, x.args)) : nothing
    visit(form.args[3])
    return names
end

"The name of the function of the method `x`, or `x` itself when it is a name. A method of a type with parameters, as `Box{T}(value)`, gives `nothing`."
function find_method_name(x)
    signature = x
    while get_head(signature) in (:function, :(=), :where, :(::), :call)
        signature = signature.args[1]
    end
    return signature isa Symbol ? signature : nothing
end

"""
The methods that the reader read so far for `asked`, a function of the `macro_questions`, each with its module. During the read, `asked`
has only one method, which gives the answer of `answering`, a function with the methods in `forms` that come from one of `packages`.

Each method that the reader finds makes a new `answering`. A call in compiled code can keep the answer that it got before the function
had this method, and a new function has no such call.
"""
mutable struct FoundMethods
    asked::Function
    forms::Vector{Pair{Module, Expr}}
    packages::Vector{Module}
    answering::Function
end

mutable struct DefinitionReader
    rules::ProgramRules
    definitions::Vector{Definition}
    failures::Vector{String}            # each form that the reader can not read, with its place
    hidden_counts::Dict{Tuple{Module, String}, Int}     # how many constants with a hidden name the reader found in a module
    found_methods::Vector{FoundMethods}                 # those of each function of the `macro_questions`
    second::SecondJulia                                 # it runs the loops with `@eval` again
end

"A reader for a file of Julia itself. The second Julia can not load such a file again, so a loop with `@eval` in it has no second run."
DefinitionReader(rules::ProgramRules) =
    DefinitionReader(rules, Definition[], String[], Dict(), FoundMethods[], SecondJulia(Module[], String[], "a file of Julia itself has no second run"))

"""
The definitions of all packages of the program, and what the reader could not read.

The reader goes through the files in the order of the load, and the packages are loaded already. So a
macro could ask a function for an answer that the program gives only later in its load. The reader hides
the methods of the `macro_questions` first, and a macro gets the answer of the methods before its place.
After the last file, each function has its methods again. A method of a package that is loaded and is no
part of the program stays. `second` is the second Julia for the loops with `@eval`. Its process ends with the read,
and with `keeps_second` it stays for the next read.
"""
function read_program_definitions(rules::ProgramRules, second = SecondJulia(rules.packages, rules.entries); keeps_second::Bool = false)
    find_own_methods(asked) = filter(method -> is_own_module(rules, method.module), collect(methods(asked)))
    counts = [length(find_own_methods(asked)) for asked in rules.macro_questions]
    foreach(asked -> foreach(Base.delete_method, find_own_methods(asked)), rules.macro_questions)
    reader = DefinitionReader(rules, Definition[], String[], Dict(), [FoundMethods(asked, [], Module[], make_empty_function(nameof(asked))) for asked in rules.macro_questions], second)
    passing_methods = map(make_passing_method!, reader.found_methods)
    try
        for (package, entry) in zip(rules.packages, rules.entries)
            foreach(found -> choose_packages!(found, find_loaded_packages(package, rules.packages)), reader.found_methods)
            read_file!(reader, parentmodule(package), entry)
        end
    finally
        keeps_second || stop_second_julia!(reader.second)
    end
    foreach(Base.delete_method, passing_methods)
    for (found, count) in zip(reader.found_methods, counts)
        length(found.forms) == count || error("the program defines ", length(found.forms), " of the ", count, " methods of ", found.asked)
        foreach(((owner, form),) -> Core.eval(owner, form), found.forms)
    end
    return reader
end

"A new function with the name `name` and without a method."
make_empty_function(name::Symbol) = Core.eval(Module(), Expr(:function, name))

"Give `found.asked` a method that passes each question to `found.answering`."
function make_passing_method!(found::FoundMethods)
    Core.eval(@__MODULE__, :((::$(typeof(found.asked)))(arguments...) = Base.invokelatest($found.answering, arguments...)))
    return only(filter(method -> method.module === @__MODULE__, collect(Base.invokelatest(methods, found.asked))))
end

"Keep the method of `definition` for the macros behind it when it belongs to a function of the `macro_questions`."
function add_found_method!(reader::DefinitionReader, definition::Definition)
    definition.kind === :method || return nothing
    callee = definition.form.args[1]
    while get_head(callee) in (:where, :(::), :call)
        callee = callee.args[1]
    end
    any(found -> get_macro_name(callee) === nameof(found.asked), reader.found_methods) || return nothing
    asked = Base.invokelatest(Core.eval, definition.owner, callee)
    place = findfirst(found -> found.asked === asked, reader.found_methods)
    place === nothing && return nothing
    found = reader.found_methods[place]
    push!(found.forms, definition.owner => definition.form)
    choose_packages!(found, found.packages)
    return nothing
end

"Let a macro get only the answers of the methods in `packages`."
function choose_packages!(found::FoundMethods, packages::Vector{Module})
    found.packages = packages
    found.answering = make_empty_function(nameof(found.asked))
    for (owner, form) in found.forms
        any(package -> is_inside(owner, package), packages) && Core.eval(owner, replace_callee(form, Expr(:(::), typeof(found.answering))))
    end
    return nothing
end

"Whether `owner` is `package` or a module in it."
is_inside(owner::Module, package::Module) = owner === package || parentmodule(owner) !== owner && is_inside(parentmodule(owner), package)

"""
The packages of `packages` whose methods are there while Julia compiles `package`: `package` and those that it loads, also through other packages. A
module that comes from a file and not from a package has no list of its packages, so it can see each one.
"""
function find_loaded_packages(package::Module, packages::Vector{Module})
    Base.PkgId(package).uuid === nothing && return packages
    loaded, waiting = Set{Module}(), Module[package]
    while !isempty(waiting)
        next = pop!(waiting)
        next in loaded && continue
        push!(loaded, next)
        folder = pkgdir(next)
        project = folder === nothing ? nothing : Base.locate_project_file(folder)
        project isa String || continue
        for (name, identifier) in get(Base.parsed_toml(project), "deps", Dict{String, Any}())
            found = Base.maybe_root_module(Base.PkgId(Base.UUID(identifier), name))
            found === nothing || push!(waiting, found)
        end
    end
    return filter(in(loaded), packages)
end

"The form of a method, with `callee` in the place of the function that gets the method."
replace_callee(x::Expr, callee) = Expr(x.head, x.head === :call ? callee : replace_callee(x.args[1], callee), x.args[2:end]...)

function read_file!(reader::DefinitionReader, owner::Module, path::String)
    path = normpath(path)
    startswith(path, reader.rules.root) || find_outer_entry(reader.rules, path) !== nothing || return nothing
    form = Meta.parseall(read(path, String); filename = path)
    read_forms!(reader, owner, path, form.args, nothing, 1)
    return nothing
end

function read_forms!(reader::DefinitionReader, owner::Module, path::String, forms, macro_name, line::Int)
    for form in forms
        form isa LineNumberNode && macro_name === nothing && (line = form.line)
        read_form!(reader, owner, path, form, macro_name, line)
    end
    return nothing
end

function read_form!(reader::DefinitionReader, owner::Module, path::String, form, macro_name, line::Int)
    form isa Expr || return nothing
    head = form.head
    if head in (:toplevel, :block)
        read_forms!(reader, owner, path, form.args, macro_name, line)
    elseif head === :module
        inner = Base.invokelatest(getglobal, owner === Main || !isdefined(owner, form.args[2]) ? find_package(reader, form.args[2]) : owner, form.args[2])
        read_forms!(reader, inner, path, form.args[3].args, nothing, line)
    elseif head in (:using, :import, :export, :public, :meta, :incomplete)
        nothing
    elseif head === :call && form.args[1] === :include
        read_file!(reader, owner, joinpath(dirname(path), compute_static_path(owner, path, form.args[end])))
    elseif has_evaluated_code(reader.rules, owner, form) && read_evaluated_code!(reader, owner, path, form, macro_name, line)
        nothing
    elseif head === :macrocall
        read_macro_call!(reader, owner, path, form, macro_name, line)
    elseif macro_name !== nothing && is_documentation(form)
        nothing
    elseif macro_name !== nothing && find_documented_definition(form) !== nothing
        read_form!(reader, owner, path, find_documented_definition(form), macro_name, line)
    elseif head in (:if, :elseif) && asks_only_about_julia(owner, form.args[1])
        branch = Core.eval(owner, form.args[1])::Bool ? 2 : 3
        branch <= length(form.args) && read_form!(reader, owner, path, form.args[branch], macro_name, line)
    else
        for definition in take_struct_functions(make_definition(reader, owner, path, form, macro_name, line))
            push!(reader.definitions, definition)
            add_found_method!(reader, definition)
        end
    end
    return nothing
end

"""
Whether the condition of an `if` outside of a method asks only about Julia, such as `VERSION < v"1.11"` and `isdefined(Base, :StringVector)`.
The converter runs with the Julia of the program, so the program has the definitions of the branch that this Julia takes. A condition with
a name of the program can have another answer in Giulia, and one without a name is code of a macro.
"""
function asks_only_about_julia(owner::Module, condition)
    names = find_condition_names!(Symbol[], Base.invokelatest(macroexpand, owner, condition))
    is_name_of_julia(name) = Base.invokelatest(isdefined, owner, name) && find_root_module(Base.binding_module(owner, name)) in (Base, Core)
    return !isempty(names) && all(is_name_of_julia, names)
end

"Add the names that the code `x` reads. A name behind a point and a name of a keyword or of a part are no such names."
function find_condition_names!(names::Vector{Symbol}, x)
    x isa Symbol && push!(names, x)
    x isa GlobalRef && push!(names, x.name)
    x isa Expr && !(x.head in (:quote, :inert)) || return names
    parts = x.head === :. ? x.args[1:1] : x.head in (:(=), :kw) ? x.args[2:end] : x.args
    foreach(part -> find_condition_names!(names, part), parts)
    return names
end

"The code of an expression of a macro without the notes about its lines."
get_statements(x) = get_head(x) === :block ? filter(part -> !(part isa LineNumberNode), x.args) : Any[x]

"""
The definition that `@doc` of Julia puts into `if true; value = definition; end` when the code
of a macro has it, or `nothing` for each other form.
"""
function find_documented_definition(form::Expr)
    form.head === :if && length(form.args) == 2 && form.args[1] === true || return nothing
    statements = get_statements(form.args[2])
    length(statements) == 1 && get_head(statements[1]) === :(=) && statements[1].args[1] isa Symbol || return nothing
    definition = statements[1].args[2]
    return is_definition(definition) ? definition : nothing
end

"Whether a form is one of the two others that `@doc` makes: the text of the documentation, and the value of the definition."
function is_documentation(form::Expr)
    form.head === :if && form.args[1] === true && return all(part -> part isa Symbol, get_statements(form.args[2]))
    form.head === :call || return false
    callee = form.args[1]
    return callee === Base.Docs.doc! || callee isa GlobalRef && callee.name === :doc! || get_head(callee) === :. && callee.args[end] == QuoteNode(:doc!)
end

function find_package(reader::DefinitionReader, name::Symbol)
    package = only(package for package in reader.rules.packages if nameof(package) === name)
    holder = Module(:Holder)
    Core.eval(holder, :(const $name = $package))
    return holder
end

"Whether the file `path` has an `include` with the plain text of a path to a file in `folder`."
function includes_file_of(path::String, folder::String)
    is_inside(file) = startswith(normpath(joinpath(dirname(path), file)), joinpath(normpath(folder), ""))
    has_include(x) = get_head(x) === :call && length(x.args) == 2 && x.args[1] === :include && x.args[2] isa String ? is_inside(x.args[2]) :
        x isa Expr && any(has_include, x.args)
    return has_include(Meta.parseall(read(path, String)))
end

"The value of the path of an `include`. The path can use `@__DIR__` and the constants of the module."
function compute_static_path(owner::Module, path::String, expression)
    expression isa String && return expression
    replace_folder(x) = get_head(x) === :macrocall && get_macro_name(x.args[1]) === Symbol("@__DIR__") ? dirname(path) :
                        x isa Expr ? Expr(x.head, map(replace_folder, x.args)...) : x
    return Core.eval(owner, replace_folder(expression))::String
end

function read_macro_call!(reader::DefinitionReader, owner::Module, path::String, form::Expr, macro_name, line::Int)
    name = get_macro_name(form.args[1])
    if name in HINT_MACROS
        for inner in form.args[3:end]
            get_head(inner) === :block ? read_forms!(reader, owner, path, inner.args, macro_name, line) :
            inner isa Expr && !(get_head(inner) in (:., :string, :tuple)) &&
                (name !== Symbol("@doc") || is_definition(inner)) && read_form!(reader, owner, path, inner, macro_name, line)
        end
        return nothing
    end
    if name === Symbol("@enum") && !is_own_macro(reader.rules, owner, form.args[1])
        read_enumeration!(reader, owner, path, form, line)
        return nothing
    elseif name === Symbol("@cenum") && !is_own_macro(reader.rules, owner, form.args[1])
        read_foreign_enumeration!(reader, owner, path, form, line)
        return nothing
    elseif name === Symbol("@static") && !is_own_macro(reader.rules, owner, form.args[1])
        read_form!(reader, owner, path, Base.invokelatest(macroexpand, owner, form; recursive = false), macro_name, line)
        return nothing
    elseif name === Symbol("@generated") && !is_own_macro(reader.rules, owner, form.args[1]) && is_method_with_body(form.args[end])
        # The code of such a method makes the code that runs. The mark in its body keeps the reason, and a replacement can take the method by its name.
        signature, body = form.args[end].args
        read_form!(reader, owner, path, Expr(:function, signature, Expr(:block, Expr(:macrocall, form.args[1], form.args[2], body))), macro_name, line)
        return nothing
    elseif name === Symbol("@eval") && length(form.args) == 3 && is_method_with_body(form.args[3]) && reads_fixed_values(owner, form.args[3])
        # The module has the definition already, so only the parts of its code that come from a value run again.
        read_form!(reader, owner, path, Base.invokelatest(Core.eval, owner, Expr(:quote, form.args[3])), macro_name, line)
        return nothing
    elseif name !== Symbol("@kwdef") && !is_own_macro(reader.rules, owner, form.args[1])
        push!(reader.definitions, Definition(:other, owner, path, line, form, expand_macros(reader.rules, owner, form), macro_name))
        return nothing
    end
    name in reader.rules.build_macros && return nothing
    expanded = try
        Base.invokelatest(macroexpand, owner, form)
    catch exception
        push!(reader.failures, string(path, ":", line, ": ", name, ": ", first(sprint(showerror, exception), 200)))
        push!(reader.definitions, Definition(:other, owner, path, line, form, Expr(:call, UnexpandedMacro(name)), something(macro_name, name)))
        return nothing
    end
    read_form!(reader, owner, path, use_loaded_names!(reader, owner, remove_hidden_methods(remove_hints(expanded))), something(macro_name, name), line)
    return nothing
end

is_method_with_body(x) = is_short_method(x) || get_head(x) === :function && length(x.args) == 2

"""
Whether each `\$(…)` in the code `x` reads only functions, types, and constants whose value never changes, such as a number or a text. Then it gives
the same code in each run, and the code of the load is that of the program.
"""
function reads_fixed_values(owner::Module, x, is_inside = false)
    get_head(x) === :$ && return all(part -> reads_fixed_values(owner, part, true), x.args)
    x isa Expr && return x.head !== :-> && all(part -> reads_fixed_values(owner, part, is_inside), x.args)
    is_inside && x isa Symbol || return true
    Base.invokelatest(isdefined, owner, x) && Base.invokelatest(isconst, owner, x) || return false
    value = Base.invokelatest(getglobal, owner, x)
    return value isa Union{Function, Type, Module, String, Symbol} || isbits(value)
end

"The name that Julia gives to a function that a macro defines without `esc`, such as `#12#read_gesture`."
const HIDDEN_FUNCTION_NAME = r"^#\d+#.+$"

"""
The expanded form of a macro without the methods that no code can call: those of a function with a hidden name that
the rest of the form does not use. Each expansion gives such a function another name, so only the same form can name it.
"""
function remove_hidden_methods(form)
    methods = find_hidden_methods(form)
    names = Set(name for (name, _) in methods)
    used = filter(name -> count_name(form, name) > count(method -> method[1] === name, methods), names)
    hidden = Set{Any}(definition for (name, definition) in methods if !(name in used))
    remove(x) = get_head(x) in (:block, :toplevel) ? Expr(x.head, Any[remove(part) for part in x.args if !(part in hidden)]...) : x
    return isempty(hidden) ? form : remove(form)
end

"The methods of functions with a hidden name in the statements of `form`, each with this name."
function find_hidden_methods(form)
    get_head(form) in (:block, :toplevel) && return mapreduce(find_hidden_methods, vcat, form.args; init = Tuple{Symbol, Any}[])
    is_short_method(form) || get_head(form) === :function || return Tuple{Symbol, Any}[]
    callee = form.args[1]
    while get_head(callee) in (:where, :(::), :call)
        callee = callee.args[1]
    end
    return callee isa Symbol && occursin(HIDDEN_FUNCTION_NAME, string(callee)) ? Tuple{Symbol, Any}[(callee, form)] : Tuple{Symbol, Any}[]
end

"The name before the number in a name that `gensym` made, such as `table` of `##table#12`."
const HIDDEN_NAME = r"^##(.+)#(\d+)$"

"""
The expanded form of a macro with the names that the loaded module has for its hidden constants, such
as `const ##table#12 = 1`. Each expansion gives such a constant a new number. A module expands its
macros in the order of the source, so the constants of both have the same order.
"""
function use_loaded_names!(reader::DefinitionReader, owner::Module, form)
    for name in find_hidden_constants(form)
        stem = match(HIDDEN_NAME, string(name))[1]
        place = reader.hidden_counts[(owner, stem)] = get(reader.hidden_counts, (owner, stem), 0) + 1
        found = filter(!isnothing, [match(HIDDEN_NAME, string(other)) for other in names(owner; all = true)])
        numbers = sort!([parse(Int, other[2]) for other in found if other[1] == stem])
        place <= length(numbers) && (form = replace_hidden_name(form, name, Symbol("##", stem, "#", numbers[place])))
    end
    return form
end

"The hidden names of the constants that the code `form` at the top level defines, in their order."
function find_hidden_constants(form)
    get_head(form) in (:block, :toplevel) && return mapreduce(find_hidden_constants, vcat, form.args; init = Symbol[])
    name = get_head(form) === :const && get_head(form.args[1]) === :(=) ? form.args[1].args[1] : nothing
    return name isa Symbol && occursin(HIDDEN_NAME, string(name)) ? [name] : Symbol[]
end

"The code `x` with the name `new` in each place of `old`."
replace_hidden_name(x, old::Symbol, new::Symbol) = x === old ? new : x isa Expr ? Expr(x.head, Any[replace_hidden_name(part, old, new) for part in x.args]...) : x

"""
Read an enumeration as the definitions that it has in Giulia: a struct with the number of the
value, a constant for each value, the methods of `print` and `show` that
write the name of a value, and the method of `Int` that gives its number. Julia gives the numbers,
because the code does not need to write them.
A method of the program itself for `print` or `show` stays, and the enumeration gets no other one.
"""
function read_enumeration!(reader::DefinitionReader, owner::Module, path::String, form::Expr, line::Int)
    head = form.args[3]
    name = get_head(head) === :(::) ? head.args[1] : head
    type = Base.invokelatest(getglobal, owner, name)
    make!(kind, made) = push!(reader.definitions, Definition(kind, owner, path, line, form, made, Symbol("@enum")))
    make!(:struct, Expr(:struct, false, name, Expr(:block, Expr(:(::), :number, GlobalRef(Core, nameof(Base.Enums.basetype(type)))))))
    for value in Base.invokelatest(instances, type)
        make!(:constant, Expr(:const, Expr(:(=), Symbol(value), Expr(:call, name, Integer(value)))))
    end
    for action in (print, show)
        Base.invokelatest(which, action, Tuple{IO, type}).module === Base.Enums || continue
        choice = nothing
        for (place, value) in Iterators.reverse(enumerate(Base.invokelatest(instances, type)))
            question = Expr(:call, :(==), :(value.number), Integer(value))
            write_name = Expr(:block, Expr(:call, Expr(:., :Base, QuoteNode(:print)), :io, string(value)))
            choice = Expr(place == 1 ? :if : :elseif, question, write_name, (choice === nothing ? () : (choice,))...)
        end
        make!(:method, Expr(:(=), Expr(:call, Expr(:., :Base, QuoteNode(nameof(action))), :(io::IO), :(value::$name)), Expr(:block, choice, :(return nothing))))
    end
    make!(:method, Expr(:(=), Expr(:call, Expr(:., :Base, QuoteNode(:Int)), :(value::$name)), Expr(:block, :(return $Int(value.number)))))
    return nothing
end

"""
Read an enumeration of C, which the macro `@cenum` of the package CEnum makes, as a constant for each
value. The type has no definition, because the text has the type of its numbers in its place.
"""
function read_foreign_enumeration!(reader::DefinitionReader, owner::Module, path::String, form::Expr, line::Int)
    values = mapreduce(get_statements, vcat, filter(part -> !(part isa LineNumberNode), form.args[4:end]); init = Any[])
    for name in [value isa Symbol ? value : value.args[1] for value in values]
        value = Base.invokelatest(getglobal, owner, name)
        type = get_number_type(typeof(value))
        make(maker) = Expr(:const, Expr(:(=), name, Expr(:call, maker, Int(reinterpret(type, value)))))
        push!(reader.definitions, Definition(:constant, owner, path, line, make(typeof(value)), make(type), Symbol("@cenum")))
    end
    return nothing
end

is_definition(x) = get_head(x) in (:function, :struct, :abstract, :const, :macrocall, :block, :module, :primitive, :macro) || is_short_method(x) || get_head(x) === :(=)

"`const global a = 3` at the top level of a module defines the same constant as `const a = 3`, so the word `global` goes away."
remove_global_word(form::Expr) = form.head === :const && get_head(form.args[1]) === :global ? Expr(:const, only(form.args[1].args)) : form

function make_definition(reader::DefinitionReader, owner::Module, path::String, form::Expr, macro_name, line::Int)
    form = remove_global_word(form)
    kind = form.head === :function ? (length(form.args) == 1 && !is_signature(form.args[1]) ? :function_name : :method) :
           is_short_method(form) ? :method : form.head === :struct ? :struct : form.head === :abstract ? :abstract_type :
           form.head === :primitive ? :primitive_type :
           form.head === :const ? :constant : form.head === :macro ? :macro : :other
    if macro_name === nothing && kind === :method && length(form.args) == 2 && get_head(form.args[2]) === :block && form.args[2].args[1] isa LineNumberNode
        line = form.args[2].args[1].line                    # a docstring gives its own line to the definition behind it
    end
    expanded = kind === :macro ? form : expand_macros(reader.rules, owner, form)
    kind === :method && (expanded = Expr(expanded.head, name_called_function(owner, expanded.args[1]), expanded.args[2:end]...))
    return Definition(kind, owner, path, line, form, expanded, macro_name)
end

"A method with the signature `(::typeof(f))(…)` is a method of the function `f`, so its signature gets the name `f`."
function name_called_function(owner::Module, signature)
    get_head(signature) in (:where, :(::)) && signature.args[1] isa Expr && return Expr(signature.head, name_called_function(owner, signature.args[1]), signature.args[2:end]...)
    get_head(signature) === :call && get_head(signature.args[1]) === :(::) && get_head(signature.args[1].args[end]) === :call || return signature
    type = try
        Base.invokelatest(Core.eval, owner, signature.args[1].args[end])
    catch
        return signature
    end
    type isa DataType && type <: Function && Base.issingletontype(type) || return signature
    return Expr(:call, GlobalRef(parentmodule(type.instance), nameof(type.instance)), signature.args[2:end]...)
end
