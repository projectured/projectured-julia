# The converter keeps the text of the source

**The user approved this on 2026-12-31** (decision 352 of Giulia): the converter copies the source as it stands, with its comments and
docstrings, and writes only the parts again that Giulia refuses. The branch is `converter-keeps-source`. A land needs a word of the user of its own.

## The problem

The converter prints each definition again from the syntax tree, in its own way. A reader of the converted text does not find the code of the editor in it:

```julia
"The area of a box, or 0 for a closed one."
get_area(box) = box.is_closed ? 0 : box.width * box.height   # in square meters
```

becomes

```julia
function get_area(box::Any)
    if box.is_closed
        return 0
    else
        return (box.width * box.height)
    end
end
```

Giulia has each form of the first text now: the short method, `? :`, the docstring and the comment. Of the 30 most frequent forms that the converter changes, 19 are in Giulia.
The reader of Giulia took 11,255 of the 17,836 definitions of the editor without a macro of the program as they stand, and 5,181 more lack only a `return`.

## The design

**The converter writes its text as before, and then it compares this text with the source.** Both are trees of the parser of Julia, and that parser gives the place of each part.

- A part with the same tree in both texts gets the text of the source: its comments, its line breaks, its brackets, the form of its numbers.
- A part with the same shape and other values keeps the source around the values that changed.
- Each other part gets the text of the converter.
- **The result must have the tree of the converted text.** A program compares both for each definition. If they differ, the definition gets the text of the converter. So a fault of the comparison
  can cost a comment, and it can not change what a method does.

**A short form is the same tree as its long form,** as in Giulia (its decision 241): `f(x) = value`, `total += x`, `low <= x < high`, `0x1f`, `a ≤ b`, a mark such as `@inbounds`, a docstring, a loop over two lists,
a `do` block, and `test && statement` where nothing uses the value. One table says how the parts of the short form belong to those of the long one.

**The text of today stays for each other use.** The slot of a method, the question for a missing type and the list of the calls with an effect outside read the converted text. Only the text for the server and for the store has the form of the source.

### Alternatives

- **Each part carries its place through the steps of the converter.** 16 steps copy code that they do not change, so the place gets lost there, and each new step must take care of it. Nothing checks the result.
- **A small rule for each form in the writer.** 19 rules, and one more for each form that Giulia gets later. The comments need a part of their own.

### What does not come through

- An empty line inside a function, and the line breaks inside a statement: Giulia keeps neither in its store (its decisions 39 and 40). The text that the converter writes has them.
- A comment inside a definition that a macro of the program makes, where the code of the macro has no part with the same shape.

## The steps

- [x] **Step 1: comments, docstrings and the proof.** The comparison, the table of the short forms, the comments between the definitions, and the text for the server.
  *Done when* each definition without a changed part is equal to its source, byte by byte, a program counts it for the whole editor, and the user saw five definitions beside their source.
- [x] **Step 2: a block, an `if`, a `try`, a `let` and `? :` as a value.** The writer puts them at their place, without the lines in front of the statement.
- [x] **Step 3: the small forms by their count.** `"a" * name`, constants without a written type, `==(x)` as a function, `[a, b]` of variables, `sum(items; init)`, and the five forms of the gaps:
  three loops in one list, `first, rest... = items`, a default value that is a block, `vcat` with one list, `zip(lists...)`.
- [x] **Step 4: a list from a rule, and a rule as an argument.** Alone and last, because an empty list can get another type without a message (decision 288 of Giulia).
- [x] **Step 5: names for types and the next small forms by their count.** A second name of a type stays (`Cell`, `TaskGroup`), and a union keeps the order of its parts. A choice in a choice, `for _ in`, `Tuple(items)`, `Dict{K,V}(a => 1, b => 2)`,
  `(; a, b)`, `x isa A || x isa B`, an unused argument `_`, and most symbols of one sign or word stay too.
