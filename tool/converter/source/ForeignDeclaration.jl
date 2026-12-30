# Takes the declarations of C that a program uses, and gives each struct of C the form that Giulia has for it.
#
# A package with the declarations of a library of C has thousands of definitions, and a program names a few of them.
#
# Giulia gives C a struct only when each field is a number, an address or such a struct. A struct of C can also have
# an array, which is a tuple in Julia, and a union, which has only bytes in Julia and a `getproperty` for its parts:
#
#     struct Message                              struct Message
#         kind::Cint                                  kind::Int32
#         letters::NTuple{2, UInt8}                   letters_1::UInt8
#     end                                             letters_2::UInt8
#                                                 end
#
#     struct Event                                struct Event
#         data::NTuple{16, UInt8}                     data_1::UInt64
#     end                                             data_2::UInt64
#                                                 end
#
# The memory is the same. A method of `getproperty` gives `message.letters` and `event.message` their values again.

is_foreign_module(rules::ProgramRules, owner::Module) = any(((package, _),) -> package === find_root_module(owner), rules.foreign_packages)

"The definitions of the packages with declarations of C."
function read_foreign_definitions(rules::ProgramRules)
    found = Definition[]
    for (package, entry) in rules.foreign_packages
        append!(found, read_program_definitions(ProgramRules(rules.name, dirname(entry), [package], [entry], rules.area_of)).definitions)
    end
    return found
end

"""
The declarations of C that the code of `definitions` names, and those that these name themselves. The second value has
the names of the parts that a `getproperty` reads.
"""
function take_used_declarations(rules::ProgramRules, definitions::Vector{Definition})
    taken = Definition[]; part_names = Set{Symbol}()
    isempty(rules.foreign_packages) && return taken, part_names
    by_name = Dict{Symbol, Vector{Definition}}()
    for definition in read_foreign_definitions(rules)
        name = find_declared_name(definition)
        name === nothing || push!(get!(by_name, name, Definition[]), definition)
    end
    read_names = Set{Symbol}(); seen = Set{Symbol}(); waiting = Set{Symbol}()
    collect!(definition) = collect_declared_names!(waiting, rules, definition.owner, definition.form)
    for definition in definitions
        collect_read_names!(read_names, definition.form)
        collect!(definition)
    end
    while !isempty(waiting)
        name = pop!(waiting)
        name in seen && continue
        push!(seen, name)
        for definition in get(by_name, name, ()), made in make_foreign_forms(definition, read_names, part_names)
            push!(taken, made)
            collect!(made)
        end
    end
    return sort!(taken; by = definition -> (definition.file, definition.line), alg = MergeSort), part_names
end

"The name of the struct, the constant or the function that a declaration of C makes, or `nothing` for each other form."
function find_declared_name(definition::Definition)
    definition.kind === :constant && return find_constant_name(definition.form)
    definition.kind === :struct && return definition.form.args[2] isa Symbol ? definition.form.args[2] : nothing
    definition.kind === :method || return nothing
    call = get_signature_call(definition.form.args[1])
    return get_head(call) === :call && call.args[1] isa Symbol ? call.args[1] : nothing
end

"Put the name of each declaration of C that the code `x` in the module `owner` names into `found`."
function collect_declared_names!(found::Set{Symbol}, rules::ProgramRules, owner::Module, x)
    if x isa Symbol
        Base.invokelatest(isdefined, owner, x) && is_foreign_module(rules, something(Base.binding_module(owner, x), owner)) && push!(found, x)
    elseif x isa GlobalRef
        collect_declared_names!(found, rules, x.mod, x.name)
    elseif x isa Type
        plain = Base.unwrap_unionall(x)
        plain isa Union && return foreach(part -> collect_declared_names!(found, rules, owner, part), Base.uniontypes(plain))
        plain isa DataType || return nothing
        is_foreign_module(rules, plain.name.module) && push!(found, plain.name.name)
        foreach(part -> collect_declared_names!(found, rules, owner, part), filter(part -> part isa Type, collect(plain.parameters)))
    elseif x isa Expr
        # A name behind a dot, such as `Package.make_window`.
        holder = x.head === :. && length(x.args) == 2 && x.args[2] isa QuoteNode ? find_holder(owner, x.args[1]) : nothing
        holder === nothing || return collect_declared_names!(found, rules, holder, x.args[2].value)
        foreach(part -> collect_declared_names!(found, rules, owner, part), x.args)
    end
    return nothing
end

"The module that the code `x` in the module `owner` names, or `nothing`."
function find_holder(owner::Module, x)
    x isa Module && return x
    get_head(x) === :. && x.args[2] isa QuoteNode && (owner = find_holder(owner, x.args[1]); x = x.args[2].value)
    owner isa Module && x isa Symbol && Base.invokelatest(isdefined, owner, x) || return nothing
    value = Base.invokelatest(getglobal, owner, x)
    return value isa Module ? value : nothing
end

