# Forms of Julia that have another form in Leia. Each function gives a value that depends on
# the order of the steps or on the variables, so its test finds a wrong text.

"Writes a letter down, and gives the value. The letters show the order of the steps."
note!(letters::Vector{String}, letter::String, value) = (push!(letters, letter); value)

join_letters(letters::Vector{String}) = (text = ""; for letter in letters; text = string(text, letter); end; text)

apply(action::Function, value) = action(value)
apply_two(action::Function, a, b) = action(a, b)

# ── closures ──

add_all(items::Vector{Int}, more::Int) = (total = 0; each_item(items) do item
    total += item + more
end; total)

each_item(action::Function, items::Vector{Int}) = (for item in items; action(item); end; nothing)

hide_name(x::Int) = (y = apply(x -> x + 1, 5); (x, y))

"The two closures and the loop have a variable `value` each."
function keep_apart(count::Int)
    for number in 1:count
        value = number
    end
    first_action = () -> (value = "a"; value)
    second_action = () -> begin
        value = 2
        value + 1
    end
    return (first_action(), second_action())
end

"The function assigns `value` too, so the closure changes the variable of the function."
function share_value()
    value = 10
    action = () -> (value = 2; value + 1)
    before = value
    return (before, action()::Int, value)
end

function make_counters()
    counters = Function[]
    for number in 1:3
        start = number * 10
        push!(counters, () -> (start += 1; start))
    end
    counters[1]()
    return (counters[1]()::Int, counters[2]()::Int)
end

function call_local(count::Int)
    double(x) = 2x
    function walk(n::Int)::Int
        n == 0 && return 0
        return 1 + walk(n - 1)
    end
    return double(count) + walk(count)
end

"A call of a closure that has lines of its own."
call_at_once(x::Int) = (y -> (z = y + 1; z * x))(3)::Int

take_apart(pairs::Vector{Tuple{Int, Int}}) = apply_two(((a, b)::Tuple{Int, Int}, c) -> a * b + c, pairs[1], 5)
weigh_pair(factor::Int, (a, b)::Tuple{Int, Int} = (factor, 2)) = factor * (a - b)
ignore_value(value) = apply(_ -> 7, value)
default_action(value::Int; action = x -> (y = x; y + 1)) = action(value)::Int

# ── tuples ──

swap(a::Int, b::Int) = ((a, b) = (b, a); (a, b))
nest(value::Tuple{Tuple{Int, Int}, Int}) = (((a, b), c) = value; a + 10b + 100c)
read_parts(; width = 3, height = 4) = (size = (; width, height, depth = 1); size.width + size.height + size.depth)
read_fields(label::Label) = ((; size, text) = label; string(text, size))
get_corner(corner::@NamedTuple{x::Int, y::Int}) = corner.x - corner.y
take_open(value) = ((a, b) = value; string(b::String, a::Int))
sum_pairs(values::Vector{Any}) = (total = 0; for (a, b) in values; total += (a::Int) * (b::Int); end; total)
only_part(a::Int) = (a,)

"Tuples with any number of parts."
count_parts(numbers::Tuple{Vararg{Int}}, parts::Tuple) = length(numbers) * 10 + length(parts)
take_reader() = getindex
take_writer() = setindex!
pack_parts(numbers::Vector{Int}) = Tuple(numbers)

"A list in a tuple gives its items, in the order of the tuple."
join_items(pair::Tuple{Int, String}, items::Vector{Int}, value) = (0, pair..., items..., value...)
copy_items(items) = (items...,)

rotate!(items::Vector{Int}) = ((items[1], items[2], _) = (items[2], items[1], 0); items)

# ── values with lines of their own ──

"The steps `a`, `b`, `c` and `d` run in this order, also when `c` needs lines."
function keep_order(is_large::Bool)
    letters = String[]
    total = note!(letters, "a", 1)::Int + note!(letters, "b", 2)::Int * (is_large ? note!(letters, "c", 3)::Int : 0) + note!(letters, "d", 4)::Int
    return string(join_letters(letters), total)
end

"The keywords run after the other arguments, also when one of them needs lines."
function keep_keyword_order(is_large::Bool)
    letters = String[]
    text = join_all(note!(letters, "a", "p"); left = note!(letters, "b", "q"), right = (is_large ? note!(letters, "c", "r") : "s"))
    more = join_all(left = note!(letters, "d", "t"), right = "u", note!(letters, "e", "v"))
    return string(text, more, join_letters(letters))
end

join_all(text; left = "", right = "") = string(left::String, text::String, right::String)

mutable struct Counter
    count::Int
    items::Vector{Int}
end

"The order of the value and of its place on the left side."
function keep_place_order(counter::Counter)
    letters = String[]
    (note!(letters, "a", counter.items)::Vector{Int})[note!(letters, "b", 1)::Int] = note!(letters, "c", 5)::Int
    (note!(letters, "d", counter)::Counter).count = note!(letters, "e", 6)::Int
    counter.items[note!(letters, "f", 2)::Int] += note!(letters, "g", 7)::Int
    (note!(letters, "h", counter)::Counter).count += note!(letters, "i", 8)::Int
    counter.items[note!(letters, "j", 1)::Int], (note!(letters, "k", counter)::Counter).count = note!(letters, "l", 1)::Int, note!(letters, "m", 2)::Int
    last_value = counter.items[note!(letters, "n", 2)::Int] = note!(letters, "o", 3)::Int
    return string(join_letters(letters), last_value, counter.count, counter.items[1], counter.items[2])
end

"The object on the left side runs one time, and before the value."
function keep_object(counter::Counter)
    letters = String[]
    find_counter!(letters, counter).count += 2
    result = find_counter!(letters, counter).count = note!(letters, "v", counter.count + 1)::Int
    return string(join_letters(letters), result)
end

find_counter!(letters::Vector{String}, counter::Counter) = (push!(letters, "x"); counter)

"The place on the left side needs lines, and the value still runs first."
function keep_parts_order(items::Vector{Int})
    letters = String[]
    items[(place = note!(letters, "a", 1)::Int; place + 1)], rest = make_parts(letters)
    return string(join_letters(letters), items[2], place, rest)
end

make_parts(letters::Vector{String}) = (note!(letters, "b", 8)::Int, 9)

"The right side of `&&` runs only when the left side is true."
function keep_condition(is_large::Bool)
    letters = String[]
    is_good = is_large && (is_large ? note!(letters, "a", true) : false) && !(letters === nothing)
    is_bad = is_large || begin note!(letters, "b", 1); true end
    return string(is_good, is_bad, join_letters(letters))
end

"A variable keeps the value that it had at its place in the call."
keep_variable(x::Int) = (z = x + (x = 5; x) * 10; (x, z))

function choose_branch(x::Int)
    letters = String[]
    result = if x > 10
        "large"
    elseif (y = note!(letters, "y", x + 1)::Int; y > 5)
        string("middle", y)
    elseif x == 0
        "zero"
    else
        "small"
    end
    return string(result, join_letters(letters))
end

function read_until(items::Vector{Int}, last::Int)
    place = 0; count = 0
    while (place += 1; item = items[place]; item != last)
        item == 2 && continue
        count += item
    end
    return count
end

"The first variable gets its value again for each value of the second."
function change_outer_variable(count::Int)
    total = 0
    for a in 1:count, b in a:count
        total += 10a + b
        a = 5
    end
    return total
end

"Four variables have the name `value`, and each one keeps its own value."
function hide_twice(count::Int)
    value = 1; total = 0
    for value in 1:count
        for value in 3:4
            for _ in 1:1
                local value = 9
                total += value
            end
        end
        total += 100value
    end
    return (total, value)
end

function find_divisor(x::Int, y::Int)
    value = try
        div(x, y)
    catch
        -1
    end
    return value + 1
end

function read_count(text::String, other)
    count = try
        parse(Int, text)
    catch
        return other
    end
    return count + 1
end

function find_reading(texts::Vector{String})
    for text in texts
        reading = try
            text == "" && return
            parse(Int, text)
        catch
            0
        end
        reading > 0 && return reading
    end
    return -1
end

function shadow_let(x::Int)
    y = let x = x + 1, z = x
        y = x + z
        y * 2
    end
    z = let; x; end
    return (x, y, z)
end
"The value of a `let` is a block with variables of its own. One of them has the name of a variable of the method."
function compute_shares(sizes::Vector{Int}, place::Int)
    total = 0
    share = let part = begin
            first_size = sizes[1]
            last_size = sizes[end]
            total = first_size + last_size
            last_size - first_size
        end
        part * place
    end
    other = let part = (first_size = sizes[2]; first_size * 2), rest = first_size + 1
        part + rest
    end
    return (share, other, total)
end

function chain(letters::Vector{String}, x::Int)
    is_sorted = 1 < note!(letters, "a", x)::Int < note!(letters, "b", 10)::Int
    return string(is_sorted, join_letters(letters))
end

"The place of `+=` runs one time."
function grow_once!(items::Vector{Int}, letters::Vector{String})
    items[note!(letters, "a", 1)::Int] += 5
    items[end] -= 1
    return string(items[1], items[end], join_letters(letters))
end

leave_early(x) = (y = x === nothing ? (return "none") : x::Int; string("some", y + 1))
store_value!(items::Vector{Int}) = (last_value = items[1] = 7; last_value + items[1])
read_ends(items::Vector{Int}, places::Vector{Int}) = items[end] + items[end - 1] * 10 + items[places[end]] * 100
count_down(count::Int) = (text = ""; for number in count:-2:1; text = "$text$number,"; end; text)
describe_all(name::String, count::Int) = "$name: $(count + 1) \"$(count > 1 ? "many" : "one")\" \$"
grow_value!(items::Vector{Int}) = ncodeunits(string(push!(items, 1) === items)) + length(items)

"Leia has only `end` in an index."
get_start(items::Vector{Int}) = items[begin]

# ── other forms ──

push_all!(items::Vector{Int}, more::Int) = (push!(items, more, more + 1, length(items)); length(push!(items, 1, 2)))

"The result has two types, so Leia needs a written result type."
find_shape(size::Int) = size > 1 ? Box(size) : size == 1 ? Label(size, "one") : nothing

const LEVEL = ScopedValue(1)
read_level() = LEVEL[]
raise_level() = with(LEVEL => LEVEL[] + 1) do
    read_level()
end

(box::Box)(scale::Int) = box.width * scale
call_box(box::Box) = box(3)

stop_always(text::String) = error("a stop: ", text)
stop_or_give(x::Int) = x > 1 ? x : stop_first("small")
stop_first(text::String) = throw(ErrorException(text))

"These two call each other, so Leia needs a written result type."
count_even(n::Int) = n == 0 ? "even" : count_odd(n - 1)
count_odd(n::Int) = n == 0 ? "odd" : count_even(n - 1)

struct Envelope
    content::Any
end

"Two methods call the function with an open value, so both are in one circle."
find_number(value::Int) = value
find_number(values::Vector{Any}) = find_number(values[1])
find_number(envelope::Envelope) = find_number(envelope.content)
get_number(values::Vector{Any}) = find_number(values)
double_number(values::Vector{Any}) = get_number(values)::Int * 2

"Three methods come back to the function: through a helper, through two helpers, and through the constructor of a struct. The helper of the fourth method does not come back."
measure_depth(value::Int) = 0
measure_depth(values::Vector{Any}) = add_level(values[1])
measure_depth(envelope::Envelope) = add_two_levels(envelope.content)
measure_depth(name::Symbol) = Nest(0).depth + length(string(name))
measure_depth(text::String) = find_text_depth(text)
add_level(content) = 1 + measure_depth(content)
add_two_levels(content) = 1 + add_level(content)
find_text_depth(text::String) = length(text)
struct Nest
    depth::Int
    Nest(content) = new(measure_depth(content))
end
(nest::Nest)(content) = nest.depth + measure_depth(content)

# ── type parameters ──

abstract type Shelf{T} end

"A shelf with a key, for the things of one type."
mutable struct Drawer{K, T} <: Shelf{T}
    key::K
    items::Vector{T}
    last_item::Union{Nothing, T}
    Drawer{K, T}(key) where {K, T} = new{K, T}(key, T[], nothing)
end

Drawer(key::K, item::T) where {K, T} = put_item!(Drawer{K, T}(key), item)
const OpenDrawer = Drawer{Int, Any}

function OpenDrawer(key::Int, first_item, last_item)
    drawer = OpenDrawer(key)
    push!(drawer.items, first_item, last_item)
    return drawer
end

function put_item!(drawer::Drawer{K, T}, item::T) where {K, T}
    push!(drawer.items, item)
    drawer.last_item = item
    return drawer
end

(drawer::Drawer{Int, T})(place::Int) where {T} = drawer.items[place]
get_item_type(::Shelf{T}) where {T} = T
can_hold(::Shelf{T}, value) where {T} = value isa T
is_text_shelf(shelf) = shelf isa Shelf{String}
count_pair(a::T, b::T) where {T <: Shape} = length(T[a, b])

function fill_drawer(text::String)
    drawer = put_item!(Drawer(1, text), "b")
    return string(drawer.key, drawer(1), drawer(2), length(drawer.items), drawer.last_item::String)
end

function compare_shelves()
    texts = Drawer(1, "a"); values = OpenDrawer(2)
    put_item!(values, nothing)
    return (is_text_shelf(texts), is_text_shelf(values), can_hold(texts, 1), can_hold(values, 1), get_item_type(texts) === String)
end

"A pair of things. Its declaration limits both types."
struct ShapePair{K <: Shape, V <: Shape}
    first_shape::K
    last_shape::V
end

ShapePair{K}(shape::K) where {K <: Shape} = ShapePair{K, K}(shape, shape)
double_shape(box::Box) = ShapePair{Box}(box)
get_first_width(pair::ShapePair{Box, <:Shape}) = pair.first_shape.width

"A value that comes after its owner."
mutable struct LateValue{T}
    value::T
    LateValue{T}() where {T} = new{T}()
end

"Shelves of four kinds. The head of this struct has two lines in the files of Leia, and its limits have braces of their own."
struct ShelfWall{FirstShelf <: Shelf{Int}, SecondShelf <: Shelf{String}, ThirdShelf <: Shelf{Any}, LastShelf <: Shelf}
    first_shelf::FirstShelf
    second_shelf::SecondShelf
    third_shelf::ThirdShelf
    last_shelf::LastShelf
end

get_wall_key(wall::ShelfWall) = wall.first_shelf.key + wall.last_shelf.key

"Two parts whose types become the types of the struct. The constructor makes the struct in two places."
struct Couple{A, B}
    first_part::A
    last_part::B
    function Couple(first_part, last_part; is_swapped::Bool = false)
        is_swapped && return new{typeof(last_part), typeof(first_part)}(last_part, first_part)
        return new{typeof(first_part), typeof(last_part)}(first_part, last_part)
    end
end

has_text_first(couple) = couple isa Couple{String}

"A key with a label. The constructor gives a value of one of three types."
struct Tile{A, B <: Shape}
    key::A
    shape::B
    function Tile(key, shape)
        key isa Int && shape isa Box && return new{Int, Box}(key, shape)
        shape === nothing && return new{Any, Shape}(key, Box(0))
        return new{typeof(key), typeof(shape)}(key, shape)
    end
end

# ── own properties and an own comparison ──

"A count with an own `setproperty!`, which also counts the writes, and with a property that is no field."
mutable struct Tally
    count::Int
    writes::Int
end

function Base.setproperty!(tally::Tally, name::Symbol, value)
    setfield!(tally, :writes, getfield(tally, :writes) + 1)
    return setfield!(tally, name, value)
end

Base.getproperty(tally::Tally, name::Symbol) = name === :double ? 2 * getfield(tally, :count) : getfield(tally, name)

Base.propertynames(::Tally) = (:count, :double)

function count_twice!(tally::Tally)
    tally.count = 4
    tally.count += 1
    return (tally.count, tally.double, tally.writes)
end

"Whether two shapes of one type have equal fields. Here `T` is always the type of `a`."
have_equal_fields(a::T, b::T) where {T <: Shape} = all(place -> getfield(a, place) == getfield(b, place), 1:fieldcount(T))
compare_shapes(shapes) = typeof(shapes[1]) === typeof(shapes[2]) && have_equal_fields(shapes[1], shapes[2])

"A value of any type. Two of them are equal when their values are equal."
struct Wrapped
    value::Any
end

Base.:(==)(a::Wrapped, b::Wrapped) = a.value == b.value

# ── questions about types and fields, and prints ──

"An entry that its maker fills later. Leia has a field without a value in a struct that can change."
mutable struct Entry
    name::String
    next::Union{Nothing, Entry}
    value::Any
    Entry(name) = new(name)
end

has_value(entry::Entry) = isdefined(entry, :value)
is_part_of(part::DataType, whole::DataType) = part <: whole
get_parent_name(type::DataType) = isabstracttype(supertype(type)) ? nameof(supertype(type)) : :none
has_item(items::Vector{Int}, item) = item in items
join_names(first_name::String, last_name::String) = first_name * " " * last_name * "!"

struct Slot
    letters::Vector{String}
end

function Base.show(io::IO, slot::Slot)
    get(io, :compact, false) && return Base.show_default(io, slot)
    print(io, "Slot("); show(io, length(slot.letters)); print(io, ")")
end

"The value of the closure is that of a call for its effect behind two conditions."
function add_new!(items::Vector{Int}, item::Int)
    apply(item) do value::Int
        length(items) < 3 && !(value in items) && push!(items, value)
    end
    return length(items)
end