- [x] **Step 6: a method without a value.** A method that ends with a loop, a test or a print gets no line `return nothing` when no code uses its value. The parts of an open list stay behind their dots, and a rule in brackets stays a rule as the value of a variable.
- [ ] **Step 7: the forms that the library and the reader of Giulia have now.** Each rule of the converter for such a form belongs to the older form, which a definition gets only when Giulia refuses its text. The converter has one test set for the
  forms that stay ("the forms that Giulia has stay"), and each of its samples also has its older text there.

**The proof after each step:** the count of the definitions that stay as they are, the count with the text of the converter for each reason, and the accepted methods, compared by name with the step before. No count goes down.
Then all tests of the converter in Julia and with Giulia, and the test sets of the editor at GitHub.

## What the work found

- **A value behind `=` or `->` and a block of lines are two things.** `f(x) = value`, `f(x) = (a; b)` and `f(x) = test ? a : b` give their value without a `return`, and the block of a `function` or of a `do`
  needs one (decision 242 of Giulia). The tree of the parser shows the difference: only a block of lines has a line mark before its first statement.
- **The comparison has a direction.** When the converted text has only a call in the body, the call gives no value. So `f(x) = g(x)` is the same there. A `function` with the line `g(x)` is never the same as `f(x) = g(x)`.
- **The first run with Giulia on the sample program:** 74 of 1,120 definitions were refused in the form of the source. The causes were `(a; return b)` in brackets (60), brackets around the head
  of a method (8), a sign such as `\e` in a string (2), and four single ones. All but one have a rule now.
- **A local function whose name a variable of a branch before it has is refused,** in the short form and in the long form. The converter gives the function another name. Its rule reads the message about both forms.
- **A definition that Giulia refuses in the new form gets the older form of the statement first,** with an `if` or a block as lines in front of it. Then it gets the text of the converter, and at last this text without comments. So no definition
  loses its acceptance. The report has the first message of Giulia about each form that a definition left.
- **A `? :` as the last statement of a function gets a `return` in front of it,** as in `return test ? a : b`. The converter wrote an `if` with two `return`s before, so its text had another shape than the source, and the function kept no line of it.
- **The result of steps 2 and 3:** the sample program has the same 1,106 accepted definitions, compared by name. Of the 16,017 functions of the editor that a person wrote, 5,975 are equal to their source, and 3,004 have only a new `return`.
  After step 1, these counts were 5,748 and 2,308. The reader of Giulia refuses 16 texts of the editor. After step 1, it refused 711.
- **Of the five forms of the gaps, Giulia takes the three loops in one list.** It refuses `first, rest... = items`, a default value that is a block, `vcat` with one list, and `zip(lists...)`. The converter writes nothing around them, because the
  language can get these forms.
- **A list from a rule has its own fallback.** A refused definition gets a loop for each of its lists first, and the other older forms after that. The type of such a list is the one that Julia finds.
- **A rule as an argument has a result of the type `Any` in Giulia for most functions,** such as `sum` and `any` (decision 307 of Giulia). So such a call can be slower than the loop that the converter wrote before. The text is that of the source, and
  Giulia can learn the types later.
- **The result of step 4 in the editor:** 6,399 functions of a person are equal to their source, and 4,210 have only a new `return`, of 16,017. Before it, these counts were 5,975 and 3,004. Five functions have no line of their source, before it 1,130.
- **A name for a type is a constant of the program.** `const Cell = ReactiveCell{Any}` and `const TaskGroup = MTaskGroup` stay, and each use names the constant: a type, a value and a constructor. Only a method with the name of the constant gets
  the name of the type, because a constant of Giulia has no methods (decision 274 of Giulia).
