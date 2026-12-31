# The types with a part that only the run knows, such as `CellVector{eltype(input)}(rule)`.
#
# Giulia takes a type parameter in the braces of a struct, and no code that computes a type. So the converter adds a
# small method for each such struct. It gets the type as a parameter:
#
#     function make_CellVector_value(::Type{T1}, value_1) where {T1}
#         return CellVector{T1}(value_1)
#     end
#
# The code calls `make_CellVector_value(eltype(input), rule)` then. A type that is a value itself, such as `File{typeof(format)}`,
# has the method `get_File_type(::Type{T1})`, which returns `File{T1}`. The Julia program does not have these methods.

"The module that has the functions of the added methods. Julia gets each function without a method, so that its name has a meaning."
module OpenTypeModule end

"The structs of the functions in `OpenTypeModule`. Two structs with one name in two modules have two functions."
const OPEN_TYPE_STRUCTS = Dict{Symbol, Any}()

"The function that makes a value of a struct from the types in its braces, or that gives its type when `is_call` is false."
function find_open_type_function(type, is_call::Bool)
    place = Base.unwrap_unionall(type).name
    name = is_call ? Symbol("make_", place.name, "_value") : Symbol("get_", place.name, "_type")
    get!(OPEN_TYPE_STRUCTS, name, place.wrapper) === place.wrapper || (name = Symbol(name, "_", nameof(place.module)))
    Base.invokelatest(isdefined, OpenTypeModule, name) || Core.eval(OpenTypeModule, Expr(:function, name))
    return GlobalRef(OpenTypeModule, name)
end

"The struct in front of the braces of `x` when a part of the braces can be open, or `nothing`. `Val` and the types of the language have other forms."
function find_braced_struct(c::Conversion, x)
    get_head(x) === :curly && length(x.args) > 1 || return nothing
    any(part -> part isa Symbol || get_head(part) in (:call, :if), x.args[2:end]) || return nothing
    meaning = find_global(c, x.args[1])
    meaning !== nothing && meaning.kind === :type && meaning.value isa UnionAll && meaning.value !== Val || return nothing
    plain = Base.unwrap_unionall(meaning.value)
    is_struct = plain isa DataType && !isabstracttype(plain) && !(plain <: Union{Tuple, NamedTuple, Type, Array, Ref, Ptr}) && length(x.args) - 1 <= length(plain.parameters)
    return is_struct ? meaning.value : nothing
end

"Whether only the run knows the part `x` of a type: a variable, or a call that Julia can not compute without the variables."
is_open_part(c::Conversion, x) = x isa Symbol ? haskey(c.locals, x) : get_head(x) in (:call, :if) && (mentions_name(x, keys(c.locals)) || compute_type(c, x) === nothing)

"The call of the added function for a type with an open part, or `nothing`. `arguments` are the values of the constructor, or `nothing` for the type itself."
function make_open_type_call(c::Conversion, x, arguments)
    type = find_braced_struct(c, x)
    type === nothing && return nothing
    is_plain(argument) = !(get_head(argument) in (:parameters, :kw, :...))
    any(part -> is_open_part(c, part), x.args[2:end]) && (arguments === nothing || all(is_plain, arguments)) || return nothing
    return Expr(:call, find_open_type_function(type, arguments !== nothing), x.args[2:end]..., something(arguments, ())...)
end

"""
The added methods for a struct with `part_count` types in its braces. `value_count` is the count of the values of the constructor, or `nothing` for the type itself.
A constructor with a limit for one of the types has a second method, which throws a `TypeError` for another type, as Julia does.
"""
function make_open_type_method(definition::Definition, type, part_count::Int, value_count::Union{Int, Nothing})
    plain = Base.unwrap_unionall(type)
    names = [Symbol("T", place) for place in 1:part_count]
    values = Any[Symbol("value_", place) for place in 1:something(value_count, 0)]
    limits = Any[variable.ub === Any || Base.has_free_typevars(variable.ub) ? name : Expr(:<:, name, variable.ub) for (name, variable) in zip(names, plain.parameters)]
    filled = Expr(:curly, GlobalRef(plain.name.module, plain.name.name), names...)
    call = Expr(:call, find_open_type_function(type, value_count !== nothing), (Expr(:(::), Expr(:curly, :Type, name)) for name in names)..., values...)
    make_method(head, body) = (form = Expr(:function, head, Expr(:block, body)); Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED))
    added = [make_method(Expr(:where, call, limits...), Expr(:return, value_count === nothing ? filled : Expr(:call, filled, values...)))]
    if value_count !== nothing && limits != names
        # The support function throws, and the `error` around it ends the path for Giulia.
        refusal = Expr(:call, GlobalRef(Base, :error), Expr(:call, GlobalRef(Base, :string), Expr(:support, "throw_type_error")))
        push!(added, make_method(Expr(:where, Expr(:(::), call, filled.args[1]), names...), refusal))
    end
    return added