"The places of a list, and a `Ref` that has their sum."
function add_places(items::Vector{String})
    total = Ref(0)
    for place in eachindex(items)
        total[] = total[] + place
    end
    return total[]
end

# ── definitions that a macro makes ──

"The state of a lamp. Julia counts the numbers."
@enum LampState::UInt8 lamp_off lamp_on = 4 lamp_broken

mutable struct Lamp
    state::LampState
end

"The state after a press of the switch."
function press_switch!(lamp::Lamp)
    lamp.state === lamp_broken && return lamp_broken
    lamp.state = lamp.state === lamp_off ? lamp_on : lamp_off
    return lamp.state
end

"The text of a value of an enumeration is its name."
describe_lamp(lamp::Lamp) = string("the state is $(lamp.state), and not ", lamp_broken)

function use_lamp()
    lamp = Lamp(lamp_off)
    first_state = press_switch!(lamp)
    is_on = first_state === lamp_on && first_state isa LampState
    second_state = press_switch!(lamp)
    lamp.state = LampState(5)
    return (is_on, second_state === lamp_off, press_switch!(lamp) === lamp_broken, Int(lamp.state) + Int(lamp_on))
end

"Defines a function that reads a hidden constant."
macro define_limit(name, limit)
    hidden = gensym(:limit)
    return esc(:(const $hidden = $limit; $name() = $hidden))
end

@define_limit get_lower_limit 3
@define_limit get_upper_limit 8

"The number of a level. The macro refuses each other value."
macro level(value)
    value isa Int || error("a level needs a number")
    return value
end
get_first_level() = @level 1

"Defines a function that goes through a list from its last place on. The names of Julia in it have a module."
macro define_reversal(name)
    return quote
        function $(esc(name))(items)
            kept = Any[]
            for place in length(items):-1:1
                push!(kept, items[place])
            end
            return kept
        end
    end
end

@define_reversal list_from_last

"The text for a sign, which a macro asks. A program can add a sign at each place of its load."
get_sign_text(::Val) = "none"

"The text that `get_sign_text` gives for the sign `name` when the program loads this line."
macro sign_text(name)
    return get_sign_text(Val(name))
end

get_early_sign() = @sign_text star
get_sign_text(::Val{:star}) = "star"

"The names that a function has a method for, from its methods."
function list_method_names(asked)
    names = Any[]
    for method in methods(asked)
        type = Base.unwrap_unionall(method.sig).parameters[2]
        type isa DataType && type <: Val && type.parameters[1] isa Symbol && push!(names, type.parameters[1])
    end
    return sort!(names; by = string)
end

list_sign_names() = [string(name, "!") for name in list_method_names(get_sign_text)]
count_method_names(asked) = length(list_method_names(asked))
get_late_sign() = @sign_text star

"Defines a function with a docstring, and a method of `apply_power` by the type of this function."
macro define_power(name, power)
    text = "The number with itself, $power times."
    return esc(quote
        $(Expr(:macrocall, GlobalRef(Core, Symbol("@doc")), __source__, text, :($name(number::Int) = number * number * $power)))
        (::typeof($apply_power))(::Val{$power}, number::Int) = $name(number)
    end)
end

function apply_power end

@define_power double_square 2

@static if VERSION >= v"1.13"
    count_versions(number::Int) = number + 1
else
    count_versions(number::Int) = number + 1 + 0
end

"A function with the name of a type of `Base` that `Base` does not export, so it is no method of this type."
IteratorSize(count::Int) = count > 1

"The version of a package, and the text for a module that is no package."
get_package_version() = string(something(pkgversion(Test), v"0.0.0"))
get_lost_version() = string(something(pkgversion(@__MODULE__), "none"))

"A method for the type of one function beside one for each value."
has_power(value) = false
has_power(::typeof(double_square)) = true

"Each method is for one function. A call can also give the function in a variable."
plan_count(::typeof(double_square), number::Int; more = 0) = string("double ", number, " and ", more)
plan_count(::typeof(count_versions), number::Int, others::Int...) = string("versions of ", number + length(others))
plan_count(::typeof(count_versions), ::Nothing; keywords...) = "no versions"
list_plans(number::Int) = [plan_count(double_square, number; more = 1), plan_count(count_versions, number, 5, 6), plan_count(count_versions, nothing)]
plan_any(action, number::Int) = plan_count(action, number)

# ── lists ──

"Each list from a rule makes its values in the order of its source, and it has the type of its values."
function list_boxes(count::Int)
    letters = String[]
    boxes = [note!(letters, string(size), Box(size))::Box for size in 1:count]
    large = [box.width for box in boxes if box.width > 1]
    names = String[string("n", place) for place in eachindex(large)]
    return string(join_letters(letters), boxes isa Vector{Box}, large == [2, 3], join_letters(names))
end

"Each closure keeps the value that the variable of its list had."
make_steps(count::Int) = (steps = Function[() -> number * 10 for number in 1:count]; steps[1]()::Int + steps[count]()::Int)

"The head of this method has lines of its own, because the default value is a list from a rule."
count_steps(sizes::Vector{Int}, steps::Vector = Any[nothing for _ in sizes]) = length(steps)

"The inference does not know the type of these values, so the list gets the type of the first one."
function list_open(values::Vector{Any})
    kept = [identity(value) for value in values]
    return (kept isa Vector{Int}, length(kept))
end

list_pairs(count::Int) = length([a * b for a in 1:count for b in a:count if a != b])
add_rule(boxes::Vector{Box}) = sum(box.width * 2 for box in boxes)
add_list(values) = sum(values)

"`any` stops at the first box that fits, so its rule runs two times."
function stop_early(boxes::Vector{Box})
    letters = String[]
    found = any(note!(letters, "x", box.width == 2)::Bool for box in boxes)
    return string(found, join_letters(letters), all(box.width > 0 for box in boxes))
end

"Functions that only go through a range, a tuple or a list."
function visit_all(boxes::Vector{Box})
    total = 0
    foreach(number -> total += number, 1:4)
    foreach(number -> total += number, (10, 20))
    is_small = all(number -> number < 5, 1:4)
    return (total, is_small, count(box -> box.width > 1, boxes), collect(2:4) == [2, 3, 4], only([7]))
end

join_lists(first_items::Vector{Int}, item::Int) = Int[first_items; item; [8, 9]]
join_kinds(kinds, label) = Pair{Type, Any}[kinds; Label => label; [Box => label.text]]

"`getindex` as a function reads each place, and as a call it is an index."
Base.getindex(slot::Slot) = (push!(slot.letters, "r"); length(slot.letters))
read_slots(slots::Vector{Slot}) = (foreach(getindex, slots); getindex(slots[1]))

function find_missing_write(slot::Slot)
    return try
        write_slot!(slot)
    catch exception
        exception isa MethodError
    end
end
write_slot!(slot) = (slot[] = 1; false)

read_number(text) = parse(Int, text)::Int

"The code of a test asks `@inferred` whether Julia knows the type before the run."
get_known_width(box::Box) = Test.@inferred(get_area(box)) + 1
get_open_width(value) = Test.@inferred(identity(value))

"""
A closure gives a variable of the function its first value. An argument of a closure and a
variable of a loop with the name of a variable are others.
"""
function make_first_value()
    first_value, get_next = run_action() do
        first_value = 3
        return (first_value, () -> first_value + 1)
    end
    before = get_next()
    first_value = 7
    numbers = any(numbers -> numbers == 2, [1, 2])
    letters = String(['t', 'e'])
    return string(before, get_next(), numbers, letters)
end
run_action(action) = action()

"The value of a holder has the type of the holder. The count of the letters `T` has the same type for each holder."
get_held(holder::Holder) = holder.value
count_holders(first_holder::Holder, T::Int) = T + 1
get_known_value() = (holder = Holder("a"); Test.@inferred(get_held(holder)) == "a" && count_holders(holder, 1) == 2)

function hold_local_function()
    get_answer() = 42
    return get_held(Holder(get_answer)) === get_answer
end

"The list of numbers has one element, or `@assert` throws."
check_count(count::Int) = (@assert count == 1; "one")

"The first of the two names that is not `nothing`, and else a new one. `@something` makes the new one only when it needs it."
choose_name(one, other, new_names::Vector{String}) = @something(one, other, (push!(new_names, "new"); "new"))

"Whether one of the two parts is the name. The parts have an open type, and `nothing` stands for a part that is not there."
has_name_part(name::String, one, other) = any(part -> part !== nothing && part == name, (one, other))

const RATIO = isdefined(Base, :no_such_name) ? Base.no_such_name : 2.5
const global LETTER = 'q'
const BELL = '\a'
const SMALL_BOX = Box(3)
const WIDE_LABEL = Label(SMALL_BOX.width + 1, "wide")
const RUN_NAME = gensym(:run)

get_small_width() = SMALL_BOX.width
is_small_box(box) = box === SMALL_BOX
get_wide_label() = WIDE_LABEL
get_constants() = (RATIO * 2, LETTER)

# ── sets ──

"A set that finds its things by their identity."
function count_things(first_entry::Entry, last_entry::Entry)
    things = IdSet{Entry}()
    push!(things, first_entry)
    push!(things, last_entry)
    push!(things, first_entry)
    return (length(things), first_entry in things)
end

# ── tasks ──

"The sum of the numbers and the sum of their doubles, with a task for each number."
function add_in_tasks(numbers::Vector{Int})
    total = 0
    owned = ReentrantLock()
    tasks = Task[]
    for number in numbers
        push!(tasks, @async begin
            lock(owned) do
                total += number
            end
            number * 2
        end)
    end
    doubled = 0
    for task in tasks
        doubled += fetch(task)::Int
    end
    return (total, doubled)
end

"A channel with the type `Any`, one without a type, and one that takes only `nothing`."
function pass_values()
    go = Channel{Nothing}(1); numbers = Channel(2); others = Channel{Any}(1)
    put!(go, nothing); put!(numbers, 1); put!(others, "a")
    return (take!(go), take!(numbers), take!(others))
end

"The numbers that a task puts into a channel, until the task closes it. The channel gets `fault` as the reason of its end when there is one."
function gather_numbers(count::Int, fault::Union{Nothing, Exception} = nothing)
    line = Channel{Any}(Inf)
    producer = @async begin
        for number in 1:count
            put!(line, number)
            yield()
        end
        fault === nothing ? close(line) : close(line, fault)
    end
    numbers = Any[]
    for number in line
        push!(numbers, number)
    end
    wait(producer)
    return numbers
end

"The lines that a task reads from a stream while this one writes `texts` into it."
function pass_lines(texts::Vector{String})
    stream = Base.BufferStream()
    reader = @async collect(String, eachline(stream))
    for text in texts
        write(stream, text, '\n')
        yield()
    end
    was_open = isopen(stream)
    close(stream)
    return (fetch(reader)::Vector{String}, was_open, isopen(stream))
end

function read_with_lock(owned::ReentrantLock, action::Function)
    value = @lock owned action(1)
    return (value::Int, islocked(owned))
end

function start_later(task::Task)
    schedule(task)
    wait(task)
    return istaskdone(task)
end

"The doubles of the numbers, with a task for each number, where a task can start another one. The end of `@sync` waits for all of them."
function double_in_tasks(numbers::Vector{Int})
    doubles = [0; copy(numbers)]
    @sync for (place, number) in enumerate(numbers)
        @async begin
            number < 0 && error("the number ", number, " is below zero")
            yield()
            doubles[place] = 2 * number
            place == 1 && @async doubles[end] = -1
        end
    end
    return doubles
end

"The value of the last task, and the count of the tasks that ended before the end of `@sync`."
function count_ended_tasks()
    ended = Int[]
    last_task = @sync begin
        @async (yield(); push!(ended, 1))
        @async (yield(); push!(ended, 2); "last")
    end
    return (fetch(last_task), length(ended))
end

"The names that a join gets: one name, a pair of names or a list of them."
const JoinName = Union{Symbol, AbstractString, Pair{<:AbstractString, <:AbstractString}}
count_join_names(names::Union{<:JoinName, AbstractVector}) = names isa AbstractVector ? length(names) : 1
find_join_name(name::Union{Nothing, <:AbstractString} = nothing; other::Union{<:JoinName, Nothing} = name) = other === nothing ? "no name" : string(other)

"One value with the type of an array without a dimension."
struct SingleValue{T} <: AbstractArray{T, 0}
    value::T
end
holds_one_value(value) = value isa Union{AbstractArray{<:Any, 0}, Ref}
count_directions(::AbstractArray{<:Any, 0}) = 0
count_directions(::AbstractVector) = 1

"The ends of tasks and blocks in their order. A block waits only for the tasks of its text, also for those of a closure. The block around it and a function that it calls start others."
function list_block_ends()
    ends = String[]
    late = nothing
    @sync begin
        @async (yield_often(20); push!(ends, "a task of the outer block"))
        late = @sync begin
            start = text -> @async (yield(); push!(ends, text))
            foreach(start, ["one", "two"])
            start_late(ends, "a task of the function")
        end
        push!(ends, "the inner block")
    end
    push!(ends, "the outer block")
    wait(late)
    return ends
end
yield_often(count::Int) = (for _ in 1:count; yield(); end)
start_late(ends::Vector{String}, text::String) = @async (yield_often(60); push!(ends, text))

"With one thread, this is the task that `@async` makes."
start_on_thread(value::Int) = fetch(Threads.@spawn value + 1)::Int

"The work that waits for one task: numbers in a channel, a mark for each start, and the last number of each task."
struct WorkLine
    numbers::Channel{Int}
    state::Threads.Atomic{Int}
    has_work::Threads.Atomic{Bool}
    last_numbers::WeakKeyDict{Task, Int}
end
WorkLine(size) = WorkLine(Channel{Int}(size), Threads.Atomic{Int}(0), Threads.Atomic{Bool}(false), WeakKeyDict{Task, Int}())

function add_work!(line::WorkLine, number::Int)
    put!(line.numbers, number)
    return Threads.atomic_xchg!(line.has_work, true)
end

"Add to the state, and give the state before."
change_state!(line::WorkLine, step::Int) = Threads.atomic_add!(line.state, step)

"The threads of a group, without the one of the caller."
find_other_threads(pool::Symbol) = [thread for thread in Threads.threadpooltids(pool) if thread != Threads.threadid()]

"Take the numbers that wait. Only the first call with a state of 0 starts."
function do_work!(line::WorkLine)
    Threads.atomic_cas!(line.state, 0, 1) == 0 || return Int[]
    done = Int[]
    for _ in 1:Base.n_avail(line.numbers)
        push!(done, take!(line.numbers))
    end
    line.last_numbers[current_task()] = length(done)
    line.has_work[] = false
    return done
end

function run_work_line()
    line = WorkLine(2)
    producer = @async foreach(number -> add_work!(line, number), 1:3)
    yield()
    waiting = Base.n_avail(line.numbers)
    done = do_work!(line)
    wait(producer)
    second = do_work!(line)
    line.state[] = 0
    count = get(line.last_numbers, current_task(), 0)
    close(line.numbers)
    is_closed = try add_work!(line, 4); false catch exception; exception isa InvalidStateException end
    return (waiting, done, second, line.has_work[], count, get(line.last_numbers, producer, -1), haskey(line.last_numbers, producer), is_closed)
end

"A field that each task reads and writes at once."
mutable struct Turn
    @atomic name::String
    @atomic count::Int
end

function give_turn!(turn::Turn, name::String)
    before = @atomic turn.name
    @atomic turn.name = name
    return string(before, (@atomic turn.name))
end

"No other task runs between the read and the write of this change, so it has no plain form."
add_turn!(turn::Turn, step::Function) = @atomic turn.count += step()

# ── the store of the task ──

"The names of the sections that run now in this task. Leia has no store of a task, so three replacements use a scoped value."
get_open_sections() = get!(() -> String[], task_local_storage(), :sample_sections)::Vector{String}

function run_in_section(body::Function, name::String)
    sections = get_open_sections()
    push!(sections, name)
    try
        return body()
    finally
        pop!(sections)
    end
end

function describe_sections()
    text = ""
    for name in get_open_sections()
        text = string(text, name, "/")
    end
    return text
end

"A section inside a section has both names, and a new task has none."
function use_sections()
    inside = run_in_section("a") do
        run_in_section(describe_sections, "b")
    end
    in_task = run_in_section("a") do
        fetch(@async describe_sections())
    end
    return (inside::String, in_task::String, describe_sections())
end

"Whether the `catch` gets the list of the calls that waited at the throw."
function has_waiting_calls()
    try
        stop_first("a stop")
    catch
        calls = catch_backtrace()
        return calls !== nothing
    end
end

# ── conversions ──

function change_value!(holder::Holder{T}, value) where {T}
    holder.value = convert(T, value)
    return holder.value
end

"Whether a value that does not fit leaves the old one."
function keep_value(holder::Holder{Int}, value::Float64)
    try
        change_value!(holder, value)
    catch exception
        return exception isa InexactError && holder.value === 1
    end
    return false
end

"The constructor has a type parameter of its own."
struct Kept{T}
    value::Any
    Kept{T}(value) where {T} = new{T}(value isa T ? value : convert(T, value))
end

get_real(number) = convert(Float64, number)
get_shapes(shapes) = convert(Vector{Shape}, shapes)
Base.convert(::Type{Label}, text::String) = Label(length(text), text)
make_label(text::String) = convert(Label, text)
convert_part(parts::Vector{Any}, place::Int) = convert(typeof(parts[place]), parts[place + 1])

"The word for a size."
name_size(size::Symbol) = get(Dict(:small => "S", :medium => "M", :large => "L"), size, "?")

