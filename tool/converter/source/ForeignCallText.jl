# The text of a call of C, and of the types and the addresses that it takes.
#
# Julia converts each argument of a call of C to its type in C. Giulia takes only a value that has this type, so the
# text has the conversion. A `Ref`, an array, a text and an address of C go to C as they are.
#
# Giulia needs a constant with the name of the library. The converter makes one for each library that the program calls.

"A call of C: the name of the function, the file of its library, the types of its result and of its arguments, and the code of the arguments."
struct ForeignCall
    name::String
    library::String
    result::Any
    types::Vector{Any}
    values::Vector{Any}
end

"The libraries that each program on Linux has. A call without a library finds its function there."
const SYSTEM_LIBRARIES = ("libc.so.6", "libm.so.6")

# ── the function and its library ────────────────────────────────────────────

"The name of a function of C and the file of its library in the code `x`, such as `(:abs, \"libc.so.6\")`, or `nothing` for another form."
function read_foreign_function(owner::Module, x)
    name, library = get_head(x) === :tuple && length(x.args) == 2 ? x.args :
        get_head(x) === :. && length(x.args) == 2 ? reverse(x.args) : (x, nothing)
    name isa QuoteNode && (name = name.value)
    name isa Union{Symbol, String} || return nothing
    file = library === nothing ? find_system_library(Symbol(name)) : find_library_file(owner, library)
    return file === nothing ? nothing : (String(name), file)
end

function find_system_library(name::Symbol)
    has_function(file) = (handle = Libdl.dlopen(file; throw_error = false); handle !== nothing && Libdl.dlsym(handle, name; throw_error = false) !== nothing)
    index = findfirst(has_function, SYSTEM_LIBRARIES)
    return index === nothing ? nothing : SYSTEM_LIBRARIES[index]
end

"The file of the library that the code `x` names, without its folder, or `nothing` when Julia can not compute a text."
function find_library_file(owner::Module, x)
    path = try
        Base.invokelatest(Core.eval, owner, x)
    catch
        nothing
    end
    return path isa String ? find_versioned_file(path) : nothing
end

"""
The name of the file `path` with its main version, such as `libz.so.1` for `/folder/libz.so`. A
system has this name also without the files for a compiler of C.
"""
function find_versioned_file(path::String)
    isabspath(path) && isfile(path) || return basename(path)
    is_same(file) = occursin(r"\.so\.\d+$", file) && realpath(joinpath(dirname(path), file)) == realpath(path)
    names = filter(is_same, readdir(dirname(path)))
    return isempty(names) ? basename(path) : first(names)
end

"The constant with the name of the library `file`. It belongs to the first package of the program."
get_library_thing(rules::ProgramRules, file::String) = (first(rules.packages), Symbol("LIBRARY_", replace(file, r"[^A-Za-z0-9]" => "_")))

"A definition for each library that the code of `definitions` calls, with the place of its first call."
function make_library_definitions(rules::ProgramRules, definitions::Vector{Definition})
    found = Set{String}(); made = Definition[]
    visit(definition, x) = nothing
    function visit(definition, x::Expr)
        if x.head === :call
            parts = split_foreign_call(x.args[1], x.args[2:end])
            named = parts === nothing ? nothing : read_foreign_function(definition.owner, parts[1])
            if named !== nothing && !(named[2] in found)
                push!(found, named[2])
                owner, name = get_library_thing(rules, named[2])
                form = Expr(:const, Expr(:(=), name, named[2]))
                push!(made, Definition(:constant, owner, definition.file, definition.line, form, form, nothing))
            end
        end
        return foreach(part -> visit(definition, part), x.args)
    end
    foreach(definition -> visit(definition, definition.form), definitions)
    return made
end

# ── the parts of a call ─────────────────────────────────────────────────────