"Put the name of each field that the code `x` reads into `found`."
function collect_read_names!(found::Set{Symbol}, x)
    x isa Expr || return nothing
    x.head === :. && length(x.args) == 2 && x.args[2] isa QuoteNode && x.args[2].value isa Symbol && push!(found, x.args[2].value)
    return foreach(part -> collect_read_names!(found, part), x.args)
end

# ── the form of a struct ────────────────────────────────────────────────────

is_number_tuple(type) = type isa DataType && type <: Tuple && isconcretetype(type) && fieldcount(type) > 0 && all(is_foreign_number, fieldtypes(type))

"The definitions of a declaration of C in a form that Giulia has. Only a struct with a tuple gets another form, and a function gets the type of its result."
function make_foreign_forms(definition::Definition, read_names::Set{Symbol}, part_names::Set{Symbol})
    definition.kind === :method && return make_function_forms(definition)
    definition.kind === :struct || return [definition]
    type = Base.invokelatest(getglobal, definition.owner, definition.form.args[2])
    isbitstype(type) && any(is_number_tuple, fieldtypes(type)) || return [definition]
    make(kind, form) = Definition(kind, definition.owner, definition.file, definition.line, definition.written, form, definition.macro_name)
    if is_foreign_union(type)
        stem = fieldname(type, 1)
        words = [Expr(:(::), Symbol(stem, "_", place), UInt64) for place in 1:sizeof(type) ÷ 8]
        parts = [name => find_union_part(type, name) for name in sort!(collect(read_names))]
        filter!(((_, part),) -> part !== nothing, parts)
        union!(part_names, first.(parts))
        values = [name => make_part_code(stem, part...) for (name, part) in parts]
        return [make(:struct, make_struct_form(type, words)); isempty(values) ? Definition[] : make(:method, make_reader_form(type, values))]
    end
    fields = reduce(vcat, [make_field_forms(type, name) for name in fieldnames(type)])
    tuples = [name for name in fieldnames(type) if is_number_tuple(fieldtype(type, name))]
    read_tuples = filter(in(read_names), tuples)
    union!(part_names, read_tuples)
    values = [name => Expr(:tuple, [make_field_read(field.args[1]) for field in make_field_forms(type, name)]...) for name in read_tuples]
    return [make(:struct, make_struct_form(type, fields)); make(:method, make_constructor_form(type, tuples));
        isempty(values) ? Definition[] : make(:method, make_reader_form(type, values))]
end

"""
The method of a declaration of a function of C, with the type of its result: `open_file(name, mode) = ccall(…)` becomes
`open_file(name, mode)::Ptr{File} = ccall(…)`. Giulia then knows this type also for a call with arguments of an open type.

A function that takes the address of letters gets a second method, `open_file(name::String, mode)`. C needs a value with an
exact type. When only the run knows that a value is a text, the call selects this method. A function that takes the address of a value
without known parts, such as a file, gets a method for the same reason: `write_file(text::String, file::Ptr{Cvoid})` or `close_file(file::Ptr{Cvoid})`.
"""
function make_function_forms(definition::Definition)
    call = definition.form.args[1]
    get_head(call) === :call && length(definition.form.args) == 2 || return [definition]
    result = find_result_type(definition.owner, definition.form.args[2])
    types = Dict{Symbol, Any}()
    collect_argument_types!(types, definition.owner, definition.form)
    texts = Dict{Symbol, Any}(name => String for (name, type) in types if type in (Cstring, Ptr{Cchar}, Ptr{UInt8}))
    addresses = Dict{Symbol, Any}(name => Ptr{Cvoid} for (name, type) in types if is_closed_address(type))
    lists = [call.args[2:end]]
    for exact in (texts, isempty(addresses) ? Dict{Symbol, Any}() : merge(texts, addresses))
        isempty(exact) || push!(lists, [argument isa Symbol && haskey(exact, argument) ? Expr(:(::), argument, exact[argument]) : argument for argument in call.args[2:end]])
    end
    return map(unique(lists)) do arguments
        signature = Expr(:call, call.args[1], arguments...)
        form = Expr(definition.form.head, result === nothing ? signature : Expr(:(::), signature, result), definition.form.args[2:end]...)
        Definition(:method, definition.owner, definition.file, definition.line, definition.written, form, definition.macro_name)
    end
end

"Whether `type` is the address of a value whose parts the declarations do not name: `Ptr{Cvoid}`, or the address of a struct without fields."
is_closed_address(type) = type isa DataType && type <: Ptr && (target = type.parameters[1]; target === Cvoid || target isa DataType && isstructtype(target) && fieldcount(target) == 0)

"The type of the result of a function whose last line is a call of C, or `nothing` for another function and for a call without a result."
function find_result_type(owner::Module, body)
    while get_head(body) in (:block, :return)
        lines = filter(line -> !(line isa LineNumberNode), body.args)
        isempty(lines) && return nothing
        body = last(lines)
    end
    parts = get_head(body) === :call ? split_foreign_call(body.args[1], body.args[2:end]) : nothing
    type = parts === nothing ? Cvoid : Core.eval(owner, parts[2])
    return type === Cvoid ? nothing : type
end