"The call of a `Scale` has no name, and Leia has no `sizeof`. So the method has a replacement."
struct Scale
    factor::Int
end

(scale::Scale)(text::String) = scale.factor * sizeof(text)
measure_text(scale::Scale, text::String) = scale(text)

# ── names ──

"The keyword has the name of a function of Leia."
function repeat_letter(letter::String; length::Int = 2)
    text = ""
    for _ in 1:length
        text = string(text, letter)
    end
    return text
end

repeat_twice() = string(repeat_letter("a"), repeat_letter("b"; length = 3))

"The packages that the program can load, each with its number."
const KNOWN_PACKAGES = (Dates = Base.PkgId(Base.UUID("ADE2ca70-3891-5945-98fb-dc099432e06a"), "Dates"), Printf = Base.PkgId(Base.UUID("de0858da-6303-5e67-8744-51eddeeeb8d7"), "Printf"))

"The names of the packages, the number of the first one, the text of the second one, and whether the program knows another one."
describe_packages() = ([String(name) for name in keys(KNOWN_PACKAGES)], string(KNOWN_PACKAGES[:Dates].uuid), repr(KNOWN_PACKAGES.Printf), haskey(KNOWN_PACKAGES, :Plots))

"The text of an exception with the calls at this place, outside of a `catch`."
describe_calls() = sprint(showerror, ErrorException("a stop"), backtrace())

"The double of each number, for a value whose type only the run knows, and the numbers that two such values share."
double_open_values(box) = (map(item -> 2item, box[1]), map((item, other) -> item + other, box[1], box[2]), intersect(box[1], box[2]))

"The largest of five numbers, a path of eight parts, one of seven, and the powers of the number of Euler for a number of each type."
find_largest_side(box) = max(box[1] - 1, box[2], -box[1], 2 * box[2], 0)
join_long_path(name::String) = (joinpath("a", "b", "c", "d", "e", "f", "g", name), joinpath("a", "b", "c", "d", "e", "f", name))
compute_exponentials(x::Float64, count::Int) = (exp(x), exp(count))

"Adds the numbers from the smallest one. The local function has a keyword with the name of a function that the method calls too."
function add_in_order(numbers)
    ordered = sort(numbers)
    take(; sort = 1) = sum(ordered[1:sort])
    return (take(), take(; sort = 2))
end
get_empty_type() = Union{}

get_stored_type(T) = T
get_stored_type(::Type{Label}) = Texts
get_changed_type() = get_stored_type(Label)
get_kept_type() = get_stored_type(Box)
get_run_type(value) = get_stored_type(typeof(value))

# ── folds ──

abstract type Chain end
struct ChainEnd <: Chain end
struct ChainLink <: Chain
    head::Any
    rest::Chain
end

"The hash of all fields."
hash_fields(value::T, seed::UInt) where {T} = foldl((sum, place) -> hash(getfield(value, place), sum), 1:fieldcount(T); init = seed)
make_chain(items) = foldr(ChainLink, items; init = ChainEnd())

function build_chain(items)
    count = 0
    chain = ChainEnd()
    while count < length(items)
        chain = ChainLink(items[end - count], chain)
        count = count + 1
    end
    return chain
end
add_sizes(items) = sum(item.size for item in items if item.size > 1; init = 10)
get_most(items) = maximum(item -> item.size, items; init = 0)
get_most_of(sizes) = maximum(sizes; init = 1)
join_texts(texts) = reduce((text, other) -> string(text, "/", other), texts; init = "")
list_sizes(texts) = Dict{String, Any}(string("size of ", text) => length(text) for text in texts if text != "")
count_letters(texts::Vector{String}) = Dict(text => length(text) for text in texts)

"Local functions with keywords: a default value of the code, one that the function computes, one that a call must give, and keywords for another call."
function write_marks(count::Int)
    size = 1
    repeat_mark(mark, times = 2; size = size + 1, ending = "!", start) = string(start, repeat(mark, times * size), ending)
    write_all(count; options...) = write_sides(; middle = count, options...)
    join_all(first, others...; between = "") = string(first, (string(between, other) for other in others)...)
    function add_two(first, second; by::Int = 1)
        by > 1 || return first + second
        return (first + second) * by
    end
    texts = [repeat_mark("b"; start = "<"), repeat_mark("c", 1; ending = "?", start = "", size = count), write_all(1; left = "-", right = size)]
    return texts, foldl(add_two, [1, 2, count]), add_two(size, count; by = 3), join_all(1, texts...; between = " "), join_all(2)
end

"Only the run knows the types of the values, so the pairs decide the types of the dictionary. An empty list with open values gives open types."
list_open_sizes(parts) = Dict(name => (size === nothing ? "none" : size) for (name, size) in parts)

"The run can know the type of `other`, so the converter does not know the types of an empty dictionary."
list_filled_sizes(parts, other) = Dict(name => (size === nothing ? other : size) for (name, size) in parts)

abstract type Leaflet end
struct LinedLeaflet <: Leaflet
    lines::Vector{String}
end

"Each value of the list has the one type below `Leaflet`, so the converter knows the types of a dictionary, and an empty one has them too."
list_line_sizes(leaflets::Vector{Leaflet}) = map(leaflets) do leaflet
    Dict(line => length(line) for line in leaflet.lines)
end

"The list holds values of each type, so Julia finds no type for the pairs in any run, and an empty list gives a dictionary with open types."
list_row_sizes(rows::Vector{Any}) = Dict(first(row) => last(row) for row in rows)
index_open_pairs(pairs) = Dict(pairs)
count_open_parts(parts) = length(Base.IdSet{Any}(part for (_, part) in parts))
find_other_letter(texts) = only(letter for text in texts for letter in text if letter != 'a')

"The rule gives one keyword for each name."
write_wide_sides(sides) = write_sides(; (name => getproperty(sides, name) + 1 for name in (:left, :right))..., middle = 4)
write_sides(; left, right, middle) = string(left, " ", middle, " ", right)
drop_middle(sides) = Base.structdiff(sides, (middle = 0,))
read_shade(text) = (parse(Int, text; base = 16), tryparse(UInt8, text; base = 16), length(text, 2, 3), Base.isidentifier(text))
function read_sized_shade(digits::String)
    type = length(digits) <= 2 ? UInt8 : length(digits) <= 4 ? UInt16 : UInt64
    return parse(type, digits; base = 16)
end
list_first_words(texts, count) = [word for word in Iterators.take(Iterators.flatten(map(Base.shell_split, texts)), count)]

"The names and the sizes of a list of pairs."
struct NamedSizes
    names::Vector{Symbol}
    sizes::Vector{Int}
end

function NamedSizes(pairs)
    table = NamedSizes(Symbol[], Int[])
    for (name, size) in pairs
        push!(table.names, name)
        push!(table.sizes, size)
    end
    return table
end

"The inference knows no type for the rule of the local function, which is an argument of a constructor."
function split_named_sizes(rows)
    collect_rows(items) = NamedSizes(name => size + 1 for (name, size) in items)
    return collect_rows(rows[1:1]), collect_rows(rows[2:end])
end

"The rule throws at its last text, so the search must end before it."
find_first_long(texts, count) = first(text for text in texts if (text == "" ? error("an empty text") : length(text)) > count)

"The common type of the pairs is `Pair{Symbol,Any}`."
join_named_values(names, sizes) = vcat(Pair{Symbol, Any}[name => "a" for name in names], [:count => length(names)], Pair{Symbol, Any}[], Pair{Symbol, Int}[:size => size for size in sizes], [:last => 0])

"A field with a value or with a type."
struct ShapeChoice
    kind::Union{Shape, Type{<:Shape}}
end

is_type_choice(choice::ShapeChoice) = getfield(choice, :kind) isa Type
get_mark() = "<"
add_mark(text::String) = get_mark() * text
add_open_mark(value) = get_mark() * value
show_short(items) = repr(items; context = :limit => true)
join_backwards(items) = foldr((item, text) -> string(text, item), items, init = "")

# ── a type as an argument ──

holds_type(value, type::Type) = value isa type
check_shelf(shelf::Shelf{T}, ::Type{D}) where {T, D} = T <: D ? "each" : holds_type(shelf.last_item, D) ? "last" : "none"
describe_type(::Type{T}) where {T} = (T, fieldcount(T), nameof(T))
make_type_list(::Type{T}, item) where {T} = push!(T[], item)
name_type(::Type{T}, type::Int) where {T} = (type, T)

function check_shelves(types)
    shelves = Any[Drawer(1, "a"), put_item!(OpenDrawer(2), nothing)]
    return Any[check_shelf(shelf, type) for shelf in shelves for type in types]
end

# ── a type that only the run knows, as a function ──

abstract type Record end

struct Note <: Record
    text::String
    size::Int
end

struct Bundle{K, V} <: Record
    name::V
    Bundle{K}(name) where {K} = new{K, typeof(name)}(name)
end

"A record with a constructor that takes no values."
struct Blank <: Record
    text::String
    size::Int
end
Blank() = Blank("blank", 1)
make_new_record(type::Type) = type()

"The type of its records is a type parameter. Only the run knows it when the file comes from a list."
struct RecordFile{T}
    name::String
end
make_file_record(::RecordFile{T}) where {T} = T()
list_file_records(files) = Any[make_file_record(file) for file in files]
make_sized_record(::Type{T}, text, size) where {T <: Record} = T(text, size)
"No type of the limit is a record, so the call stays as it is."
make_number(::Type{T}, value) where {T <: Number} = T(value)

"A copy of a record. Its type is called with the values of its fields."
function copy_record(record::Record)
    type = typeof(record)
    values = Any[getfield(record, name) for name in fieldnames(type)]
    base = Base.typename(type).wrapper
    return (record isa Bundle ? base{type.parameters[1]} : base)(values...)
end

"A record whose fields have the values that `change` gives."
get_note_type(::Type{<:Record}) = Note
make_first_note(name) = get_note_type(Note)(name, 1)
Note(text) = Note(text, 7)
make_short_note(name) = get_note_type(Note)(name)

"The constructor that Julia makes converts a list of another type."
struct MarkTable
    title::String
    marks::Vector{Pair{Symbol, Any}}
end
make_mark_table(marks) = MarkTable("marks", marks)

join_mark_lists(lists) = vcat(lists...)
add_mark_group!(marks::Vector{Any}, others) = push!(marks, :group, others...)

"The rest of the values is a tuple."
function sum_item_places(items...)
    sum = 0
    for place in eachindex(items)
        sum += place
    end
    return sum, collect(eachindex(items))
end

"The other keywords have no name."
get_mark_size(name; size = length(name), _...) = size

"The computation of the constant makes a new function each time, with the same code."
struct MarkFilter
    accepts::Function
end
MarkFilter(; accepts = Returns(true)) = MarkFilter(accepts)
const SHOWN_MARKS = MarkFilter(; accepts = (name, value) -> name !== :hidden && value !== nothing)
count_shown_marks(table::MarkTable) = count(((name, value),) -> SHOWN_MARKS.accepts(name, value), table.marks)
is_run_name(name) = name === RUN_NAME

function change_record(record::Record, change)
    type = typeof(record)
    return type((change(getfield(record, name)) for name in fieldnames(type))...)
end

make_filled(kind::Type, type::Type, value) = kind{type}(value)

"The type without its parameters, and the names of the types above it."
function describe_types_above(type::Type)
    body = Base.unwrap_unionall(type)
    body isa DataType || return "a union"
    names = String[string(nameof(body.name.wrapper))]
    above = supertype(body)
    while above isa DataType && above !== Any
        push!(names, string(nameof(above)))
        above = supertype(above)
    end
    return join(names, " < ")
end

"An expression gives the type of the new record."
renew_record(record::Record, text, size) = typeof(record)(text, size)
rebuild_record(record::Record, values) = Base.typename(typeof(record)).wrapper(values...)

# ── a type that only the run knows, with names for its values ──

abstract type Paper end

struct Sheet <: Paper
    title::String
    width::Int
    color::Symbol
    lines::Vector{String}
end
Sheet(title; width = length(title) + 1, color::Symbol = width > 3 ? :wide : :small, lines) = Sheet(string(title), width, color, lines)
Sheet(title::Symbol, width::Int = 3; color = :blue) = Sheet(string(title), width, color, String[])
Sheet(; title = "empty", size = 2) = Sheet(title, size, :none, String[])

struct Card <: Paper
    text::String
    shade::Int
end
find_shade(text) = length(text) + 10
Card(text::T; size = 1, find_shade = find_shade) where {T} = Card(string(text), size * find_shade(text))
Card(parts...; joint) = Card(join(parts, joint), 0)

"Two names for a struct with fixed type parameters. A run finds only the first one by its name."
struct Ticket{T} <: Paper
    price::T
    seat::Int
end
const CountTicket = Ticket{Int}
const OpenTicket = Ticket{Any}
CountTicket(seat; price = 2) = CountTicket(price, seat)
OpenTicket(seat; price = "free") = OpenTicket(price, seat)

"A constructor without the type in braces. The default value of the text reads the type, and it has no value there."
struct Parcel{T<:Real} <: Paper
    weight::T
    text::String
end
Parcel(weight; text = string(T(1), T)) = Parcel(weight, text)

"The type or the function of the program with this name, or a text when the name has no value."
find_paper_type(name::Symbol) = name === :Letter ? "two papers have the name Letter" : getglobal(@__MODULE__, name)
make_paper(name::Symbol, values::Vector{Any}, names::Vector{Pair{Symbol, Any}}) = find_paper_type(name)(values...; names...)
"Calls with names that only the run knows: of a type of the run, of a type of the program, and of a function."
make_wide_paper(type::Type{<:Paper}, title, names) = type(title; width = 30, names...)
make_red_sheet(title, names) = Sheet(title; color = :red, names...)
make_blue_sheet(title, names...) = Sheet(title; color = :blue, names...)

"A sheet of a width, from the type or the function `make`. Only the run knows which of them it is."
make_with(make, title; width::Int = 5) = make(title; width, lines = String[title])
make_green_sheet(title; width = 1, lines = String[]) = Sheet(title; color = :green, width = width + 1, lines)
list_made_sheets(title) = Any[make_with(Sheet, title), make_with(make_green_sheet, title; width = 6)]
make_with_field(make, title, field::Symbol, value) = make(title; (field => value,)...)
"The same with a variable that holds only functions. It has the name of the argument that gets a type."
function make_sheet_of_kind(kind::Symbol, title, names)
    make = kind === :green ? make_green_sheet : kind === :red ? make_red_card : (title; lines, width = 0) -> string(title, width, length(lines))
    return make(title; lines = String[title], names...)
end
make_red_card(title; lines) = make_red_sheet(title, (; lines))

write_other_sides(table) = write_sides(; middle = 0, table...)
write_one_side(name::Symbol, side) = write_sides(; left = 1, right = 2, middle = 3, (name => side,)...)
fill_holder(kind::Type, value) = make_filled(kind, value isa Int ? Any : typeof(value), value)

make_new_value(::Type{T}) where {T} = T()

# ── values that a function takes as one value ──

"The keywords of a call as one value."
write_options(; options...) = write_option_list(options)
"The keywords of a local function and of a closure as one value."
function write_size_of_options(text)
    write_size(; width = 1, more...) = string(text, width, get(more, :size, 0), length(write_options(; more...)))
    measure = (; more...) -> get(more, :size, 0)
    return string(write_size(; size = 3), write_size(), measure(; size = 4))
end
function write_option_list(options)
    text = haskey(options, :size) ? "sized " : ""
    for (name, value) in options
        text = string(text, name, "=", value, ";")
    end
    return text
end

"Gives the place of its call."
macro get_place()
    return QuoteNode(__source__)
end
describe_place(place) = string(place.file, ":", place.line)
write_place() = describe_place(@get_place)

write_open_name(value) = string(nameof(value))
get_kind_text(::Val{:number}) = "a number"
has_kind_text(kind::Symbol) = hasmethod(get_kind_text, Tuple{Val{kind}})
get_type_text(::Type{Box}) = "a box"
has_type_text(value) = hasmethod(get_type_text, Tuple{Type{typeof(value)}})
has_text_for_type(type::Type) = hasmethod(get_type_text, Tuple{Type{type}})

struct Stub
    place::Int
    Stub(; place::Int = 1) = new(place)
end
"Whether `type` has a constructor without values that takes the keywords `names`."
takes_keywords(type::Type, names::Tuple) = hasmethod(type, Tuple{}, names)
can_place_stub() = hasmethod(Stub, Tuple{}, (:place,))

"An empty value of a type. `Stub` has a method of its own, and each other type gets the general one."
make_empty(::Type{T}) where {T} = T()
make_empty(::Type{<:Stub}) = Stub(place = 0)
const GENERAL_EMPTY_SIGNATURE = Tuple{typeof(make_empty), Type{T}} where {T}
has_own_empty(type::Type) = which(make_empty, Tuple{Type{type}}).sig != GENERAL_EMPTY_SIGNATURE
write_kinds(kinds::Vector{Symbol}, counts::Dict{Symbol, Int}) = string(join(kinds, ", "), " ", join((:a, 2), "-"), " ", last(first(counts)))
write_short(values) = sprint(show, values; context = :compact => true)
describe_part(parts::Vector{Any}) = string("(", join((describe_part(part) for part in parts), " + "), ")")
describe_part(part) = part
function measure_steps(count::Int)
    rule = place -> 10 * measure_step(place)
    measure_step(place) = place == 0 ? count : rule(place - 1) + 1
    return rule(2)
end
"A record of one of two types, from two values. The function `change` gets a value too."
function make_open_record(is_note::Bool, change)
    type = is_note ? Note : get_type_without_text(Note)
    return type("ab", change(2))
