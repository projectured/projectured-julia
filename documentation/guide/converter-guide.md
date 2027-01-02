# Convert a Julia program to Giulia

> **Kind:** procedure · **For:** developer · **Status:** current

`tool/converter` reads the sources of a Julia program and writes each definition in
the language of Giulia. Giulia is a language and a store for programs that agents
write, in the repository `projectured/giulia`. The tool has four commands:

- `write-report.jl` writes a report: what Giulia accepts, what it refuses, and all
  reasons for each refusal.
- `write-program.jl` also puts each accepted definition into a branch of a store.
- `write-day.jl` does both for the whole program and for each part of it, runs the tests in
  Julia and in Giulia, and compares the result with the run before. It runs once a day on
  GitHub.
- `compare-cell-graphs.jl` runs random graphs of cells in both languages, and compares each value
  and each count of computations.

They change no source file. Nobody edits a converted program, because the next run
takes its place.

## The library of Giulia

A converted program starts with the library of Giulia, which has functions of Julia such as
`isempty`, `max` and `startswith`. The converter reads its files in the folder `library` of the
checkout. So when the library gets a new function, the next run uses it, and the converter
needs no change.

- **A call** of a function of `Base` goes to the function of the library with the same name. `Base` does not
  export each of them, such as `Base.process_signaled`.
- **A method** that the program adds to such a function, such as `Base.isempty(texts::Texts)`,
  becomes a method of the function of the library.
- **An equal name.** The library also has helpers with names of their own. A thing of the program
  with the name of a thing in the library gets the name of its module behind its own name.
- **The same name in two packages.** A package outside of the folder of the program gives way. When both have a
  type `Position`, the type of the program stays `Position`, and that of the package `Shapes` is `Position_Shapes`.
- **The numbers.** The things of the library keep their numbers in the store.

**A function of Julia that the program gets.** A program can add a method to a function of Julia that Giulia does not have, such as
`Base.parent(cut::CutBox)`. Then `parent` is a function of the program in Giulia:

```julia
Base.parent(cut::CutBox) = cut.whole          # Julia
find_whole(cut) = parent(cut)

function parent(cut::CutBox)                  # Giulia
    return cut.whole
end

function find_whole(cut)
    return parent(cut)
end
```

- **The function has only the methods of the program.** A call with a value that only a method of Julia takes, such as `parent([1, 2])`, stops with a `MethodError`, or Giulia
  refuses the call before the run. It never gives another value than Julia.
- **Julia comes first in one case.** When a method of Julia is more exact than a method of the program for some values, a call with such a value would select the method of the
  program in Giulia. Then the converter refuses the methods, with the reason "a method of a function of the library of Julia".
- **Neither the language nor the library calls the function.** In Julia, `eachindex(value)` calls `axes(value)`, so a method of `axes` changes what `eachindex` gives. In Giulia it does not.
  In the same way, `write` and `print` call `unsafe_write` in Julia, and a method of the program for it has no effect inside the library of Giulia.
- **The two functions for a call of C are never such functions.** Julia calls `Base.unsafe_convert` and `Base.cconvert` for each argument. The methods of the program for `Base.unsafe_convert` belong to the support
  function `convert_to_address`, which a converted call of C names. The converter refuses a method for `Base.cconvert`.
- **The library comes first.** The converter reads the names of the library in each run. As soon as the library has a function that `Base` exports and that takes methods, the methods of the program go to
  this function, and the program has none of its own. When the library has another thing with the name, the converter does not know whether both are the same. So it refuses
  the methods, and a person decides. The two never stand side by side without a message.

The part "The functions of Julia that are functions of the program" of the report names them.

The library takes fewer kinds of values than Julia. For example, it has `isempty` for a text and not
for a list. The part "Values that the library of Giulia does not take" of the report names each such call.
The converter finds a wrong count of values itself, and it finds a keyword that the library
does not have. Only the checker of Giulia has the types of the values, and it checks only a method that
has no other reason. So the numbers of the calls with types are lower limits.

**The support functions** stand beside the library, in the folder
[support](../../tool/converter/support/) of the converter. They have two kinds: functions of Julia that the
library does not have yet, such as `sum`, and helpers that the text of the converter calls, such as
`append_part!`. When the library gets a method of the same function that takes the same types, the converter
leaves its own one out. A method of the library for each value, such as `count(test, items)`, does not replace one with
types, such as `count(letter::Char, text)`, because the letter is a pattern there and no test. The
tests of the converter run these files in Julia, and compare each function with that of Julia. A support file can also give
a function of the language a method, such as `Base.in(item, items::Tuple)`. The converter leaves it out when
the library has a method for the same types.

Giulia takes the library from the last commit of the checkout. When the folder `library` has a
change without a commit, the tool stops.

## Write the report

1. Build Giulia, as the `README.md` of its repository says. The build puts the file
   `giulia` into the root folder of the checkout.
2. Run the tool. It needs about 80 seconds and 3 GB of memory.

   ```bash
   julia --project=environment/all tool/converter/write-report.jl \
     tool/converter/rule/EditorRules.jl ../giulia/giulia report.md
   ```

The tool starts a server of Giulia with a new store in a temporary folder. It stops the
server and removes the folder at the end.

[editor-report.md](../../tool/converter/editor-report.md) is the last report about this
repository, and [cells-report.md](../../tool/converter/cells-report.md) is the one about
the cells and their tests. The first lines name the commit of both repositories.

## Read the converted text

The converted text of a definition has the form of its source: the comments, the docstring,
the line breaks, the brackets and the short forms. Only a part that Giulia does not take has
another text. For example, this method calls a function by the name of its module, and its last
line has no `return`:

```julia
"The area of a box in square meters."
function get_area(box)
    box.is_closed && return 0
    size = Shapes.get_size(box)   # the outer size
    size.width * size.height
end
```

Giulia has no module in front of a name, and a block of lines gives its value with a `return`:

```julia
"The area of a box in square meters."
function get_area(box)
    box.is_closed && return 0
    size = get_size(box)   # the outer size
    return size.width * size.height
end
```