"Put each name that a call of C in the code `x` takes as an argument into `found`, with the type that C has there."
function collect_argument_types!(found::Dict{Symbol, Any}, owner::Module, x)
    x isa Expr || return nothing
    parts = x.head === :call ? split_foreign_call(x.args[1], x.args[2:end]) : nothing
    if parts !== nothing
        foreach((type, value) -> value isa Symbol && (found[value] = Core.eval(owner, type)), parts[3], parts[4])
    end
    foreach(part -> collect_argument_types!(found, owner, part), x.args)
    return nothing
end

make_struct_form(type::DataType, fields) = Expr(:struct, false, nameof(type), Expr(:block, fields...))

"The fields that stand for one field of a struct of C: one for each value of a tuple."
function make_field_forms(type::DataType, name::Symbol)
    field = fieldtype(type, name)
    is_number_tuple(field) || return [Expr(:(::), name, field)]
    return [Expr(:(::), Symbol(name, "_", place), part) for (place, part) in enumerate(fieldtypes(field))]
end

make_field_read(name::Symbol) = Expr(:call, GlobalRef(Core, :getfield), :value, QuoteNode(name))

"A constructor that takes a tuple for each field that has one in C."
function make_constructor_form(type::DataType, tuples)
    arguments = [name in tuples ? Expr(:(::), name, Tuple) : name for name in fieldnames(type)]
    values = reduce(vcat, [name in tuples ? [Expr(:ref, name, place) for place in 1:fieldcount(fieldtype(type, name))] : Any[name] for name in fieldnames(type)])
    return Expr(:function, Expr(:call, nameof(type), arguments...), Expr(:block, Expr(:return, Expr(:call, nameof(type), values...))))
end

"A method of `getproperty` that computes the values of `values`, and reads each other field."
function make_reader_form(type::DataType, values)
    signature = Expr(:(::), Expr(:call, GlobalRef(Base, :getproperty), Expr(:(::), :value, nameof(type)), Expr(:(::), :name, Symbol)), Any)
    lines = [Expr(:if, Expr(:call, :(===), :name, QuoteNode(name)), Expr(:block, has_no_address(code) ? NO_ADDRESS : Expr(:return, code))) for (name, code) in values]
    return Expr(:function, signature, Expr(:block, lines..., Expr(:return, Expr(:call, GlobalRef(Core, :getfield), :value, :name))))
end

# ── a union ─────────────────────────────────────────────────────────────────

"""
Whether a struct is a union of C, as the package Clang writes it: it has only bytes, and an address of it has a method
of `getproperty` that gives the address of each part. The bytes must fill numbers of 64 bits.
"""
is_foreign_union(type::DataType) = fieldcount(type) == 1 && fieldtype(type, 1) <: Tuple{Vararg{UInt8}} && sizeof(type) % 8 == 0 &&
    parentmodule(type) === Base.invokelatest(which, getproperty, Tuple{Ptr{type}, Symbol}).module

"The type of the part `name` of a union, and its place in the bytes, or `nothing` when the union has no such part."
function find_union_part(type::DataType, name::Symbol)
    address = try
        Base.invokelatest(getproperty, Ptr{type}(C_NULL), name)
    catch
        return nothing
    end
    return address isa Ptr ? (eltype(address), Int(UInt(address))) : nothing
end

"The code for a part of a union with an address. It stops the run, so nothing makes a value with it."
const NO_ADDRESS = Expr(:call, GlobalRef(Base, :error), "Giulia makes no address from a number")

has_no_address(code) = code === NO_ADDRESS || code isa Expr && any(has_no_address, code.args)

"The code that makes a value of the type `type` from the numbers of a union, from the byte `place` on. Their fields have the names `<stem>_1` and so on."
function make_part_code(stem::Symbol, type::DataType, place::Int)
    is_address_type(type) && return NO_ADDRESS
    is_foreign_number(type) && return make_number_code(stem, get_number_type(type), place)
    parts = [make_part_code(stem, fieldtype(type, index), place + Int(fieldoffset(type, index))) for index in 1:fieldcount(type)]
    return type <: Tuple ? Expr(:tuple, parts...) : Expr(:call, GlobalRef(parentmodule(type), nameof(type)), parts...)
end

"The code of one number in a union. The first byte has the lowest bits."
function make_number_code(stem::Symbol, type::DataType, place::Int)
    word = make_field_read(Symbol(stem, "_", place ÷ 8 + 1)); size = 8 * sizeof(type)
    size == 64 && return type === UInt64 ? word : Expr(:call, GlobalRef(Base, :reinterpret), type, word)
    most = 1 << size - 1
    bits = Expr(:call, :&, place % 8 == 0 ? word : Expr(:call, :(>>>), word, 8 * (place % 8)), most)
    type <: AbstractFloat && return Expr(:call, GlobalRef(Base, :reinterpret), type, Expr(:call, UInt32, bits))
    type <: Unsigned && return Expr(:call, type, bits)
    # A number with a sign: the upper half of the bits has the numbers below zero.
    half = 1 << (size - 1)
    return Expr(:call, type, Expr(:call, :-, Expr(:call, :&, Expr(:call, :+, Expr(:call, Int, bits), half), most), half))
end