end
get_type_without_text(type)::DataType = type
read_named_part(holder, note) = hasfield(typeof(holder), note.text) ? getfield(holder, note.text) : nothing
struct FieldName
    text::Any
end
is_blank_part(letters::Vector{Char}, first::Int, last::Int) = all(isspace, @view letters[first:last])

"The names at these places, in the order of the places."
take_names(names::Vector{String}, places::Vector{Int}) = names[places]
function change_names(names::Vector{String}, places::Vector{Int}, change)
    changed = copy(names)
    changed[places] = map(change, names[places])
    return changed
end

"The number with this count of digits."
round_number(number::Float64; digits::Integer = 1) = round(number; digits)
round_to_places(number::Float64) = round(number; sigdigits = 3)
"The truth value of a text, a path with the home folder, the text of an error of the system, and a name for a new file."
read_truth(text::AbstractString) = tryparse(Bool, text)
find_home_path(path::AbstractString) = expanduser(strip(path))
describe_error_number(code::Int) = Libc.strerror(code)
describe_small_error(code::Int32) = Libc.strerror(-code)
make_free_path(folder::String) = tempname(folder; cleanup = false)

"The names from `first` to `last` as one text."
join_part(names::Vector{String}, first::Int, last::Int) = join(@view(names[first:last]), ' ')
drop_up_to(items::Vector{String}, first) = items[(first + 1):end]
"The limits of a number are a range of `Float64`, and only the run knows its type."
list_limits() = Any[0.1:0.05:1.0, 1:5, nothing]
describe_limits(limits) = limits isa AbstractRange ? string(first(limits), " to ", last(limits), " by ", step(limits)) : "no limits"
list_axis_values() = collect(1.0:-0.25:0.0)
function write_marked(io::IO, text::String)
    write(io, "<", text, ">")
    return nothing
end
function measure_ends(count::Int, has_ends::Bool)
    ends = has_ends ? find_ends(count) : nothing
    has_ends && ends === nothing && return 0
    return has_ends ? ends.stop - ends.start : 1
end
find_ends(count::Int) = count == 0 ? nothing : (start = count, stop = 2 * count)
"A function that gets its methods from another package."
function measure_from_outside end
measure_known(items::Vector{Int}) = isempty(items) ? 0 : measure_from_outside(items)
"A place in the program, which can have a module."
struct CodePlace
    owner::Union{Module, Nothing}
    line::Int
end
get_place_line(place::CodePlace) = place.owner === nothing ? place.line : 0
join_open_texts(first::AbstractString, second::AbstractString) = ("<" * first * second * ">", first * second)

# ── questions for a method, and functions of the language as values ──

get_record_part(note::Note, place::Int, default) = place == 1 ? note.text : default
find_record_part(record, place) = applicable(get_record_part, record, place, "none") ? get_record_part(record, place, "none") : "no parts"
"The item at a place of a list, or `nothing` for a value that is no list."
function find_indexed_item(items, place::Int)
    applicable(length, items) && return 1 <= place <= length(items) ? items[place] : nothing
    return applicable(getindex, items, place) ? items[place] : nothing
end
has_written_form(value) = which(show, Tuple{IO, typeof(value)}).sig !== Tuple{typeof(show), IO, Any}
apply_to_all(action, items) = [action(item) for item in items]
list_texts(items::Vector{Int}) = apply_to_all(string, items)
read_clock(; now::Function = time) = now()
find_item(find, items, place) = find(items, place)
get_second(items) = find_item(getindex, items, 2)

"Whether each field of a value has a value that is a number, a text or a function that captures nothing."
function has_plain_fields(value)
    value isa Union{String, Module, Number} && return true
    value isa Function && return Base.issingletontype(typeof(value))
    value isa Union{AbstractArray, AbstractDict, Pair} && return all(part -> has_plain_fields(part), value)
    return all(place -> !isdefined(value, place) || has_plain_fields(getfield(value, place)), 1:nfields(value))
end

is_same_family(first, second) = Base.typename(typeof(first)) === Base.typename(typeof(second))
get_family(value) = Base.typename(typeof(value)).wrapper
get_stem(type) = type isa DataType ? type.name.wrapper : type

make_table(size, name) = Dict{Any, Any}((name, 1) => (; size, name), "b" => size)

get_color(::Val) = "black"
get_color(::Val{:dark}) = "gray"
get_color(::Val{3}) = "blue"
print_choice(::Val{K}, size::Int) where {K} = string(K, size)
find_color(name) = get_color(Val(name))
is_named_type(type) = (type isa DataType || type isa UnionAll) && nameof(type) === :Holder
has_choice(size) = hasmethod(print_choice, Tuple{Val{:dark}, typeof(size)})

struct Pack{A, B}
    first::A
    second::B
end
const NumberPack = Pack{<:Any, Int}
NumberPack(items::Vector) = Pack{Any, Int}(items[1], length(items))
NumberPack(first) = NumberPack(Any[first, first])
pack_twice(value) = NumberPack(value)
make_wide_shape(width::Int) = Shape(2 * width)

abstract type Tag{T} end
struct PlainTag{T} <: Tag{T}
    value::T
end
struct Page{S}
    tag::S
end
struct TagHolder{T}
    tag::Tag{T}
end
list_pages(holders::Vector{TagHolder}) = [Page(holder.tag) for holder in holders]

function join_backwards_in_loop(items)
    text = ""
    for item in Iterators.reverse(items)
        text = string(text, item)
    end
    return text
end
find_in_part(sizes::Vector{Int}, first::Int, last::Int) = findfirst(size -> size > 2, view(sizes, (first + 1):last))
list_numbers(count::Int) = (1:count, count:-1:1)

"The two branches give lists of two types, for a variable and for an argument."
function count_chosen(items, is_open::Bool)
    chosen = is_open ? Any[item for item in items] : Int[item for item in items]
    return length(chosen) + length(is_open ? Any["a", 1] : Int[1])
end

"Each branch has a variable of another type with one name, and no code outside of the branches names it."
function count_by_branch(text::String, is_short::Bool)
    if is_short
        part = length(text)
        return part + 1
    elseif text == "abc"
        part = length(text) / 2
        return part + 0.5
    else
        part = string(text, "!")
        return length(part) + 10
    end
end

"A text with the longer list, or with `false` when the list is full. The value has lines of its own, because `push!` gives none in Leia."
describe_growth(items::Vector{Int}, item::Int) = string("the list: ", length(items) < 2 && push!(items, item))

"Two of these symbols have the names of values."
list_answer_names() = (:true, Symbol("true"), Symbol("false"), :other)
has_no_arguments(items...; options...) = isempty(items) && isempty((; options...))
collect_shapes(shapes::Shape...) = collect(shapes)
function fill_similar(items::AbstractVector, copies::Vector{Any})
    list = similar(items, length(copies))
    for place in eachindex(copies)
        list[place] = copies[place]
    end
    return list
end

make_corner(x) = NamedTuple{(:x, :y)}((x, 1))
make_no_corner(has_type) = has_type ? NamedTuple{()}(()) : NamedTuple()

"A tuple with one name. The macro puts the type of the tuple itself into the code."
macro make_named(name, value)
    return :($(NamedTuple{(name,)})(($(esc(value)),)))
end

make_left_corner(x) = @make_named left x

list_answers(items) = apply_to_all(Returns(false), items)
"A function that gives one value for each count of arguments, in a loop and after it."
function list_fixed_answers(items)
    answers = Any[]
    for item in items
        found = item
        push!(answers, apply_to_all((_...) -> found, [1]))
    end
    return push!(answers, apply_to_all((parts...) -> nothing, [1]))
end

# A macro writes such methods for each function of a list.
struct Crowd
    members::Vector{Any}
end
Base.length(crowd::Crowd, items...; options...) = length(getfield(crowd, :members), items...; options...)
Base.getindex(crowd::Crowd, items...; options...) = getindex(getfield(crowd, :members), items...; options...)
Base.setindex!(crowd::Crowd, items...; options...) = (setindex!(getfield(crowd, :members), items...; options...); crowd)
Base.push!(crowd::Crowd, items...; options...) = (push!(getfield(crowd, :members), items...; options...); crowd)
Base.pop!(crowd::Crowd, items...; options...) = pop!(getfield(crowd, :members), items...; options...)
Base.iterate(crowd::Crowd, items...; options...) = iterate(getfield(crowd, :members), items...; options...)
Base.lastindex(crowd::Crowd) = length(crowd)
get_last_member(crowd::Crowd) = crowd[lastindex(crowd)]
has_only_numbers(items::Vector{Any}) = all(place -> items[place] isa Int, eachindex(items))
function change_crowd(first)
    crowd = Crowd(Any[first, "b"])
    push!(crowd, 3)
    crowd[2] = length(crowd)
    last = pop!(crowd)
    texts = String[]
    for member in crowd
        push!(texts, string(member))
    end
    return string(texts[1], texts[2], last, crowd[1])
end

# A list of its own with a type for its members.
struct Team{T}
    members::Vector{T}
end
Base.length(team::Team) = length(team.members)
Base.iterate(team::Team, state = 1) = iterate(team.members, state)
Base.eltype(::Type{<:Team{T}}) where {T} = T
list_members(team) = collect(team)
measure_team(team, wanted) = (sum(member -> member * 2, team; init = 1), sum(member -> member > 1, team), wanted in team, minimum(size -> -size, values(Dict(:first => first(team)))))
Base.keys(team::Team) = eachindex(team.members)
Base.getindex(team::Team, place::Int) = team.members[place]
find_members(team, wanted) = (findfirst(member -> member >= wanted, team), findlast(member -> member <= wanted, team), Any[wanted, team...])
list_swaps(swaps; more = ()) = Pair{Any, Any}[swaps..., more...]
make_first_team() = Team{Any}(Any[1, "near"])
"A tuple of two arguments as the value and as the place of a list whose type only the run knows, and one with names."
put_corner!(table, key, a, b) = (table[key] = (a, b); table[(b, a)] = key; table[:named] = (left = a, right = b); table)
"A list of pairs whose values have different types, and one whose values have the same type."
list_message_parts(name::String, count::Int) = (["name" => name, "count" => count], ["kind" => "box", "form" => "flat"])
count_team_values(first, second, others...) = (first, second, length(others))
"The parts of a list of the program as the arguments of a call, and those of a text, a tuple and a list."
count_all_values(others) = count_team_values(make_first_team()..., others...)
get_only_member(team) = only(team)
count_places(items) = length(eachindex(items))

struct Length{T}
    size::T
    unit::String
end
(::Type{Length{Int}})(size::Int) = Length{Int}(size, "mm")
double_length(size::Int) = Length{Int}(2 * size)

# ── functions for lists and pairs ──

find_last_large(sizes::Vector{Int}, limit::Int) = findlast(size -> size > limit, sizes)
put_at(items::Vector{Int}, place::Int, item::Int) = insert!(copy(items), place, item)
drop_at(items::Vector{Int}, place::Int) = deleteat!(copy(items), place)
sort_down(items::Vector{Int}) = (sort(items; rev = true), sortperm(items; by = item -> -item), minmax(items[1], items[2]))
get_sides(pair::Pair) = (last(pair), first(pair))
copy_open(items) = (Vector{Any}(items), collect(Any, items))
get_least(records) = minimum(record.size for record in records)
print_size(io::IO, size::Int) = print(io, "size ", size)
show_size(io::IO, size) = size === nothing || print_size(io, size)

# ── tuples whose types only the run knows ──

"Boxes with the places of two corners."
struct Area
    boxes::Vector{NTuple{4, Int}}
end
"The corners of one box, and a name."
struct NamedBox
    corners::NTuple{4, Int}
    name::Symbol
end

"The corners in a list or in a tuple of another type as a tuple of four numbers."
make_corners(items) = NTuple{4, Int}(items)
is_inside(inner::NTuple{4, Int}, outer::NTuple{4, Int}) = outer[1] <= inner[1] && outer[2] <= inner[2] && outer[3] >= inner[3] && outer[4] >= inner[4]
move_box(box::NTuple{4, Int}, offset::NTuple{2, Int}) = (box[1] + offset[1], box[2] + offset[2], box[3] + offset[1], box[4] + offset[2])
count_sides(box::NTuple{4, Int}) = 4
count_sides(size::Int) = 1

"Adds a box that no other box of the area holds, and removes the boxes inside of it."
function take_box!(area::Area, box::NTuple{4, Int})
    any(other -> is_inside(box, other), area.boxes) && return length(area.boxes)
    filter!(other -> !is_inside(other, box), area.boxes)
    push!(area.boxes, box)
    return length(area.boxes)
end
function find_moved_box(boxes::Dict{Int, NTuple{4, Int}}, number::Int, offset)
    box = get(boxes, number, nothing)
    return box === nothing ? nothing : move_box(box, offset)
end
name_box(corners, name) = NamedBox(corners, name)
count_both_sides(box::NTuple{4, Int}, size::Int) = count_sides(box) + count_sides(size)

# ── two lists together, and calls with a point ──

"Two texts go through the loop together, letter by letter."
function has_same_letters(text::AbstractString, other::AbstractString)
    for (letter, another) in zip(text, other)
        letter == another || return false
    end
    return true
end
"The smallest step between two lists, and the places of a text and of two lists with one length."
find_smallest_step(items, others) = minimum(other - item for (item, other) in zip(items, others))
list_letter_places(text::String) = [place for place in eachindex(text) if text[place] != ' ']
function add_shared_products(items::Vector{Float32}, others::Vector{Float32})
    total = 0.0f0
    @inbounds @simd for place in eachindex(items, others)
        total += items[place] * others[place]
    end
    return total
end
"A part of a list without a copy, a check that is only a hint, and the folder of this file."
sum_middle(items::Vector{Int}) = measure_part(@view items[2:end-1]) + measure_part(@view items[1:1])
measure_part(items::AbstractVector) = sum(items) + 10 * length(items)
function get_checked_item(items::Vector{Int}, place::Int)
    @boundscheck checkbounds(items, place)
    return items[place]
end
get_sample_folder() = basename(@__DIR__)
"The bytes of texts and of a list with numbers, as a file has them."
function write_number_file(texts::Vector{String}, numbers::Vector{Float32})
    buffer = IOBuffer()
    for text in texts
        write(buffer, Int32(ncodeunits(text)))
        write(buffer, codeunits(text))
    end
    write(buffer, numbers)
    return take!(buffer)
end
"The value of a `Val`, the names of the fields of a type with parameters, and a tuple from a rule."
get_kind_name(kind::Val) = string("kind ", only(typeof(kind).parameters))
has_ticket_field(name::Symbol) = name in fieldnames(Ticket)
take_three_bytes(text::String) = (bytes = codeunits(text); ntuple(place -> place <= length(bytes) ? reinterpret(Int8, bytes[place]) : Int8(0), 3))
count_marked_texts(texts::Vector{String}, mark) = (count(startswith(mark), texts), count(endswith("b"), texts), count(contains(mark), texts), count(occursin("a b"), texts))
has_same_items(items, others) = all(item === other for (item, other) in zip(items, others))
count_own_places(items) = count(((place, item),) -> place == item, enumerate(items))
add_moved_boxes!(boxes::Vector{NTuple{4, Int}}, others, offset) = append!(boxes, (move_box(box, offset) for box in others if box !== nothing))
"Runs a list of steps, one of them for each name."
function run_steps(names)
    done = String[]
    for step in (() -> push!(done, "first"), (() -> push!(done, name) for name in names)..., () -> push!(done, "last"))
        step()
    end
    return done
end

"The products of two lists, and the numbers with their places."
function add_products(items, others)
    total = 0
    for (item, other) in zip(items, others)
        total += item * other
    end
    for (index, (left, right)) in enumerate([(1, 2), (3, 4)])
        total += index * left * right
    end
    for (index, place) in enumerate(eachindex(items))
        index == place || return -1
    end
    return total
end

"The places of the texts that are longer than `size`."
find_long_texts(texts::Vector{String}, size::Int) = [index for (index, text) in enumerate(texts) if length(text) > size]

"The least left side and the greatest right side of boxes with four numbers."
compute_outer_sides(boxes::Vector{NTuple{4, Int}}) = (minimum(left for (left, _, _, _) in boxes), maximum(box[3] for box in boxes))
find_most_letters(texts) = maximum(length(text) for text in texts if !isempty(text))
list_kinds(items) = unique(item isa Int for item in items)

subtract_sides(left::NTuple{2, Int}, right::NTuple{2, Int}) = max.(0, left .- right)
has_sides(sides) = sides .> 0
measure_texts(texts::Vector{String}) = length.(texts)

"The names as texts. The list of no names has the type of the texts too."
list_name_texts(names) = String.(names)
has_text_list(names) = list_name_texts(names) isa Vector{String}

# ── tuples whose parts have types that only the run knows ──

round_corners(corners) = Tuple{Int, Int}[(round(Int, corner[1]), round(Int, corner[2])) for corner in corners]

"The rectangle around the points, and the points that are above its middle."
function split_points(points::Vector)
    frames = NTuple{4, Int}[]
    above = Tuple{Int, Int}[]
    frame = (minimum(point[1] for point in points), minimum(point[2] for point in points), maximum(point[1] for point in points), maximum(point[2] for point in points))
    push!(frames, frame)
    for point in points
        point[2] > div(frame[2] + frame[4], 2) && push!(above, (point[1], point[2]))
    end
    return frames, above
end

struct BoxMove
    offset::NTuple{2, Int}
    guard::Any