"""
The code of the function, of the type of the result, of the types of the arguments and of the arguments of
a `ccall` or an `@ccall`, or `nothing` for another call and for a form that Giulia does not have: another
way to call a function than that of C, and a variable number of arguments.
"""
function split_foreign_call(callee, arguments)
    arguments = filter(argument -> !(argument isa LineNumberNode), arguments)
    if callee === :ccall
        length(arguments) >= 3 && get_head(arguments[3]) === :tuple || return nothing
        types = arguments[3].args
        any(type -> get_head(type) === :..., types) && return nothing
        return length(types) == length(arguments) - 3 ? (arguments[1], arguments[2], types, arguments[4:end]) : nothing
    end
    callee isa LibraryMacro && callee.name === Symbol("@ccall") && !isempty(arguments) || return nothing
    # Giulia runs a call of C without a search for free memory beside it, so it needs no word about it.
    all(option -> get_head(option) === :(=) && option.args[1] === :gc_safe, arguments[1:end-1]) || return nothing
    typed = arguments[end]
    get_head(typed) === :(::) && get_head(typed.args[1]) === :call || return nothing
    values = typed.args[1].args[2:end]
    all(value -> get_head(value) === :(::) && length(value.args) == 2, values) || return nothing
    return typed.args[1].args[1], typed.args[2], map(value -> value.args[2], values), map(value -> value.args[1], values)
end

"The call of C that the code is, or `nothing` when it is another call or has a form that Giulia does not have."
function read_foreign_call(c::Conversion, callee, arguments)
    parts = split_foreign_call(callee, arguments)
    parts === nothing && return nothing
    named = read_foreign_function(c.owner, parts[1])
    named === nothing && return nothing
    result, types = compute_type(c, parts[2]), Any[compute_type(c, type) for type in parts[3]]
    result === Cvoid || is_foreign_number(result) || is_address_type(result) || return nothing
    all(type -> is_foreign_number(type) || is_address_type(type) || is_foreign_reference(type) || is_number_struct(type), types) || return nothing
    return ForeignCall(named..., result, types, parts[4])
end

# ── the types ───────────────────────────────────────────────────────────────

is_foreign_number(type) = type isa DataType && isprimitivetype(type) && (type <: Number && haskey(GIULIA_TYPES, type) || is_foreign_enumeration(type))

"Whether `type` is an enumeration of C, which the package CEnum makes. Its values are numbers in Giulia."
is_foreign_enumeration(type) = type isa DataType && isprimitivetype(type) && nameof(supertype(type)) === :Cenum

"Whether `type` is the type of an address of C."
is_address_type(type) = type isa DataType && type <: Union{Ptr, Cstring}

"Whether `type` is `Ref{T}`, which in the types of a call of C is the address of a `T`."
is_foreign_reference(type) = type isa DataType && type <: Ref && !(type <: Ptr)

"Whether a value of the struct `type` goes to C in one number: it has 4 or 8 bytes, and its fields are numbers without a sign."
is_number_struct(type) = type isa DataType && isstructtype(type) && isbitstype(type) && sizeof(type) in (4, 8) &&
    all(field -> field <: Unsigned && is_foreign_number(field), fieldtypes(type))

"""
Whether C and Giulia have the struct `type` in the same form: it can not change, and it has only numbers, addresses and such
structs. A struct of a package with declarations of C can also have a tuple of numbers ([`ForeignDeclaration.jl`](ForeignDeclaration.jl)).
"""
is_foreign_struct(names::ProgramNames, type) = type isa DataType && isstructtype(type) && isbitstype(type) && fieldcount(type) > 0 &&
    is_own_thing(names, (type.name.module, type.name.name)) &&
    all(field -> is_foreign_number(field) || is_address_type(field) || is_foreign_struct(names, field) ||
        is_number_tuple(field) && is_foreign_module(names.rules, type.name.module), fieldtypes(type))