end

"""
The added methods for all types with an open part in the methods of the program. The scan does not know the variables of a method,
so it also finds a type with a type parameter of the method, unless the method has a `where` with this name.
"""
function make_open_type_methods(names::ProgramNames, definitions::Vector{Definition})
    made, seen = Definition[], Set{Any}()
    for definition in definitions
        definition.kind === :method || continue
        parameters = Set{Symbol}()
        c = Conversion(names, definition.owner; code = definition.form)
        is_open(x) = x isa Symbol ? !(x in parameters) && find_meaning(names, definition.owner, x).kind === :unknown : get_head(x) in (:call, :if)
        function visit(x, is_called::Bool)
            x isa Expr || return nothing
            x.head === :quote && return nothing
            x.head === :where && union!(parameters, (find_names_of_bound(bound) for bound in x.args[2:end]))
            called = x.head === :call ? x.args[1] : nothing
            type = is_called ? nothing : find_braced_struct(c, called === nothing ? x : called)
            if type !== nothing
                braces = (called === nothing ? x : called).args[2:end]
                key = (type, length(braces), called === nothing ? nothing : length(x.args) - 1)
                any(is_open, braces) && !(key in seen) && (push!(seen, key); append!(made, make_open_type_method(definition, key...)))
            end
            foreach(part -> visit(part, part === called), x.args)
        end
        visit(definition.form, false)
    end
    return made
end

"""
The added methods `eltype(value::X) = eltype(typeof(value))`, one for each method `eltype(::Type{<:X})` of the program. Julia has such a method
for each value, and Giulia gives `Any` for the value of a struct.
"""
function make_item_type_methods(names::ProgramNames, definitions::Vector{Definition})
    made = Definition[]
    for definition in definitions
        definition.kind === :method && find_defined_thing(names, definition) == (Base, :eltype) || continue
        argument = last(get_signature_call(definition.form.args[1]).args)
        type = get_head(argument) === :(::) ? argument.args[end] : nothing
        get_head(type) === :curly && type.args[1] === :Type || continue
        owner = get_head(type.args[2]) === :<: ? type.args[2].args[end] : type.args[2]
        owner = get_head(owner) === :curly ? owner.args[1] : owner
        call = Expr(:call, GlobalRef(Base, :eltype), Expr(:(::), :value, owner))
        body = Expr(:call, GlobalRef(Base, :eltype), Expr(:call, GlobalRef(Core, :typeof), :value))
        form = Expr(:function, call, Expr(:block, Expr(:return, body)))
        push!(made, Definition(:method, definition.owner, definition.file, definition.line, form, form, ADDED))
    end
    return made
end

"The name of a type parameter such as `T` or `T <: Item`."
find_names_of_bound(bound) = (name = split_bound(bound)[1]; name isa Symbol ? name : Symbol(""))

"Whether the code `x` is `Type` or `Type{T}`, which an argument has when each of its values is a type."
names_type_of_types(x) = x === :Type || get_head(x) === :curly && x.args[1] === :Type

"Whether the code `x` is the name of a type of the program."
is_own_type_name(c::Conversion, x) = (x isa Union{Symbol, GlobalRef} || get_head(x) === :.) && (meaning = find_global(c, x)) !== nothing &&
    meaning.kind in (:type, :type_value) && is_own_thing(c.names, meaning.thing)