end
make_box_move(x::Int, origin, guard) = BoxMove((x - origin[1], x - origin[2]), guard)

"The place of the smallest rank. The first part of a rank decides, and then the second one."
function find_best_rank(ranks)
    found, found_rank = 0, (0, 0)
    for (place, rank) in enumerate(ranks)
        own_rank = (rank[1] == 1 ? 0 : 1, rank[2])
        if found == 0 || own_rank < found_rank
            found, found_rank = place, own_rank
        end
    end
    return found
end

"The constructor gets a dictionary of another type than the field, and Julia converts it."
struct PlaceNotes
    places::Dict{Int, Any}
    names::Vector{Any}
end
PlaceNotes() = PlaceNotes(Dict{Int, Int}(), String[])
add_note!(notes::PlaceNotes, place::Int, note) = (notes.places[place] = note; push!(notes.names, note); length(notes.places) + length(notes.names))

# ── numbers ──

const SQUARE_MOVE = BoxMove((2, sum([number * number for number in 1:4])), nothing)
add_square_sum(number::Int) = number + SQUARE_MOVE.offset[2]

make_typed_table(::Type{K}, pairs::Pair...) where {K} = Dict{K,Int}(pairs...)
set_part!(numbers::Vector{Int32}, start::Int, values) = (numbers[start:start+1] .= values; numbers)
add_to_each!(numbers::Vector{Float64}, number) = (numbers .+= number)
copy_each!(numbers::Vector{Int}, values) = (numbers .= values; sum(numbers))
measure_line(x::Float64, y::Float64) = (hypot(x, y), sincosd(x), isinteger(y))
measure_circle(radius) = 2pi * radius - pi / 2
scale_bits(value::UInt8, mask::UInt64) = (UInt64(value) * ((UInt64(1) << count_ones(mask)) - 1) ÷ 0xff) << trailing_zeros(mask)
get_wide_edge(a::Int32, b::Int32) = max(0, max(a, b) - min(a, b))
join_second_parts(pairs::Vector) = reduce(vcat, (pair[2] for pair in pairs); init = Int[])
get_outer_side(a::Int, b::Int, c::Int, d::Int) = max(a, b, c, d) - min(a, b, c, d)
drop_repeats!(texts::Vector{String}) = unique!(texts)

find_name(names, name::Symbol) = findfirst(==(name), names)
get_part_or(parts, place::Int, other) = place <= length(parts) ? parts[place] : other
"Whether a list has a part at a place. The part can be `nothing`."
has_part(parts, place::Int) = get_part_or(parts, place, missing) !== missing && !ismissing(get_part_or(parts, place, missing))
is_equal_to_missing(value) = isequal(value, missing)
drop_value(items::Vector{Int}, value::Int) = filter!(!=(value), copy(items))
count_missing(items) = count(isnothing, items)
is_blank(text::String) = all(isspace, text)
has_control_sign(text::String) = any(iscntrl, text)
get_high_byte(number::UInt16) = number >> 8
drop_first(values::Tuple) = Base.tail(values)
change_part(values::NTuple{3, Int}, place::Int) = Base.setindex(values, 0, place)
keep_small(values, limit::Int) = Tuple(value for value in values if value < limit)
make_tuple(items) = Tuple(items)
put_first!(items::Vector{Int}, others) = prepend!(items, others)
find_largest(items::Vector{Int}) = argmax(items)

"Each part of the target gets a box of its own."
function make_two_slots()
    left, right = (Ref{Int}(1) for _ in 1:2)
    left[] = 5
    return (left[], right[])
end

# ── forms for the start of an application ──

"A function of the library as the default value of a keyword, and a function that `Base` does not export as a value."
measure_stamps(count::Int; now::Function = time) = [now() > 0 for _ in 1:count]
find_names(texts::Vector{String}) = filter(Base.isidentifier, texts)

"The pair of a call has the type `Pair{DataType, Int}`, and Julia converts it."
make_number_row() = Int => 1
list_type_rows(others) = Pair{Type, Any}[String => "a", make_number_row(), others[1]]

is_after(one::String, other::String) = one > other

"Only a call gives the type of the list."
function collect_values_of(items, T::Type)
    found = T[]
    for item in items
        item isa T && push!(found, item)
    end
    return found
end

"No type is the domain of a plain text, so its seed is an empty text."
is_below(type::Type, limit::Type = Union{}) = type <: limit
make_seed(::Type{Union{}}) = ""
make_seed(type::Type) = type()

const SAMPLE_STEPS = (first = (1, 2.5), second = (3, 4.5))
make_named_steps(start::Float64) = Dict{Symbol, NTuple{3, Float64}}(:base => (start, 1.0, 2.0), (name => (step, step + number, start) for (name, (number, step)) in pairs(SAMPLE_STEPS))...)
join_three(one::Tuple, other, third) = map((a, b, c) -> string(a, b, c), one, other, third)
measure_angle(x::Float64, y::Float64) = (atan(y, x), cbrt(x))

"A tuple with names that is a part of another one."
describe_sides(size) = (title = "box", sides = (left = size, right = 2))
get_left_side(size) = describe_sides(size).sides.left

"The lists of pairs take pairs of other types."
function list_name_sizes(names)
    sizes = Pair{Symbol, Any}[]
    for name in names
        push!(sizes, name => length(string(name)))
    end
    push!(sizes, make_name_size(:last))
    return sizes
end
make_name_size(name::Symbol) = name => 1.5
join_rows(rows, others) = vcat(rows, others, rows)

"The names of a function that the rules name, as a function without arguments."
list_known_signs() = list_method_names(get_sign_text)

"A list of pairs from outside changes the type of a pair that it takes."
add_type_rows!(rows, name) = (push!(rows, Int => name); pushfirst!(rows, String => name); push!(rows, Bool => name, Char => name); rows)
copy_type_rows(rows) = Pair{Type, Any}[String => "a", rows...]
function change_name_sizes!(sizes, place::Int)
    sizes[place] = sizes[1].second > 1 ? sizes[1] : :small => 0.5
    return sizes
end

"A type in the place of a function, and the function for a part that is not there."
sum_as_numbers(weights) = sum(Float64, weights)
get_seed(options::NamedTuple) = get(Blank, options, :seed)

"Each value with an own `iterate` has a first value."
visit_values(visit, items) = (foreach(visit, items); first(items))

"No code of the program has a method for this function."
function find_outside_mark end
find_mark_of(name::Symbol) = applicable(find_outside_mark, Val(name)) ? find_outside_mark(Val(name)) : "no mark"
count_outside_mark(count::Int) = find_outside_mark(count)
count_marks_with(count::Int; is_wide::Bool = false) = count == 0 ? 0 : find_outside_mark(count; is_wide = is_wide)

"A type with a parameter that no field shows, so Julia has no method for the call of the type without its braces."
struct ShelfLabel{T}
    texts::Vector{String}
    size::Int
end
ShelfLabel(; texts = String["a"], size = 1) = ShelfLabel(texts, size)

"Two calls that no method takes, because of the count of the values and because of a type, and a call that takes only some values."
add_marks(left::Int, right::Int; scale = 1) = (left + right) * scale
add_three_marks(first, second) = add_marks(first, second, 3)
add_text_mark(count) = add_marks(count, "a"; scale = 2)
add_known_mark(count) = add_marks(count, 1)

"The first line of the message of the exception that `run` throws."
function read_failure(run)
    text = try
        string(run())
    catch problem
        sprint(showerror, problem)
    end
    return string(first(eachsplit(text, '\n')))
end
list_call_failures() = String[read_failure(() -> add_three_marks(1, 2)), read_failure(() -> add_text_mark(1)), read_failure(() -> count_outside_mark(4)), read_failure(() -> count_marks_with(4; is_wide = true)),
    read_failure(() -> ShelfLabel()), read_failure(() -> add_known_mark(1))]

"Messages of Leia about an item of a list, about the value of a symbol, and about a result."
list_named_shapes(name, shape) = Tuple{String, Shape}[(name, shape)]
function list_wide_sizes(width, height)
    sizes = Union{Nothing, Tuple{Int, Int}}[]
    push!(sizes, nothing)
    push!(sizes, (width, height))
    sizes[1] = (height, width)
    return sizes
end
function list_named_steps(item, parent)
    rows = @NamedTuple{item::Any, steps::Vector{Any}, parent::Int}[]
    push!(rows, (item = item, steps = Any[parent], parent = parent))
    return rows
end
function list_rest_of(item, steps::Vector{Int})
    found = Tuple{Any, Vector{Any}}[]
    push!(found, (item, steps[2:end]))
    return found
end
list_language_words() = (:in, :isa, :where, :inner)
has_good_bytes(letter) = isvalid(letter)
hide_type(value) = Base.inferencebarrier(value)
"A tuple with a part of an open type for a field, and parts of a text as the items of a list."
mutable struct LastReading
    result::Union{Nothing, Tuple{Float64, Vector{Int}}}
end
keep_reading!(reading::LastReading, values) = (reading.result = (1.5, values); reading)
split_key_words(text::AbstractString) = String[name for name in split(text, "+") if !isempty(name)]
"The text takes the bytes out of the list."
take_first_text!(bytes::Vector{UInt8}, count::Int) = (text = String(bytes[1:count]); deleteat!(bytes, 1:count); text)
take_all_text!(bytes::Vector{UInt8}) = (text = String(bytes); (text, length(bytes)))
make_small_symbol(letter::Char) = Symbol(lowercase(letter))
"The symbols of three values, where one is a symbol already and one is a text."
join_symbols(name::Symbol, size::Int, title::String) = (Symbol(name), Symbol(size), Symbol(title))
hash_open(parts, start::UInt) = foldl((made, part) -> hash(part, made), parts; init = start)
struct PartBag
    parts::Vector{Any}
end
Base.hash(bag::PartBag, start::UInt) = hash_open(bag.parts, start)

"Types with a part that only the run knows."
struct RowKeep{T}
    items::Vector{T}
    count::Int
end
struct ItemKind{T} end
struct ShapeKeep{T <: Shape}
    shape::T
end
keep_items(items, others) = RowKeep{eltype(items)}(others, length(others))
keep_first(items, others) = RowKeep{isempty(others) ? Any : typeof(first(others))}(items, 1)
function keep_shape(shape)
    type = typeof(shape)
    return ShapeKeep{type}(shape)
end
find_item_kind(item) = ItemKind{typeof(item)}
is_kind_of(kind, item) = kind === find_item_kind(item) && ItemKind{typeof(item)}() isa kind
choose_items(items, places) = eltype(items)[items[place] for place in places]
list_same_type(items, a, b) = eltype(items)[a, b]

"A type with the name of a type in the library of Leia, which a replacement names."
struct Event
    place::Int
end
move_event(event, step) = event
move_event(event::Union{Event, Note}, step::Int) = Base.typename(typeof(event)).wrapper((name === :text ? event.text : getfield(event, name) + step for name in fieldnames(typeof(event)))...)

"A type in the place of a function, and an own list in a field with an open type."
struct NoteList <: AbstractVector{Note}
    notes::Vector{Note}
end
Base.size(list::NoteList) = (length(list.notes),)
Base.getindex(list::NoteList, place::Int) = list.notes[place]
"A list with a method for a write, which keeps the place of each write."
struct CountedList <: AbstractVector{Int}
    items::Vector{Int}
    places::Vector{Int}
end
Base.size(list::CountedList) = (length(list.items),)
Base.getindex(list::CountedList, place::Int) = list.items[place]
Base.setindex!(list::CountedList, item, place::Int) = (push!(list.places, place); list.items[place] = item)

"A write into a list that has no method for it, with the type and without it."
replace_first_note!(list::NoteList, note) = (list[1] = note; list)
replace_first_item!(list, item) = (list[1] = item; list)
explain_write(list, item) = try replace_first_item!(list, item); "written" catch exception; sprint(showerror, exception) end
struct NoteShelf
    make::Any
    notes::Any
end
NoteShelf(notes; make = Note) = NoteShelf(make, notes)
add_note(shelf::NoteShelf, text, size) = Any[shelf.notes..., shelf.make(text, size)]
make_twice(builder, text) = (builder(text, 1), builder(text, 2))
make_two_notes(text) = make_twice(Note, text)
function drop_letters(text::String, count::Int)
    builder() = text
    return builder()[(count + 1):end]
end
keep_long(words) = filter(word -> length(word) > 1, words)
list_named_rows(rows) = [row::NamedTuple for row in rows]

"The variable `reverse` has the name of a function that the method calls."
order_items(items, reverse::Bool) = reverse ? Base.reverse(items) : items
function pair_sizes(items)
    found = Pair{String, Real}[]
    for item in items
        push!(found, string("item ", length(found)) => item.size)
    end
    return found
end
measure_values(table) = (minimum(values(table)), maximum(values(table)))
function count_lines_with(text, mark)
    found = falses(3)
    for (place, line) in enumerate(eachsplit(text, '\n'))
        found[place] = startswith(line, mark)
    end
    return count(found)
end

"The variables of the environment."
function change_variable(name::String, value)
    old = get(ENV, name, "none")
    ENV[name] = value
    changed = (haskey(ENV, name), ENV[name])
    delete!(ENV, name)
    return old, changed, haskey(ENV, name)
end
is_known_process() = getpid() > 0 && homedir() == ENV["HOME"]

# ── lists as arguments ──

count_others(first, others...) = (first, length(others))
count_all(items) = count_others(items...)
count_twice(items, value) = count_others(value, items..., items...)
put_between(items, value) = Any[items..., value, items...]
count_halves(sizes::Vector{Int}) = count_others((size / 2 for size in sizes)...)
draw_text(text::String; size::Int = 12, color::String = "black") = string(text, " ", size, " ", color)
draw_title(text::String; size::Int = 20, options...) = draw_text(text; size, options...)
draw_known(text::String; options...) = haskey(options, :size) ? draw_text(text; options...) : draw_text(text; size = 1, options...)
draw_later(text::String; options...) = () -> draw_text(text; options...)
name_options(; options...) = (; kind = "title", options...)
list_options(; options...) = [name for (name, value) in options]
"The other keywords go into a list, and a call gets them too."
function draw_counted(text::String; options...)
    others = [name for (name, value) in options if name !== :size]
    more = (color = string(length(others)),)
    return draw_text(text; options..., more...)
end

"A call gets the pairs of a rule as its keywords."
draw_given(text::String, options) = draw_text(text; (name => value for (name, value) in pairs(options) if value !== nothing)...)

# ── local functions and closures ──

"A closure and a local function whose last values have a default value."
make_label_maker(start) = (name, ending = start, count::Int = length(ending)) -> string(start, name, ending, count)
label_twice(start) = (make = make_label_maker(start); (make("a"), make("a", "bc"), make("a", "b", 7)))
function get_shares(total::Int)
    get_share(part, whole = total, scale::Int = 10) = scale * part ÷ whole
    return get_share(1), get_share(1, 2), get_share(1, 2, 100)
end

"A local function with a method for each kind of value. One method calls the other one, and the order of the methods has no effect."
function measure_kinds(values, lengths::Dict{String, Int})
    measure(value) = -1
    function measure(place::Int)
        place > length(values) && return 0
        value = values[place]
        value isa Int && return value
        measure(value)
    end
    measure(text::AbstractString) = get(lengths, text, length(text))
    measure(value::Integer) = 100
    return [measure(place) for place in 1:(length(values) + 1)], measure("abc"), measure(0x01)
end
function get_outer_kind(value)
    kind(::Int, ::Any) = "a number first"
    kind(::Nothing, text::String) = string("only ", text)
    return kind(value, 1.5), try kind(nothing, 2.5) catch exception; exception isa MethodError end, kind(nothing, "a")
end

"No method of `kind` is the most exact one for a number and a text, so no function can stand for both."
function get_unclear_kind(value)
    kind(::Int, other) = "a number first"
    kind(other, ::String) = "a text last"
    return kind(value, 1.5)
end

# ── sets, joined lists, pairs and digits ──

collect_even_sides(boxes::Vector{Box}) = Set(box.width for box in boxes if iseven(box.width))
collect_numbers(items) = Set{Int}(item for item in items if item isa Int)
collect_kinds(items) = Set(item isa Int ? "number" : "text" for item in items)
join_sides(first::Int, others::Vector{Int}) = [first; others; first + 1; others[1:1]]
join_others(others::Vector{Int}, last::Int) = [others; last]
list_option_pairs(options::NamedTuple) = [string(name, "=", value) for (name, value) in pairs(options)]
sum_counts(counts::Dict{String, Int}) = sum(length(name) * count for (name, count) in pairs(counts))
write_digits(number) = (string(number; base = 16, pad = 4), string(number, base = 2), string(number; pad = 3))

# ── sessions ──

"Runs each text of a session, and prints it with its value. A text that starts with `#` has none."
function print_session(io::IO, layer::Module, texts::Vector{String})
    session = Module(:Session)
    Core.eval(session, :(const $(nameof(layer)) = $layer))
    for text in texts
        println(io, "> ", text)
        startswith(text, "#") && continue
        value = Core.eval(session, Meta.parse(text))
        value === nothing || println(io, Base.invokelatest(repr, value))
    end
    return nothing
end

get_first_field(value) = isdefined(value, 1) ? getfield(value, 1) : nothing
list_first_fields(value, count::Int) = Any[getfield(value, place) for place in 1:count]

indent_text(text::String, depth::Int) = "  " ^ depth * text
underline_text(text::String) = string(text, '=' ^ length(text))
repeat_mark(count::Int) = get_mark() ^ count