"""
The text of the type of an address. Giulia has addresses of numbers, of addresses and of the structs of
[`is_foreign_struct`](@ref). An address of each other type has no type for its target, as `Ptr{Cvoid}`.
"""
function write_address_type!(c::Conversion, type)
    target = type === Cstring ? UInt8 : type.parameters[1]
    text = target isa TypeVar ? write_type_variable!(c, target) : is_address_type(target) ? write_address_type!(c, target) :
        is_foreign_number(target) || is_foreign_struct(c.names, target) ? write_type_value!(c, target) : "Nothing"
    return string("Ptr{", text, "}")
end

# ── the text ────────────────────────────────────────────────────────────────

function write_foreign_call!(c::Conversion, call::ForeignCall)
    place = 0
    values = write_in_order!(value -> write_foreign_argument!(c, call.types[place += 1], value), c, call.values)
    types = map(call.types) do type
        is_address_type(type) || is_foreign_reference(type) ? write_address_type!(c, type) : GIULIA_TYPES[get_number_type(type)]
    end
    library = get_library_thing(c.names.rules, call.library)
    add_need!(c, library)
    result = call.result === Cvoid ? "Cvoid" : is_address_type(call.result) ? write_address_type!(c, call.result) : GIULIA_TYPES[get_number_type(call.result)]
    parts = [string("(:", call.name, ", ", get_name(c.names, library), ")"), result, string("(", join(types, ", "), length(types) == 1 ? ",)" : ")"), values...]
    text = string("ccall(", join(parts, ", "), ")")
    call.result === Cvoid || return text
    write_line!(c, text)
    return "nothing"
end

"The type of the number with which a number, a value of an enumeration or a struct goes to C."
get_number_type(type) = is_foreign_enumeration(type) ? supertype(type).parameters[1] : isprimitivetype(type) ? type : sizeof(type) == 4 ? UInt32 : UInt64

function write_foreign_argument!(c::Conversion, type, x)
    if is_foreign_number(type)
        has_type = get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], type)
        return has_type || type === Bool ? write_value!(c, x) : string(GIULIA_TYPES[get_number_type(type)], "(", write_value!(c, x), ")")
    elseif is_number_struct(type)
        return write_struct_number!(c, type, x)
    end
    # Julia gives C a `String` with the letters of each other text (`Base.cconvert`).
    type === Cstring && find_argument_type(c, x) === AbstractString && return string("String(", write_value!(c, x), ")")
    # Giulia keeps an array in its place while C has it, so the array itself stands for the address of its values.
    text = write_value!(c, use_whole_array(c, x))
    has_own_address(c, type, find_argument_type(c, x)) || return text
    address = write_address_type!(c, type)
    call = string("convert_to_address(", address, ", ", text, ")")
    # C takes a text as it is where it needs the address of letters, so the result can be the text itself. Giulia must then know its type.
    type in (Ptr{Cchar}, Ptr{UInt8}) && return call
    # Only the run knows the method for a value with an open type, and C needs an address with an exact type.
    return string(call, "::", address)
end

"The type that the method writes for its argument `x`, or `Any` for each other code."
function find_argument_type(c::Conversion, x)
    signature = x isa Symbol && get_head(c.code) in (:function, :(=)) ? get_signature_call(c.code.args[1]) : nothing
    get_head(signature) === :call || return Any
    place = findfirst(argument -> get_head(argument) === :(::) && length(argument.args) == 2 && argument.args[1] === x, signature.args)
    type = place === nothing ? Any : compute_type(c, signature.args[place].args[2])
    return type isa Type ? type : Any
end

"The array itself for the code `pointer(array)`, and each other code as it is."
use_whole_array(c::Conversion, x) = get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], pointer) ? x.args[2] : x

"Whether the program gives a value of the type `value` an address of the type `type`, with a method of `Base.unsafe_convert`."
has_own_address(c::Conversion, type, value::Type) = type <: Ptr && has_support(c, "convert_to_address") &&
    any(method -> is_own_module(c.names.rules, method.module), methods(Base.unsafe_convert, Tuple{Type{type}, value}))