"""
Find the arguments, the keywords and the fields that get a type of the program as their value, such as `open_file` in
`make_tree(; open_file = OpenFileOperation)`. A call `tree.open_file(name)` can be a call of a type then, which Giulia does not
have. The names of the arguments of a function come from the places of the types in its calls.
"""
function collect_type_value_names!(names::ProgramNames, definitions::Vector{Definition})
    places = Dict{Symbol, Set{Int}}()
    get_argument_name(x) = x isa Symbol ? x : get_head(x) === :kw ? get_argument_name(x.args[1]) :
        get_head(x) === :(::) && length(x.args) == 2 && x.args[1] isa Symbol && !names_type_of_types(x.args[2]) ? x.args[1] : nothing
    add!(name) = name === nothing || push!(names.type_value_names, name)
    function visit(c, x)
        x isa Expr || return nothing
        x.head === :kw && is_own_type_name(c, x.args[2]) && add!(get_argument_name(x.args[1]))
        if x.head === :call && x.args[1] isa Union{Symbol, GlobalRef}
            name = x.args[1] isa Symbol ? x.args[1] : x.args[1].name
            for (place, value) in enumerate(filter(value -> !(get_head(value) in (:parameters, :kw)), x.args[2:end]))
                is_own_type_name(c, value) && push!(get!(() -> Set{Int}(), places, name), place)
            end
        end
        foreach(part -> visit(c, part), x.args)
    end
    methods_of_program = filter(definition -> definition.kind === :method, definitions)
    foreach(definition -> visit(Conversion(names, definition.owner), definition.form), methods_of_program)
    for definition in methods_of_program
        call = get_signature_call(definition.form.args[1])
        get_head(call) === :call && call.args[1] isa Union{Symbol, GlobalRef} || continue
        arguments = filter(value -> get_head(value) !== :parameters, call.args[2:end])
        for place in get(places, call.args[1] isa Symbol ? call.args[1] : call.args[1].name, ())
            place <= length(arguments) && add!(get_argument_name(arguments[place]))
        end
    end
    return nothing
end

"Whether the code gives the variable `callee` the type `Type`, as in an argument `type::Type{<:Box}`."
is_type_argument(c::Conversion, callee) = has_part(x -> get_head(x) === :(::) && length(x.args) == 2 && x.args[1] === callee && names_type_of_types(x.args[2]), c.code)

"Whether the value of the code `x` is always a function: the name of one, a closure, an `if` with such values, or a variable with only such ones."
function gives_function(c::Conversion, x, seen::Vector{Symbol} = Symbol[])
    is_closure(x) && return true
    head = get_head(x)
    head === :block && return any(part -> !(part isa LineNumberNode), x.args) && gives_function(c, last(x.args), seen)
    head in (:if, :elseif) && return length(x.args) == 3 && all(part -> gives_function(c, part, seen), x.args[2:3])
    x isa Symbol && haskey(c.locals, x) && return !(x in seen) && holds_function(c, x, [seen; x])
    x isa Union{Symbol, GlobalRef} || head === :. || return false
    meaning = find_global(c, x)
    return meaning !== nothing && meaning.kind === :function
end

"""
The code of each value that the variable `name` gets, or `nothing` when it can have another value: an argument, a variable of a loop or
of a `catch`, or a part of a tuple. So the method gives the variable a value only with `name = value`.
"""
function find_variable_values(c::Conversion, name::Symbol)
    values = Any[]
    names_variable(target) = target === name || get_head(target) === :(::) && target.args[1] === name
    # Whether each place in `x` that gives the variable a value has the form `name = value`.
    function is_plain(x)
        x isa Expr && !(x.head in (:quote, :inert)) || return true
        (is_closure(x) || is_local_function(x)) && name in find_argument_names(x.args[1]) && return false
        x.head === :try && x.args[2] === name && return false
        x.head === :(=) && names_variable(x.args[1]) && push!(values, x.args[2])
        x.head === :(=) && get_head(x.args[1]) === :tuple && mentions_name(x.args[1], (name,)) && return false
        return all(is_plain, x.args)
    end
    get_head(c.code) in (:function, :(=)) && length(c.code.args) == 2 && is_signature(c.code.args[1]) || return nothing
    name in find_argument_names(c.code.args[1]) && return nothing
    return is_plain(c.code.args[2]) && !isempty(values) ? values : nothing
end

"Whether the variable `name` holds a function at each place. An argument and a variable of a loop can hold each value."
function holds_function(c::Conversion, name::Symbol, seen::Vector{Symbol} = [name])
    values = find_variable_values(c, name)
    return values !== nothing && all(value -> gives_function(c, value, seen), values)
end

"""
Whether the value `callee` of a call can be a type and also a function: a variable or a field with a name of `type_value_names`. An argument
`type::Type` is always a type. A function that the method defines itself is never one, and neither is a variable that holds only functions.
"""
function can_be_type(c::Conversion, callee)
    is_type_argument(c, callee) && return false
    callee isa Symbol && holds_function(c, callee) && return false
    has_part(x -> is_local_function(x) && get_signature_call(x.args[1]).args[1] === callee, c.code) && return false
    name = get_head(callee) === :. && length(callee.args) == 2 && callee.args[2] isa QuoteNode ? callee.args[2].value : callee
    return name isa Symbol && name in c.names.type_value_names && (callee !== name || haskey(c.locals, name))