"The name of the field has an open type."
read_field(value, name) = getproperty(value, name)
describe_fields(T, names = fieldnames(T)) = join(["$name $(fieldtype(T, name))" for name in names], ", ")
write_field!(value, name, part) = setproperty!(value, name, part)

"The order of two tuples whose types are not equal."
is_rank_after(size, name, other) = (size, name) > other

"A struct with an order of its own, which compares two tuples."
struct ReleaseMonth
    year::Int
    month::Int
end

Base.isless(a::ReleaseMonth, b::ReleaseMonth) = isless((a.year, a.month), (b.year, b.month))

"Whether the first release comes before the second one."
is_released_before(one::ReleaseMonth, other::ReleaseMonth) = isless(one, other)

"The count of the new array has an open type."
function list_open_items(items)
    result = Vector{Any}(undef, length(items))
    for (place, item) in enumerate(items)
        result[place] = item
    end
    return result
end

"A colour. Its cover has a value when the call gives none."
struct Tint
    red::Float64
    green::Float64
    blue::Float64
    cover::Float64
end
Tint(red, green, blue) = Tint(red, green, blue, 1.0)
"Only the run knows how many values the list has."
make_tint(bytes, cover) = Tint((byte / 100 for byte in bytes)..., cover)
join_tint(parts) = Tint(0.5, parts...)

"A reference without a value, until a text comes."
function find_last_text(items)
    found = Ref{Any}()
    found[] = "none"
    for item in items
        item isa String && (found[] = item)
    end
    return found[]
end

"The members of a collection of the program, and a number as a collection with one item."
collect_members(first) = collect(Crowd(Any[first, "b"]))
find_place_item(items, place::Int) = hasmethod(get, Tuple{typeof(items), Int, Nothing}) ? get(items, place, nothing) : "no items"

"A dictionary whose values are tuples with names. The key has an open type."
function count_by_name(items)
    entries = Dict{Any, NamedTuple}()
    for item in items
        entry = get!(() -> (name = item, count = 0), entries, item)
        entries[item] = (name = item, count = entry.count + 1)
    end
    return [entries[item].count for item in items]
end

"One text from two texts whose types are open."
join_open(left::AbstractString, right::AbstractString) = left * right

"The number that two texts have together, or `nothing`."
function read_joined_number(left::AbstractString, right::AbstractString)
    text = join_open(left, right)
    isempty(text) && return nothing
    return something(tryparse(Int, text), tryparse(Float64, text), Some(nothing))
end

"A call of `write` with a character, and one with three values."
function write_letters(letters::String)
    io = IOBuffer()
    count = 0
    for letter in letters
        letter == 'a' ? (count += write(io, "<", string(letter), ">")) : (count += write(io, letter))
    end
    return (count, String(take!(io)))
end

"The closure `measure` reads a local function that stands behind it."
function measure_early(texts)
    measure = text -> get_size(text)
    function get_size(text)
        return text isa Vector ? sum(Int[get_size(part) for part in text]; init = 0) : length(text)
    end
    return measure(texts)
end

"The variable `place` has a number first, and then it has a function."
function find_place_twice(texts, has_number::Bool)
    if has_number
        place = length(texts)
        return place + 1
    end
    place(index) = texts[index]
    return place(1)
end

"The call names the type of the items."
struct Crate{T, S}
    items::Vector{T}
    size::S
end
Crate{T}() where {T} = Crate{T, Int}(T[], 0)
Crate() = Crate{Any}()

"Each pair gets the types of the list."
list_shape_pairs(pairs) = collect(Pair{Type, Any}, pairs)

"A list with two structs, and a list from a rule whose values have two types."
list_two_records(name, size) = [Note(name, size), Envelope(size)]
list_two_notes(name, size) = [Note(name, size), Note(name, size + 1)]
list_mixed_values(items) = [item isa Int ? Box(item) : Note(item, 1) for item in items]
"The type that a list has for its items."
write_item_type(items) = string(nameof(eltype(items)))

"Only the run knows the type `kind`, and the code in front of the call handles each value that comes."
function build_shape(kind::Type, side)
    kind === Box && return Box(side)
    return kind(side)
end

find_field_place(value, name::Symbol) = Base.fieldindex(typeof(value), name, false)

"The jumps of a loop out of a `try` that gives a variable its value. The jumps of the loop inside stay there."
function add_readings(texts::Vector{String})
    total = 0
    for text in texts
        number = try
            text == "stop" && break
            for letter in text
                letter == '1' && continue
                letter == '#' && break
            end
            parse(Int, text)
        catch
            continue
        end
        total += number
    end
    return total
end

"The method of a wider type, with a keyword."
name_scaled(::Shape; factor = 1) = string("a shape times ", factor)
name_scaled(box::Box; factor = 1) = string(invoke(name_scaled, Tuple{Shape}, box; factor), " with width ", box.width)

"A function of the library can give `missing` back."
has_mark(value) = ismissing(something(value, missing))

"Control characters in a constant and in texts, also the one with the number 0."
const CLEAR_LINE = "\e[2K"
const TEXT_END = "end\0"
list_signs(name::String) = (CLEAR_LINE, "\x7f\u0085a", "\e1$name\a", "a\0b\0", TEXT_END)

"Two constants whose constructor gives a value of an open type in Leia."
const NUMBER_COUPLE = Couple(1, "one")
const TWO_COUPLES = (NUMBER_COUPLE, Couple("two", 2; is_swapped = true))
name_couples() = string(NUMBER_COUPLE.last_part, TWO_COUPLES[2].last_part)

"The two functions call each other, and the first one gives a closure. So Leia needs a type for its result."
make_shrinker(size::Int) = () -> size > 1 ? shrink_box(size - 1) : Box(size)
shrink_box(size::Int) = make_shrinker(size)()

"A default value whose function gives a value of an open type in Leia."
find_shared_box(name) = name === :shared ? Box(6) : nothing
measure_default(factor::Int; box::Box = find_shared_box(:shared)) = factor * box.width
measure_first(box::Box = find_shared_box(:shared)) = box.width

"Arguments without a name that have default values."
count_corners(::Box, ::Int = 0, _ = "none") = 4

"Short forms of a question for the items of a list, and a sort with the name of its method."
is_other_kind(kind::Symbol) = kind ∉ (:box, :label)
keep_known!(items::Vector{Int}, known::Vector{Int}) = filter!(in(known), items)
sort_by_width!(boxes::Vector{Box}) = sort!(boxes; by = box -> box.width, alg = MergeSort)

"Places that take only a `String` in Leia. Julia changes a part of a text into a `String` there."
function read_point_text(text::String)
    parts = split(text, ',')
    number = tryparse(Int, parts[1])
    names = String[parts[2]]
    push!(names, parts[1])
    names[1] = parts[1]
    for part in parts
        push!(names, part)
    end
    return (number, names, Symbol(parts[2]), Label(1, parts[2]), isempty(parts[2]))
end

function find_last_word(text::String)
    word = isempty(text) ? "" : last(split(text, ' '))
    return word * "."
end

function find_first_word(text::String)::String
    parts = split(text, ' ')
    return parts[1]
end

"A constant list, which is a function in Leia. A method that changes it has no text, because the change has no effect there."
struct SideName
    name::String
    place::Int
end
const SIDE_NAMES = SideName[SideName("top", 1), SideName("bottom", 2)]
get_side_name(place::Int) = SIDE_NAMES[place].name
copy_side_name!(names::Vector{SideName}, place::Int) = (push!(names, SIDE_NAMES[place]); length(names))
add_side_name!(name::String) = (push!(SIDE_NAMES, SideName(name, 3)); nothing)
drop_side_names!(name::String) = filter!(side -> side.name != name, SIDE_NAMES)
change_side_name!(name::String) = (SIDE_NAMES[1] = SideName(name, 1); nothing)

"The only method of this function throws, and two functions use its value. Another program can add a method that gives one."
find_marker(kind, item) = error("no marker for ", kind)
function use_marker(kind, item, limit::Int)
    limit > 1 && return item
    marker = find_marker(kind, item)
    return marker === nothing ? item : marker
end
name_marker(kind) = string("the marker ", find_marker(kind, 1))

"The names of the fields have an open type."
function count_set_fields(value, names)
    count = 0
    for name in names
        isdefined(value, name) && (count += 1)
    end
    return count
end

"A task that can be missing. `fetch` gives `nothing` back, and `wait` has no method for it."
struct LateWork
    task::Union{Nothing, Task}
end
fetch_work(work::LateWork) = fetch(work.task)
finish_work(work::LateWork) = (wait(work.task); istaskdone(work.task::Task))

"How many parts of a value have another value than `nothing`. The value can be a struct or a tuple, whose names are numbers."
function count_given_parts(value)
    count = 0
    for name in fieldnames(typeof(value))
        getfield(value, name) === nothing || (count += 1)
    end
    return count
end

"The fields of a type that only the run knows, without those of the state of a view."
list_content_fields(T) = [name for name in fieldnames(T) if name !== :selection]
get_field_kind(T, name::Symbol) = T === nothing ? Any : fieldtype(T, name)
has_content_field(T, name::Symbol) = hasfield(T, name)

"Lists of literals whose types have no common concrete type."
list_mixed_literals() = (["cut it", nothing, "sort"], [1, "a"], [:a, nothing])
"Lists whose rows are literals with different types."
list_pair_rows() = ["near" => ("a", nothing), "far" => (nothing, "b")]
list_mixed_rows() = ([(:run, "D", nothing), (:stop, "D", 1.5)], [((:a, :b, :c), 1.5), ((:d,), 2.5)], ["near" => 1, "far" => 2.5])
list_literal_rows() = [(name = :run, rows = [("D", nothing), ("E", "x")]), (name = :stop, rows = [("D", 1.5)])]

"A search with a test, or with a text or a regular expression. The small library has no regular expression."
count_matches(items::Vector{String}, test) = count(test, items)
count_matches(items::Vector{String}, query::Union{AbstractString, Regex}) = count_matches(items, item -> occursin(query, item))
"Without `Regex`, the second method would have the signature of the first one."
describe_query(query::AbstractString) = string("the text ", query)
describe_query(query::Union{AbstractString, Regex}) = "a regular expression"
"A keyword is no part of the signature, so each of these two methods stays without `Regex`."
measure_title(title::String; query::Union{Regex, Nothing} = nothing) = query === nothing ? length(title) : 0
struct TitleRow
    size::Int
    title::String
end
TitleRow(title::String; query::Union{Regex, Nothing} = nothing, more...) = TitleRow(measure_title(title; query), title)
"Without `Regex`, this constructor would have the signature of the one above."
TitleRow(title::Union{String, Regex}) = TitleRow(0, "a regular expression")
mutable struct WorkState
    process::Union{Base.Process, Box, Nothing}
    count::Int
end
start_work(box) = (state = WorkState(nothing, 0); state.process = box; state.count += 1; state)
"A test for a type without a value is false, so the branch that needs it goes away."
is_expression(query::Union{AbstractString, Regex}) = query isa Regex
function measure_query(query::Union{AbstractString, Regex}, command = nothing)
    command isa Cmd && (command = command.exec)
    text = query isa Regex ? query.pattern : String(query)
    if query isa Regex
        return -length(text)
    elseif isempty(text) && !(command isa Cmd)
        return 0
    end
    return length(text)
end
make_expression(query::AbstractString) = Regex(query)
"Values whose types only the run knows, and a joined list that does not start with a list."
list_views(left, right) = [left, right]
join_edges(count::Int, places) = vcat(0, count, places)
name_outcome(outcome) = outcome isa Test.Broken ? "broken" : string(outcome)
"The program has each of these structs, also without a value of `Regex` and of `Base.AbstractCmd`."
struct WordRule
    pattern::Regex
    is_open::Bool
end
mutable struct StartedRun
    command::Base.AbstractCmd
    state::Int
    StartedRun(command::Base.AbstractCmd) = new(command, -1)
end
mutable struct WorkRecord
    run::Union{Base.Process, StartedRun, Nothing}
    rules::Vector{WordRule}
    words::Vector{Union{String, Regex}}
end
make_work_record(word) = WorkRecord(nothing, WordRule[], Union{String, Regex}[word])
is_started(record::WorkRecord) = record.run !== nothing && record.run.state >= 0
count_open_rules(record::WorkRecord) = count(rule -> rule.is_open, record.rules)

"Patterns, and the groups that a pattern finds. A group can be `nothing`."
const SIZE_PATTERN = r"^(\d+)x(\d+)([a-z]*)$"i
function read_page_size(text::AbstractString)
    found = match(SIZE_PATTERN, text)
    found === nothing && return nothing
    return (parse(Int, found[1]), tryparse(Int, found[2]), String(found[3]))
end
function list_word_pair(text::AbstractString)
    found = match(r"(\w+)(?: (\w+))?", text)
    return String[found[1], found[2]]
end
count_marks_in(text::AbstractString) = (count(_ -> true, eachmatch(r"[.!?]", text)), occursin(r"\$|\"", text))
make_turned_words() = s"\2 \1"

"A character and a text with a byte that is no character."
list_loose_bytes() = ('\x80', "a\xffb")

"Functions that a program calls with the name of their module."
join_other_words(words::Vector{String}) = join([word for word in Iterators.drop(words, 1)], " ")
find_free_number(numbers::Vector{Int}) = (for number in Iterators.countfrom(2); number in numbers || return number; end)
count_groups(items::Vector{Int}, size::Int) = [sum(group) for group in Iterators.partition(items, size)]
write_raw_word(word::String) = sprint(Base.escape_raw_string, word)
multiply_safely(a::Int, b::Int) = Base.mul_with_overflow(a, b)
encode_bytes(bytes::Vector{UInt8}) = base64encode(bytes)
decode_text(text::AbstractString) = String(base64decode(text))
make_digest(text::String) = bytes2hex(sha256(text))
sign_text(key::Vector{UInt8}, text::String) = bytes2hex(hmac_sha256(key, text))
has_program(name::String) = Sys.which(name) !== nothing

"A local function with the name of a variable of a branch that ends before it."
function place_rows(count::Int, is_short::Bool)
    if is_short
        place = count * 2
        return place + 1
    end
    place(row) = row * 3
    return place(count) + place(1)
end

"Functions of the language as a value."
finish_tasks(tasks::Tuple) = (foreach(wait, tasks); all(istaskdone, tasks))

"The lines of a text."
measure_lines(text::AbstractString) = [length(line) for line in eachline(IOBuffer(text))]
list_text_lines(text::AbstractString) = readlines(IOBuffer(text))

"A list behind another value. A change of a place goes to the list."
struct Tray
    items::Vector{Any}
end
get_tray_items(tray::Tray) = tray.items
get_plain_item(item) = item isa Symbol ? string(item) : item
Base.setindex!(tray::Tray, item, place) = setindex!(get_tray_items(tray), get_plain_item(item), place)
change_tray(items::Vector{Any}, item) = (tray = Tray(items); tray[2] = item; tray.items)

"A character from the number of a text."
function read_character(digits::AbstractString)
    code = tryparse(UInt32, digits; base = 16)
    return code === nothing || !isvalid(Char, code) ? "?" : string(Char(code))
end

"A field that can be `nothing`, with a part of a text."
mutable struct FaultNote
    text::Union{Nothing, String}
end
keep_first_line!(note::FaultNote, text::AbstractString) = (note.text = first(split(text, '\n')); note.text)

"Two values for the output of another value."
struct LinePrinter
    output::IO
end
print_marked_line(printer::LinePrinter, text::AbstractString) = write(printer.output, text, '\n')

"A pattern with the text of another one, and a function of the library with the text first."
const COUNT_PATTERN = r"\d+[a-z]+"
const WIDE_COUNT_PATTERN = Regex("^(?:" * COUNT_PATTERN.pattern * ") wide")
is_wide_count(text::AbstractString) = match(WIDE_COUNT_PATTERN, text) !== nothing
has_word(text::AbstractString, word) = contains(text, word)

"The key of a value in a table that only the run knows. A dictionary and a tuple with names give a symbol, and a list gives a place."
describe_key(key::Symbol) = string("the key ", key)
describe_key(place::Int) = string("the place ", place)
function find_described_key(table, wanted)
    key = findfirst(held -> held == wanted, table)
    return key === nothing ? "nothing" : describe_key(key)
end

"A table that never changes, with functions in its tuples."
struct StepTable
    steps::Vector{Tuple{String, Function}}
end
const STEP_TABLE = StepTable([("near", () -> string("one", " step")), ("far", () -> "two steps")])
function describe_step(name::String)
    for (key, describe) in STEP_TABLE.steps
        key == name && return describe()
    end
    return "no step"
end

"Julia knows that each value of these rules is a text. The first rule has a condition."
join_long_names(names::Vector{String}, least::Int) = string(join((name for name in names if length(name) >= least), "+"), " ", join((string(name, "!") for name in names), ", "))
find_long_name(names::Vector{String}, least::Int) = only(name for name in names if length(name) >= least)

"An operator that a library can have as a function with methods."
join_rules(outer, inner) = outer ∘ inner

"The first method has a hidden name, so no call finds it. The second one is a method of `get_corner_name`."
macro define_corner_name(type)
    return quote
        get_corner_count(::$(esc(type))) = 4
        $(esc(:get_corner_name))(::$(esc(type))) = "corner"
    end
end
@define_corner_name Box

"Only the build of a package needs the code of this macro."
macro build_ahead()
    return esc(:(get_build_time() = time()))
end
@build_ahead

get_side(box::Box) = box.width
get_side(::Slot) = stop_first("a slot has no side")

