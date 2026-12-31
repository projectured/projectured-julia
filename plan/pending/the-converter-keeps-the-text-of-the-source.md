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
- [ ] **Step 4: a list from a rule, and a rule as an argument.** Alone and last, because an empty list can get another type without a message (decision 288 of Giulia).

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
- **The lines that the converter adds lose the brackets that no reader needs,** such as those of `if (a < b)`. The same comparison guards this.