end

"The call of the constructor function of the rules that makes a value of the type `callee` from the `arguments` of its constructor."
function make_list_constructor_call(constructor::ListConstructor, callee, arguments)
    is_list = length(arguments) == 1 && get_head(arguments[1]) === :...
    items = is_list ? arguments[1].args[1] : nothing
    list = !is_list ? Expr(:ref, GlobalRef(Core, :Any), arguments...) : Expr(:typed_comprehension, GlobalRef(Core, :Any), get_head(items) === :generator ? items :
        (item = find_free_name(:item, items, ()); Expr(:generator, item, Expr(:(=), item, items))))
    return Expr(:call, GlobalRef(constructor.owner, constructor.name), callee, list)
end

"""
The call of the type parameter `name`. Giulia takes `T()` only when it knows `T` before the run. A type below the supertype of the
constructor function of the rules also makes its value with this function, and then a method that the run selects can make the value. The
code tests the type when the limit of the type parameter lets it be another type too.
"""
function write_type_parameter_call!(c::Conversion, name::Symbol, arguments)
    constructor = c.names.rules.list_constructor
    limit = c.type_variables[name].ub
    is_direct = constructor === nothing || Base.has_free_typevars(limit) || typeintersect(limit, constructor.supertype) === Union{} ||
        any(argument -> get_head(argument) in (:parameters, :kw), arguments)
    direct = Expr(:parameter_call, name, arguments...)
    is_direct && return write_value!(c, direct)
    made = make_list_constructor_call(constructor, name, arguments)
    limit <: constructor.supertype && return write_value!(c, made)
    return write_value!(c, Expr(:if, Expr(:<:, name, constructor.supertype), made, direct))
end

"""
The call of a value that can be a type. The run tests this: a type makes its value with the constructor function of the rules, and each
other value is called.
"""
function write_call_of_type_or_function!(c::Conversion, callee, arguments)
    constructor = c.names.rules.list_constructor
    value = callee
    if !(callee isa Symbol)
        value = make_variable!(c)
        write_line!(c, string(c.locals[value], " = ", write_value!(c, callee)))
    end
    made = Expr(:call, GlobalRef(constructor.owner, constructor.name), value, Expr(:ref, GlobalRef(Core, :Any), arguments...))
    return write_value!(c, Expr(:if, Expr(:call, GlobalRef(Core, :isa), value, GlobalRef(Core, :Type)), made, Expr(:value_call, value, arguments...)))
end

"""
The code of a call with keywords of a type that only the run knows, or `nothing` for another call. The constructor function with names of the
rules ([`NameConstructor.jl`](NameConstructor.jl)) makes the value from a list and a dictionary. When the value can also be a function, the run
tests this, and a function gets the call as it is.
"""
function find_named_type_call(c::Conversion, callee, arguments)
    constructor = c.names.rules.name_constructor
    is_named(argument) = get_head(argument) in (:parameters, :kw)
    constructor !== nothing && any(is_named, arguments) && has_support(c, "take_made_value") || return nothing
    is_type = find_given_structs(c, callee, constructor) !== nothing || callee isa Symbol && is_type_argument(c, callee)
    is_type || callee isa Symbol && can_be_type(c, callee) || return nothing
    add_given_structs!(c, callee, constructor)
    words = Any[word for argument in filter(is_named, arguments) for word in (argument.head === :kw ? (argument,) : argument.args)]
    parts = Any[get_head(word) === :... ? Expr(:..., convert_named_values(c, word.args[1]; is_needed = true)) : word for word in words]
    names = Expr(:support, "list_named_values", Expr(:tuple, Expr(:parameters, parts...)))
    list = Expr(:ref, GlobalRef(Core, :Any), filter(!is_named, arguments)...)
    made = Expr(:support, "take_made_value", Expr(:call, GlobalRef(constructor.owner, constructor.name), callee, list, names))
    is_type && return made
    return Expr(:if, Expr(:call, GlobalRef(Core, :isa), callee, GlobalRef(Core, :Type)), made, Expr(:value_call, callee, Expr(:parameters, parts...), filter(!is_named, arguments)...))
end