const SHAPE_SESSION = [
    "# The variables of a session stay until its end.",
    "side = 2; box = SampleProgram.Box(side); SampleProgram.get_side(box)",
    "side = side + 1",
    "add_side(number::Int) = number + side; add_side(4)",
    "side = 5; add_side(4)",
    "struct Room <: SampleProgram.Shape; side::Int; end",
    "SampleProgram.get_side(room::Room) = room.side; nothing",
    "SampleProgram.get_side(Room(7))",
    "slot = SampleProgram.Slot(String[]); try slot[] = 1 catch exception; typeof(exception) end",
    "try SampleProgram.get_side(SampleProgram.Slot(String[])) catch exception; typeof(exception) end",
]
print_shape_session(io::IO = stdout) = print_session(io, SampleProgram, SHAPE_SESSION)

"The session has a variable with the name of the argument, so it stays as it is."
print_wrong_session(side::IO) = print_session(side, SampleProgram, SHAPE_SESSION)

# ── the name of a module, functions with two values, and commands ──

"A local name of a module, which a closure and a question use too."
function list_shelf_sides(box::Box)
    shelf = SampleProgram
    sides = map(step -> shelf.get_side(box) + step, [1, 2])
    isdefined(shelf, :Box) && !Base.isexported(shelf, :LostBox) && push!(sides, shelf.LIMIT)
    return sides
end

has_same_objects(items, others) = length(items) == length(others) && all(map(===, items, others))

"Whether the items have these types, in this order."
has_types(items, types...) = length(items) == length(types) && all(map(isa, items, collect(types)))

"The first two numbers with the wanted sum, and the count of the sums. The `break` ends the loops over both lists."
function find_addends(numbers::Vector{Int}, others::Vector{Int}, wanted::Int)
    found, count = (0, 0), 0
    for number in numbers, other in others
        count += 1
        number + other == wanted || continue
        found = (number, other)
        break
    end
    return found, count
end

"What `issetequal`, `allequal`, `⊇`, `diff`, `setdiff` with three lists and `isassigned` of a list that is no `Vector` say about two lists."
compare_numbers(numbers::Vector{Int}, others::Vector{Int}) =
    (issetequal(numbers, others), allequal(numbers), allequal(number > 0 for number in others), numbers ⊇ others, diff(numbers), setdiff(numbers, others, [1]),
     isassigned(1:length(numbers), length(others)))

list_command_words(name::String, parts::Vector{String}) = `sh -c $name a/$(name).txt "two words" -x=1,2 $parts $(string(name, "\x60"))`.exec

"The count of the lines of a file with this text."
function count_file_lines(text::String)
    path = tempname()
    write(path, text)
    count = countlines(path)
    rm(path)
    return count
end

# ── values that change their type in a tuple, in a list and in a struct ──

"The steps from the first number of a list to another one. Behind the last number, the place has no value."
function count_steps_to(numbers::Vector{Int}, wanted::Int)
    count, at = 0, [numbers[1]]
    while at !== nothing && at != [wanted]
        count, at = count + 1, find_next_number(numbers, at)
    end
    return count
end
function find_next_number(numbers::Vector{Int}, at::Vector{Int})
    for place in 1:length(numbers) - 1
        numbers[place] == at[1] && return [numbers[place + 1]]
    end
    return nothing
end

"The paths of a list of pairs replace the first path, one after the other."
function replace_first_path!(names::Vector{Any}, paths::Vector{Vector{Int}}, rows)
    count = 0
    for (name, path) in rows
        names[1], paths[1] = name, path
        count += length(path)
    end
    return count
end

struct WidthRow
    side::Any
    widths::Vector{Int}
    count::Int
end

"Only a row with widths reads the variable, and it is `nothing` for each other row."
function make_width_row(widths::Vector{Int}, has_widths::Bool)
    measured, side = has_widths ? copy(widths) : nothing, has_widths ? :left : nothing
    return has_widths ? WidthRow(side, measured, length(widths)) : WidthRow(side, Int[], 0)
end

"The place of each number, or `nothing` for a number that is not positive."
find_open_places(numbers) = [number > 0 ? (number, number + 1) : nothing for number in numbers]

"The middle of each thing with a known place. The rule of the second `for` uses variables with an open type, and the list is empty when no place is known."
function count_known_places(things, sizes, places)
    size = sizes[1]
    known = [(place[1] + size / 2, place[2] + size / 2)
             for (number, thing) in enumerate(things)
             for place in (places[number],)
             if place !== nothing]
    return isempty(known) ? 0 : length(known)
end

"A work with its own `wait`."
struct CountedWork
    waits::Vector{Int}
end
Base.wait(work::CountedWork) = (push!(work.waits, 1); nothing)

"The work can be a task, a process or a work of the program."
finish_any_work(work) = (wait(work); true)

"Sleeps for a number of seconds whose type only the run knows, and gives this number."
rest_for(seconds) = (sleep(seconds); seconds)

Base.fetch(work::CountedWork) = length(work.waits)

"The value of a task or of a work of the program."
fetch_any_work(work) = fetch(work)

"Two words with a mark between them."
join_marked(first, second; mark = " ") = string(first, mark, second)

"A row that takes no write, and that counts only the numbers of a row."
struct FixedRow
    numbers::Vector{Int}
end
count_row(row::FixedRow; start::Int = 0) = start + length(row.numbers)

"The numbers from 1 to `count` as a tuple."
list_first_numbers(count) = Tuple(1:count)

"The sum of two numbers. The call must give the first one."
add_named(; first, second = 1) = first + second

"The sum of 1 and a number, and the name of the exception of a call that gives no first number."
function try_additions(second::Int)
    sum = add_named(first = 1; second)
    fault = try string(add_named(; second)) catch exception; string(nameof(typeof(exception))) end
    return sum, fault
end

"The sum of two keywords. A short row gives its own count, and each other row gives an empty tuple in the place of the keyword."
add_row_marks(; start::Int, count::Int = 3) = start + count
count_row_marks(is_short::Bool) = add_row_marks(; start = 2, (is_short ? (count = 1,) : ())...)

"Julia can not prove that each load of the program gives these names. Nothing can change the tuple, so the program has the names of this load."
const EDGE_NAMES = Tuple(sort!(collect(keys(Dict("right" => 2, "left" => 1)))))
list_edge_names() = EDGE_NAMES

"Whether the part of the text between two places has a line break. This part is a `SubString`."
has_line_break(text::String, first::Int, last::Int) = '\n' in SubString(text, first, last)

"The places of a grid that a rule takes. The first variable of the rule changes fastest."
list_grid_places(limit) = [(x, y) for y in 1:2, x in 1:limit if x > y]

"A new tag beside another one. Only the run knows whether both tags hold values of one type."
list_mixed_tags(value, tag) = [PlainTag(value), tag]

"A local name of a type, which a closure uses too."
function is_tag_of_value(value)
    Tag = PlainTag
    is_tag(tested) = tested isa Tag
    return is_tag(Tag(value)) && !is_tag(value)
end

"A variable of the loop has the name of the function that the last line calls."
function sum_side_steps(box::Box, steps::Vector{Int})
    total = 0
    for step in steps
        get_side = step + 1
        total += get_side
    end
    return total + get_side(box)
end

"The bytes of a text are not its characters. Only the run knows whether the value is a text."
list_value_bytes(value) = Vector{UInt8}(value)

"The list has pairs with a value of each type."
function list_tag_options(name::String, count)
    options = Pair{Symbol, Any}[:name => name]
    push!(options, :count => count)
    return options
end

count_word(word::String, text::String) = count(word, text)

"The places of two marks. A local function and the code after it share the variables `x` and `y`, and `join_place` has arguments with these names."
function list_mark_places(marks::Vector{Int})
    join_place(x, y) = 10 * x + y
    function read_mark(place)
        (x, y) = (marks[place], place)
        join_place(x, y)
    end
    first_place = read_mark(1)
    (x, y) = (7, 8)
    return Int[first_place, x, y, read_mark(2), x, y]
end

"The items after the first `count` ones without `left`. The text of the index needs a closure and a joined list, and `make_items` runs one time."
list_other_items(items::Vector{Int}, count::Int, left::Int) = items[[1:count; filter(place -> place < length(items) || place == left, count + 2:end)]]

"The first and the last item. The function in front of the index runs one time."
read_both_ends(make_items) = make_items()[[begin, end]]

"Each number two times, in a tuple or a tuple with names. Only the run knows the names."
double_parts(values::Union{Tuple, NamedTuple}) = map(values) do part
    part isa Union{Tuple, NamedTuple} && return double_parts(part)
    return part isa Int ? 2 * part : part
end

"The values of a dictionary that a rule fills, and the widths of some boxes by the name of the field."
list_filled_values(names, boxes) = (table = Dict(name => length(name) for name in names); (sum(values(table)), getproperty.(boxes, :width)))

"The first value that `find` has for some items. Only the run knows how many items there are."
find_first_present(find, items) = something(map(find, items)..., "none")

"The first and the third value of a tuple or a list."
take_outer_values(values) = values[[1, 3]]

"The results of some functions with names. Each function has a type of its own."
list_named_results(step::Int) = [string(name, compute()) for (name, compute) in ["near" => () -> step, "far" => () -> 2 * step]]
find_passed_tests(value) = [name for (name, passes) in ["none" => ==(0), "digit" => <(10), "large" => >=(10)] if passes(value)]

"Some rows as one value. A list of another type becomes a list of the type of the field."
struct RowGroup
    rows::Vector{Any}
end
RowGroup(rows...) = RowGroup(Any[rows...])
RowGroup(row::FixedRow) = RowGroup(Any[row])
count_grouped_rows(rows::Vector{FixedRow}) = (length(RowGroup(rows).rows), length(RowGroup(rows[1]).rows), length(RowGroup(rows[1], 2, 3).rows), length(RowGroup().rows))

"Whether two values have a type of one family, such as `PlainTag{Int}` and `PlainTag{String}`."
have_one_family(one, other) = typeof(one).name === typeof(other).name

"A local function with a method for one value and one for two values, both with keywords."
function press_keys(label::String)
    press(text, key; times = 1) = string(text, repeat(key, times))
    press(key; options...) = press(label, key; options...)
    return [press("a", "b"), press("c"; times = 2), press("a", "b"; times = 3)]
end

"Two closures that have an inner function with one name."
function change_two_ways(numbers::Vector{Int})
    function double_items(items)
        change_item(item) = 2 * item
        return [change_item(item) for item in items]
    end
    function raise_items(items)
        change_item(item) = item + 1
        return [change_item(item) for item in items]
    end
    return (double_items(numbers), raise_items(numbers))
end

"A tuple with a name that only the run knows, and a call with such a keyword."
make_named_side(name::Symbol, size::Int) = ((; name => size), write_sides(; left = 1, right = 2, name => size))

"The dictionary after a call of `setindex!` whose value the code uses."
count_after_change(sizes::Dict{String, Int}) = length(setindex!(sizes, 1, "new"))

"The value that a comparison such as `<(3)` waits with, or `nothing` for another function."
get_compared_value(comparison) = comparison isa Base.Fix2 ? comparison.x : nothing

"The count and the last one of the values that a closure with any number of arguments gets."
count_given_values(call) = call((values...) -> (length(values), last(values)))

"The items of a kind and their count. The local function takes the kind as a type parameter."
function list_items_of_kinds(items::Vector{Any})
    collect_kind(values, ::Type{T}) where {T} = begin
        found = T[]
        foreach(value -> value isa T && push!(found, value), values)
        found
    end
    return (collect_kind(items, Int), collect_kind(items, String), length(collect_kind(items, Any)))
end

"Whether each number is near its partner. `make_limit` runs one time."
are_near(items, others, make_limit) = all(isapprox.(items, others; atol = make_limit()))

"Whether all sums of two numbers stay below a limit, and the count of the other sums. Only the values of the rule count, and not its shape."
have_small_sums(items::Vector{Int}, limit::Int) = (all(item + step < limit for item in items, step in 1:3), sum(item + step >= limit ? 1 : 0 for item in items, step in 1:3))

# ── random numbers ──

"The count of some random numbers of the normal distribution, and whether their mean and the mean of their squares are near 0 and 1."
function measure_normal_numbers(count::Int)
    numbers = randn(count)
    return (length(numbers), abs(sum(numbers) / count) < 0.2, abs(sum(number * number for number in numbers) / count - 1) < 0.3)
end

"The smallest and the largest one of three numbers, each with a type that only the run knows."
find_both_ends(sizes::Vector{Any}) = (min(sizes[1], sizes[2], sizes[3]), max(sizes[1], sizes[2], sizes[3]))

"What `work` gives, or a line about its error. A function outside of the `catch` block reads the trace."
function describe_fault(work, label::String)
    describe(exception) = string(label, ": ", exception.msg, catch_backtrace() === nothing ? " nowhere" : " somewhere")
    value = try
        work()
    catch exception
        describe(exception)
    end
    return value
end

"The parts of the type `T` in a list, or in the value alone or two times."
function list_parts_of(value, ::Type{T}, is_doubled::Bool) where {T}
    candidates = value isa AbstractVector ? value : is_doubled ? [value, value] : (value,)
    found = T[]
    for candidate in candidates
        candidate isa T && push!(found, candidate)
    end
    return found
end

"A type, or a text."
choose_kind(name::Symbol) = name === :box ? Box : string(name)

"The size, or an error: no name `lost_size` and no function `find_lost_size` has a value."
read_lost_name(size::Int) = size > 2 ? lost_size + size : size
call_lost_name(size::Int) = size > 2 ? find_lost_size(size) : size

"A macro that reads `mark\"near\"` in its argument. No macro has the name `@mark_str`."
macro read_mark(code)
    return Meta.isexpr(code, :macrocall) && code.args[1] === Symbol("@mark_str") ? uppercase(code.args[end]) : code
end

get_own_mark() = @read_mark mark"near"

"A step with its size. The macro puts a list of such steps into the code as a value."
struct CodeStep
    name::Symbol
    size::Union{Nothing, Int}
end

macro list_code_steps(names...)
    return CodeStep[CodeStep(name, place == 1 ? nothing : place) for (place, name) in enumerate(names)]
end

count_code_steps() = sum(step -> step.size === nothing ? 10 : step.size, @list_code_steps near far wide)

"The sizes with their kinds, in a list that says only the names of the parts."
function list_named_kinds(sizes::Vector{Any})
    rows = NamedTuple{(:size, :kind)}[]
    foreach(size -> push!(rows, (size = size, kind = size isa Int ? :whole : :other)), sizes)
    return rows
end

"The numbers from 0.5 to `count` in steps of 1."
list_half_steps(count::Int) = collect(0.5:count)

"The size that belongs to `wanted` itself, or 0. Another list with the same items has no size here."
function find_own_size(near::Vector{Int}, far::Vector{Int}, wanted::Vector{Int})
    sizes = IdDict(near => 1, far => 2)
    return get(sizes, wanted, 0)
end

"The two sizes as tables: with their names, in one row, and as numbers of one type."
make_size_tables(near::Int, far::Int) = (["near" near; "far" far], [near far + 1], Float64[near -far; (near > 2 ? near : far) 0])

"The count of the sizes of `wanted` itself. The values have different types."
count_own_sizes(near::Vector{Int}, far::Vector{Int}, wanted::Vector{Int}) = length(get(IdDict(near => [1, 2], far => "one"), wanted, ""))

"Whether a random number is below 1, whether random places are in `names`, and a random name of the list."
function pick_names(names::Vector{String}, count::Int)
    share = rand()
    places = rand(1:length(names), count)
    return (0 <= share < 1, length(places) == count && all(place -> 1 <= place <= length(names), places), rand(names))
end

"A random mark. Leia has no random number of a type."
make_random_mark() = rand(UInt32)

# ── the log ──

"The number or the limit. The value `twice` of the line is computed only when a logger takes the line."
function keep_limit(number::Int, limit::Int, calls::Vector{Int} = Int[])
    number <= limit && return number
    @warn "a number is too large" number limit twice = (push!(calls, number); 2 * number)
    return limit
end

"Writes a line for each step. The log gets the first two."
log_steps(count::Int) = foreach(step -> (@info string("step ", step) maxlog = 2), 1:count)

"The lines that `action` writes into the log, as texts."
function list_log_lines(action, logger)
    Base.CoreLogging.with_logger(action, logger)
    return [string(record.level, " ", record.message, " ", record.line === nothing ? "nowhere" : "somewhere") for record in logger.logs]
end

"Writes a line that says no file."
log_without_place(text::String) = (@error text _module = nothing _file = nothing _line = nothing; text)

# ── code as a value ──

"The names in a code, in the order of the code. A quoted name has a colon before it, and a sum of two values gives the word `sum` first."
function list_code_names(code)::Vector{String}
    code isa Symbol && return [string(code)]
    code isa QuoteNode && return [string(":", code.value)]
    code isa Expr || return String[]
    names = Meta.isexpr(code, :call, 3) && code.args[1] === :+ ? ["sum"] : String[]
    foreach(part -> append!(names, list_code_names(part)), code.args)
    return names
end

"The code of `left + get(:size, 1)`, part for part."
make_sum_code() = Expr(:call, :+, :left, Expr(:call, :get, QuoteNode(:size), 1))

"The code of a short method `name` that calls `work` with its value, a quoted name and each of `arguments`."
make_method_code(name::Symbol, arguments::Vector{Any}) = :($name(value) = work(value, :size, $(arguments...)))

"The statements of a code with two lines, without the places of the lines."
function list_code_statements(size::Int)::Vector{Any}
    code = quote
        left = $(size + 1)
        show(left)
    end
    return Base.remove_linenums!(code).args
end