- **A type of C keeps its name in the text, and not in the slot of the method.** `Cint` and `Csize_t` are second names of `Int32` and `UInt`. Giulia writes a slot with the first name, so the converter compares with that one.
- **A variable can have the name of a function of the language,** such as `length` or `copy`. When the same method also calls this function, the variable gets another name, because the variable hides the function (decision 324 of Giulia).
- **`test || error("…")` as the last statement** gets a new line `return true`, because `error` gives no value in Giulia. A call that can give a `Bool` stays: `return is_empty(items) || add!(items)`. The inference of Julia says which case it is.
- **A change as the last statement** becomes `return box.size = value`, and not three lines with a variable. The value of the change is the value of the method in both languages.
- **An `if` with a `return` in each branch can not be the last statement of `(a; b)`.** Such a block gets the lines of the converter.
- **A real conversion gives each message of Giulia back to the converter.** So a message such as `a path reads name before it has a value` leads to another form, and the definition is not lost.
- **The program module of the sample had no source text.** Its docstring and the `module` are one node of the tree, and the reader of the file did not look into it.
- **The lines that the converter adds lose the brackets that no reader needs,** such as those of `if (a < b)`. The same comparison guards this.
- **A range, a tuple and a part of a list stay as an argument:** `any(test, (first, last))`, `map(change, 1:count)`, `sum(view(items, 1:3))`. The new Giulia takes them in the functions of its library. So do `a % b`, `a ÷ b`, `string(number; base = 16, pad = 2)`
  and `round(x; digits = 2)`. The older form of the converter has the support functions for them.
- **A function of the program that always throws stands behind a `return` as each other call,** as in `return refuse(name)`. The converter wrote a second statement `error(…)` behind the call before.
- **`Ptr{Cvoid}` stays in the text.** The slot of such a method has `Ptr{Nothing}`.
- **The result of step 5 in the editor:** 6,893 functions of a person are equal to their source, and 5,017 have only a new `return`, of 16,017. The sample program has 1,135 accepted definitions. Before this work it had 1,106, and no name of them is lost.
- **The reader of Giulia refuses 37 texts of the editor in the first round, and 2 at the end.** A definition gets another form after a message, as in a real conversion. 20 of the 37 have `enumerate(items)` or `zip(a, b)` as a value, 6 have a text in `"""` with a value
  or with a sign at the end of a line, and 9 read a variable of a closure before its first value. The two at the end are `(==) => :equal`, which has a rule now, and `catch_backtrace()` in a function that a `catch` calls.
- **What keeps the other 4,107 functions from their source** is mostly no question of the converter: two modules with one name (1,030 functions), a module in front of a name (616), the macros of the editor (504), code as a value (134) and forms that the language gets.
- **A method without a value needs no `return nothing` when no code uses its value.** Giulia refuses only the call that uses the missing value. So the converter looks at each use of a function in the program: a call as an argument, behind `=` or behind `return`,
  the call of a short function, the last call of a closure, a name without a call, a symbol with this name, and a word in a replacement. One such use keeps the line. `foreach(change!, items)` is no use. A method whose last statement calls a function without a value
  has no value either. When Giulia still says that a call gives no value, the methods of the called function get the line again.
- **A type parameter as a value waits for Giulia.** `f(::Type{T}) where {T} = (T, 1)` works when the call knows the type, and it stops in the run when only the run knows it. So do `Any[T]`, `string(T)`, `hash(T)` and `typeof(T)`. The name of the argument works in both
  cases, so the converter still writes `f(type::Type{T})` and `type`. 22 functions of the editor wait for this.
- **A name for a type stays inside of braces,** as in `Dict{SpanPath,Int}()` and `::Type{<:AnyPage}`. Only `Vector{SpanPath}(undef, 1)` gets the type itself, because Giulia refuses the name there.
- **Keywords such as `options...` stay in a closure.** When the method also uses `options` as one value, only this use gets the support function.
- **The methods of `Base.show`, `Base.showerror` and `Base.print` stay as they are.** They call each other through `print(io, part)`. A Giulia without the rule for a circle without a value refuses such a method, and then it gets the result `::Nothing` and
  `return nothing`.

- **A function without a value can not stand behind `return`, and it can not be the body of a short function.** Giulia refuses both, so such a use keeps the line in the called function.
- **The result of step 6 in the editor:** 7,066 functions of a person are equal to their source, and 5,081 have only a new `return`, of 16,017. Before it, these counts were 6,893 and 5,017. Only 23 methods of 16 functions need the line
  `return nothing` because code uses their value, and 32 need it because another path gives a value. The sample program has 1,154 accepted definitions, and no name of the step before is lost.