The converter first writes each definition in its own way, from the tree of the code. Then it
compares this text with the source, part by part, and takes the text of the source for each part
that says the same. The result must have the meaning of the first text, or the definition keeps
the first text. A definition also gets the first text when Giulia refuses the form of the source.
[Read the report](#read-the-report) says how to count both.

Some parts of the source do not come through:

- a comment inside a definition that a macro makes, when the macro writes other code;
- a comment directly above a statement that makes no definition, such as an `export`;
- a docstring with a value, such as `"The limit is $LIMIT."`, and one above a statement that
  makes several definitions, for each of them but the first;
- the docstring of a module.

An `if`, a block, a `let`, a `try` and an assignment stay values where Julia uses them as values. A list from a rule, such as
`[f(item) for item in items]`, stays such a list, and a rule stays an argument, as in `sum(f(item) for item in items)`. Some of
these texts, and some calls with a function as an argument, have a second form, the *older form*. A definition gets the older forms only when
Giulia refuses its text, or when the library of Giulia lacks a function that the text calls:

| In Julia | The older form |
|---|---|
| an `if`, a block, a `let` or an assignment inside a value | Lines in front of the statement, and a variable such as `temporary_1` that takes the value. Each value that Julia computes before it gets a variable too, so the order of the steps stays. |
| a `try` that gives a variable its value | A closure with the `try`, and a call of it. A `return` inside the `try` gives a `ReturnedValue` from the closure, and the line behind the call returns its value. A `break` and a `continue` give a `LoopBreak` and a `LoopContinue` in the same way. |
| `[f(item) for item in items if is_good(item)]` | A loop that fills a list. The inference of Julia gives the type of its values. When only the run knows this type, `narrow_list` gives the list the type of its values: their own type, or the nearest type above them when the values have two types. The loop fills a list with a wider type when the type of Julia has a limit that names another variable: `Page{S} where {T,S<:Tag{T}}` gives `Page{<:Tag}[]`. A list of tuples keeps the type that the inference found, because a tuple gives no type for a new list in Giulia. A list over two sources at once with a condition, as `[(x, y) for y in 1:2, x in 1:9 if x > y]`, is a loop in a loop, and the first variable changes fastest. The converter refuses such a list without a condition, which is a matrix. |
| `Dict(key => value for item in items)`, when only the run knows the types of the pairs | Two lists that a loop fills, and `make_open_dictionary(keys, values)`. The dictionary gets the nearest type above its keys and above its values, as in Julia. An empty dictionary is a `Dict{Any,Any}` when Julia can find no type for the pairs in any run, for example for `items::Vector{Any}`. When a run of Julia can find one, the text has `make_filled_dictionary`, and an empty dictionary is an error. |
| `sum(f(item) for item in items)` | The same loop, and then the function. For `any` and `all`, the rule becomes a function, because they stop early. |
| `only(part for part in parts if is_good(part))` | `only` of a list that a loop fills |
| `first(part for part in parts if is_good(part))` | A loop that ends at the first value, as in Julia. Without a value, it throws the same `ArgumentError`. |
| `collect_rows(name => size for (name, size) in rows)`, a rule as an argument of another function | A list that a loop fills. The function gets a list in place of the rule, so a function that counts on the lazy values of the rule is a fault of the converted text. The list has the type `Any` or the nearest type above its values when the inference of Julia knows no type. |
| `Set(item.name for item in items)` | A loop that fills a list, and `Set(list)`. |
| `minimum(f(item) for item in items)` | `minimum(item -> f(item), items)`, when the library has this method. |
| `f((g(item) for item in items)...)` and `(first, (g(item) for item in items)...)` | A loop that fills a list, and `f(list...)` or `(first, list...)`. |
| `append!(list, (f(item) for item in items))`, and the same for `prepend!` | A loop that fills a list, and the call with this list. |
| `foldl(f, items; init = start)`, and `foldr`, `reduce`, `sum`, `maximum` and `minimum` with a start value | A loop that changes one variable, as Julia computes them. The rule of a closure or of a generator stands in the loop itself. |
| `count(startswith("a"), texts)`, and the same for `endswith`, `contains` and `occursin` | `count((value) -> startswith(value, "a"), texts)` |
| `[first, second]` with values of two types | `collect_shared((first, second))` or `list_values(first, second)`, two functions of the converter that find the type of the list in the run |
| `value isa A || value isa B` | `value isa Union{A,B}`. The checker of Giulia then knows the type of `value` behind the test in more places. |
| `Tuple(items)` | `(items...,)` |
| `(f(item) for item in items)` as the value of a variable, of a field or of a method | A list that a loop fills |
| `move_box(box)`, where only the run knows the type of `box` and each method takes a tuple of one type there | `move_box(box::Tuple{Int,Int,Int,Int})`. The run then compares no types in the tuple. A value of another type gives a `TypeError`, and a `MethodError` in Julia. |
| `low <= first(entry) <= high`, a chain with a call in the middle | `temporary_1 = low`, `temporary_2 = first(entry)`, and then the two comparisons with `&&` |
| `hasmethod(f, Tuple{Val{name}})` with a variable `name` | `temporary_1 = Val(name)`, and then `hasmethod(f, Tuple{typeof(temporary_1)})` |
| `isless((a.year, a.month), (b.year, b.month))` | `cmp((a.year, a.month), (b.year, b.month)) < 0` |
| `Any[first, items...]` and `join_names(items...)`, where only the run knows the type of `items` | `Any[first, get_list_parts(items)...]`. This support function gives the parts of a list, of a tuple and of another value with parts. |
| a method that ends with a loop, with an `if` without `else`, or with a call that gives no value, when no code uses the value of the method | The same method with the last line `return nothing`. A `return` alone becomes `return nothing`. |
| `(a, b), c = value`, `for (index, (name, size)) in pairs` and `((a, b),) -> a + b` | A variable for the inner tuple, and then `a, b = temporary_1` |
| `enumerate(items)` and `zip(items, others)` as a value | A loop that fills a list with the pairs |
| `UInt`, `Cint` and the other second names of a number type | `UInt64`, `Int32` |
| `isnothing(name)`, `error("no ", name)`, `Symbol("part", 1)` and `[]` | `name === nothing`, `error(string("no ", name))`, `Symbol(string("part", 1))` and `Any[]` |
| `round(value; digits = count)` and `round(value; sigdigits = count)` | `round_to_digits(value, count)` and `round_to_significant_digits(value, count)`, support functions with the results of Julia |
| `text ^ count` | `repeat(text, count)` |
| `sort(items; alg = MergeSort)` | `sort(items)`. The sort of Giulia always keeps the places of two equal items, as `MergeSort` does. |
| `sprint(show, value; context = :limit => true)` | `sprint(show, value; context = IOContext(IOBuffer(), (:limit => true)))` |
| `eachline(IOBuffer(text))` | `list_lines(text)`, a support function with the lines as a list |
| `[name for name in fieldnames(typeof(value))]` | A loop that fills a list |
| `() -> draw(text; options...)`, where `options...` has the keywords of the method around the closure | The line `temporary_1 = (; options...)` at the start of the method, and `draw(text; temporary_1...)` in the closure. |
| `for _ in 1:3` | `for temporary_1 in 1:3` |
| `Dict{K,V}(key => value, …)` | The variables for the keys and the values, an empty dictionary, and an assignment such as `dictionary[key] = value` for each pair. A library without a `Dict` of pairs side by side gets this form at once. |
| `cell::Cell` with `const Cell = Box{Any}`, and `Shelf(3)` with `const Shelf = Box` | `cell::Box{Any}` and `Box(3)` |
| `items[find(x)] += 1` | `temporary_1 = find(x)`, and then `items[temporary_1] = items[temporary_1] + 1` |
| `const START = Box(3)` | `const START::Box = Box(3)` |
| `box.width > 0 \|\| error("no width")`, and a call such as `add_name!(names)` behind the `\|\|`, as the last statement | An `if` with a `return` in each branch |
| `eachindex(items)`, where only the run knows the type of `items` | `list_tuple_places(items)`, a support function that also takes a tuple. Another value, such as a text or a dictionary, stops there. |
| `return box.width = find_width(items)`, a change of a field or of an element as the value of a method | `temporary_1 = find_width(items)`, `box.width = temporary_1` and `return temporary_1` |
| `findfirst(test, view(items, a:b))`, and the same for `findlast`, `sum`, `all`, `any` and `count` | `findfirst(test, items[(a:b)])`, because these functions only read the values |
| `all(isspace, @view text[first:last])`, and the same with `view(text, first:last)` | `text[first:last]`, only as an argument of a function that reads the values. The copy has the same values. |
| `string(number; base = 16, pad = 2)` | `write_in_base(number, 16, 2)`, a support function for a base from 2 to 36. |
| `map(rule, 1:count)` and `any(test, (first, last))`, a range or a tuple as an argument of a function that goes through it | `map(rule, make_number_list(1, count))` and `any(test, Any[first, last])` |
| `vcat(1, items)`, where the first part is a number, a text or a character | `collect_joined_items(Any[1, items])`, a support function |
| `Dict{Any,NamedTuple}` and `Dict{Tuple,Int}` | `Dict{Any,Any}` and `Dict{Any,Int}`. One difference: the dictionary does not refuse a value of another type. |
| `(_...) -> value`, a closure for each count of arguments | `Returns(value)`, when `value` is a literal or a variable that the method assigns at one place before the closure. |
| a local function with `items...` | A local function with one tuple in place of `items...`. Each call gives the tuple. When the function is a value, or when the code changes its variable, the converter keeps the function as it is, and Giulia refuses the method. |
| `write(io, "<", text, ">")` | A call of `write` for each value. `add_counts` of the support functions adds their results. |
| `write(io, letter)` | `write_open_value(io, letter)`, whose methods write a character or a number as its bytes, and each other value as `write` does. `write(io, '\n')` is `write(io, "\n")`, and a text goes to `write` as it is. |
| `String(bytes)` for a new list of bytes | `String(copy(bytes))` |
| `AbstractMatrix{T}` | `AbstractArray{T,2}` |
| `pairs(LIST)` of a constant list in a loop | `enumerate(LIST)` |
| `draw(; names...)`, where `names` is a list of pairs or a dictionary | `draw(; make_named_values(names)...)`, a support function that makes a tuple with names. It stands there for an argument without a type, for the pairs of an argument `names...`, for the pairs of a rule such as `(name => value for (name, value) in options)...`, and for another value after the message of Giulia. |
| `type(title; width = 30, names...)`, where only the run knows `type` | `type(title; width = 30, make_named_values(names)...)`. The call stays as it is, and only the list of names gets a support function. |
| `filter(in(names), items)` | `filter((item) -> (item in names), items)`, with a variable that has the value of `names` at this place |
| `count % 26` and `NamedTuple()` | `rem(count, 26)` and `(;)` |
| `f(shape::Shape) = refuse(shape)`, where each method of `refuse` throws | `function f(shape::Shape)::Any` with the call and the line `error("a call that never gives a value gave one")` |
| a variable with the name of a function of the language: such as `length`, `copy`, `new` or `error` | A name of its own, such as `length_2`. The variable gets this name at once when the method calls the function too. |
| the variable of a loop with the name of another variable of the method | A name of its own, such as `item_2` |
| `UInt`, `Cint`, `Csize_t` and the other second names of a number type | They stay. |

These forms of Julia have another form in Giulia:

| In Julia | In the converted text |
|---|---|
| a variable with the name of a function that the method calls as `Base.reverse(items)` | A name of its own, such as `reverse_2`, because Giulia has no module in front of a name. An argument with a keyword keeps its name. |
| a variable of a closure with the name of another variable of the method, and one of a `let` in its older form | A name of its own, such as `x_2`. A closure that changes a variable of the method keeps the name. |
| an argument `(a, b)` of a method | A variable for the tuple, and then `a, b = temporary_1`. |
| a tuple inside a tuple, as in `(a, b), c = value`, in a loop and in the arguments of a closure | It stays. |
| `(; width, height) = box` | `width = box.width` and `height = box.height` |
| `isnothing(name)`, `error("no ", name)`, `Symbol("part", 1)` and an empty list `[]` | They stay. |
| `f(box) = (box.width = 3)`, an assignment behind the `=` of a method | The long form with `return box.width = 3`. In Giulia, the short form gives no value. |
| `box.width > 0 \|\| error("no width")`, as the last statement | The same text, and `return true` behind it, because `error` gives no value in Giulia. Behind `&&`, the line is `return false`. |
| a loop whose condition needs lines | `while true` with a `break` |
| `for a in items, b in others`, with a `break` | Two loops. A variable gets `true` before the `break`, and the outer loop asks it after the inner loop and ends too. |
| an enumeration, such as `@enum State off on` | A struct `State` with the field `number`, and a constant for each value, so each use of `on` stays. Two methods, for `print` and `show`, write the name of a value, unless the program has its own ones. |
| `(::typeof(f))(value) = …` | A method of `f`. |
| `invokelatest(area, box)` | It stays when the library of Giulia has `invokelatest`. For an older Giulia, and in the older form, it is `area(box)`. Each call of Giulia runs the newest code, so both give the same value. |
| `convert(T, value)`, and a method of the program for `convert` | The same text. Giulia calls the methods of `convert` also at each place with a type, such as a field, an item of a list or a result, as Julia does. |
| `:(left + $size)`, a quoted code | `make_quoted_code(:call, Any[:+, :left, size])`. It gives an `Expr`, a type of the support functions with the parts that Julia gives. A place in the source stays as a `LineNumberNode`. |
| `Shapes`, a module as a value | `Module(:Shapes, read_table_of_Shapes)` when the program has tables of its modules, and `Module(:Shapes)` when it only asks a type for its module. In another program, the definition is refused with the reason `a module as a value`. |
| `parentmodule(typeof(shape))` | `get_module_in_julia(get_home_line(typeof(shape)))`. The converter adds this function, and it has the module of each type. |
| `@__MODULE__` | The module of this code, as a module as a value. |
| `@atomic x` for a field, a read or a write | The same. When a method does not keep the text of its source, a read is `x`, which gives the same value. The converter refuses a change such as `@atomic x.count += 1`. |
| `NamedTuple{(:x, :y)}((a, b))`, which a macro writes | `(x = a, y = b)`, when the names and the values stand in the code. |
| `NamedTuple{(:x,), Tuple{Float64}}((a,))`, with the types of the parts | `(x = Float64[a][1],)`: each value has the text of `convert(Float64, a)`. |
| `join = Words.join_marked`, and then `join("a", "b"; mark = "-")` | The same text. Giulia selects a method by the keywords also when the function is in a variable. |
| `NamedTuple{names}(values)`, where only the run knows the names or the count of the values | The same text. A Giulia before the third group of library functions refuses it. |
| `Returns(value)` | The struct `Returns` of the support code, whose call gives the value. It takes no keywords, because a call of a value has none in Giulia. |
| `a:b` and `a:step:b` as a value | The same text, when the library of Giulia has the type `UnitRange`. Else the converter refuses it. |
| `0.1:0.05:1.0`, a range of `Float64` | The same text. The library of Giulia has the range of Julia. |
| `eachindex(items)` and `lastindex(items)`, as a call and as a method of the program | The same text, when the library of Giulia writes its own methods as `function Base.eachindex(…)`. The converter reads this from the library for each function of `Base`, and no table names it. |
| `collect(items)`, where `items` is a tuple | A support function that gives the list the nearest type above the types of all values, as Julia does. One difference: for `(1 => 2, 1 => "a")`, Julia gives a `Vector{Pair{Int}}`, and Giulia gets a `Vector{Pair}`. |
| `[Note(name, size), Envelope(size)]`, a list of calls that make two structs | `collect_shared((Note(name, size), Envelope(size)))`, which gives the list the nearest type above both structs. The inference of Julia says which struct a function makes. |
| `isempty(items)`, where `items` is a tuple or a tuple with names | A support function, `length(items) == 0`. |
| `for item in Iterators.reverse(items)` | `for item in reverse(items)`. The loop reads a copy, so a loop that changes its list would see the old values. No loop of the editor does this. |
| `findfirst(test, items)` and `findlast`, where the type of `items` has an own `iterate` | The same call. A support function goes through the values and counts them. It throws for a dictionary and for a tuple with names, because Julia gives their key. |
| `f(; (name => find(name) for name in (:first, :last))..., size = 4)` | One keyword for each name: `first = …, last = …, size = 4`. The code must write the names. |
| `Base.structdiff(values, (size = 0,))` | `remove_named_values(values, (size = 0,))`, a support function. It needs a Giulia with `NamedTuple{names}(values)`. |
| `foreach(f, 1:count)`, and a tuple in the same place, as in `any(is_good, (a, b))` | A list with the same values, for the functions of `ITERATING_FUNCTIONS`, which only go through them. The list has the type `Any` when a value is not a literal, as in `Any[a, b]`, because Giulia stops at `[a, b]` when the values have different types that the code does not show. |
| `f(::Type{T}) where {T} = g(T)`, where `T` is a value | `f(type::Type{T})`, and `type` in the place of `T`. Both are always the same type. Giulia takes the argument also where only the run knows the type. |
| `f(items...)`, `[items..., x]`, `items...` as the last argument of a method, and `f(; options...)` | The same text. The checker of Giulia decides, and its message has the reason `splat`, `keyword_splat` or `variable_arguments`. |
| `Base.length(box::Box, items...; options...) = length(box.parts, items...; options...)`, and the same for the other functions of a list | `Base.length(box::Box) = length(box.parts)`. The method gets the count of arguments that the function takes in Giulia, and no keywords. The checker refuses a call with another count. |
| a method with `options...` that uses `options` in a closure, or in `haskey`, `get`, `keys`, `isempty`, `length` or `options[name]` | The line `temporary_1 = (; options...)` at the start of the method, and `temporary_1` in each use. |
| `f(; (is_short ? (count = 1,) : ())...)`, an empty tuple in a branch of the value behind the `;` | `(;)` in place of `()`. Giulia takes only the parts of a tuple with names there. Julia takes both. |
| a method with `options...` that has a loop over `options`, or gives `options` as one argument to a function | The line `temporary_1 = list_keywords((; options...))` at the start of the method. This support function gives a `KeywordPairs`, whose loop gives a pair for each keyword, as in Julia. A loop over a tuple with names gives only the values. |
| `repr(value; context = :limit => true)` | `repr(value; context = IOContext(IOBuffer(), (:limit => true)))`. A tuple of pairs gives an `IOContext` with each pair. The same keyword of `sprint` stays. |
| `+(first, others...)`, the call of an operator with a list of values | `(+)(first, others...)`. Giulia refuses it when only the run knows the count of the list. Then the call of `+` or `*` becomes a loop that starts with `first`. For `*` with a text in the code, it is `string("a", others...)`. |
| `IOBuffer(; sizehint = 2 * count)` | `IOBuffer()`, because the size has no effect on the text. A size with an effect of its own, such as `pop!(list)`, stays, and Giulia refuses it. |
| `const Numbers = Vector{Int}` with `Numbers()`, `Numbers(items)` and `Numbers(undef, 3)` | `Int[]`, `collect(Int, items)` and `Vector{Int}(undef, 3)`, the same as for `Vector{Int}` in the code |
| `(value,) = place`, where `place` is a `Ref` | `value = place[]` |
| `rethrow(exception)` in a `catch exception` block, and `rethrow(other)` | `rethrow()`, and `throw(other)` for another exception. The other exception has no stack trace of the caught one. |
| `join((describe(part) for part in parts), " + ")` | `join` of a list with the text `string(describe(part))` of each part, because `join` prints each value in this way. A rule whose values are texts fills the list with them. |
| `nameof(value)`, where only the run knows whether `value` is a function or a type | `get_name_of(value)` of the support functions, with one method for a function and one for a type |
| `nameof(value)`, in a program with two types or two functions of one name in two modules | `get_name_in_julia(get_name_of(value))`. The converter writes this function. It gives `:ListNode` for `:ListNode_CollectionModule`, which is the name in Giulia. |
| `hasmethod(f, Tuple{Val{kind}})`, where `kind` is a variable | `temporary_1 = Val(kind)`, and then `hasmethod(f, Tuple{typeof(temporary_1)})`. |
| `hasmethod(f, Tuple{Type{typeof(value)}})` | `has_backend_output(typeof(value))`, an added function that the rules name for `f`. See [Questions for a method](#questions-for-a-method). |
| `T(values...)` and `T(value; names...)`, where only the run knows the type `T` | The same. The run finds the constructor by the type and the values. See [Call a type that only the run knows](#call-a-type-that-only-the-run-knows). |
| the place of a macro call, which a macro gives to a check | `LineNumberNode(12, Symbol("source/File.jl"))`, a struct of the support functions. The path starts at the root folder of the program. |
| `all(place -> is_good(place), 1:count)` | The closure gets the type of the numbers, as in `(place::Int) -> is_good(place)`. |
| `fieldcount(T)` in a method `f(a::T, b::T) where {T}` | `fieldcount(typeof(a))`, when each use of `T` in the signature is the plain type of an argument. Then both are the same type in Julia. |
| `Base.fieldindex(T, name, false)` | `find_field_index(T, name)` of the support functions. |
| `getfield(value, place)` and `isdefined(value, place)`, where a closure over a range gets `place` | `get_field_at(value, place)` and `is_field_defined_at(value, place)` of the support functions. A number in the text stays, as in `getfield(value, 1)`: Giulia finds the field when it compiles the function. |
| `nfields(value)` | `fieldcount(typeof(value))` |
| `Base.issingletontype(typeof(value))` | `is_single_value(value)` of the support functions. For a closure with a number or another value without references, the run stops with an error, because Giulia does not give the parts of a closure. |
| `value isa Union{Module, Number}` | `value isa Number`. Giulia has no value that is a module. |
| `shelf = Kernel.ShelfModule`, a local name of a module | The line goes away, and `shelf.find_row(1)` becomes `find_row(1)`. `isdefined(shelf, :name)` and `Base.isexported(shelf, :name)` become the answer of Julia, `true` or `false`. The converter does it only when the code uses the name in no other way. |
| `f(query::Union{AbstractString,Regex})`, an argument whose union has a type that Giulia does not have | `f(query::AbstractString)`. No code can make a value of such a type in Giulia. The field of a struct, such as `process::Union{Base.Process,Nothing}`, loses the type in the same way. The method stays refused when its body makes a value of the type, or when another method has the shorter signature. |
| `query isa Regex`, a test for a type whose values only a constructor or a literal makes, when Giulia does not have the type | `false`. The branch that needs the test goes away, because no value in Giulia can have the type. The types are `Regex`, `RegexMatch`, `Cmd`, `Base.Process` and those of a library besides `Base` that Giulia does not have. |
| `[left, right]`, a list of two, three or four variables | `list_values(left, right)`, a support function. Values of one type give a list of this type, also for the checker. When the types are different and only the run knows them, the run finds the type of the list, and Giulia alone would stop there. |
| `[PlainTag(value), tag]`, a list of a variable beside a call, or of calls of two functions, that makes a struct with a type in braces | `list_values(PlainTag(value), tag)` as in the row above, because the types in the braces can be different. A list with more than four such values is `collect_shared((…))`. |
| `vcat(0, count, places)`, a joined list that starts with a number or a text | `join_parts(Any[0, count, places])`, as for `[0; count; places]`, because the `vcat` of Giulia starts with a list. |
| `make_change(::typeof(close_box), box)`, a method for the type of one function | The same text. A function type without a name in the program, such as the type of a function without a name, has the reason `function_type`. |
| `pattern::Regex`, a field with only such a type, and `command::Base.AbstractCmd`, an abstract type when no type below it has a value in Giulia | `pattern::Never`. So the program has the struct, and each function that needs no value of the type runs. In `Vector{Union{String,Regex}}`, the union becomes `String`. A constructor inside of the struct gets `Never` for such an argument. The code that makes a `Regex` stays refused. |
| a field or an argument with the type `Module` | The struct `Module` of the support functions, which has only a name. |
| `f(::Val{:dark})`, `f(::Val)`, `f(::Val{K}) where {K}`, and `f(Val(name))` | The same text. The checker of Giulia decides about each other place of a `Val`, such as a field. |
| `Base.typename(T).wrapper`, and `T.name.wrapper` | `get_type_without_braces(T)`, which gives `Box` for `Box{Int}`. The comparisons `Base.typename(S) === Base.typename(T)` and `typeof(a).name === typeof(b).name` compare these types. Giulia takes no union there. |
| `cell::Cell` with `const Cell = Box{Any}` | The same text, and the program has the constant. The same is true for a second name of a type of the program, such as `const Shelf = Box`. Another name for a type of Julia, such as `const Name = Symbol`, and a name for a type that Giulia has in another way, get the type itself. |
| `OpenBox(size) = …` with `const OpenBox = Box{<:Any,Int}` | The function `make_OpenBox`, and this name in each call. In Giulia, a method can not have a limit in its braces. |
| `(::Type{Box{Int}})(size) = …` | `function Box{Int}(size)`. It is the same method in Julia. |
| `all(f, items)`, `any(f, items)` and `count(f, items)` for a dictionary, a set or a pair | The same text. The support functions take each value that a `for` takes. |
| a call of a function that computes a type from types | The type itself, when Julia knows it for this method. The rules name these functions in `type_functions`. |
| `get_note_type(Note)(name, 1)`, the call of a type that a function gives | The type gets a variable, and the call has the form for [a type that only the run knows](#call-a-type-that-only-the-run-knows). |
| a field with the type `Type{<:Shape}` | A field with the type `Type`, because Giulia has no limit there. A wrong type gives no error at the constructor. |
| a call of a function that reads the methods of a function, such as `list_method_names(get_sign_text)` | The list that Julia gives, without the types of a package that the program does not have. The rules name these functions in `list_functions`. [A part](#take-a-part-of-the-program) can have fewer values. A call with a variable stays as it is. |
| `const COLOR = make_color(1)`, a constant with a computed value | `const COLOR::Color = make_color(1)`. The program computes the value at the first use. See [Constants with a computed value](#constants-with-a-computed-value). |
| `Dict{K,V}(pairs...)` | `Dict{K,V}(pairs)`. Giulia does not find a type parameter of the method in a call with `...`. |
| `Dict(pairs...)` | `Dict(pairs)`, when the library of Giulia has a method for a tuple of pairs. |
| `T[items; item]` | An empty list, and a call of `append_part!` for each part. |
| `vcat(a, b, c, d, e)`, and a `vcat` that the checker of Giulia refuses | `join_two_lists(join_two_lists(a, b), c)` and so on, a support function. The list has the common type of the values of both lists, also for two types of pairs. |
| `vcat(lists...)` | `join_all_lists(Any[lists...])`, a support function that joins two lists at a time. When one list has pairs with the value type `Any`, the result has this type too, as in Julia. |
| `string(first, others...)`, after Giulia refused a list whose count only the run knows | `join(Any[first, others...])`, which prints the same text. |
| `f(items, T::Type)` with a list `T[]` in the method | `f(items, T::Type{T_value}) where {T_value}` and `T_value[]`. Both signatures take the same types. |
| `CellVector{eltype(input)}(rule)` and `K{typeof(value)}(value)`, a type with a part that only the run knows, or with a type in the variable `K` | The same. |
| a function in the body of a struct that is no constructor, such as `check_parts(parts) = …` in `struct Lamp` | The function `check_parts_Lamp` outside of the struct. Giulia takes only fields and constructors in the body. A method of a function that exists, such as `Base.length(lamp::Lamp)`, keeps its name. A method that calls `new` has a reason, because only a constructor can do this. |
| `entries::AbstractArray{Tuple{K, V}}`, a list with any count of dimensions | The same text. Each list of Giulia has one dimension. A type that names more dimensions, such as `Matrix{Int}`, has a reason with their count. |
| `find_type(layout, Memo)[a, b]` | `make_list_of_type(find_type(layout, Memo), Any[a, b])`, as for `eltype(list)[a, b]`. |
| `Any[shelf.notes..., note]` or `Any[items..., note]`, where only the run knows the type of the list: a field, an argument without an exact type, or a variable in a list for each value | `Any[get_list_parts(shelf.notes)..., note]`. A list with an own type of the program, a set or a dictionary becomes a list of Giulia, and each other value stays. |
| `eltype(list)[a, b]`, and `eltype(list)[f(item) for item in items]` | `make_list_of_type(eltype(list), Any[a, b])`, a support function. Each value gets the type, as in Julia. |
| `Pair{Type,Any}[A => b, rows...]` | `convert(Vector{Pair{Type,Any}}, Any[(A => b), rows...])`, because Giulia converts no part of a list with `...`. |
| `sum(Float64, items)`, `get(Blank, options, name)`, a type in the place of a function | A closure that calls the type: `item -> Float64(item)` and `() -> Blank()`. Giulia calls no type that only the run knows. |
| `now::Function = time`, a function of the language as a value | `() -> time()`. A function with a support function, such as `Base.isidentifier`, gets the name of this function. |
| `Dict{K,V}(a => 1, (b => 2 for b in names)...)` | An empty dictionary, an assignment for each pair of the code, and a loop for each list. |
| `Union{}` as a value, and `f(::Type{Union{}})` | They stay. |
| `ENV` | The constant `ENV` of the library of Giulia. For a library without it, `EnvDict()`, a struct of [SystemFunctions.gl](../../tool/converter/support/SystemFunctions.gl). |
| `r"^(\w+)$"i`, a regular expression | `Regex("^(\\w+)\$", "i")`. |
| `Iterators.drop(items, 1)`, `Libc.strftime(format, time)`, `Base.escape_raw_string(io, text)`, `Base.show_default(io, value)` and other functions with the name of their module | `drop(items, 1)`, `strftime(format, time)` and `escape_raw_string(io, text)` of the library of Giulia, which has no modules. The table `INNER_FUNCTIONS` in [ListCallText.jl](../../tool/converter/source/ListCallText.jl) has them. |
| `[items..., item]`, where `items` is a list of the program such as `ImmutableList` | `[collect(items)..., item]`, only after Giulia refused the method. |
| `count_values(items..., item)`, a call with the parts of such a list | `count_values(get_list_parts(items)..., item)`, only after Giulia refused the method. A tuple and an own list of Giulia stay as they are. |
| `[a; b; c]` | `join_parts(Any[a, b, c])`, a support function. The list has the type of the first part, and a part of another type ends the run with an error. |
| `pairs(options)` of a tuple with names, and `pairs(dictionary)` | The same call of a support function. The first one gives a list of the pairs, and the second one the dictionary itself. |
| `(ins, text, place = Any) -> …`, and a local function with a default value | The same text. The converter refuses a default value that needs lines of its own, has a closure, or names an argument behind it. |
| a call that no method takes, such as `add(1, "a")` and `Holder(values)` for a type whose parameter no field shows | `call_in_run(add, (1, "a"))`. Giulia refuses such a call before the run. Julia computes the values, and then it throws a `MethodError` with this function and these values, and so does the text. Before the print, the converter asks Julia for the methods with this count of values, and for those that take the types that are sure: the type of a literal, and the one of a call of a type. The report has a table of these calls with their causes. |
| a local function with more than one method | One local function. It selects the code with `isa`, and the most exact method comes first, as in Julia. Another value throws a `MethodError`, by a call of `throw_method_error()` of the support functions, because a program can not make this exception in Giulia. The converter refuses methods without an order, with another count of arguments, or with default values. |
| `press(box, key) = …` beside `press(key) = …`, two methods of a local function with other counts of values | One local function for each count, `press` and `press_2`, and each call has the right name. Each use of the name must be a call that shows its count of values. |
| `write(; name => value)` and `(; name => value)`, where only the run knows the name | `write(; make_named_values(Any[name => value])...)`, a support function. |
| `randn()` and `randn(count)` | A support function with the same distribution. For a seed, it gives other numbers than Julia. |
| `sleep(seconds)` with a number of an open type | `sleep_for_seconds(seconds)`, a support function, only after Giulia refused the method. |
| `NamedTuple{(:size, :kind)}[]`, a list that says only the names of the parts | `NamedTuple[]`. The list also takes a tuple with other names, and Julia stops there. |
| `catch_backtrace()` in a local function that `catch` blocks call | The function gets the trace as its last argument, and each call gives `catch_backtrace()`, because Giulia has it only in the block. |
| a name without a value, such as one that a module imports and that its module never defines | `read_unknown_name(:name)`, a support function that throws the `UndefVarError` of Julia when the run reads the name. |
| a list or a struct that a macro puts into the code as a value | `CodeStep[CodeStep(:near, nothing), CodeStep(:far, 2)]`. Each run of the code makes the value again. In Julia, it is one value, so the program must not change it. |
| `collect(0.5:count)`, a range of numbers with a point | `make_number_list(0.5, count)`, a support function |
| `IdDict(near => 1, far => 2)` | `make_identity_dictionary([near => 1, far => 2])`, a support function. The list of the pairs gives the types of the dictionary. |
| `setindex!(sizes, 1, "new")` as a value | `set_item!(sizes, 1, "new")`, a support function that gives the object, because Giulia has no call of `setindex!`. |
| a local function that calls itself | The same function with the result type `Any`, when the program writes none. |
| a local function with keywords | The same text. |
| `a * b` with a text | `string(a, b)` |
| `setindex!(list, value, place)`, when nothing uses its result | `list[place] = value` |
| `setindex!(get_items(tray), get_plain(value), place)` | The list, the value and the place get a variable each, in the order of the call, and `part[part_3] = part_2` follows. As the last value of a method of `setindex!`, the same lines and `return nothing`. Only assignments call such a method in Giulia, and they do not use its value. |
| `list[place] = value`, where `list` is an `AbstractVector` of the program with no `setindex!` | The text does not change. The converter adds a method `Base.setindex!(list::X, value, place::Int)` for this type, which throws a `CanonicalIndexError`, as Julia does. |
| `readlines(IOBuffer(text))` | `list_lines(text)`, a support function with the lines as a list. `eachline(IOBuffer(text))` stays. |
| `write(io, codeunits(text))`, `write(io, Int32(count))` and `write(io, numbers)` with a `Vector{Float32}` | `write_open_value(io, value)`, a support function that writes the bytes as Julia does. The converter writes it after the message `there is no write(…)`. |
| `eachindex(text)`, and `eachindex(items, others)` | `list_places(text)`, a support function with the places of the letters, after the message of Giulia. For two lists, `list_shared_places(items, others)`, which throws a `DimensionMismatch` for different lengths. |
| `@view items[a:b]` | `view(items, a:b)` |
| `round(value; digits = count)`, `round(value; sigdigits = count)` and `" " ^ count` | They stay. |
| `tryparse(Bool, text)` | `tryparse_truth(text)`, a support function |
| `expanduser(path)` and `Libc.strerror(code)` | `expanduser(path)` and `strerror(code)` of the library of Giulia. |
| `tempname(folder; cleanup = false)` | `tempname(folder)`. Giulia removes no such file at the end of the program. |
| `@simd for …` and `@boundscheck check` | The loop and the check without the macro, which is only a hint. |
| `@__DIR__` | The path of the folder as a text. |
| `Base.Cartesian.@nexprs 2 i -> total += values[i]`, `@ntuple`, and `@static if Sys.iswindows() … end` | The code that Julia makes from the macro. `@static` takes the branch for the computer that converts. |
| `Base.depwarn(text, name)` | `depwarn(text, name)` of the support files. It writes no line, as in Julia without the option `--depwarn`. |
| `table[1, :]`, and `:` as an argument or as a default value | It stays. An own type gets methods with `::Colon`. For an array with one place, `items[:]` gives a copy, and `view(items, :)` gives a view. |
| `T >: Missing` | `Missing <: T`. The left side gets a variable when the order of the two sides can have an effect. A type parameter with a limit from below, as in `where {T >: Missing}`, has no form. |
| `ifelse(test, left, right)` | An `if` with the two values. Each one that is no plain name or literal gets its variable first, because Julia computes both. |
| `MIME"text/plain"`, `MIME("text/plain")` | `Val{Symbol("text/plain")}`, `Val(Symbol("text/plain"))`. Giulia has no other type with a value in its braces. The print of such a value is not that of Julia. |
| `show(io, format, value)`, `sprint(show, format, value)`, `repr(format, value)` | `show_in_format(io, format, value)` of the support files, which also has the methods that the program gives to such a `show`. Without an own method, `"text/plain"` gives the print of `show`. A list, a dictionary, a set, a function, a character, a task, a channel or a lock then throws, because Julia has another print of it for a person. |
| `copy(table; copycols = true)`, a function of the language with a keyword | The same text, when the program has a method of the function. Giulia says whether a method has the keyword. Else the converter refuses the call. |
| `` `git log $path "two words"` ``, a literal command | The same text in backticks, when the library of Giulia has the type `Cmd`. A word with a letter that has a meaning in a command stands as `$("two words")`. Else the converter refuses the command. |
| `fieldnames(Box)`, where `Box` has type parameters | `(:first, :second)`, the names of its fields. |
| `only(typeof(kind).parameters)`, where `kind` is a `Val` | `get_value_of_val(kind)`, a support function. |
| `Base.unwrap_unionall(type)` and `type isa DataType` | `type` and `is_no_union(type)`. In Giulia, a type without its braces is a `UnionAll`, and its fields and its name need no other form. |
| `Steps(["near" => find_near, …])`, a constant list whose tuples have functions | `Tuple{String,Function}[("near", …), …]`. The list gets its type from the field or from the rule. |
| `f(; options...)` that uses `options` in a loop and gives `options...` to a call | The tuple `(; options...)` has a variable for the call, and `list_keywords` gives the pairs for the loop. |
| `Box(size = string(T(1)))` for a `struct Box{T}`, a default value that reads a type parameter without a value | `read_unknown_name(:T)`, a support function that throws the `UndefVarError` of Julia. The method with all its values given works. |
| `write(printer.output, text, '\n')`, with more than one value | `output = take_output(printer.output)`, and one call of `write` for each value. The support function takes only an output. A path in this place is an error, because each call would write the file again. |
| `foreach(wait, tasks)`, and the same for `fetch` | `foreach((value) -> wait(value), tasks)` |
| `getindex(cell)` and `foreach(getindex, cells)` | `cell[]` and `foreach(item -> item[], cells)` |
| `issetequal(a, b)`, `allequal(items)`, `diff(items)`, `setdiff(a, b, c)` and `countlines(path)` | The same calls of support functions. |
| `@assert check` | An `if` that throws an `AssertionError`. |
| `applicable(f, a, b)` | `hasmethod(f, Tuple{typeof(a), typeof(b)})`, for a function of the program or of the library. For a function of the language, such as `length` or `getindex`, the rules name a function that has the answer: see [Questions for a method](#questions-for-a-method). A function of the library must take the same types as in Julia, because a missing method changes the answer and gives no message. |
| `string`, `repr`, `typeof` and other functions of the language as a value, and `getindex` | A closure that calls the function, such as `value -> string(value)` and `(object, index) -> object[index]`. `time` and `time_ns` as a value become `() -> time()` and `() -> time_ns()`. |
| `map(===, items, others)` | `map((one, other) -> one === other, items, others)` |
| `for (index, item) in enumerate(items)`, `for (index, (name, size)) in enumerate(pairs)` and `for (a, b) in zip(items, others)` | The same loop. When the converter does not know that a later list of a `zip` is an array or a tuple, it writes `collect(Any, others)`, and `collect(others)` for a text. |
| `all(a === b for (a, b) in zip(items, others))`, and `enumerate` or `zip` as a value | They stay. |
| `items[count + 1:end]`, when the index needs a closure or lines in front of the statement, and `items[begin]` | The value in front of the index gets a variable when it is no name, and `lastindex(items)` or `firstindex(items)` stands in the index. |
| `values[[1, 3]]` | `take_places(values, Int[1, 3])`, a support function, because Giulia takes a list of places only for a list. |
| `Vector{UInt8}(value)` | `list_bytes(value)`, a support function: the bytes of a text or the numbers of a list. |
| `map(rule, values)` for an argument that can be a `NamedTuple`, and `something(items...)` | `change_parts(rule, values)` and `find_present(Any[items...])`, support functions, because only the run knows the names or the count of the values. |
| `["near" => () -> 1, "far" => ==(2)]` | `Pair{String,Function}[("near" => () -> 1), …]`, because each closure has a type of its own |
| `mark(text; size = size + 1) = …`, a local function whose default value names a variable around it by the name of the argument | A closure in front of the function computes the value: `temporary_1 = () -> size + 1`, and `size = temporary_1()` in the head. |
| `Tag = PlainTag` in a function, when nothing else writes `Tag` | The name of the type stands in each place of `Tag`. |
| A variable that a local function writes before the code around it does | The line `name = nothing` stands in front of the local function. A read before the first value gives `nothing` then, and an error in Julia. |
| `f.(items)`, `a .- b` and `max.(0, a)` | `broadcast_values(f, items)`, a support function for one value or two values. Each of them is a tuple, a list, a `Ref` or a plain value. Another value ends the run with an `ArgumentError`. |
| `String.(items)`, `string.(items)`, `repr.(items)` and `length.(items)` | `broadcast_to_type(String, part -> String(part), items)`. The function or the type says the type of each result, so the list for no items has a type too. Julia finds this type before the run, and it gives a `Vector{Any}` when it does not know the types of the items. |
| `==(value)`, `!=(value)`, `<(value)` and `in(items)` as a function | `item -> item == fixed`, where `fixed` holds the value from the time of the call. A literal such as `==("done")` stays as it is, when the library of Giulia has this function. |
| `Base.tail(values)` and `Base.setindex(values, value, place)` | The support functions `get_rest_values(values)` and `replace_value(values, value, place)`. |
| `a, b = (Ref(0) for _ in 1:2)` | `a, b = (Ref(0), Ref(0))`, when the rule does not use its variable and the counts are equal. |
| `Vector{T}(items)` | `collect(T, items)` |
| `Union{<:Item, Nothing}` | `Union{Item,Nothing}`, which has the same values. |
| `AbstractArray{<:Any, 0}`, `AbstractMatrix{T}` | The same type. Giulia has no array of these types, but a program can have a type below them. |
| `[Note(name, size), Envelope(size)]`, a list of calls that make two structs | `collect_shared((Note(name, size), Envelope(size)))`, which gives the list the nearest type above both structs. The inference of Julia says which struct a function makes. |
| `Pair{Symbol,Any}[:size => 1]`, and a rule with such a type | `Pair{Symbol,Any}(:size, 1)` for each pair, because Giulia does not convert a pair. |
| `Ref{Any}()`, which has no value until the first write | `Ref{Any}(nothing)`. One difference: a read before the first write gives `nothing`, and Julia throws an `UndefRefError`. |
| `get(7, 1, default)`: a number as a collection with one item | A support function. A program can also ask for it with `hasmethod`, so a missing one changes a result with no message. |
| a variable that gets a value of another type in each branch of an `if` | A variable of its own in each branch, `part` and `part_2`, when only the branches name it. Each of them keeps an exact type. The converter writes it only after Giulia refused the method, and only for the variable that the message names. |
| each other variable that gets values of two types | Its first value is `open_value(value)`, so the variable has an open type. The converter writes it only after Giulia refused the method, and only for the variable that the message names. When the value is a conditional, each branch gives `open_value(…)`. The converter also gives a variable to `a && b` and `a \|\| b` when `b` has lines of its own, as in `length(items) < 2 && push!(items, item)`. |
| `return a || b`, where `b` gives no `Bool` | An `if` with a `return` in each branch. The converter writes it only after Giulia refused `||`. |
| `@inferred f(x)` | `[f(x)][1]`. Giulia refuses a list with one value of an open type, so its checker answers the same question before the run. |
| `Base.show(io, value) = …` and the other prints | A method with a written result type, because the print of a part can reach the method again. |
| `read(box::Box) = box.value`, where `Box{T}` has an open type parameter and the type of the result depends on it | `function read(box::Box{T})::T where {T}`. Both are the same method in Julia, which compiles it for each `T`. Giulia compiles the first one for all boxes together, so its result has an open type. The result type stands there only when the inference gives the type parameter itself. |
| `first, last = f(() -> first = 1)`, where a closure gives a variable of the method its first value | The line `first = nothing` before it. A read before the first value gives `nothing`, and an error in Julia. |
| `Channel{Any}(1)` and `Channel{Nothing}(1)` | `Channel(1)`. The channel of Giulia has no type parameter and takes each value. The converter refuses each other type, because `put!` of Julia converts the value to it. |
| `Channel{Task}` as the type of a field | `Channel`. The channel of Giulia has no type parameter, so nothing checks the type of a value that goes in. |
| `Base.BufferStream()` | The type of [TaskFunctions.gl](../../tool/converter/support/TaskFunctions.gl), which stands on a pipe of the system. A write of more than 64 KB waits until another task reads. |
| `for value in channel` | The same loop. Giulia has no `iterate` for a channel, so [TaskFunctions.gl](../../tool/converter/support/TaskFunctions.gl) has one, with the end and the errors of Julia. |
| `Threads.Atomic{T}(value)`, `atomic_add!`, `atomic_xchg!`, `atomic_cas!`, `Base.n_avail(channel)` and `WeakKeyDict{K,V}()` | The types and the functions of [TaskFunctions.gl](../../tool/converter/support/TaskFunctions.gl). All tasks of a program run on one thread, so a plain field is enough. |
| `missing` and `ismissing(value)` | They stay. A program can use `missing` as a mark. `missing == 1` gives `missing` in Julia, so the converter refuses `missing` as an argument of each function of Julia but `===`, `!==`, `ismissing`, `something` and `get`. |
| `pi`, as in `2pi * radius` | `3.141592653589793`, the `Float64` that Julia uses in each operation with a `Float64` or an `Int`. |
| `const SIDES = FixedList([f(item) for item in items])` | A constant whose computation has a loop that fills a list. The inference does not read the code of a constant, so the converter makes the list one time in Julia and takes the type of its values. |
| `list[1:3] .= values`, `list .= values` and `list .+= values` | `write_point_values!(list, 1:3, values)` of the support functions. For a whole list, the places are `eachindex(list)`, and the values of the last form are `list .+ values`. The converter refuses each other assignment with a point. |
| `push!(rows, (item = item, count = count))`, where the list has the type `@NamedTuple{item::Any, count::Int}` | `(item = open_value(item), count = (count::Int))`. Giulia changes no tuple with names as a whole, so each part gets its type. The converter writes it only after the message of Giulia, which has the type of the list. |
| `push!(found, (item, steps))`, where the list has `Tuple{Any,Vector{Any}}` and `steps` is a `Vector{Int}` | `((item, convert(Vector{Any}, steps))::Tuple{Any,Vector{Any}})`. Julia converts the list in the tuple. |
| `:(=)`, `:(:)`, `:.`, `:(::)`, `:->`, `:...`, `:true`, and a sign with a letter that is not in ASCII | `Symbol("=")`, and the same for each of them. Giulia has the other signs and each word as a symbol, such as `:(==)`, `:where` and `:end`. |
| `Base.inferencebarrier(value)` | `open_value(value)`. Both give their value, and hide its type from the compiler. |
| a call with keywords of a function that has no method in the program | The call without the keywords, with `open_value` for its first argument. Both only throw a `MethodError`. |
| `hypot`, `sincosd`, `isinteger`, `count_ones` and other functions for numbers | The functions of [NumberFunctions.gl](../../tool/converter/support/NumberFunctions.gl). They have the steps of Julia, so each bit of the result is the same. |
| `codeunits`, `sizeof`, `chomp`, `eachsplit`, `isvalid`, `Base.isidentifier`, `Base.shell_split` and other functions for texts | The functions of [TextFunctions.gl](../../tool/converter/support/TextFunctions.gl). They give the results of Julia. `eachsplit` gives a list, not an iterator. |
| `parse(Int, text; base = 16)`, and the same for `tryparse` | `parse_in_base(Int, text, 16)` and `tryparse_in_base(Int, text, 16)` of the support functions. When a variable has the type, `parse_in_open_base(type, text, 16)`, which takes six types of whole numbers. |
| `length(text, first, last)` | `count_characters(text, first, last)` of the support functions. |
| `invoke(area, Tuple{Shape}, box; scale)`, with keywords | `invoke(area, Tuple{Shape}, box; scale = scale)` |
| a control character in a text, such as `"\e[2K"` | It stays. A text with the character 0 is a call, such as `string("end", Char(0))`. |
| a byte that is no character, such as `'\x80'` and `"a\xffb"` | The same sign with the number of the byte. Giulia takes one such byte in a character, and each count of them in a text. |
| `f(box, ::Int = 0) = …`, a default value of an argument without a name | `f(box, unused::Int = 0)` |
| `a ∉ items`, and `in(items)` as a function | `!(a in items)`, and `item -> item in items` |
| `a ⊇ b` | `issubset(b, a)` |
| `sort(items; alg = MergeSort)`, and the same for `sort!` and `sortperm` | They stay. |
| `String(['a', 'b'])` | `string('a', 'b')` |
| `Symbol('a')` | `Symbol(string('a'))` |
| `0x8000000000010200`, a `UInt64` above the largest `Int` | `reinterpret(UInt64, …)` of the `Int` with the same bits |
| `struct Table{K,V} <: AbstractDict{K,V}` | The same line. `table[key]` calls the own `haskey` and the own `get`, and throws a `KeyError` for another key. |
| `Threads.@spawn value` | The same line, with its pool, such as `Threads.@spawn :default value`. This holds only when the rules say `has_one_thread`, because all tasks of a program run on one thread in Giulia. Without it, the converter refuses the macro. |
| `@sync for item in items … end`, whose code starts tasks with `@async` or `@spawn` | A list that gets each such task, the loop, and `wait_for_tasks(tasks)`, a support function. It waits for all tasks and then throws a `CompositeException` with the faults, in the order of the tasks, as Julia does. A task belongs to the nearest `@sync` around its text, also when a closure starts it. **A difference:** Julia keeps the tasks in a channel, and here a list has them. So the text is right only with one thread. |
| `rethrow(exception)` with the exception of the `catch` around it | `rethrow()`. With another exception, `throw(exception)`: the program then loses the places of the first one. |
| `@isdefined(name)` for a name of the module | `true`, and only the branch that belongs to it. A question about a variable of the method keeps its reason. |
| `parse(Edition, text)`, `tryparse(Edition, text)` and `string(edition)` with own methods for the struct `Edition` | `parse_value`, `tryparse_value` and `make_string`. The three names belong to the language of Giulia, so the methods of the program get names of their own. An own method of `string` needs the line `Base.print(io, edition::Edition) = print(io, string(edition))`, because Giulia makes a text of a value with `print`. |
| `read(stream)`, `readavailable(stream)` and `VersionNumber(version)` with own methods for a type of the program | `read_value`, `read_available` and `make_version`, for the same reason. A call gets the own name only when its first value is an argument with a written type that has the method. For a call such as `read(http.stream)`, write a replacement. |
| `parse(UInt8, text[1])`, where the value is a character | `parse(UInt8, string(text[1]))`, after the checker of Giulia names the character. The exception for a wrong character has another text. |
| `const ItemList{T} = Union{Tuple{Vararg{T}}, AbstractVector{T}}` as the limit in a `where` or in a call of the type | `Union{Tuple,AbstractVector}`, when the two forms have the same values. The declaration of a struct gets the same limit when two parts of it name a type parameter, because Giulia can not compare two constructors of a struct with the exact limit. Then a list with values of another type gives no error at the constructor. |
| `Pairing{K,V,<:AbstractVector{K},<:AbstractVector}`, a type that repeats limits of its declaration | The type without the last limits that only repeat the declaration. |
| `parse(IPAddr, text)`, `ip"127.0.0.1"` and `ip"::1"` | `read_address(text)`, `IPv4("127.0.0.1")` and `IPv6("::1")`. A test that opens a connection gets `declares(outside_effect)`. |
| `v"1.10"` and `VersionNumber(1, 10)` | A struct with the three numbers and their order, from [VersionFunctions.gl](../../tool/converter/support/VersionFunctions.gl). A version with a text behind its numbers, such as `v"1.2.0-beta1"`, keeps its reason. |
| `uuid4()` and `rand(RandomDevice(), UInt8, count)` | `uuid4()` and `read_random_bytes(count)`, whose bytes come from the system. A seed of the generator does not change them. A test that reaches them gets `declares(outside_effect)`. |
| `value isa Array` | `value isa Vector`, because Giulia has no array with more dimensions. |
| `Threads.threadid()`, `Threads.nthreads()`, `Threads.threadpooltids(pool)` | `1`, `1` and `get_pool_threads(pool)`, which gives `[1]` for the group `:default` and no thread for `:interactive`. Only when the rules say `has_one_thread` and the library of Giulia does not have these functions. Else the call stays. |
| a call of a function that always throws | The same call, and an `error` behind it, because Giulia does not know that the path ends there. |
| `find_marker(kind) = error("no marker")`, a function that only throws, when the program uses its value, as in `marker = find_marker(kind)` | `function find_marker(kind)::Any`. Another program can add a method that gives a value, so the code that uses the value stays. |
| `["cut it", nothing]` and `[1, "a"]`, lists of literals with more than one type | `Union{Nothing,String}["cut it", nothing]` and `Any[1, "a"]`, with the type that Julia gives the elements. |
| `[("a", nothing), ("b", 2.5)]`, a list whose rows are tuples, pairs or lists of literals with different types | `Tuple{String,Any}[("a", nothing), ("b", 2.5)]`, with the type that Julia gives the elements. Giulia takes the type of the first row for the whole list. |

Some forms depend on the types, which only the checker of Giulia knows. The converter first writes the plain form. When
Giulia refuses it with one of these messages, the converter writes the other form and asks again:

| What Giulia says | The other form |
|---|---|
| `f(Int) calls itself and has no written result type` | The result type that Julia finds for the method, or `Any`. When Giulia then refuses this type, the result is `Any`. An own `==` and an own `isequal` get `Bool`, and an own `hash` gets `UInt64`. A constructor whose code ends with `Box{T}(…)` or `new{T}(…)` gets `Box{T}`, and another one whose exact type has no text gets the name of its struct. The type of a closure is `Function`. |
| `a method of FilledDict{K,V,F} in a call that selects its method in the run is not in the language yet` | `FilledDict{K,V,F}(start::F, items::Dict{K,V})`, where the method has no exact type for `start` and `items`. Each constructor that can take the values has these types there, and the braces of the call give them. A value of another type is a `MethodError` in Julia and a `TypeError` in Giulia. [BracedCall.jl](../../tool/converter/source/BracedCall.jl) has the rule. |
| `group_words(…) gives a closure of its own to FilledDict{#1,#2}(Any), which needs a written result type` | A written result type for the method that gets the closure, and not for the caller with the error |
| `the result of STEPS() is Tuple{Step{Int}}, … gives Tuple{Step}`, for a constant with a computed value | `return (value::Tuple{Step{Int}})`, because Julia knows the type of the constant. |
| `the keyword editor needs Editor, find_editor() gives Any`, for a default value | `editor::Editor = (find_editor()::Editor)`. Julia tests the type of the value in the same call. |
| `only a tuple or an array gives its parts, value gives Any` | `a = value[1]` and `b = value[2]` in place of `a, b = value`. |
| `parse needs a value of an exact type`, and the same for `tryparse` | `parse_integer(value)`, `tryparse_integer(value)` or `tryparse_float(value)`, which select their method when the program runs. |
| `this array needs a value of an exact type`, for a list of variables such as `[a, b]` | `make_value_list(Any[a, b])`, which gives the list the type of its values. Two kinds of numbers become one, as in Julia. One difference: beside a `nothing`, the numbers keep their types. |
| `this array needs A, … gives B`, for a list such as `["type" => "text", "count" => 1]`, when no other form of the item helps | `make_value_list(Any["type" => "text", "count" => 1])`. The list is open. A list with tuples or with pairs of different types is a `Vector{Any}`, and Julia finds a nearer type, such as `Vector{Pair{String}}`. |
| `for needs a value of an exact type`, for a range such as `1:count` | `1:Int[count][1]`, because an element of a list has the type of the list. |
| `right is ChainEnd, … gives ChainLink`, for the result of a fold | `right = open_value(ChainEnd())` as the start, so the loop can give the variable values of other types. |
| `<` or `>` needs two numbers, it gets two tuples or two texts | `is_before(a, b)`, whose methods compare the parts of two tuples, two numbers or two texts. `a > b` is `is_before(b, a)`. |
| `>` needs a value of an exact type, for `(size, name) > other` | The same call of `is_before`, because a tuple stands on one side. |
| `isless` needs two numbers or two characters, it gets two tuples | `(cmp((a.year, a.month), (b.year, b.month)) < 0)`, because `cmp` of the library of Giulia compares any two values. TEMPORARY until `isless` of Giulia takes tuples. |
| `a path reads visit before it has a value`, for a local function that another closure names before its definition | `visit = open_value(nothing)` at the start of the method. The local function has the name `visit_2`, and `visit = visit_2` follows its definition. |
| `` `function place(at, depth)`: place has a value before this place, so a local function needs another name `` | The same form: the local function has the name `place_2`, and `place = place_2` follows its definition. In Julia, both are one variable. |
| `field text is Union{Nothing,String}, first(…) gives SubString{String}` | `note.text = String(first(…))`, as for a field with the type `String`. |
| `there is no f(Int); f exists as f(Never, Vararg{Any})`, for a function `f` whose methods the program lacks | `call_in_run(f, (count,))`. The call selects its method in the run, so it throws a `MethodError` there, as in Julia. |
| `field result is Union{Nothing,Tuple{Float64,Vector{Int}}}, temporary_1 gives Tuple{Float64,Any}` | `value.result = (time, items)::Tuple{Float64,Vector{Int}}`. The run tests each part, and a part of another type is an error. |
| ``write `String(copy(bytes))`, because `String(bytes)` empties the array in Julia`` | `take_text!(bytes)`, a support function that gives the text and empties the list, as Julia does. |
| `wait needs a value of an exact type, task gives Any` | `wait_for_open_value(task)`, a support function that waits for a task, a condition, an event, a timer or a program. It gives an error for another value. A test such as `task isa OwnWork` stands before it for each type of the program with its own `wait`. |
| `notify needs a value of an exact type, ready gives Any` | `notify_open_value(ready)`, a support function for an event and a condition. The tests for the types of the program stand before it, as for `wait`. |
| `fetch needs a value of an exact type, work gives Any` | `fetch_value(work)`, a support function that waits for a task and gives back each other value, as in Julia. A test such as `work isa OwnWork` stands before it for each type of the program with its own `fetch`. |
| `` `...` needs a tuple, a pair, an array, a text, a character or a number, (1:count) gives UnitRange{Int}``, in a tuple | `(collect(1:count)...,)` |
| ``a method of `Base.hash` gives a UInt64, hash_open gives Any`` | `return (hash_open(bag.parts, start)::UInt64)`: a test of the type stands around each result of the method. |
| `a part with the type @NamedTuple{left::Int} in the type of a tuple with names is not in the language yet` | `(sides = open_value(sides), title = "box")`: each part that is no literal gets an open type. A tuple with names in the code of another one, such as `(sides = (left = 1,),)`, gets it without the question. |
| `a value of Union{Nothing,@NamedTuple{start::Int,stop::Int}} can be no struct with a field start` | `open_value(ends).start`, so the run finds the part. |
| `the name of a field needs a value of an exact type` | `getproperty(value, name::Symbol)`, and the same for `hasfield`, `fieldtype` and `setproperty!`. When the message comes again, also for `getfield` and `isdefined`, which take the number of a part too in a newer Giulia. |
| `the count of a new array needs a value of an exact type` | `Vector{Any}(undef, Int[count][1])`. |
| `Tint() needs the keyword red`, for the call of a constructor with a list, such as `Tint(parts..., 1.0)` | A call for each count of values that a method of `Tint` in Julia takes, such as `Tint(list[1], list[2], 1.0)` when the list has two values. Another count stops with an error, but it is no `MethodError`. |
| `tryparse needs String, strip(…) gives SubString{String}`, and the same for `parse`, `Symbol`, an element of a list, a field, a variable and a result. Also `Symbol needs String, name gives Symbol`, and the same for each other value but a list of bytes, with `Symbol(string(name))` | `tryparse(Int, String(strip(text)))`. Julia takes a part of a text there, or it changes the part into a `String`. Only the place and the value that the message names get this form. |
| `parse needs a value of an exact type, getindex(RegexMatch, Int) where {String} gives Union{Nothing,SubString{String}}`, and the same for `tryparse` and an element of a list | `parse(Int, String(found[1]))`. A group that a regular expression did not find is `nothing`. Then `String` throws a `MethodError`, as `parse` does in Julia. |
| `wait needs a value of an exact type, the value gives Union{Nothing,Task}` | `wait(work.task::Task)`, for the function of the message. Julia has no `wait` for `nothing`, so both programs throw there, but Julia throws a `MethodError`. `fetch` of Julia gives `nothing` back, so it becomes `fetch_value(work.task)`. |
| `fieldnames` needs a type, T gives Any; test it with `isa Type` first | `fieldnames(T::Type)`, for the function of the message. Another value ends the run with an error, as in Julia. |
| `this array needs Tuple{Int,Int}, band gives Tuple{Any,Any}` | `push!(list, band::Tuple{Int,Int})`, with the type and the variable of the message. A tuple in the code also gets the type. The list can also have the type `Union{Nothing,Tuple{Int,Int}}`, and the message can name an element, as in `list[1] = (a, b)`. |
| `the selection of setindex!(…) for a value of the type Tuple{Any,Any} is not in the language yet` | `table[key] = open_value((a, b))`, and the same for a tuple as the place, because only the run knows the type of `table`. |
| `only the run knows whether Move(Tuple{Any,Any}) fits Move(Tuple{Int,Int})` | `Move((x, y)::Tuple{Int,Int})`, because all methods for this count of values have this type there. |
| `at is Vector, find_next(…) gives Union{Nothing,Vector{Int}}`, for a variable with its first value in `count, at = 0, [1]` | `count, at = (0, open_value([1]))` |
| `there is no method convert(Type{Dict{Int,Any}}, Nothing)`, for a variable that is `nothing` in some runs | `Row(open_value(measured), count)`, a field of this type gets an open value. The run ends with an error when the value is `nothing`, as in Julia. |
| `an index needs an array or a text`, in a `@test_throws MethodError`, and an index write in a `@test_throws Exception` | `open_value(cell)[] = 1`, because the test asks for an exception of the run. |
| `add_named() needs the keyword first` | `add_named(; open_value((second = 2,))...)`, so only the run knows the keywords of the call, and the run throws the `UndefKeywordError` of Julia. |

`ANSWER_FORMS` in [LanguageTable.jl](../../tool/converter/source/LanguageTable.jl) has the list of these forms.

One text looks different from the Julia code, and keeps its meaning. For `const IntBox = Box{Int}`,
each use of `IntBox` has the text `Box{Int}`, and so has the name of a method such as `IntBox(size)`.

### Constants with a computed value

For `const COLOR = make_color(1)`, the converter writes `const COLOR::Color = make_color(1)`. A program of Giulia computes such
a value at its first use, one time in each process, and nothing can change it afterwards. The value is one expression, so a computation
with more lines stands in `compute_value(Type) do … end`. The converter writes such a constant only when no use can see a difference:

- The inference of Julia proves that the computation has no effect, and that it always gives the same
  value.
- A second computation in Julia gives a value with the same content. Two closures have the same content when they have the
  same code and captured the same values.

A `primitive type` of the program is one in Giulia too, with 8, 16, 32 or 64 bits. A value of it that the converter writes, such as
one that a macro gives, is its bits: `reinterpret(Kind, UInt16(5))`.

A constant such as `const NO_PART = gensym(:no_part)` has a symbol that no other code has. In Giulia it has the symbol
`Symbol("##NO_PART##ScreenModule")`, because the number in the name of `gensym` changes with each load of the packages.

When another run can give another value, but the value itself is a plain one, the constant has the value of this load
of the packages. Examples are a preference, a variable of the environment and a path that starts at `@__DIR__`. So the text
of such a program belongs to the machine that converted it.

A tuple with plain values and symbols has the same rule, because nothing can change it. An example is
`const NAMES = Tuple(sort!(collect(keys(TABLE))))`, which becomes `const NAMES = ("left", "right")`.

A table that never changes is also a value that Julia can not prove to be the same. So the rules of a program name such
types in the field `fixed_types`: no code of the program changes a value of these types after the load. For a
constant of such a type, the converter computes the value a second time, and both must have the same content. A function
in the table has the same content when it has the same code.

The load of a package can fill such a table, as in `const NUMBERS = Dict{String,Int}()` with the call `add_names!(NUMBERS, …)`
below it. A second computation then gives an empty table. So the constant gets the value of the load as written data. The call
itself has no text in Giulia, and it needs none.

A run of Giulia ends when it changes the value of a constant. So the converter refuses a definition
that changes one, for example with `push!(TABLE, item)`, `filter!(test, TABLE)`, `TABLE[1] = item` or `TABLE[1].name = "a"`. The reason
names the constant. **The limit:** a function that changes its argument and has a name without `!` stays hidden, as in `add(TABLE)`. Then the run
ends, and its message names the constant.

The constant has a written type, which is the exact type of the value. A computation can call a function whose result
has an open type in Giulia, so without the written type each use of the table has an open type too.

Giulia can not run each such computation yet. For a constant with one of these types, the converter asks Giulia for its
value. When there is none, the constant gets the value that Julia computed, as written data:

```
const LEVEL_MARKS::FixedList{LevelMark{Float64}} = FixedList(LevelMark{Float64}[LevelMark(0.14285714285714285, "low", (1, :level), nothing), …])
```

- One request asks for at most 100 constants, because Giulia answers a request in one memory region of 4 GB. After a fault of the
  server, each half of the constants gets a request of its own. A constant that has a fault alone gets the value of Julia, and the
  report names it with the text of the fault.
- The report has the section "The constants with a value that Julia computed". It names each such constant, and the nearest
  definitions that Giulia does not take, with their reasons.
- A value has such a text when all its parts are numbers, texts, symbols, types, named functions, tuples, lists, dictionaries
  and structs whose constructor takes the fields. A closure has none, so a table with closures waits for its computation.
- The text belongs to the machine that converted the program, as the paragraph above says of a preference.

[StoredValue.jl](../../tool/converter/source/StoredValue.jl) has these rules.

The converter refuses each other constant with the reason "a constant with a computed value". Such a
constant holds a value that can change, such as a dictionary, or its computation has an effect.

### Constants that change

A constant such as `const LIMIT = Ref(3)` has a value that all code can change. Giulia has no such state. So the constant
becomes a scoped value with a `Ref`, and each use reads the `Ref` out of it. A constant with a lock,
`const LIMIT_LOCK = ReentrantLock()`, has the same form:

| In Julia | In the converted text |
|---|---|
| `const LIMIT = Ref(3)` | `const LIMIT = ScopedValue{Union{Nothing,Ref{Int}}}(nothing)` |
| `LIMIT[]` | `(LIMIT[]::Ref{Int})[]` |
| `LIMIT[] = 4` | `(LIMIT[]::Ref{Int})[] = 4` |
| a test that can reach `LIMIT` | its body stands in `with(LIMIT => Ref{Int}(3)) do … end` |

- **Each test starts with the first values.** In Julia, a test can see what a test before it changed. A test that needs
  this has another result in Giulia.
- **The start function of a program gets the same `with`,** when the list of a part names it beside the tests. A read outside of a `with` stops
  the run.
- **The first value must be a plain one:** a number, a text, a character, `true`, `false` or `nothing`. The converter refuses a constant with
  another one, such as `Ref(UInt8[])`.

[ChangingConstant.jl](../../tool/converter/source/ChangingConstant.jl) has these rules.

### Constants whose list or cell the program changes

A test can fill a constant list, such as `const STEPS = String[]`, and then read it. A constant can also hold a cell, and a read of the cell in
a computation writes into the cell. A constant of Giulia takes neither. So the rules of a program name such a constant in the field `start_constants`:

```julia
start_constants = [make_start_constant(ShapeModule, :STEPS)]
```

| In Julia | In the converted text |
|---|---|
| `const STEPS = String[]` | `const STEPS_AT_START = ScopedValue{Union{Nothing,Vector{String}}}(nothing)` and the function `STEPS()` |
| `push!(STEPS, "a")` | `push!(STEPS(), "a")`, which changes the value of the start |
| a test or a start function that can reach `STEPS` | its body stands in `with(STEPS_AT_START => STEPS()) do … end` |

[StartConstant.jl](../../tool/converter/source/StartConstant.jl) has these rules. Each start of a program computes all these constants that
it can reach, also one that it does not use. So name only a constant that needs this form.

The guard for a changed constant above does not hold for such a name, because the constant has one value during a run. The converter checks only
that the code computes a value of the same type once more. Two limits:

- **Each test starts with a new value.** It does not see what a test before it wrote. So a test that needs the change of another test
  has another result in Giulia.
- **A change outside of the `with` is lost, and nothing says so.** This needs a run that starts at no test and at no start function of a part.

### Modules that the program reads as values

A program can ask a module for its names, their values and their docstrings, as a search for a function does. Giulia has no modules, so the converter
writes the names and the docstrings that Julia has after the load into a table for each module. The rules need no field for this: a program gets the tables
when its code asks Julia for all modules, with `Base.loaded_modules`, `Base.loaded_modules_array()` or `Base.Docs.modules`.

| In Julia | In the converted text |
|---|---|
| `Shapes` as a value | `Module(:Shapes, Symbol("Main.Shapes"))` |
| `Base.loaded_modules`, `Base.loaded_modules_array()` | `get_loaded_modules()`, `list_loaded_modules()`: the packages of the program |
| `names(mod)`, `Base.unsorted_names(mod)` | `list_names(find_module_table, mod)` |
| `isdefined(mod, name)`, `getfield(mod, name)`, `getglobal(mod, name)` | `has_named_value(find_module_table, mod, name)`, `get_named_value(find_module_table, mod, name)` |
| `Base.isexported(mod, name)`, `Base.isdeprecated(mod, name)`, `which(mod, name)` | `exports_name`, `is_deprecated_name` and `find_name_owner`, with the same arguments |
| `Base.Docs.modules`, `Base.Docs.Binding(mod, name)` | `list_documented_modules()`, `make_binding(find_module_table, mod, name)` |
| `Base.Docs.meta(mod)` | `get_docstrings(find_docstring_table, mod)` |

The converter writes the functions `find_module_table` and `find_docstring_table`, which find the table of a module by its path. Only the questions name
them, so a module as a value brings no table into the program, and the docstrings come only with a question for a docstring. A question that names its
module, as `names(Shapes)`, gets the function `find_table_near_Shapes` with the tables of `Shapes` and of the modules that `Shapes` uses.

A value without a known type also goes to the functions for a name, and they look in the run whether it is a module. `get_docstrings(…)` gives a
dictionary with a `MultiDoc` for each `Binding`, and a `DocStr` in it has the text and the docstrings of the fields, as in Julia. Seven limits:

- **The table is the state after the load.** A name that the program adds to a module in a run is not in it.
- **A function has only its name in the table.** The value of the name knows its name and its module, and a call of it stops with a message. If the table
  had the function itself, each executable would have each function of the program.
- **A constant has its value only when it is a number, a symbol, a `Bool` or `nothing`.** The value of another one, and that of a macro, is a `LostValue`.
- **A value that Giulia refuses is a `LostValue` too**, such as a type that the program does not get, or a type that Giulia does not take as a value yet, as
  `Box{<:Real}`. The line of the error gives the row of the table, and the other values stay.
- **The signature of a docstring is a text**, as `"Tuple{Int64}"`. The docstring of the name itself has `Union{}`, as in Julia.
- **A module of Julia itself has no table.** A question for its names stops with a message.
- **A name that a module gets from Julia itself is not in its table**, so `isdefined(Shapes, :sin)` gives `false`. The names that a module gets from another
  module of the program are there, as in Julia.

Tests often call the functions of a small module that they made for this. The field `module_tables` of the rules names such modules. Their tables have the
own functions and constants too:

```julia
module_tables = [ShapeModule]
```

**The module of a type.** A program can ask a value for the module of its type, as `parentmodule(typeof(shape))` does. When the
text names the type, the converter writes the module. When only the run knows the type, the answer comes from a function that the
converter adds. It has a line for each type of the program and for each type of Julia that the library of Giulia has:

```julia
function get_module_in_julia(line::String)
    if occursin(line, "\nBox\nCircle\n")
        return Module(:Boxes, Symbol("Shapes.Boxes"))
    end
    error(string("the program does not know the module of", line))
end
```

The lines hold names and no types, so they keep no type in an executable. `Base.moduleroot` uses the same function, and
`fullname` reads the names from the module itself. The rules need no field for this. `T.name.module` and `T.name.name` of a type
give the same answers. `T.name` and `Base.typename(T)` give a `TypeName`, which all types of one struct share, so a program can use it as the key of a group. The program knows the module of a function only for a function from a table; the question stops for each other one.

[ModuleTable.jl](../../tool/converter/source/ModuleTable.jl) has these rules.

### Calls of C

Julia converts each argument of a `ccall` or an `@ccall` to its type in C. Giulia takes only a value that has this
type, so the text has the conversion:

```julia
draw_line(renderer, x) = ccall((:draw_line, "libshape.so.1"), Cint, (Ptr{Renderer}, Cint), renderer, x)
```

```julia
const LIBRARY_libshape_so_1 = "libshape.so.1"

function draw_line(renderer::T, x::T2) where {T, T2}
    return ccall((:draw_line, LIBRARY_libshape_so_1), Int32, (Ptr{Nothing}, Int32), renderer, Int32(x))
end
```

| In Julia | In the converted text |
|---|---|
| an argument of the method without a type, or with an abstract type of numbers | A type parameter of its own, because C needs a value with an exact type. The calls of the method stay as they are. |
| the name of a library | A constant. An absolute path loses its folder, and `libshape.so` becomes the name with the main version, which each system has. A call without a library gets `libc.so.6` or `libm.so.6`. |
| `Ptr{T}`, `Ref{T}` and `Cstring` in the types | `Ptr{T}`, and `Ptr{UInt8}` for `Cstring`. Giulia has addresses of numbers, of addresses and of plain structs of the program. Each other target becomes `Ptr{Nothing}`. |
| a `Ref`, an array, a text or `C_NULL` as an argument | The same value. `pointer(values)` becomes `values`, and `GC.@preserve` goes away, because Giulia keeps the array in its place while C has it. |
| an object with an own `Base.unsafe_convert` | `convert_to_address(Ptr{T}, object)::Ptr{T}`, a support function with a method for this object. The type stands behind the call, because C needs an exact type also when only the run knows the type of the object. |
| a struct of 4 or 8 bytes by its value | One number with the bits of its fields, when they are numbers without a sign |
| a test that can reach a call of C, a file, a connection, the environment, another program or `errormonitor` | `declares(outside_effect)` as its first line. Giulia then runs the test each time and keeps no result. |

The converter refuses `@cfunction`, a variable number of arguments, a call without a library whose function is in
none of the two, and `pointer(values)` outside of a call of C. Two such forms have a text: `unsafe_load(Ptr{T}(pointer(bytes, place)))` for a
list of bytes becomes `load_from_bytes`, which copies the bytes of one value.
And `unsafe_copyto!(pointer(values, place), address, count)`, whose value nothing uses, becomes `copy_from_address!`, which writes the values of the memory of C into the list. [ForeignCallText.jl](../../tool/converter/source/ForeignCallText.jl) has these rules.

### The declarations of a library of C

A Julia package such as `SimpleDirectMediaLayer` has the declarations of a library of C: thousands of short functions with a
`ccall`, structs, and enumerations. The field `foreign_packages` of the rules names such a package with its first file. The
converter takes only the declarations that the program names, and those that these name. The report shows them in the area
`declaration`.

| In the package | In the converted text |
|---|---|
| a function `open_file(name) = ccall(…)` | The function with the type of its result, `open_file(name)::Ptr{Nothing}`. So a call with an argument of an open type still gives an exact type. |
| a function that takes the address of letters | Two methods. The second one has `::String` for this argument, so a text whose type only the run knows selects it. |
| a function that takes the address of a value without known parts, such as a window or a file | One more method, with `::Ptr{Nothing}` for the address and `::String` for a text, so a call in which only the run knows the types selects it. |
| an enumeration that `@cenum` makes | Numbers. The type becomes the type of its numbers, and each value becomes a constant such as `SDL_QUIT`. So the text of a value has the number and not the name. |
| a struct with an array of C, such as `text::NTuple{32, Cchar}` | A struct with a field for each value, `text_1` to `text_32`, because Giulia gives C no struct with a tuple. A constructor still takes the tuple, and `event.text` still gives it. |
| a union of C, which has only bytes and a `getproperty` for its parts | A struct with numbers of 64 bits. Its `getproperty` computes each part that the program reads from their bits, at the places that Julia gives. |
| `sizeof(T)` of a type that the code names | The number |
| `pointer(values)` as an argument of a declaration | `values` |

Giulia makes no address from a number, so an address in a union gives an error in the run.

[ForeignDeclaration.jl](../../tool/converter/source/ForeignDeclaration.jl) has these rules. The small program
[SdlSample.jl](../../tool/converter/rule/SdlSample.jl) opens a window of SDL, draws a picture and reads one event of each kind. Its tests
show that the converted declarations give the same bytes and the same events. They need no screen:

```bash
julia --startup-file=no --project=environment/all tool/converter/rule/sdl-sample-tests.jl ../giulia/giulia
```

### Calls that talk to Julia

Some code asks Julia about itself, or tells it something. Giulia compiles a program before its run, so these calls have plain answers:

| In Julia | In the converted text |
|---|---|
| `@debug`, `@info`, `@warn`, `@error` | A call of `log_message` from the library of Giulia, with a function that computes the message and the values. When no logger takes the line, nobody calls this function, as in Julia. A library of Giulia without `log_message` gives no text, and the report counts these lines. |
| `@logmsg level message` | The same call with this level |
| `handle_message(logger, level, text, @__MODULE__, …)` and `shouldlog(…)` | The same call with the name of the module as a symbol, which the loggers of Giulia get. A module inside another one has its whole name, `Symbol("HTTP.Servers")`, as in the text of Julia. |
| `nameof(Base.moduleroot(mod))`, the question of a logger for the package of a line | `get_root_name(mod)`, which reads this name. It takes only the module of a line of the log. |
| `@__FILE__`, `@__LINE__` | The path of the file and the number of the line on the machine of the converter |
| `@test_logs patterns... code` | A call of `check_logs` from [LogFunctions.gl](../../tool/converter/support/LogFunctions.gl). |
| `Base.generating_output()`, `ccall(:jl_generating_output, Cint, ())` | `false`, and 0 as an `Int32` |
| `ccall(:jl_arrayunset, Cvoid, (Any, UInt), items, place - 1)` | `_unsetindex!(items, place - 1 + 1)`, the function of `Base` that does the same work: the array keeps the item no more |
| `any(id -> id.name == "Tools", keys(Base.loaded_modules))` | `true` when the program has this package, and else `false`. A program of Giulia loads no package in its run. |
| `string(something(pkgversion(MyPackage), v"0.0.0"))` | The version that the package had at the conversion, as a text. A program of Giulia does not have the files of its packages. |
| `Base.cumulative_compile_time_ns()` and `Base.gc_time_ns()` | 0, because no compiler runs, and Giulia gives a program no time of its search for free memory |
| `Base.gc_bytes()` | 0, because Giulia gives a program no count of its memory. So a measure of the memory of a program is always 0. |
| `Base.Experimental.task_running_time_ns(task)` | `nothing`, as in Julia without the option `--task-metrics=yes` |
| `Sys.isapple()`, `Sys.iswindows()`, `Sys.islinux()`, `Sys.isunix()`, `Sys.isbsd()` | The answer of the machine of the converter. The part of an `&&` or an `||` that this system does not run stays out. So the text belongs to one kind of system. |
| `Sys.BINDIR` | `find_program_directory()` from [SystemFunctions.gl](../../tool/converter/support/SystemFunctions.gl), the folder of the program that runs |
| `Sys.CPU_THREADS` | `count_processors()` of the library of Giulia, the processors of the computer that runs the program |
| each other variable of the library of Julia, such as `DEPOT_PATH` | The definition is refused with the reason `a value of the library of Julia`, because the value belongs to the computer of the converter. |
| `is_available()` of a package with a library of C, such as `Xorg_libX11_jll` | The answer that Julia gives on the machine of the converter |
| `@assert condition text` | An `if` that throws an `AssertionError` with the text |
| `@something first second` | An `if` that computes `second` only when `first` is `nothing` |
| `@elapsed code` | The code between two calls of `time_ns`, and the difference in seconds |

[JuliaProcess.jl](../../tool/converter/source/JuliaProcess.jl) has these rules.

### Macros of a package around a line of the log and a task

A package can have a macro of its own that writes a macro of Julia into the code:

```julia
macro note(level, message)
    return esc(:(Base.@logmsg Logging.LogLevel($level) $message))
end
```

Julia expands such a call to its inner functions of the log, which Giulia does not have. So the converter calls the macro itself, and then it finds
`@logmsg` in the code and writes it as each other line of the log. It does the same for `Threads.@spawn`. The macro of Julia must stand
behind `esc`, because only there the names in it have their meaning in the method around it.

A macro can also ask for the name of the function around it, with `@isdefined(var"#self#") ? nameof(var"#self#") : nothing`. A check of an
argument uses this name in its message. The converter knows the name, so the text has `:divide_evenly` in this place. Julia gives a method with
keywords a name with a number, such as `#send#12`, and the text has the plain name.

### Jumps

`@goto name` and `@label name` stay as they are. When Giulia refuses a method with a jump, the converter writes the older form of the
method. Many readers of a text have one label at the end of a method, and the code behind it throws. In the older form, this code stands
in the place of each jump:

```julia
function get_size(text, place)
    place > length(text) && @goto invalid
    return read_size(text, place)
    @label invalid
    stop_reading(text, place)
end
```

```
function get_size(text, place)
    if place > length(text)
        return stop_reading(text, place)
    end
    return read_size(text, place)
end
```

A jump has an older form only when all of these conditions hold:

- The label stands in the body of the method, and no other label and no jump comes after it.
- The last call never gives a value.
- Each name in the code behind the label means the same thing at the jump. A loop with a variable of this name breaks the condition.
- The jump does not stand in a `try`, because the `try` would catch the exception.

A label that no jump names does nothing, so the older form leaves it out.

### Functions that come from the source files of Julia

Giulia has a library of its own, and it does not have each function of `Base`. A program can take such a function with the text of Julia:

```julia
taken_definitions = ["meta.jl" => [:parseall, :_parse_string, :ParseError]]
```

The names are those of functions, structs and constants in a file of the folder `base` of Julia. The program gets each method that the
file has for such a function, and the report shows it with a path such as `julia/meta.jl`. When the library of Giulia has the function, the
program does not take it.

The library can have a function and lack one of its methods. Then give the signature of this method as a text, exactly as the file of
Julia writes it. The program gets this method also when the library has the function:

```julia
taken_definitions = ["show.jl" => [:alignment, "summary(io::IO, t::AbstractSet)"]]
```

A name or a signature that the file does not have is a failure of the conversion. Julia has the MIT License, so a program with such a
definition needs the text of this licence.

[TakenDefinition.jl](../../tool/converter/source/TakenDefinition.jl) reads these definitions.

### Variables with a written type

In Julia, `place::Int = find_place(text)` converts each value that the variable gets, also at a later line. Giulia does the same, so the
variable keeps its type in the text. A tuple with written types, as in `first::Int, second::Int = pair`, has no such form in Giulia. For it, and
for a Giulia that refuses the text, the older form writes the conversion into each assignment:

| In Julia | The older form |
|---|---|
| `place::Int = find_place(text)` | `place = convert(Int, find_place(text))::Int` |
| `place += 1` | `place = convert(Int, place + 1)::Int` |

These methods keep the reason `type_assertion` in the older form:

- The variable is an argument, or it belongs to a loop, a `let` or a closure.
- The variable has its `local` line in a block such as the one of a `try`, and the code outside of this block has the same name.
- The variable has two written types.
- The code uses the value of the assignment, as in `other = (place = 1)`. Julia gives the value before the conversion there.

### Definitions that depend on the version of Julia

A package can have an `if` around its definitions, such as `if VERSION < v"1.11"` or `if isdefined(Base, :StringVector)`. The program
gets the definitions of the branch that Julia takes. All names in the condition must belong to Julia itself. A condition with a name of
the program stays a reason in the report, because it can have another answer in Giulia.

Inside a method, a question such as `isdefined(Base, :name)` gets the answer of Giulia: `true` when the library of Giulia has the name, and `false`
for each other name. Only the branch for this answer stays in the program. So a package that has other code for a Julia without a function needs no
replacement:

| In Julia | In the converted text |
|---|---|
| `isdefined(Base, :read_kinds) ? Base.read_kinds(path) : readdir(path)` | `readdir(path)` |
| `VERSION >= v"1.11" ? count_fast(list) : count(list)` | `count_fast(list)`, when the Julia that runs the converter is 1.11 or newer |

A constant gets the answer too, when a plain value stays: `const LIMIT = isdefined(Base, :limit) ? Base.limit : 16` becomes `const LIMIT = 16`.

The module must be `Base`, `Core` or a module inside of them, and the name must be a written one.
[KnownQuestion.jl](../../tool/converter/source/KnownQuestion.jl) has this rule.

### A union in a type argument

A method can take a union apart. Julia finds the part `T` at the call:

```julia
read_as(::Type{Union{Nothing,T}}, value) where {T} = value === nothing ? nothing : read_as(T, value)
```

Giulia does not take a union apart, so no call of this method finds `T`. The converter adds one method for each union that the package of
the method names and that fits, such as `Union{Nothing,Name}`:

```
function read_as(::Type{Union{Nothing,Name}}, value)
    return value === nothing ? nothing : read_as(Name, value)
end
```

The method with `T` stays in the text, and it throws an error for each other union. So a union that only another package names stops with a
message, and it gives no wrong value. The rule holds for a variable that stands in no other argument. The Julia program does not have the
added methods.

### A call of a type parameter

A method can make a value of the type that it gets:

```julia
read_as(::Type{T}, value::AbstractDict) where {T<:Message} = T(value)
```

Giulia makes this value when the compiler knows the type at the call. In `read_as(request.answer_type, value)`, only the run knows it, and the
run stops. So the converter adds one method for each struct of the package below `Message`:

```
function read_as(::Type{Greeting}, value::AbstractDict)
    return Greeting(value)
end
```

The rule holds when the limit is an abstract type of the package that has the method. A struct for which Julia selects another method gets none.
The Julia program does not have the added methods.

### Days, moments and the changes of a folder

The library of Giulia has the types and the functions of the package `Dates`, with no module in front of a name:

```julia
start = Dates.Date(2026, 12, 29) + Dates.Month(1)
text = Dates.format(start, "yyyy-mm-dd")
```

becomes

```
start = (Date(2026, 12, 29) + Month(1))
text = format(start, "yyyy-mm-dd")
```

A program can have an own function with the name of one of these functions, such as `format`. The converter gives the own function another name, as it
does for each name of the library. A function of the package that the library does not have stays a reason in the report, such as `Dates.toprev`.
The text of a value has no module either: `repr(Date("2026-11-24"))` gives `Date("2026-11-24")`, and Julia writes `Dates.Date("2026-11-24")`.
The library has the type `FolderMonitor` of the package `FileWatching` in the same way, with `wait` and `close`. A program or a test that makes one
gets `declares(outside_effect)`, and its body stands in `with(WATCH_PLACE => make_watch_place()) do … end`. So all monitors of a run share one watch of
Linux, as in Julia. Without this place, each monitor has a watch of its own, and Linux gives a user 128 of them. The packages that the library covers in this way stand in `LIBRARY_PACKAGES` of [LanguageTable.jl](../../tool/converter/source/LanguageTable.jl).

### Definitions from a loop with `@eval`

A package can make many equal definitions in a loop while it loads:

```julia
for (name, part) in ((:get_width, :width), (:get_height, :height))
    @eval $name(box::Box) = box.$part
end
```

Giulia compiles a program before its run, so its text needs each definition. The converter starts a second Julia process with the same
packages, and there it runs the loop again. When the folder of a package has an `@eval`, the process starts before the read, so it loads the
packages while Julia compiles the converter. Rules that read packages before the program, such as those that use `make_package_constants`, can make
the second Julia themselves with `make_second_julia(packages)` and give it to `ProgramRules` as `second_julia`. Then one process serves all reads. It
keeps its answers, so each loop runs one time. Each `@eval` keeps its code, and the text gets one plain definition for each round:

```
function get_width(box::Box)
    return box.width
end

function get_height(box::Box)
    return box.height
end
```

The rule holds for a `for`, a `while`, a `let` and a single `@eval` outside of a method. Each definition has the line of its `@eval` in the
report. An `@eval` inside of a method keeps its reason, because only the run knows what it makes.

The converter takes the code only with a proof. It compares the types and the lowered code of each method from the second run with the
methods of the loaded program at the lines of the loop. A method from a macro has the lines of the macro. It also compares the types and the constants that the loop makes. When one of them differs, or when one side
has a method more, the whole loop keeps its reason. The report then has a line that says why:

| Example | The line in the report |
| --- | --- |
| `@eval get_number() = $(rand(UInt64))` | the program does not have the method that a second run makes at line 18 |
| a later line of the file replaces a method of the loop | the program does not have the method that a second run makes at line 45 |
| `push!(NAMES, name)` in the loop, with a list of the program | it changes NAMES |
| `for name in readdir(folder)`, or a file that the loop writes | it opens a file, or it asks the system for something |
| `time()`, `ENV["HOME"]`, `println(name)`, `Threads.@spawn` | it asks for the time, for a variable of the environment, it prints a text, it starts a task |
| a loop that does not end | it does not end in 30 s |
| a program that writes a file while it loads | the second Julia can not load the module |

The second process can not do any harm, whatever the loop does. While it loads the packages, it can not write a file, start a program or open a
connection. Before the first loop it gets a filter of the kernel, `seccomp`, that ends the process at each system call that plain work does
not need. No code can take the filter away. The process has a limit of 6 GB of memory and of 30 s for each loop, and it uses no store of
compiled code. After a loop that ended it, a new process starts for the next loop. Another system than Linux on x86-64 has no such filter,
so there each loop keeps its reason.

When the process ends at its start, or while no loop runs, the conversion stops with an error. No loop is the cause then, and the program would
miss the definitions of all loops. The error has the last lines that the process wrote before it was ready.

The number of processors and threads, the folder of Julia and the name of the processor have other values in the second process. So a loop that
reads them makes another method, and the comparison finds it. One case stays: a constant that a package computed at the time of its own
compilation has the same value in both processes.

[SecondJulia.jl](../../tool/converter/source/SecondJulia.jl) starts the process, [SecondRun.jl](../../tool/converter/source/SecondRun.jl) is its
program, [SystemLock.jl](../../tool/converter/source/SystemLock.jl) has the filter, and
[EvaluatedCode.jl](../../tool/converter/source/EvaluatedCode.jl) compares the results.

### Questions for a method

The program can ask `applicable(length, value)`. Giulia has no such question for a function of the
language. So the rules of a program can name a function for each question, in `method_questions`:

```julia
MethodQuestion(SelectionModule, :has_length, length, [nothing])
MethodQuestion(SelectionModule, :has_index, getindex, [nothing, nothing])
MethodQuestion(DocumentModule, :has_own_show, show, [IO, nothing], Tuple{IO, Any})
```

The list has the types of the arguments, and `nothing` stands for a value that the question gets.
The last type names a method that does not count: Julia prints each value with it when there is no
better one.

The converter reads the answers from the methods that Julia has. It writes one method that gives
`false`, and one method that gives `true` for each kind of values with a method:

```
function has_length(argument_1)::Bool
    return false
end

function has_length(argument_1::CellVector)::Bool
    return true
end
```

- `applicable(length, value)` becomes `has_length(value)`. The question for `show` has another form in Julia, so it
  needs a replacement that calls `has_own_show`.
- A part of the program gets only the methods for the types that it reaches.
- **The limit:** a person who adds an own `length`, `getindex` or `show` in Giulia by hand must add the answer
  too. Without it, the answer stays `false`, and Giulia gives no message.

A test compares the answers with Julia for each type of the sample program and of Giulia.

A question can also ask about a type. The window asks a backend whether it draws a kind of document without a value of this
kind: `hasmethod(get_backend_output, Tuple{Type{typeof(value)}})`. The question has the same form, and its value is the type:
`MethodQuestion(EditorModule, :has_backend_output, get_backend_output, [nothing])`. The methods with `true` take
`Type{…}`, and the converter writes the call `has_backend_output(typeof(value))`.
For `Type{type}` with a variable `type`, it writes `has_backend_output(type)`.

**A function that only the run knows.** A server can ask each tool whether it takes the name of the user:
`applicable(tool.action, words, user)`. Giulia can not ask such a function. So the rules have the answer. The question names no function, and a
replacement adds the method with the answer, which gets the asked function first:

```julia
MethodQuestion(ServerModule, :takes_user, nothing, [nothing, nothing])
```

```
# adds ServerModule.takes_user(action::Function, words::Vector{String}, user::String)
# Each tool of this program takes the name of the user.
function takes_user(action::Function, words::Vector{String}, user::String)::Bool
    return true
end
```

### Values that belong to a task

In Julia, `task_local_storage(:user, "ann")` keeps a value until the end of the task. Giulia has no such store, and a scoped value takes its
place. It lasts only as long as the call that sets it. So the rules of the program name the functions around the uses of the store, such as the
loop of a server:

```julia
ProgramRules(…; task_store_functions = [(ServerModule, :run_loop), (ServerModule, :handle_message)])
```

- Such a function makes a store when its task has none. A call of another such function in the same task has the same store.
- The store ends with the first of these functions that the task called. In Julia it lasts until the end of the task. So name the function around
  all uses that belong together.
- A task that starts in this function has no store at first. In Julia it has an empty one.
- A use of the store outside of each named function stops the run with an error that names `task_store_functions`.
- `task_local_storage(action, key, value)` keeps its reason.

## Put the program into a store

```bash
julia --project=environment/all tool/converter/write-program.jl \
  tool/converter/rule/EditorRules.jl ../giulia/giulia /var/tmp/editor-store report.md cells
```

The arguments are the rules, the file `giulia`, the folder of the store, the report and a
part of the program. Without a part, the store gets the whole program without its tests.
The store can be a new folder. If a server runs for the store, it gets the program. If
not, the tool starts one and stops it at the end.

The rules name the branch, which is `editor` for this repository. Do not work in this
branch: each run deletes it and makes it again. The old branch goes away only when the
new program is in the store.

To run the tests of the program, start the server and ask it:

```bash
../giulia/giulia start /var/tmp/editor-store     # in a terminal of its own
/var/tmp/editor-store/giulia test editor
```

**The same sources give the same program.** The number of a definition in the store
comes from the name of its Julia definition. So a definition keeps its number in each run
and in each store, and the store keeps the results of all code that did not change.

**An abstract type stands for each type that Giulia does not accept yet.** These types are in the group
`stand-ins.gl`. No value has such a type, so a method with such an argument is in the
program, and nothing can call it.

### Take a part of the program

A part has the tests that choose it. The rules name the parts, and
[EditorRules.jl](../../tool/converter/rule/EditorRules.jl) has two parts:

- `cells` has the tests of the cells from the test package of the kernel.
- `thin chain` has the tests of [EditorThinChainTest.jl](../../tool/converter/rule/EditorThinChainTest.jl). They
  call the methods of [the list with this name](#count-the-methods-of-one-use) one by one.

The converter takes the tests and each definition that they reach by the names in the code. A method of
a reached function stays out when one of its arguments has a type whose values no code of
the part can make.

Some code names a type and makes no value of it. There are two cases:

- The type of an argument, of a field and of a result, and the head of a struct. The part then has the struct, but not its constructors and not what
  they call.
- A type in a list of types, and the type that a method gives for another type, as in `find_frame_type(::Type{Box}) = Frame`. The part then also has the
  methods for this type, such as `get_title(::Type{Frame})`.

So a table with the types of all documents does not bring the code that makes each document into the part. 
The list of a function in `list_functions` can have values of many types, such as `Format[PlainFormat(), TableFormat()]` with each format that is
loaded. Such a list alone gives no type a value, because the part would then have the code of each format. The list of a part has only the
values whose types have a value there for another reason, and the list of the whole program has all of them. The rule asks for each type in the
braces too: the row `XmlFile => File{XmlFileFormat}` needs a value of `File` and one of `XmlFileFormat`. A table of names,
`NAME_TABLE(…)` in [a replacement](#replace-a-definition), has the same rule for its types and its functions. So the code of a part must make
a value of each type that it expects there. In the small program [ListProgram.jl](../../tool/converter/test/sample/ListProgram.jl), the
part `one type` has the list `Format[PlainFormat()]`. A part with `whole_lists` has all values, as the whole program. Use it for
the tests of whole packages, which can name a type only in the text of a file.

Giulia refuses a call of a function that has no method for the count of the values. So when each method for a call would stay out, the part takes them with a body that only stops.
Giulia also refuses the name of a function without a method as a value. So the part takes the methods of such a function in the same way.
When no method of it can have a text, for example because each one takes a type that Giulia does not have, the function gets a method that takes
no value. Then the code with the value runs, such as the table of a module, and only a call of the function throws a `MethodError`.

A name can reach much more than a run calls. A window with a JSON document reaches 18,900 definitions, because each
step of the editor can name many functions. So a part can also have a `run_list`, which names [a list of
methods](#count-the-methods-of-one-use) that its tests run in Julia. Then each other method of the part keeps its head
and gets a body that only stops with the name of the method:

```
function save_document!(editor::Editor)
    stop_at_missing_form("the list of the methods that run does not have ProjecturedKernel.EditorModule.save_document!(editor::Editor)")
end
```

`stop_at_missing_form` is a function of Giulia for converted programs. It ends a test, and no `catch` of the test takes the stop. So a test can not pass because its code
expected some error. In an executable, it throws a `MissingFormError`, and the program writes the text to its error output.

A list from the runs of the tests has holes: a person can press a key that no test has, and a window on a real screen calls functions that
the driver `dummy` never calls. So a part can also name `whole_modules`. All methods that are written in these modules stay, and so does each
method that another module adds to one of their functions, such as what an operation of the platform does. For the JSON window, these are the modules
on the way of a JSON document to the window: the kernel, the domain, the syntax, the text, the graphics, the screen, the styles and the backend.

The part needs nothing that only a stopping method uses, so Giulia checks 7,700 definitions of the window. When a run calls a method that
the list does not have, the test stops with this name. Then write the list again. A method of a library of C, such as
`getproperty(event::SDL_Event, name)`, keeps its body, because the list has only files of the program. The part `json` of
[JsonWindowRules.jl](../../tool/converter/rule/JsonWindowRules.jl) is an example, and this file has the two commands that write its list.

When the converter has no text for one statement of a method, and nobody reads the value of this statement, a part with `stops` does not lose
the whole method. Only this statement stops:

```
function compute_answer(answer, steps::Vector{Symbol})::Any
    push!(steps, :read)
    if !(answer isa Expr)
        return answer
    end
    ...
    stop_at_missing_form("the program has no text for a statement of ModuleProgram.compute_answer (`eval`: `eval`)")
```

So `compute_answer(:hit, steps)` works, and a call that needs new code stops there. The method counts as refused, and the report of the program names
each method of this kind, because it can change a value or write a file before it stops. The whole body stops as before in these cases:

- The method needs the value of the statement.
- The statement is the first one of the method.
- The statement is in a `try` with a `catch`. In an executable, this `catch` would take the stop as an exception, and the program would go on in another way than in Julia. Only its error output would say why.
- Giulia refuses the text.

The method is in [ModuleProgram.jl](../../tool/converter/test/sample/ModuleProgram.jl).

Such a part is a program for a run, and not for a count. So a method that Giulia refuses also gets a body that only stops
with its name, and so does a function that has no method in the part. An error of another method can be the reason of such an
answer. So after the last question, each refused method gets its own body one more time. When methods call each other, Giulia can refuse all of
them again because of one error. So the converter then sends each refused method alone, until no method comes back, and only a refusal of this question counts. A call
of a function without a method throws a `MethodError` in Julia, and Giulia refuses the caller before the run. So the function gets the method
`f(value::Never, values...)`, which takes no value of a run, because no value has the type `Never`. Then `applicable` and `hasmethod` give `false`, as in Julia. When Giulia refuses the text of the stop too,
each default value of the method stops with the same error. After the last answer, the methods and all definitions that stayed out get their own text one more time.
The report of the part has a table with each method that only stops and its reason.

A test function of Julia becomes one test of Giulia or more:

- `@test check` becomes an `if` with an error, and `@test_throws` becomes a `try`. `@test_throws "words" code` asks whether the text of the
  exception has these words, and a regular expression in their place asks for a match. A local variable in their place holds the words.
  `@test_throws KeyError(:b) code` compares the type and each field of the exception, as in Julia. The converter refuses a function in the
  place of the words.
- A check that a macro of the program refuses wrong code, such as `@test_throws LoadError @eval @level "high"`, goes away. In Giulia, the macros run before the
  conversion, so the program has no macro that can refuse. The converter runs the macro itself. It leaves out the check only when the macro throws the exception
  or the text that the check expects, and the report names each such check. The code can also stand in `@macroexpand`, or in `macroexpand(@__MODULE__, code)`
  with `:(…)` or a local variable that holds it. A test set with no other check gives no test in Giulia.
- `@test_throws MethodError count_row([4, 5])` becomes `count_row(open_value([4, 5]))`, and so does a `TypeError`. Giulia knows the types of the
  values and refuses such a call before the run. With open values, the call throws in the run, as in Julia.
- `@test a ≈ b atol = 0.1` is the call with the option as a keyword, `≈(a, b; atol = 0.1)`, as in Julia.
- `@test_broken check` fails when the check gives `true`. A check that throws, or that gives another value, passes.
  `@test_skip` has no code in the test.
- A test of Giulia gives `true` when it passes. So a `return` that ends a test early becomes `return true`.
- A test set with a plain title becomes a test of its own when it uses no variable of the
  function around it. So one missing feature stops one test set, and not the whole function.
- Each other test set stays in its function.

A few tests ask about Julia itself. For example, `test_cell_world_age()` calls a function in an older world
of Julia, and Giulia has only the newest one. The rules name such a function in `julia_tests` of the part. The
converter does not take it, and the report of the part names it. Put only the checks that need Julia into such
a function, and keep the others in a function that both languages run.

### Draw the JSON example with the converted backend

[WindowPicture.jl](../../tool/converter/rule/WindowPicture.jl) draws the canvas of the JSON example with the real SDL backend, and it reads 1,000 random
events with it. The program has the kernel, the platform and the backend, and no domain. The settings that it shares with the whole editor
are in [EditorSettings.jl](../../tool/converter/rule/EditorSettings.jl). Its tests need no screen, and they take about 5 minutes with Giulia:

```bash
julia --startup-file=no --project=environment/all tool/converter/rule/window-picture-tests.jl ../giulia/giulia
```

The bytes of the picture and the inputs must be equal in both languages. The daily run has this test too.

### Run the JSON editor in its window

[JsonWindow.jl](../../tool/converter/rule/JsonWindow.jl) opens the JSON example in the smallest window of the editor and gives it 1,000 random
keys, letters, clicks, turns of the wheel and new sizes. [JsonWindowEvents.jl](../../tool/converter/rule/JsonWindowEvents.jl) has a list of 4,052
events, which are what a person can do: each key with each modifier, letters, selections, clicks, drags and turns of the wheel, each at different
places of the document. Each event gets a window of its own. Each input goes through the queue of SDL. The window has the driver `dummy` and the
renderer in memory, so the run needs no screen. The daily run has this test too. This command runs it in Julia and in Giulia. It takes about
20 minutes and 7 GB with 4 cores:

```bash
julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/json-window-tests.jl ../giulia/giulia ../json-editor-program
```

- The seven tests compare a number of the documents and the pictures. Giulia gives each test 1 s, so they take the first picture, 25 inputs,
  3 events, and the five sessions in four tests.
- Then the folder `../json-editor-program` gets the editor for a person and its archive, as [below](#build-the-json-editor-for-another-computer). The next
  checks run the editor of the unpacked archive in a system that has only the library of C. So a computer without Julia, SDL, fonts and the checkout
  can run it.
- The executable has the message of each use of a type parameter that can end the window, such as `I()` in a method with `where {I}`. Giulia does
  not have these uses yet in a call that selects its method in the run, and no `catch` takes this end. The check compares these messages with the three
  that are known. When a new one comes, find the method in the text of the program by the name of the parameter, and write a replacement.
- The editor runs the five sessions of [JsonWindowSession.jl](../../tool/converter/rule/JsonWindowSession.jl). A session is one window in the
  loop of the real editor, `run_editor!`, as a person has it: keys, clicks, a new place, a new size, some faults, and a close. The editor goes on
  after a fault and writes its message, such as `[fault] read in editor: a fault in a reader`. One of the faults is a method that Giulia does
  not accept, and that only stops.
- The editor runs the same sessions in a window of X11, in a server that has no screen: with the renderer in memory, with OpenGL, and with a
  screen that has a scale of 2. Julia runs them in such a server too, and the lines must be equal. This check needs the programs `xvfb-run` and `xrdb`,
  from the packages `xvfb`, `xauth` and `x11-xserver-utils` of Ubuntu. Without them, a run by hand leaves it out, and the daily run is red.
- The editor starts without an argument, as for a person. It must open the window and wait.
- The editor gets all 4,052 events. It goes on after a fault, as for a person, because only such an editor computes the inverse of an edit
  before the edit. The line of an event has its inputs, the document, the caret, the number of the picture, and the message of each fault. Each line
  must be equal to that of Julia. An event that differs runs one more time alone, because the time between two clicks comes from the clock of the computer.
- The editor gets all 1,000 inputs. It writes one line for each input and one for each of the 40 windows. A line has the document, and each
  fifth one also has a number of the picture. Each line must be equal to that of Julia. No click stands within 10 pixels of the one before, because
  two clicks at one place are a double click only when the computer is fast enough.

Without an argument, `json-editor` is the editor for a person: it opens one window with the JSON example, and it ends when the person closes the
window. With one argument, the count of the inputs, or with `session`, it writes the lines of these checks. With two arguments, the first event and a
step, it runs a part of the events. For example, `json-editor 1 4` runs each fourth one, so four processes can share the list, and
`json-editor 242 5000` runs only the event 242. `JsonWindow.run_json_editor` takes the same arguments in Julia.

The system with only the library of C needs the program `bwrap`, and one `bwrap` does not work inside another one. So in `julia-worktree run`, the editor
also has the libraries of the computer, and the summary has 1 in the column `Broken`. The daily run is red when it can not make this system. In a
worktree, run the editor in it by hand, outside of `julia-worktree run`, and compare the lines with those of Julia:

```bash
julia --project=environment/all -e 'using SimpleDirectMediaLayer
  include("tool/converter/source/ConverterModule.jl"); include("tool/converter/rule/ProgramFolder.jl")
  run(make_bare_system_command(JSON_EDITOR, realpath("../json-editor-program/json-editor"), `1000`))' > bare-system.txt
```

### Build the JSON editor for another computer

This command builds the JSON editor as a folder with all that it needs, and one archive of it:

```bash
julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/build-program-folder.jl json-editor ../giulia/giulia ../json-editor-program
```

With `projectured` in the place of `json-editor`, the command builds the whole editor. This needs about two hours and 14 GB, and it is a first test: a
method that Giulia refuses stops with its name. The program has each method that its start or a test can reach. Its folder also has `example/`, with one small
file for each format. The next section tests it.

A person unpacks `json-editor.tar.gz` on a Linux computer with an x86-64 processor and starts `json-editor/bin/json-editor`. The computer needs only the
library of C, in version 2.34 or newer. [ProgramFolder.jl](../../tool/converter/rule/ProgramFolder.jl) makes the folder:

| In the folder | What it holds |
|---|---|
| `bin/json-editor` | the executable of Giulia, for each x86-64 processor |
| `lib/` | SDL2, SDL2_ttf and each library that they need, from the package files of Julia. The code reads the needed names from the files and stops when one is missing. |
| `share/X11/locale/` | the tables that libX11 needs for the title of a window |
| `share/projectured/font/` | the fonts of the editor, each with its licence |
| `share/licenses/` | the licence text of each other part, and an index |

- The executable looks for a library first in `lib` beside its folder `bin`, and then in the system. This is a rule of Giulia.
- The library of C comes from the system, and so does the driver of the graphics card, which SDL opens by its name.
- The program sets `XLOCALEDIR` and `XCURSOR_PATH` before it opens the window, when the user did not set them. The SDL package does the same in Julia.
- The program reads the scale of the screen from the variable `PROJECTURED_DISPLAY_DENSITY`, and then from the resource `Xft.dpi` of the X server, as Julia does.
  It does not ask `xrandr` for the monitors, because a program of Giulia can not start another program.
- A key or a click can reach a method that Giulia does not accept, or that is not in the list of the part. The editor then writes a message with the
  name of the method and goes on, but the key does nothing.
- The editor writes its log to the error output, as in Julia: a line for each operation, and the message of a fault, such as
  `[fault] read in editor: a fault in a reader`. After a fault it goes on. For a call without a method and for a field that does not exist, Giulia writes only
  the first line of the message.

### Test the window of the whole editor

[ApplicationWindow.jl](../../tool/converter/rule/ApplicationWindow.jl) opens the window of the whole editor without a screen. A case of the tests gives inputs
to this window and describes the window after each input as texts: the start, each menu, each tool, and a file of each format. The number of a case stands
for all its texts, and it comes from Julia. More cases click places of the pages and of new tabs, and ask only that no code stops.
[application-window-tests.jl](../../tool/converter/rule/application-window-tests.jl) has the lists of the cases.

The case `chat` talks to an agent in the tool "Assistant". The agent is [small-agent.jl](../../tool/converter/rule/small-agent.jl), a program in a process of
its own, which has no model. [ChatWindow.jl](../../tool/converter/rule/ChatWindow.jl) has the steps of the case: a message with an answer that streams, a
question for a permission, a stop of the turn, and the close of the window. The texts of this case are the messages that the agent got, so they show that the
agent ends with the window. The case `keys of the chat` is not in the lists, because it gives a time: the time of a key press while an answer streams. A person
runs it by hand, in Julia and in the converted editor, and compares both.

The test suite of the editor runs in Julia, so it can not show that the converted code does the same. These cases do.

1. After a change of the editor, run the cases in Julia. A number that differs shows a case with another picture. When the new picture is right, write the new
   number into the list:

   ```bash
   julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/application-window-tests.jl julia
   ```

2. Build the whole editor, as above. The build also writes the folder `projectured-cases`, whose program runs one case.
3. Run the cases in this program:

   ```bash
   julia --startup-file=no --heap-size-hint=2G --project=environment/all tool/converter/rule/application-window-tests.jl ../projectured-program/projectured-cases
   ```

Each case has a process of its own there, so a case that stops the program does not stop the others. For a case with another number, the script also runs the
case in Julia, and it prints the first lines that differ. With names of cases as more arguments, the script runs only these cases.

### Compare the cells on random graphs

[CellGraphTest.jl](../../test/kernel/cell/CellGraphTest.jl) makes a graph of cells from a seed, with 8 to 32
random steps: writes, reads, new computations, invalidations and others. The run of a graph gives a text with
each value and with the count of the computations of each cell after each step. The texts of both languages must be equal.

1. Put the part `cells` into a store, as [above](#put-the-program-into-a-store) says.
2. Compare the graphs:

   ```bash
   julia --project=environment/all tool/converter/compare-cell-graphs.jl \
     ../giulia/giulia /var/tmp/editor-store
   ```

The tool compares the seeds 1 to 10,000 in about 15 seconds. It then breaks four rules of the cells in Giulia, one after
the other, and it must find a difference for each one. The exit code is 1 when a graph differs, or when a broken rule stays hidden.

For a difference, the tool takes steps and computations away as long as the difference stays, and prints the smallest
graph with both texts. To run one graph again, give its seed two times, as in `… /var/tmp/editor-store 4711 4711 --no-control`.

### Replace a definition

Some definitions need another form in Giulia, for example a definition that reads the
preferences of Julia. Put this form into a file with replacements. The kernel and the platform have
[EditorReplacements.gl](../../tool/converter/rule/EditorReplacements.gl), and the window has
[WindowReplacements.gl](../../tool/converter/rule/WindowReplacements.gl):

```
# replaces SampleProgram.get_label_size(label::Label) hash 6f603876adc2e159
# Giulia has no `sizeof`.
function get_label_size(label::Label)
    return ncodeunits(label.text)
end
```

1. Write the name of the Julia definition with its modules. A method also needs its arguments, as
   the source has them. The call of a value has the value in the place of the name, as in
   `SampleProgram.(scale::Scale)(text::String)`.
2. Write `?` as the hash, and write the reason on the next line.
3. Run the tool. The report shows the hash of today, and it says that the replacement is old.
4. Write this hash in the place of `?`.

The hash is that of the Julia definition without its comments. When the definition
changes, its replacement is old: the converter does not use it, refuses the definition,
and the report shows it. Compare both forms, correct the replacement, and write the new hash.

A replacement can need a constant that the Julia program does not have. For example, Giulia
has no store of a task, and a scoped value takes its place. Add the constant with its name, and without a hash:

```
# adds SampleProgram._OPEN_SECTIONS
# Giulia has no store of a task. So a scoped value has the names of the sections, together with their task.
const _OPEN_SECTIONS = ScopedValue{Union{Nothing,Tuple{Task,Vector{String}}}}(nothing)
```

Giulia has no `methods` too. So `VALUE_NAMES(find_shape)` in the text of a replacement stands for the list of the symbols `name` for which the
function `find_shape` of the same module has a method with the argument `::Val{name}`. The converter asks Julia for them in each run.

A replacement names a type, a constant and a function of the program as Julia does, also with the names of modules, such as
`Shapes.draw(shape)`. When the library of Giulia has a thing with this name, such as `Event` or `parse`, the thing of the program has
another name in Giulia, such as `Event_EventModule`. The converter writes this name into the text. It finds the types and the constants
by their first capital letter, and the functions by the bracket behind them. For a constant with a small first letter, write the name
that it has in Giulia.

A method with `@generated` can only come from a replacement.

Giulia lists no types of a program. So `TYPE_NAMES(find_shape_types, SampleProgram.Shape)` stands for the list of the types that the function
`find_shape_types` of the same module gives in Julia for the type `Shape`. The path of the type starts with its package. Such a list needs only
the types, so a part gets no code that makes their values.

`NAME_TABLE(list_named_values)` stands for a list of names, each with its type, its function or its text. See
[Find a type by its name](#find-a-type-by-its-name).

The run stops with an error when the Julia program has a constant with this name. In Giulia, a `do` block gives a
value only with `return`, also in the text of a replacement.

An added method has its arguments behind its name. First define the function without a method in the rules of the
program, as [EditorSettings.jl](../../tool/converter/rule/EditorSettings.jl) does. Then other definitions can name it:

```
# adds SampleProgram.count_code_units(text::String)
# Giulia has no `sizeof`, which gives this count for a text.
function count_code_units(text::String)
    return ncodeunits(text)
end
```

An added method can also belong to a function of Julia. Julia writes a text to a stream of a package with the address of its bytes, and
Giulia has no such address. So the stream gets a method for the text itself. Write the module whose names the method uses behind it:

```
# adds Base.write(stream::CountedStream, text::String) in SampleProgram
# Julia writes a text with the address of its bytes. In Giulia an address comes only from C.
function Base.write(stream::CountedStream, text::String)
    append!(stream.bytes, codeunits(text))
    return ncodeunits(text)
end
```

A replacement that stands for something that Giulia or the program can get later starts its reason with `TEMPORARY until`, and says what
must come first. Remove such a replacement when this part is there. To list them, search for the word `TEMPORARY`.

A replacement can do less than its definition. Then it must stop the run where the difference starts, and
its reason must say what is missing. An example is `_record_declared_type_mismatch!`, which writes down a wrong type for
`collect_declared_type_mismatches`: Giulia does not give the calls that wait outside of a `catch`, so the run stops with an error that names the
function. Nothing in the editor calls `collect_declared_type_mismatches`.

One replacement belongs to the window of the JSON editor alone. This window starts no process, so `_read_x11_monitors` gives the answer that Julia
gives when the system says nothing.

### Call a type that only the run knows

The editor copies a document with a call of its type, `base(arguments...)`, and only the run knows this type. A wrapper moves an event in the same
way, with `typeof(event)(fields...)`, and a cell gets its type from a variable, as in `K{typeof(value)}(value)`. In Giulia, a type is a function, so the
converter writes such a call as the source has it. The run finds the constructor by the type and the values, as it finds a method.

- **A new document needs no work.** The run finds its constructor too.
- **A list of values has at most 12 values.** Giulia ends the run for `type(values...)` with a longer list.
- **A part of a program** has the constructors of each type that its code names as a value. A type in a list, such as the list of all file formats, does not
  count. See [Take a part of the program](#take-a-part-of-the-program).

### Find a type by its name

A `.pred` file writes a document as its call, such as `Chart(title = "Load")`. So the reader finds a type by its name, and calls it with the
names of the values, `T(values...; names...)`. Giulia finds no type by its name in a run.

`NAME_TABLE(collect_pred_names)` in the text of a replacement stands for a list of pairs:

```
Pair{Symbol,Any}[Pair{Symbol,Any}(:Chart, Chart), Pair{Symbol,Any}(:Document, Document), …]
```

The function `collect_pred_names` of the same module gets the packages of the program, and runs in Julia. It gives pairs of a name and a type,
a function or a text. [EditorSettings.jl](../../tool/converter/rule/EditorSettings.jl) defines it. The table has only the types and the
functions of the program. The run can make a value of each type in the table. So [a part](#take-a-part-of-the-program) has only the rows
whose types and functions it has for another reason, or all rows with `whole_lists`.

### The type of a document without its cells

A copy calls the type of the document without the types of its cells, such as `CellVector{Int}`. `get_document_layout_type` gives
this type. `@document` writes a method of it for each layout of a document with a type parameter of its own. The converter expands
`@document`, so it converts these methods as each other method, and a new document of this kind needs no work here.

### Write a session as code

A session is a constant list of lines. A function of the program runs each line with `eval`, as a person types it
in Julia, and prints it with its value. The walkthroughs of the kernel, such as `print_cell_example()`, are
sessions. Giulia has no `eval`, but the converter knows the lines, so it writes them as code:

```julia
print_shape_session(io::IO = stdout) = print_session(io, SampleProgram, SHAPE_SESSION)
```

```
function print_shape_session(io::IO)
    print_session(io, "SampleProgram", 1, "# The variables of a session stay until its end.", nothing)
    side = 2
    box = Box(side)
    print_session(io, "SampleProgram", 2, "side = 2; box = SampleProgram.Box(side); SampleProgram.get_side(box)", get_side(box))
    ...
```

1. Name the function that runs a session in the rules: `session_function = :print_session`. It takes the output,
   a module and the lines.
2. Write a replacement for this function. In Giulia it takes the output, the name of the module, the number of the
   line, the line and its value, and it prints this one line.

A type in a session, and a method that a line gives a function of a module, become definitions of the program. A
function with a plain name becomes a local function, because it can use the variables of the session.

The converter leaves a session as it is when one of its variables has the name of an argument of the method.

## The daily run

[converter.yml](../../.github/workflows/converter.yml) runs `write-day.jl` each night at 02:47 UTC
with the newest `main` of this repository. It uses two versions of Giulia:

1. **The fixed commit.** The file [giulia-commit](../../tool/converter/giulia-commit) names the commit of Giulia that the
   table of the converter fits. The reports and the tests run with it, so a red result is a fault of this repository.
2. **The newest `main` of Giulia.** The run makes the same reports again. Their differences are the work for the
   next change of the table, and they make no run red.

A run has two jobs beside each other. `The report of the day` makes the reports. `The tests of the converter` runs the tests of the converter, the small
program with a window of SDL, the picture of the JSON example, and the JSON editor in its window with its folder.

The page of a run shows both day reports:

```bash
gh run list --workflow converter.yml --limit 7      # the last seven runs
gh run view --web <run>                             # the day report of one run
gh run download <run> --name converter-day --dir day   # all its files
gh run download <run> --name converter-newest --dir newest   # the files for the newest Giulia
gh workflow run converter.yml                       # start a run now
gh workflow run converter.yml --field count=kernel  # count the test sets of one suite: kernel, platform or formats
```

| File | What it has |
|---|---|
| `day-report.md` | what needs a person, the counts, and what changed since the run before |
| `report.md`, `report-cells.md`, `report-thin chain.md`, `report-key press.md` | the reports about the whole program and about each part |
| `list-thin-chain.md` | the report about the methods of a [list](#count-the-methods-of-one-use) |
| `day-record.tsv` | a row for each definition and for each test; the next run reads it |

The day report has three counts for the whole program and for each part:

1. the methods that Giulia accepts;
2. the methods that can run;
3. the tests that give the result of Julia. Only a part has tests.

**Giulia does not get the whole editor yet.** One process of Giulia can have 4 GB, and the first check of the whole editor
needs more. So `whole_program_limit` in [EditorRules.jl](../../tool/converter/rule/EditorRules.jl) has the reason, and the
run differs in three points:

- For the whole program, the day report says how many methods the converter has a text for. The count of Giulia is "not
  measured", with the reason. `report.md` says the same in its first lines.
- The list of the changed definitions has a table for each part. The table of the whole program has only what the converter finds.
- A method of a [list](#count-the-methods-of-one-use) has what a part found about it. The report names the methods that no part has.

When Giulia can check the whole editor, remove the line `whole_program_limit` from the rules.

**A part can have methods that only stop.** Giulia checks each method that a test can reach, also one that no run calls. The
parts `thin chain` and `key press` have `stops = true`. A method that Giulia does not take then has a body that stops with its name, and the
test of a whole key press can run. The report still counts such a method as refused, with its own reason. A test that
calls one waits.

**The tests run in both languages.** Julia runs the test functions as they are, and the converter
records the outcome of each test set. Giulia runs the tests of the converted program. A test that
Giulia can not run yet waits, and it is no fault. This is also so for a test that starts and then
stops at a form that "is not in the language yet", as Giulia says: Giulia selects the method for a
value of an open type only when the program runs. It is also so for a test that ends wrongly after
it used a function of the program with a refused method, because a call can then take a more general method. The record
names this function.

**In a part with `must_run = true`, no test can wait.** The three parts of the editor have it, because each of their tests runs in
Giulia. The report also compares the names of these tests with the run before. When you take a test away or give it
another name, one run is red, and the next one compares with it.

**A run is red when something needs a person.** GitHub then sends a mail. The day report names each case:

| Case | What to do |
|---|---|
| A test has one outcome in Julia and another one in Giulia. | Find the cause before you write new code. It is a fault of the converter, of Giulia, or of a replacement. |
| A test of a part with `must_run` waits. | Read the reason. When only GitHub has it, compare the versions of Julia: the report names the version. |
| A test of a part with `must_run` is gone. | Find the change that took it away. When a person did it on purpose, do nothing: the next run compares with this one. |
| A replacement is older than its definition, has no definition, or Giulia refuses it. | Compare both forms, as [Replace a definition](#replace-a-definition) says. |
| The table and Giulia differ. | Correct the table, as [Follow the language](#follow-the-language) says. |
| The converter can not read a form, or Giulia gives an error without a definition. | Correct the converter. |
| The step "The age of the commit of Giulia" fails: the fixed commit is not the newest one, and it is seven days old or more. | [Move the fixed commit](#move-the-fixed-commit). |
| Another step before or after the reports fails. | Read its log. |

A change of the counts makes no run red. Look at the list "no longer accepted, with the same Julia
code": it shows a change of Giulia or of the converter. That is not always a fault, because Giulia finds
new reasons in a method when it knows more about the program.

To make a day report on your machine, give the command a folder, and the folder of an older run. It
needs about 20 minutes, two cores and 11 GB of memory:

```bash
julia --project=environment/all tool/converter/write-day.jl \
  tool/converter/rule/EditorRules.jl ../giulia/giulia day [before]
```

### Count the test sets of a suite

The day report has no tests of the suites of the editor. The rules of each suite are in a file of their own:
`KernelTestRules.jl`, `PlatformTestRules.jl` and `FormatTestRules.jl`. This command runs the tests of one suite in both languages:

```bash
julia --project=environment/all tool/converter/rule/count-tests.jl \
  tool/converter/rule/KernelTestRules.jl ../giulia/giulia count
```

The folder `count` gets the report of the suite, and `tests.tsv` with a line for each test set. The platform needs 16 GB of memory.

- Giulia stops a test after one second. Some sets of the platform need more. So make a build of Giulia with a `TEST_TIME_LIMIT` of
  40 s in `server/TestRun.gl` for this count.
- [UncountedTestSets.jl](../../tool/converter/rule/UncountedTestSets.jl) names the 43 sets of the three suites that do not count. They
  test Julia itself, or a tool of the tests. The count shows them in a line of their own.

GitHub makes the same count on one machine when a run starts with `count=kernel`, `count=platform` or `count=formats`. Such a run
makes only this count, and no report of the day. Its log ends with the counts, and its files have the name `converter-count-<suite>`.
The daily run makes no count.

### Count the methods of one use

The counts of the whole program do not say how far one use of it is, such as one key press. A list has the
names of the methods that this use runs in Julia. The day report has the counts of each list, and
`list-<name>.md` has each method of the list with the reasons against it.

The rules of the editor have one list, `thin chain`: a JSON document gets one key press and is printed again,
without a window. [editor-thin-chain.md](../../tool/converter/editor-thin-chain.md) is its report. Two files make the list:

- [EditorThinChain.jl](../../tool/converter/rule/EditorThinChain.jl) is the use. Julia runs it and records the lines that ran.
- [EditorThinChain.txt](../../tool/converter/rule/EditorThinChain.txt) has the names of the methods. The tool
  `write-method-list.jl` writes it.

A list only counts. [EditorThinChainTest.jl](../../tool/converter/rule/EditorThinChainTest.jl) shows that the methods give
the same results in both languages. Each test set there has the name of its method. The function
`test_recorded_calls` has the values and the results of a key press in Julia, and `test_small_calls` has values that a
person chose. When Giulia accepts more methods of the list, give them a test set in this file.

The code that a macro makes keeps the lines of the code that the macro quotes. So a line of quoted code does not
show that its method ran, and the tool counts a method only by its other lines. The first line of a method is no proof too,
because a load of the program from its source runs it. The tool counts it only for a method in one line.

A changed argument gives a method another name, and the list then has a name without a method. This makes no
run red, and the day report shows these names. To write the list again:

```bash
julia --startup-file=no --project=environment/all --code-coverage=/tmp/chain.info tool/converter/rule/EditorThinChain.jl
julia --project=environment/all tool/converter/write-method-list.jl \
  tool/converter/rule/EditorRules.jl ../giulia/giulia "thin chain" /tmp/chain.info
```

### Move the fixed commit

The table follows Giulia in one commit of this repository, which also changes the file `giulia-commit`:

1. Read the day report about the newest Giulia. The list "What needs a person" has the differences.
2. Correct the table, as [Follow the language](#follow-the-language) says.
3. Run `write-day.jl` and the tests of the converter with a build of the newest `main` of Giulia. Both must have the exit code 0.
4. Write the commit of this build into the file:

   ```bash
   git -C ../giulia rev-parse HEAD > tool/converter/giulia-commit
   ```

The commit must be on `main` of Giulia, because GitHub gives the run no other one.

The first line of `write-day.jl` and of the tests of the converter says whether their build of Giulia is the fixed commit.
A run with another commit does not show that the daily run passes.

### Follow the language

The language of Giulia grows, so a row of the table gets old. The part "The table against Giulia" of a report
names each difference with an example. All rows are in
[LanguageTable.jl](../../tool/converter/source/LanguageTable.jl). First write the form in a small text and ask Giulia
for its answer. Then there are five cases:

| What Giulia does | What to change |
|---|---|
| It accepts the form, and the converter already writes the right text. | Remove the reason from the code of the converter, and its row from the table. |
| It accepts the form, and the converter writes only an example that stands for it. | Write `the converter` as the plan of the row. The definition stays refused until the converter writes the form. |
| It accepts the form only for some types. | Add the message to `MESSAGE_ROWS`, and the second form to `ANSWER_FORMS`. |
| It has a function, an operator or a type more. | Add it to `GIULIA_FUNCTIONS`, `GIULIA_OPERATORS` or `GIULIA_TYPES`. |
| Its checker refuses a definition with a message that no row knows. | Add the form of the message to `MESSAGE_ROWS`. |

The functions of the library need no change, because the converter reads them from the checkout.

**One wrong definition can make many differences.** When Giulia refuses the whole text, the report has no
verdict for its definitions. So look first at the errors without a definition. To find the cause of a large number of
differences, give the text to Giulia in parts.

**An answer of Giulia has a limit.** The converter asks with `--all`, and it stops when an answer still leaves entries out.

## Read the report

| Word | What it says |
|---|---|
| accepted | neither the table of the converter nor the checker of Giulia has a reason against the definition |
| can run | the definition is accepted, and so is each definition that it needs |
| methods that need it | the methods that wait for this feature |
| methods that need only it | the methods that Giulia accepts at once when it gets this feature |
| places | how many times the sources use the feature |

A method that names a missing definition is accepted, and it can not run. Giulia can find
another reason in it when the definition is there. So the number of the accepted methods is an
upper limit.

A reason with few places is a cause to change the program. A reason with many places is
a cause to change Giulia.

The number of the methods that can run has a lower and an upper limit. The converter
counts the values of a call, and it does not find which method the call selects.

A few reasons have no plan of Giulia. Their column says one of four things: the converter
does not write the form yet, the program needs another form, a rule of Giulia refuses the form, or
no plan names it. The plan *operations* is `an-operation-is-a-call-of-a-function.md` in the
repository of Giulia.

The part "What the converter could not read" must be empty. It names each form that the converter
can not read, and each name of the program that no definition gives. A macro of a library can
make such a name. A definition that needs it would never count as one that can run. The daily run is red in both
cases.

The part "The form of the source" counts the definitions that have the text of their source, and
says what the others have in another form. The last column counts only the methods that a person
wrote, so the methods that a macro makes do not hide the result. When Giulia refused a form, a
second table lists its messages. The third table lists the other forms. A definition can have
several of them. The column "Only this" counts the definitions that would have the text of their
source without this one form.

The part "The tests" is only in the report of a part. It counts the tests and their
checks for each test function of Julia.

The part "The table against Giulia" gives both sides the same definitions. A difference
without a cause says that a row of the table is old or missing. [Follow the language](#follow-the-language) says
how to correct it.

### A macro whose code has no text

Two kinds of code that a macro makes are not in the converted text:

- **The code of the build.** `@compile_ahead` of the editor makes the compiled files of a package. The rules name such macros in
  `build_macros`.
- **The methods of a function with a hidden name.** When a macro defines `read_size(…) = …` without `esc`, Julia gives the function a
  name such as `#12#read_size`. No call finds this function, so the methods do nothing in Julia too. When the macro means to add
  methods to `read_size`, this is a fault of the macro: write `$(esc(:read_size))`.

### A macro that asks the program

The converter expands each macro after the program is loaded. A macro can ask a function of the program about a type, and
the program can give this function a new method later in its load. The macro then gets another answer than in the load, so the
converted text has other code than Julia runs.

The rules name such functions in `macro_questions`. The converter hides their methods first, and a macro gets the answer of the
methods that the converter read before it. So a macro gets the answers of its place in the program. The functions have all their methods again after the
last file. In the editor, these are the two
functions that `@document` asks about the type of a field. Without the rule, the list `CellVector` had other field types than in Julia.

**How to find such a function.** Compare a value that the macro makes, such as the declared types of a document, in the
converted text and in Julia. The text also runs in Julia, as the next section says.

## Run the converted text in Julia

Giulia is close to Julia, so Julia can run most of the converted text. This finds a fault of the converter in some minutes, also when Giulia
does not take the whole program yet. Four things differ:

- Julia needs a type before its first use, so the types and the constants come first, in the order of their use.
- Julia has some of the support functions itself. Leave out each one whose name `Base` exports.
- A struct that the converter refuses has an abstract type in its place, as in the text for Giulia. `write_stand_in` writes it.
- Giulia gives some names without a module that Julia does not export, such as `KeySet`. One line with `using Base: …` has them.

[EditorKeyPress.jl](../../tool/converter/rule/EditorKeyPress.jl) is a program for such a run. It opens the JSON example, presses one key and
draws again. It prints the times, the number of the values in the picture, the text of the document, and a number computed from all plain values of
the picture. Two runs with the same number have the same picture.

## Compare the program with Julia

Three commands measure the program "key press", two in Julia and one in Giulia. The plan
[the same JSON editor is measured in Giulia and in Julia](../../plan/pending/the-same-json-editor-is-measured-in-giulia-and-in-julia.md)
says what each number means and why.

```bash
julia --startup-file=no tool/converter/measure-editor.jl <folder> --text=<folder of the converted text> --quick
julia --startup-file=no tool/converter/measure-cycle.jl <folder> --texts=<folder of the texts of each state>
julia --startup-file=no tool/converter/measure-giulia.jl <folder> --giulia=../giulia/giulia --text=<folder of the converted text> --julia=<rows.tsv of the first command>
```

The first one measures the size, the compile, the start, the speed, the memory and the tests, for the converted text and for the original packages. It writes no
number when the two give another document or another picture. The second one measures the cycle of an agent: a new place for the work, a real commit of the editor
that comes with one mistake, its repair, three small rounds, and all tests at the end. The third one does the same edits, tests and cycles in Giulia, and writes
the table with both languages. It sends the definitions that changed, as an agent does. The head of each file names the options.

Run each command in a job of 12 GB with 8 processors. The server of Giulia looks for free memory when little memory of the job is left, so a smaller limit
changes its times. Each table names the limit.

Each result after a change comes from a new process, because only a new process always gives the result of the changed text. The rows of an open session with Revise
stand in the table "Without a guarantee".

## Use it for another program

The folder `library/` has the replacements for packages that many programs use. The name of a file is the name of its package:

| File | What the program can not do |
|---|---|
| [JSON.gl](../../tool/converter/library/JSON.gl) | Read a number that is too large for an `Int64` or a `Float64`, and write a list with more than one dimension. |
| [StructUtils.gl](../../tool/converter/library/StructUtils.gl) | Make a list with more than one dimension, a value of a union with `Nothing` that is not `nothing`, or a dictionary of another type than `Dict{String,Any}`. JSON uses this package. |
| [AgentClientProtocol.gl](../../tool/converter/library/AgentClientProtocol.gl) | Nothing that the client side of the protocol needs. |
| [HTTP.gl](../../tool/converter/library/HTTP.gl) | Use encryption, start a request as a client, or share one port between several processes with `reuseaddr`. A server without encryption has all that it needs. |
| [URIs.gl](../../tool/converter/library/URIs.gl) | Escape or unescape a text of an address with `escapeuri` and `unescapeuri`. HTTP uses this package. |
| [ModelContextProtocol.gl](../../tool/converter/library/ModelContextProtocol.gl) | Call a handler of a tool that does not take the context of the request. The head of the file names two more things that the rules of the program must say. |

At each of these places, the program throws an exception that names the cause. If a program uses such a package, give the result of
`ConverterModule.define_package_replacements!(packages)` in its `replacements`.

The folder `source/` is the general program, and it names no program that it reads. The
rules of a program are one file whose last value is a `ProgramRules`:

```julia
import MyPackage, MyTests

const ROOT = "/path/of/my/program"

ProgramRules("my program", ROOT, Module[MyPackage], [joinpath(ROOT, "src", "MyPackage.jl")],
    path -> dirname(path);
    branch = "my-program",
    parts = Dict("parser" => ProgramPart([:test_parser], Module[MyTests], [joinpath(ROOT, "test", "MyTests.jl")])),
    replacements = [joinpath(ROOT, "MyReplacements.gl")])
```

The fifth value gives the row of the report for a file, in the table with the parts of the
program. The branch, the parts, the replacements, the rule for one thread, the function of the sessions, the lists
of methods, the functions that compute a type, the packages with declarations of C, the types whose values never change, the
functions that a macro asks and the macros of the build are optional.
[SampleRules.jl](../../tool/converter/test/sample/SampleRules.jl) is a small example.

Run the tool with a project that has the packages of the program, because it asks Julia
what each name means and what each macro makes.

## Test the converter

```bash
julia --startup-file=no tool/converter/test/run-tests.jl ../giulia/giulia
```

The tests use the small program in `tool/converter/test/sample`. With the last argument
they also put the program into stores and run its tests in Giulia. This needs about half a minute on two cores, when the
clone of Giulia has one commit and its compiler server is built. The first start builds the server and needs some minutes.
Without it, they start no server of Giulia, and the sample gets the small library in
`tool/converter/test/library`. The checks that compare the counts in the text of a report use the small
library in both cases, so a new function of Giulia does not change them. The daily run also runs the tests.

Take a clone of Giulia with one commit, as `git clone --depth 1` makes it. A new store takes each commit of
the library with its history. With 24 commits, this took 76 of the 84 seconds of a run.

`foreign-call-tests.jl` in the same folder has the tests of the calls of C, and it also runs alone.

### Test the replacements for a package

```bash
julia --startup-file=no --project=<a project with JSON> tool/converter/test/package/package-tests.jl ../giulia/giulia <folder>
```

This script tests [JSON.gl](../../tool/converter/library/JSON.gl) and [StructUtils.gl](../../tool/converter/library/StructUtils.gl) in two ways:

- **The tests of the package JSON itself.** The converter takes a test only as a function without arguments. So
  [PackageTestFile.jl](../../tool/converter/test/package/PackageTestFile.jl) writes the test files of the package as one module with many small functions.
  Statements that share a variable stay together. So a check that needs a missing feature stops one small function, and not the whole file.
- **Many texts.** [JsonRecordTest.jl](../../tool/converter/test/package/JsonRecordTest.jl) reads a file with texts and with what stock Julia makes of each one. The
  texts are those of the two archives in the test folder of the package, random numbers, random values, and values with one wrong byte.

The file `tests.tsv` in the folder names the outcome of each test in both languages, and the cause of a difference.

[DictionaryRules.jl](../../tool/converter/test/package/DictionaryRules.jl) is the rules for a test of the dictionaries of the packages OrderedCollections and
DataStructures. The text of these packages stays as it is. They write their own hash tables with functions that Julia has for its own use:

- `Base._unsetindex!` is in the library of Giulia. It takes an item out of a place of an array, so that the array does not keep the item alive.
- `Base._tablesz`, the count of places of a table, and `Base.isbitsunion` are in [MemoryFunctions.gl](../../tool/converter/support/MemoryFunctions.gl).

```bash
julia --startup-file=no --project=<a project with OrderedCollections and DataStructures> tool/converter/test/package/server-tests.jl DictionaryRules.jl ../giulia/giulia
```

[HttpRules.jl](../../tool/converter/test/package/HttpRules.jl) and [McpRules.jl](../../tool/converter/test/package/McpRules.jl) are the rules for a small test of
[HTTP.gl](../../tool/converter/library/HTTP.gl), [URIs.gl](../../tool/converter/library/URIs.gl) and
[ModelContextProtocol.gl](../../tool/converter/library/ModelContextProtocol.gl). Each test starts a real server, and its client writes and reads plain texts on a
connection. `server-tests.jl` runs them:

```bash
julia --startup-file=no --project=<a project with HTTP> tool/converter/test/package/server-tests.jl HttpRules.jl ../giulia/giulia
julia --startup-file=no --project=<a project with ModelContextProtocol and HTTP> tool/converter/test/package/server-tests.jl McpRules.jl ../giulia/giulia
```