"The code of a function that gives its value again. The name of the value stands nowhere else."
function make_copy_code(name::Symbol)
    value = gensym(name)
    return :($value -> $value)
end

"A code that has another code as a value. Only the second dollar sign takes a value of this method."
make_code_of_code(size) = :(:(left + $right) => $size)

"Whether an operator binds its values stronger than another one."
is_stronger(one::Symbol, other::Symbol) = Base.isoperator(one) && Base.operator_precedence(one) > Base.operator_precedence(other)

# ── methods of functions of Julia that Leia does not have ──

"A box that is cut out of another one."
struct CutBox
    whole::Union{Box, CutBox}
    places::Vector{Int}
end

Base.parent(cut::CutBox) = cut.whole
Base.parentindices(cut::CutBox; from::Int = 0) = [place + from for place in cut.places]

# Julia also has `ndims(::Type{Union{}}, rest...)`, which only throws.
Base.ndims(::Type{<:CutBox}) = 1
count_directions(cut::CutBox) = ndims(typeof(cut))

"The places of a cut under the name of their first letter."
Base.NamedTuple(cut::CutBox) = (p = cut.places,)

"The first box, and the places of each cut from the inside to the outside."
function describe_cut(box)
    places = Vector{Int}[]
    while box isa CutBox
        push!(places, parentindices(box; from = 1))
        box = parent(box)
    end
    return (box, places)
end

"The boxes that these cuts come from, with the function as a value."
list_whole_boxes(cuts::Vector{CutBox}) = Any[whole for whole in map(parent, cuts)]

"The kind of the exception for a value that no method of the program takes."
name_missing_whole(value) = try
    string(parent(value))
catch exception
    string(nameof(typeof(exception)))
end

# Julia has a method of `invperm` for a list. It comes before this one, so a function of the program would give another value for a list.
Base.invperm(cut) = cut.places

# ── small forms that packages use ──

"The sum of the first two values. The macro writes the code one time for each place."
function sum_first_two(values)
    total = 0
    Base.Cartesian.@nexprs 2 place -> (total += values[place])
    return total
end

"The sum of two numbers. Julia has a function that also says whether the sum is too large, and this function has other code for a Julia without it."
function add_numbers(a::Int, b::Int)
    if isdefined(Base.Checked, :add_with_overflow) && a > 0
        total = first(Base.Checked.add_with_overflow(a, b))
    else
        total = a + b
    end
    return isdefined(Base, :no_such_name) ? Base.no_such_name(total) : total
end

"Whether this language has the function `maximum`, and has no function `no_such_name`."
has_known_names() = isdefined(Base, :maximum) && !isdefined(Base, :no_such_name)

"The converter knows the version of Julia, so only one branch stays."
function get_version_mark(mark::Int)
    if VERSION < v"1.6"
        return -mark
    end
    return VERSION >= v"1.11.0-DEV" ? mark : 0
end

"The count of the characters at the end of a line, for the computer that converts."
count_line_ending() = @static if VERSION < v"1.0"
    count_old_ending()
elseif Sys.iswindows()
    2
else
    1
end

"A name of an older version, which still works."
function get_old_width(box::Box)
    Base.depwarn("`get_old_width(box)` is an old name of `box.width`", :get_old_width)
    return box.width
end

# A method of the program for a function of the language, with a keyword that the language does not have.
Base.copy(cut::CutBox; places::Vector{Int} = copy(cut.places)) = CutBox(cut.whole, places)
move_cut(cut::CutBox) = copy(cut; places = [place + 1 for place in cut.places])

# ── forms that packages for tables use ──

"A table with columns of numbers. A lone `:` as a place means each row or each column."
struct NumberTable
    columns::Vector{Vector{Int}}
end

Base.getindex(table::NumberTable, row::Int, column::Int) = table.columns[column][row]
Base.getindex(table::NumberTable, row::Int, ::Colon) = [column[row] for column in table.columns]
Base.getindex(table::NumberTable, ::Colon, column::Int) = table.columns[column][:]
Base.setindex!(table::NumberTable, values::Vector{Int}, ::Colon, column::Int) = (table.columns[column][:] = values; table)
get_first_row(table::NumberTable) = table[1, :]
get_last_column(table::NumberTable) = table[:, length(table.columns)]
replace_first_column!(table::NumberTable, values::Vector{Int}) = (table[:, 1] = values; table)

"The name of a choice of rows, where the default is each row."
name_rows(rows::Union{Int, Vector{Int}, Colon} = :) = rows isa Colon ? "each row" : rows === 1 ? "the first row" : "some rows"
sum_rows(column::Vector{Int}, rows = :) = sum(view(column, rows))

"The smaller value. `ifelse` computes both values, also the one that it does not select."
select_smaller(left, right) = ifelse(left < right, left, right)
select_with_steps(steps::Vector{Int}, is_first::Bool) = ifelse((push!(steps, 1); is_first), length(push!(steps, 2)), string(length(push!(steps, 3))))

"Whether a list with items of the type `T` can have a missing item, and whether a type has each whole number."
takes_missing(::Vector{T}) where {T} = T >: Missing
has_whole_numbers(type) = type >: Int
has_whole_numbers(types::Vector, places::Vector{Int}) = types[pop!(places)] >: types[pop!(places)]

"The number one with the type of the items, and the number after `number`."
get_unit(::Vector{T}) where {T<:Number} = one(T)
get_next_number(number::Number) = number + one(number)

"A note that prints in one way for a program, in another way for a person, and in a third way for a page."
struct PrintedNote
    text::String
end
Base.show(io::IO, note::PrintedNote) = print(io, "note(", note.text, ")")
Base.show(io::IO, ::MIME"text/plain", note::PrintedNote) = print(io, "a note: ", note.text)
Base.show(io::IO, mime::MIME"text/html", note::PrintedNote) = (print(io, "<p>"); show(io, MIME("text/plain"), note); print(io, "</p>"))
print_for_person(value) = sprint(show, MIME"text/plain"(), value)
print_for_page(note::PrintedNote) = repr(MIME("text/html"), note)
print_for_model(value) = Base.invokelatest(sprint, show, MIME"text/plain"(), value; context = (:limit => true, :displaysize => (20, 100)))
get_ending(::MIME"text/html") = ".html"
get_ending(::MIME) = ".txt"
list_endings() = [get_ending(MIME("text/html")), get_ending(MIME"text/csv"())]

"Calls of an operator with a list of values, where one value alone gives the operator too."
add_each(first::Int, others::Int...) = +(first, others...)
join_each(others::String...) = *("row: ", others...)

"A buffer with a hint about its size, which has no effect on the text."
function write_with_hint(text::String)
    buffer = IOBuffer(; sizehint = 2 * sizeof(text))
    print(buffer, text)
    return String(take!(buffer))
end

"The text that `write_value` gives a value for a small place. The context has more than one pair."
print_for_small_place(write_value, value) = sprint(write_value, value; context = (:limit => true, :compact => true))

"The value of a `Ref` as its only part, in the head of a method and in an assignment."
apply_held((action,)::Ref{Any}, value::Int) = action(value)
take_held_value(place::Ref{Any}) = ((value,) = place; value)

"An error that a `catch` throws again: the caught one, or another one."
function open_tin(name::String)
    try
        name == "tea" || throw(ArgumentError(name))
        return 1
    catch exception
        name == "cup" && rethrow(exception)
        rethrow(ErrorException(string("no tin with ", name)))
    end
end

"A list type with a name. The name makes a list as the type does."
const Places = Vector{Int}
make_no_places() = Places()
copy_places(places) = Places(places)
count_new_places(count::Int) = length(Places(undef, count))

"Names for types inside of braces, in a constructor and in an argument that is a type."
const LabelOrBox = Union{SecondName, Box}
count_place_kinds() = length(Dict{Places, Int}())
make_place_lists(count::Int) = Vector{Places}(undef, count)
is_crate_type(::Type) = false
is_crate_type(::Type{<:LabelOrBox}) = true
find_ticket_kind(::Type{OpenTicket}) = "open"

"Two methods take a call with two boxes, and the one with a fixed count of arguments is the better one."
choose_box(shapes::Shape...) = "many"
choose_box(box::Box, other::Union{Nothing, Box}) = "two"

"A selected call with a symbol in a type."
get_facet(shape::Shape, ::Val{:kind}) = "a shape"
get_facet(box::Box, kind::Val{:kind}) = string("a box and ", invoke(get_facet, Tuple{Shape, Val{:kind}}, box, kind))

"Forms that stay: a second name of a struct, a loop that does not use its variable, a short tuple with names, a rule in a tuple and a choice in a choice."
function describe_crate(crate::SecondName, count::Int)
    total = 0
    for _ in 1:count
        total += crate.size
    end
    limits = (; count, crate.size, name = "crate")
    return (limits, Tuple(size + 1 for size in (total, count)), total > 9 ? "large" : total > 3 ? "middle" : "small")
end

"Two type tests of one variable, and a second name as a value and as a constructor."
is_label_or_box(value) = value isa SecondName || value isa Box
find_crate_type(is_label::Bool) = is_label ? SecondName : Box
make_crate(size::Int) = SecondName(size, "crate")
make_crates(sizes::Vector{Int}) = SecondName[SecondName(size, "crate") for size in sizes]
sum_crates(crates::Vector{SecondName}) = sum(crate.size for crate in crates)

"Names of C for the types of Julia."
count_bytes(sizes::Vector{Cint}, limit::Csize_t)::Cint = min(sum(sizes), Cint(limit)) + Cint(1)

is_no_address(address::Ptr{Cvoid}, others::Vector{Ptr{Cvoid}}) = address == C_NULL && isempty(others)

"Variables with the name of a function of the language, and a loop whose variable has the name of a later one."
function measure_boxes(boxes, length::Int)
    total = 0
    for box in boxes
        total += box.width
    end
    box = Box(total + length)
    copy = box.width
    return copy
end

"The loop hides the function `length`, and the last line calls it."
function sum_lengths(items)
    total = 0
    for length in items
        total += length
    end
    return total + length(items)
end

"A condition as the last statement, in front of an error and of a call that can give each value."
function check_width(box)
    box.width > 0 || error("no width")
end
check_name!(names, name) = name in names || add_name!(names, name)
add_name!(names, name) = (push!(names, name); length(names) > 1)

"A change of a field and of an element as the last statement, whose value is that of the method."
function raise_count!(counter, step)
    counter.count += step
end
function mark_place!(marks, place::Int, name)
    marks[place] = isempty(name) ? "none" : name
end
keep_items!(counter, items) = counter.items = items
function make_setters(counter)
    set_count = count -> (counter.count = count)
    return (set_count, () -> counter.count += 1)
end

"Ranges, tuples and a part of a list as arguments, and the two signs of a division."
list_steps(count::Int, first, last) = (map(step -> step * 2, 1:count), any(step -> step > count, (first, last)), maximum(view(first:last, 1:2)))
split_steps(count) = (count % 26, count ÷ 26, string(count; base = 16, pad = 4), vcat(count, [1, 2]))
find_lonely_mark(mark) = haskey(IdDict{Any, Nothing}(mark => nothing), mark) && isempty(NamedTuple())

"A number with a fixed count of digits, and the places of a list whose type only the run knows."
describe_share(share) = string(round(share; digits = 2))
list_places_of(items) = [place + 1 for place in eachindex(items)]

"Methods whose value no code uses, with a loop, an `if` or a print as the last statement."
function add_marks!(names, marks)
    isempty(marks) && return
    for mark in marks
        push!(names, mark)
    end
end
function clean_marks!(names, is_full)
    if is_full
        push!(names, "full")
    end
end
"The last statement is a call of such a method, so this one gives no value too."
function tidy_marks!(names, is_full)
    isempty(names) && return
    clean_marks!(names, is_full)
end
"`foreach` gets this method by its name and does not use its value."
function fill_marks!(names)
    for mark in ("y", "z")
        push!(names, mark)
    end
end
"The code of a short function uses the value of its call, so the first method needs one."
function end_marks!(names)
    for mark in ("end",)
        push!(names, mark)
    end
end
close_marks!(names) = end_marks!(names)
print_marks(io::IO, names) = print(io, "marks: ", names[1])

"A loop as the last statement of a method whose value the next function uses."
function repeat_mark!(names, mark)
    for _ in 1:2
        push!(names, mark)
    end
end
function collect_marks(marks)
    names, io = String[], IOBuffer()
    add_marks!(names, marks)
    tidy_marks!(names, length(names) > 1)
    foreach(fill_marks!, [names])
    close_marks!(names)
    result = repeat_mark!(names, "c")
    print_marks(io, names)
    return (names, result, String(take!(io)))
end

"The parts of a list whose type only the run knows, in a list, in a tuple and in a call."
join_marks(marks, last) = (Any[marks..., last], (last, marks...), max(marks...))

"A rule in brackets as the value of a variable, which a loop and two calls read."
function walk_lengths(names, is_short)
    lengths = (length(name) for name in names if !isempty(name))
    for count in lengths
        is_short && count > 1 && return count
    end
    return (sum(lengths), collect(lengths))
end

"A chain of comparisons with a call in the middle, as the value of a method and as a test."
is_first_between(low, entry, high) = low <= first(entry) <= high
make_first_test(low, high) = entry -> low < first(entry) < high && last(entry) == high

"Lists of pairs from two lists and from the places of a list, and names in brackets in brackets."
pair_marks(names, counts) = collect(zip(names, counts))
name_first_places(names) = map(first, enumerate(names))
function find_same_mark(marks)
    for (place, (name, count)) in enumerate(marks)
        length(name) == count && return place
    end
    return 0
end
list_mark_counts(marks) = [count for (place, (name, count)) in enumerate(marks)]
function add_corners(first_corner, last_corner)
    (left, top), (right, bottom) = first_corner, last_corner
    return (left + right, top + bottom)
end

"Two variables that get their value in the brackets of a condition."
split_corner(corner) = (first(corner), last(corner))
function measure_corner(corner)
    if ((left, top) = split_corner(corner); left > 0 && top > 0)
        return left * top
    end
    return 0
end

"Texts with a power and with a control character, a pattern without a case and a symbol of three parts."
const MARK_PATTERN = r"^mark"i
indent_mark(count) = " " ^ count * "\e[7m"
is_mark_text(text::AbstractString) = occursin(MARK_PATTERN, text)
name_mark(name, count) = Symbol(name, "_", count)
function check_mark(count, limit)
    count > limit && error("the count ", count, " is above ", limit)
    return count
end

"Dictionaries with their pairs, as a constant and as a value."
count_known_mark(name) = get(Dict{Symbol, Int}(:open => 1, :close => 2), name, 0)
make_mark_words(value) = Dict{String, Any}("value" => value, "size" => 2)

"The fields of a value whose type only the run knows, in a list and in a loop."
list_field_names(value) = [name for name in fieldnames(typeof(value))]
function find_wide_field(value)
    for name in fieldnames(typeof(value))
        name === :width && return getfield(value, name)
    end
    return nothing
end

"The tests for `nothing`, for `missing` and for the empty union, and an empty list."
describe_absent(value) = isnothing(value) ? "nothing" : value === missing ? "missing" : value === Union{} ? "no type" : "a value"
keep_known(items) = filter(!isnothing, items)
is_whole_range(index) = index === (:)
make_empty_list() = []

"A number without a sign, an order that keeps equal items, a rounded number and a variable with the name `where`."
add_unsigned(count, step::UInt) = UInt(count) + step
sort_marks(marks) = sort(marks; by = last, alg = MergeSort)
round_share(share, digits::Int) = round(share; digits)
find_place(; where = 1) = where
print_short(value) = sprint(show, value; context = :limit => true)
list_line_lengths(text) = [length(line) for line in eachline(IOBuffer(text))]
is_place_in_text(place, text) = 1 <= place[1] <= length(text)

"A change as the value of a short function and of a closure."
set_mark_count!(counts, name, count) = counts[name] = count
raise_items!(counter, steps) = map(step -> counter.count += step, steps)

"Many values in one call of `write`, the text of new bytes, and each part of a struct in a tuple."
write_mark_line(out::IO, name, count) = write(out, name, ':', count, "\n")
make_small_letters(text) = String([letter | 0x20 for letter in codeunits(text)])
list_all_parts(value) = ntuple(place -> getfield(value, place), fieldcount(typeof(value)))

"Functions with any count of arguments: closures and a local function."
count_marks_together(names, counts) = map((parts...) -> length(parts), names, counts)
give_one_always(names, counts) = map((_...) -> 1, names, counts)
function count_all_marks(names)
    count_given(items...) = length(items)
    return count_given(names...) + count_given()
end

"A dictionary with tuples of any type as its keys, the places of a constant list, and a list with two dimensions."
count_place_rows(rows::Dict{Tuple, Int}) = length(rows)
function find_mark_place(name)
    for (place, side) in pairs(SIDE_NAMES)
        side.name == name && return place
    end
    return 0
end
count_grid_marks(grid::AbstractMatrix) = length(grid)

"Variables with a written type, which convert each of their values, and a change as the value of a closure."
function sum_shares(shares)
    total::Float64 = 0
    foreach(share -> total += share, shares)
    return total
end
function find_last_count(counts)
    local last_count::Int
    last_count = 0
    for count in counts
        whole::Int = count
        last_count = whole
    end
    let next_count::Int = last_count + 1.0
        return (last_count, next_count)
    end
end

"A read of a box as a statement, alone and behind a test."
struct SideMark
    seen::Any
    count::Int
end
function read_mark(mark::SideMark)
    mark.seen[]
    mark.count > 1 && getfield(mark, :seen)[]
    return mark.count
end