- **The forms of step 7,** each checked with a program that runs in the new Giulia and gives the values of Julia:
  - `zip`, `enumerate` and `pairs(LIST)` as they stand, and names in names, as in `for (place, (name, count)) in enumerate(marks)`;
  - `UInt`, `Union{}`, `AbstractMatrix`, `Dict{Tuple,Int}`, `[]`, `isnothing(x)`, `error(a, b)`, `Symbol(a, "_", b)`, `text ^ count`;
  - `write(io, a, b, c)`, `String(bytes)`, `eachline(io)`, `round(x; digits)`, `sort(items; alg = MergeSort)`, `sprint(show, x; context = :limit => true)`;
  - a type as a function, as in `sum(Float64, items)` and `get(Blank, options, :seed)`, and `f(; names...)` for a list of pairs;
  - closures and local functions with `items...`;
  - a variable with a written type, as in `place::Int = first`, with `local`, in a `let`, and as the value of a method.
- **`(a, b) = pair` between brackets needs the brackets of its names.** The converter wrote `(a, b = pair; a > b)`, which is a tuple with another meaning. The comparison with the source found no fault, because it reads the text of the converter with its own rules.
- **A change of a variable is a value, as a change of a field is.** So `foreach(share -> total += share, shares)` stays. The value of `count = first` for a variable `count::Int` is `first` before the conversion, in both languages.
- **The sample program after the first part of step 7:** 1,190 of 1,219 definitions are accepted, and 675 of them have the text of the source. Before it, these counts were 1,154 of 1,182, and 576. No definition of the program lost its acceptance.

**State of step 7 on 2026-12-31, not finished.**

- With the newer join ed9f1b502 of Giulia, 7,206 functions of a person are equal to the source, and 5,332 have only a new `return`. This is 12,538 of 16,017.
- All tests in Julia on 719220e54: 5,384 passed in the main file, 3 known broken. In the tests for calls of C, 2 failed. Both had the expected text of the older form, and they are correct now: 80 of 80.
- The sample in ed9f1b502: 1,203 of 1,230 definitions accepted, before 1,200.
- New after 719220e54: the values of an enumeration are constants, and a read such as `box[]` stays as a statement.
- **A value of an enumeration needs no proof that it is always the same.** The proof reads the source of a constant, and here the source is the call of `@enum`. Without this rule the converter kept the constants
  back as `computed_constant`, and Giulia refused `press_switch!`, `describe_lamp` and `use_lamp` of the sample. The list of the refused definitions in the tests and the sample in Giulia both found this.
- **`invokelatest(f, x)` stays** when the library of Giulia has the function (the owner, 2026-12-31). The converter looks into the library, so an older Giulia still gets `f(x)`, and so does a definition whose text Giulia refuses.
- **The editor with these changes** (d18313322 with Giulia ed9f1b502): 7,219 functions of a person are equal to the source, and 5,360 have only a new `return`. This is 12,579 of 16,017, before 12,538. No function lost its text.
- **The sample in ed9f1b502:** 1,205 of 1,232 definitions accepted, before 1,203 of 1,230. No name is lost.

**What the namespaces of Giulia bring,** measured on 2026-12-31 with the branch `converter-namespaces` (ded112479, on ca5ac1676) and Giulia c6809e179. The numbers are about the text: no build of Giulia has the links and the newest join together.

| The converted text | Functions of 16,017 that keep their source |
|---|---:|
| without namespaces | 12,520 |
| with namespaces, and the long form for a method of another module (decision L of the plan of the namespaces) | 10,997 |
| with namespaces, and the plain word after an explicit import, as in Julia | 13,581 |

- The difference between the last two rows is a definition such as `get_modifier_keys(::Gesture) = ModifierKeys()` below `import ..EventModule: get_modifier_keys`. The editor has 3,063 such methods. The owner has the question.
- `export`, `using` and `import` for all 125 modules are 252 commands, which take 14 to 20 s together. The longest one takes 0.22 s.
- With the last row, 2,436 functions are left. 687 of them have a macro of the editor (`@computation` in at least 143), 528 another name, 460 another call, 414 a module in front of a name, and 160 quoted code. A function can have more than one cause.