"A struct as the number that C reads from its place: the first field has the lowest bits."
function write_struct_number!(c::Conversion, type, x)
    variable = make_variable!(c)
    write_line!(c, string(c.locals[variable], " = ", write_value!(c, x)))
    number = GIULIA_TYPES[get_number_type(type)]
    parts = map(1:fieldcount(type)) do place
        part = string(number, "(", write_value!(c, Expr(:., variable, QuoteNode(fieldname(type, place)))), ")")
        return place == 1 ? part : string("(", part, " << ", 8 * Int(fieldoffset(type, place)), ")")
    end
    return length(parts) == 1 ? parts[1] : string("(", join(parts, " | "), ")")
end

"""
The arguments of `load_from_bytes` for a read of the memory of an array: the type, the array, the place of its first
value and the size of the type in bytes. The code is `unsafe_load(Ptr{T}(pointer(values, place)))`, or the same without
the type or the place. `nothing` for another address, and for a type whose size only the run knows. Giulia gives no
address of an array to a program, because an array can move.
"""
function find_array_part(c::Conversion, arguments)
    length(arguments) == 1 && get_head(arguments[1]) === :call || return nothing
    address = arguments[1]
    get_head(address.args[1]) === :curly && length(address.args) == 2 || return nothing
    type = compute_type(c, address.args[1])
    type isa DataType && type <: Ptr && isbitstype(type.parameters[1]) || return nothing
    is_address = get_head(address.args[2]) === :call && length(address.args[2].args) in 2:3 && has_meaning(c, address.args[2].args[1], pointer)
    is_address || return nothing
    target = type.parameters[1]
    return target, address.args[2].args[2], get(address.args[2].args, 3, 1), sizeof(target)
end

"""
The call of `copy_from_address!` for `unsafe_copyto!(pointer(values, place), address, count)` whose value nothing uses, or the same code. The
address is in the memory of C, and `values` is an array of the program, whose address Giulia does not give (`find_array_part`).
"""
function write_address_copy(c::Conversion, x::Expr)
    x.head === :call && length(x.args) == 4 && has_meaning(c, x.args[1], unsafe_copyto!) && has_support(c, "copy_from_address!") || return x
    target = x.args[2]
    get_head(target) === :call && length(target.args) in 2:3 && has_meaning(c, target.args[1], pointer) || return x
    return Expr(:support, "copy_from_address!", target.args[2], get(target.args, 3, 1), x.args[3:4]...)
end

"`unsafe_store!` gives no value in Giulia, and its address in Julia."
function write_memory_store!(c::Conversion, arguments)
    texts = write_values!(c, arguments)
    address = is_simple(arguments[1]) ? texts[1] : keep_value!(c, texts[1])
    write_line!(c, string("unsafe_store!(", join([address; texts[2:end]], ", "), ")"))
    return address
end

# ── a method that gives its arguments to C ──────────────────────────────────

"""
The signature of a method with a type parameter for each argument without an exact type that a call of C in its body
takes: `draw(place, size::Real) = ccall(…, place, size)` becomes `draw(place::T, size::T2) where {T, T2<:Real}`.
Both are the same method in Julia, which compiles it for each type of the argument. Giulia compiles the
first one for all types together, and C needs a value with an exact type.
"""
function name_foreign_arguments(c::Conversion, form::Expr)
    signature = form.args[1]
    call = get_signature_call(signature)
    get_head(call) === :call && length(form.args) == 2 || return signature
    given = Set{Symbol}()
    collect_foreign_names!(given, form.args[2])
    names = Symbol[]; bounds = Any[]
    arguments = map(call.args[2:end]) do argument
        is_typed = get_head(argument) === :(::) && length(argument.args) == 2
        name = is_typed ? argument.args[1] : argument
        name isa Symbol && name in given && (!is_typed || is_abstract_number(compute_type(c, argument.args[2]))) || return argument
        push!(names, find_free_name(:T, form, names))
        push!(bounds, is_typed ? Expr(:<:, names[end], argument.args[2]) : names[end])
        return Expr(:(::), name, names[end])
    end
    isempty(names) && return signature
    replace_call(x) = x === call ? Expr(:call, call.args[1], arguments...) : Expr(x.head, replace_call(x.args[1]), x.args[2:end]...)
    return Expr(:where, replace_call(signature), bounds...)