"""
The code of a tuple with names from the list `x` behind a `;`. The keywords `options...` of the method are one already. A message of Giulia
says when the list has another type. For an argument without a type, only the run knows it, so this argument always goes through the support function.
So do the pairs of an argument `fields...`, which are a tuple, and the pairs of a rule, such as `(name => value for (name, value) in options)`.
"""
function convert_named_values(c::Conversion, x; is_needed::Bool = :named_values in c.forms)
    x = name_empty_tuples(x)
    signature = get_head(c.code) in (:function, :(=)) ? get_signature_call(c.code.args[1]) : nothing
    arguments = get_head(signature) === :call ? signature.args[2:end] : Any[]
    keywords = Any[part for argument in arguments if get_head(argument) === :parameters for part in argument.args]
    is_open = Expr(:..., x) in arguments || any(argument -> (get_head(argument) === :kw ? argument.args[1] : argument) === x, [arguments; keywords])
    is_own_list = Expr(:..., x) in keywords
    is_rule = get_head(x) in (:generator, :comprehension, :typed_comprehension)
    return (is_needed || is_open || is_rule) && !is_own_list && has_support(c, "make_named_values") ? Expr(:support, "make_named_values", x) : x
end

"""
Whether the variable `x` gets its value from `Base.unwrap_unionall` or from `supertype`. In Julia, this value is a `DataType` for each type
that is no union. In Giulia, it is a type without its braces, which can be a `UnionAll`.
"""
is_unwrapped_type(c::Conversion, x) = x isa Symbol && has_part(c.code) do part
    get_head(part) === :(=) && part.args[1] === x && get_head(part.args[2]) === :call && any(value -> has_meaning(c, part.args[2].args[1], value), (Base.unwrap_unionall, supertype))
end

"""
Whether `x` is a type that only the run knows and that can stand before a list: a call that gives the type of the items of a list, as
`eltype(list)[a, b]` has it, a call that gives a struct of the program, as `find_type(Memo)[a, b]`, or the type parameter of a local function, as in `T[a, b]`.
"""
gives_item_type(c::Conversion, x) = has_support(c, "make_list_of_type") &&
    (get_head(x) === :call && length(x.args) == 2 && has_meaning(c, x.args[1], eltype) || x isa Expr && find_given_structs(c, x) !== nothing || is_type_of_closure(c, x))

"Whether the variable `x` is a type parameter of a local function, which gets a type as its argument in Giulia."
is_type_of_closure(c::Conversion, x) = x isa Symbol && has_part(c.code) do part
    (part !== c.code && is_local_function(part) || is_closure(part)) && get_head(part.args[1]) === :where && x in part.args[1].args[2:end] &&
        write_out_type_parameters(c, part.args[1]) !== part.args[1]
end

"The added function that gives the name of a type or a function in Julia for its name in Giulia, which can be longer."
const JULIA_NAME = :get_name_in_julia

"""
The method of the added function that `nameof(value)` goes through, or no definition for a program without a type or a function that has a longer name in
Giulia, such as

    function get_name_in_julia(name::Symbol)
        if (name === :ListNode_CollectionModule)
            return :ListNode
        end
        return name
    end

Two modules of a program can have a type or a function with one name, and Giulia has no modules. So the text of Giulia has a longer name for each of them.
The functions have a row only in a program that asks a value for its name.
"""
function make_name_answer(names::ProgramNames, definitions::Vector{Definition})
    has_question = any(definition -> asks_for_name(definition.form), definitions)
    changed = sort!([name => thing[2] for (thing, name) in names.names if name != make_plain_name(thing[2]) &&
        (is_type_at_home(thing...) || has_question && is_function_at_home(thing...))]; by = first)
    isempty(changed) && return Definition[]
    rows = [Expr(:&&, Expr(:call, GlobalRef(Core, :(===)), :name, QuoteNode(Symbol(name))), Expr(:return, QuoteNode(own))) for (name, own) in changed]
    call = Expr(:call, find_added_function(JULIA_NAME), Expr(:(::), :name, GlobalRef(Core, :Symbol)))
    form = Expr(:function, call, Expr(:block, rows..., Expr(:return, :name)))
    get_name(names, (OpenTypeModule, JULIA_NAME))
    neighbor = first(definitions)
    return [Definition(:method, neighbor.owner, neighbor.file, neighbor.line, form, form, ADDED)]
end

"Whether the code names the function `nameof`."
asks_for_name(x) = x isa Expr ? any(asks_for_name, x.args) : (x isa Symbol ? x : x isa QuoteNode ? x.value : x isa GlobalRef ? x.name : nothing) === :nameof

"Whether a type or a function of the program has a longer name in Giulia, so the program has the added function for it."
has_longer_names(names::ProgramNames) = haskey(names.names, (OpenTypeModule, JULIA_NAME))