end

is_abstract_number(type) = type isa DataType && isabstracttype(type) && type <: Number

"Put the names in the arguments of each call of C in the code `x` into `found`."
function collect_foreign_names!(found::Set{Symbol}, x)
    x isa Expr || return found
    parts = x.head === :call ? split_foreign_call(x.args[1], x.args[2:end]) : nothing
    parts === nothing || foreach(value -> union!(found, find_names(value)), parts[4])
    foreach(part -> collect_foreign_names!(found, part), x.args)
    return found
end

"The text of a call that can have an effect outside of the program. In the library of Giulia, the functions for the environment, the process, other programs and connections call C, and `errormonitor` writes a message when its task fails. A `Timer` with a function calls it. A `BufferStream` is a pipe of the system. `run_code` opens the file of the program at its first run."
const OUTSIDE_CALLS = r"\b(?:ccall|unsafe_store!|load_from_bytes|open|getpid|uuid4|read_random_bytes|homedir|expanduser|username|strerror|which|isexecutable|withenv|run|pipeline|errormonitor|Timer|BufferStream|FolderMonitor|connect|listen|listenany|accept|getaddrinfo|getalladdrinfo|count_processors|find_program_directory|run_code|evaluate_in_module|run_expression)\(|\bENV\b"

"""
The tests of the program that can reach one of the `OUTSIDE_CALLS`: a call of C, a write to its memory, a file that a call of `open`
opens, the environment, another program, a connection or a task with `errormonitor`. A test in Giulia must say that it has such an effect. A call counts for each method with the count of its values, because the converter does not know the types.
"""
function find_foreign_tests(names::ProgramNames, converted::Vector{ConvertedDefinition})
    starts = findall(definition -> definition.thing !== nothing && is_accepted(definition) && occursin(OUTSIDE_CALLS, definition.text), converted)
    counts = find_callers(converted, list_users(converted), starts)
    return [thing for thing in keys(names.tests) if haskey(counts, thing)]
end

"""
The accepted definitions that have each [`Need`](@ref), by their places in `converted`. A definition of `later_things` counts as accepted,
because its text comes after this search.
"""
function list_users(converted::Vector{ConvertedDefinition}; later_things = ())
    users = Dict{Need, Vector{Int}}()
    for (place, definition) in enumerate(converted)
        definition.thing !== nothing && (is_accepted(definition) || definition.thing in later_things) || continue
        foreach(need -> push!(get!(Vector{Int}, users, need), place), definition.needs)
    end
    return users
end

"""
The things of the definitions at the places `starts` of `converted`, and of those that can call one of them, with the counts of the values that these
methods take. `users` is the table of [`list_users`](@ref).
"""
function find_callers(converted::Vector{ConvertedDefinition}, users::Dict{Need, Vector{Int}}, starts)
    counts = Dict{Thing, Set{Int}}(); waiting = collect(Int, starts); is_done = falses(length(converted))
    while !isempty(waiting)
        place = pop!(waiting)
        is_done[place] && continue
        is_done[place] = true
        definition = converted[place]
        haskey(counts, definition.thing) || append!(waiting, get(users, Need(definition.thing, -1), ()))
        found = get!(Set{Int}, counts, definition.thing)
        for count in definition.counts
            count in found && continue
            push!(found, count)
            append!(waiting, get(users, Need(definition.thing, count), ()))
        end
    end
    return counts
end
