# Design Decisions

> **Kind:** decision · **For:** developer · **Status:** current · **Stands on:** [accepted-requirements.md](../requirement/accepted-requirements.md), [system-anatomy.md](system-anatomy.md)

This document explains the *why* behind ProjecturEd's key architectural
choices. For the *what* (module inventory, package/layer/slice structure) see the
[architecture guide](system-anatomy.md). For the full reference/selection mechanism
see the [selection deep dive](../package/kernel/selection.md).

---

## 1. Pull-based reactivity (not push-based)

The `Cell` system is **pull-based / lazy**: invalidation propagates eagerly
and marks cells stale, but recomputation happens only on read. This matches
ProjecturEd's performance strategy:

- **Laziness** — only the visible portion of a document is ever computed. A
  JSON array with 10 000 elements projects only as many rows as fit on screen.
- **The reader is event-driven** — only the projection path touched by the
  current event is traversed; off-screen projections are never invoked.

A push-based system (e.g. Observables) would eagerly recompute every
downstream dependency when any cell changes, wasting work on content that is
not visible and not relevant to the current event. Pull-based evaluation gives
the incremental recomputation for free: if a cell's value hasn't been read
since its last invalidation, no work is done.

## 2. Structural vs. value incrementality

Every domain module distinguishes two kinds of changes:

- **Value changes** — e.g. changing a JSON string's content. Invalidates only
  the leaf cell in the syntax tree and the corresponding text span. The span
  list itself stays cached; the word-wrap layout is unchanged.
- **Structural changes** — e.g. adding a JSON array element. Invalidates the
  children cell of the affected array, triggering a rebuild of that subtree's
  flat representation.

This two-level strategy avoids full-document recomputation for the common case
(editing a single field value).

## 3. Every field is a `Cell`

All domain types wrap every field in a `Cell`, even fields that rarely change
(like static delimiters). This uniform approach:

- Keeps the type hierarchy simple — no separate "static" vs "reactive" variants.
- Allows any field to become computed later without changing the type definition.
- Enables projections to be expressed as simple computations that read upstream cells.
- Makes the `@document` macro straightforward: it just intercepts
  `getproperty` / `setproperty!` to unwrap/wrap the `Cell` transparently.

The cost is a small amount of heap allocation per field. In practice this is
dominated by the rendering work and is not a bottleneck.

## 4. Multiple dispatch for projections

Julia's multiple dispatch is a natural fit for ProjecturEd's
**type-dispatch projection** pattern. `print_document` dispatches on the
concrete projection struct *and* the input document type — no visitor pattern,
no explicit type-case, no abstract method table.

```julia
function print_document(p::JsonStringToSyntaxLeaf, rec, s::JsonString, ctx::PrinterContext)
    ...
end

function print_document(p::JsonArrayToSyntaxNode, rec, a::JsonArray, ctx::PrinterContext)
    ...
end
```

`TypeDispatchingProjection` wraps a map of `Type → Projection` and uses Julia's
`typeof` to select the right sub-projection at runtime. For the common recursive
case `RecursiveProjection` passes itself as the `recursion` argument, so the
inner projection can recurse without knowing about the outer wrapper.

## 5. Module-per-domain / module-per-projection

Each domain and each projection lives in its own `module`. This mirrors
ProjecturEd's principle that domains are independent of each other and of
projections. Dependencies are explicit: `JsonToSyntax` imports from `Json` and
`Syntax`, and has no reference to `Text` or `Graphics`.

The trade-off is verbosity in `Projectured.jl` (the root module that assembles
them all), but it prevents accidental coupling and makes the dependency graph
auditable.

## 6. `print_document` returns an IO map

Rather than returning just the output document, every `print_document` method
returns an `IoMap` that carries both the input and the output (and any
additional mapping data the reader needs). This ensures the reader always has
access to both contexts without any additional bookkeeping.

`ChainingProjection` collects all step IO maps into
`ChainingIoMap.step_iomaps`, enabling the reader to walk backward
through each step:

```julia
function read_intent(seq, recursion, change::Intent, iomap)
    change = read_intent(seq.projections[end], recursion, change, iomap.step_iomaps[end])
    for i in (n-1):-1:1
        change.operation === nothing && return change
        change = read_intent(seq.projections[i], recursion, change, iomap.step_iomaps[i])
    end
    return change
end
```

## 7. Shared selection cell

For a simple leaf pipeline (e.g. `JsonString → SyntaxLeaf → Text`), the
printer passes the *same* `selection::Cell` object from the `JsonString` struct
through to the `SyntaxLeaf` and on to the `Text`. All three objects reference
the same `Cell` instance.

When `evaluate_operation` writes `doc.selection[] = new_path`, the change is
immediately visible at every projection level without any wiring, because the
`Text.selection` computed cell reads `leaf.selection` which reads
`json_string.selection` — they are the same cell. The cursor redraws
automatically.

This optimisation is valid for *leaf-to-leaf* projections where the input and
output selection formats are identical. For compound projections (arrays,
objects) each child document manages its own `selection` cell and
`set_selection!` sets them individually. See
[Selection projection under recursion](../package/kernel/selection.md#selection-projection-under-recursion).

## 8. `ProjectionReferenceStep` for projection-introduced elements

When the cursor moves onto a character introduced by a projection (e.g. the
`"` delimiters of a JSON string), there is no corresponding index in the JSON
document to point to. Rather than clamping or skipping these positions, the
reference path contains a `ProjectionReferenceStep` step:

```julia
struct ProjectionReferenceStep <: ReferenceStep
    projection::Any             # which projection introduced this element
    output_path::Reference  # where within that projection's output
end
```

This allows the editor to represent a cursor on the opening `"` as:
```
ProjectionReferenceStep(json_string_proj, FieldReferenceStep("open") + PositionReferenceStep(0))
```

The reader translates this back: a `ProjectionReferenceStep` to the
`open` field means the cursor is on the delimiter, not in the value, so no
JSON-domain path can represent it. The reader keeps the `ProjectionReferenceStep`
as-is and stores it in the `JsonString.selection`.

## 9. `KeyPress` abstraction

SDL keysyms are converted to a `KeyDown(key::Symbol, modifiers::ModifierKeys)`
struct in the backend before being passed to `read_intent`. This decouples
projections from the SDL backend — a future terminal or web backend produces
the same events, and projection reader code stays unchanged.

## 10. Propagation starts at a write and stops at plain data that stays the same

When a cell that holds a value is written, the engine marks its direct readers
invalid and every cell below them maybe invalid. There is no `old == new` check.
The engine computes on a read, and a read sees the state after the last write.

Propagation stops at plain data that stays the same, by one test in two places.
Plain data is a value that is `isbits`, a `String` or a `Symbol`. Such a value
can not change inside, so `===` proves that no reader can see a difference, and
the test needs no `==` of a document payload.

- A write of plain data `===` to the value of a cell that holds no computation
  invalidates nothing.
- A computation that gives plain data `===` to the value that it gave before
  leaves the cells below it that wait for a check. A read of such a cell brings
  the cells that it read up to date in the order of the reads, and the cell
  computes only when one of them gave a new value.

A mutable value can change inside, so a write of the same mutable object, and a
computation that gives a mutable value, count as a change.
`invalidate_cell!(cell)` makes the readers compute again with no write, for a
change that a write does not show.

The reason for the stop is the cost of a view that depends on many cells. A
change of the state of the edits of one file made the table of a roster of 200
files place every row again, 2282 computations, though no size changed; with the
stop it computes 8, and the backend paints one cell in place of the pane. A check
at each read of a maybe invalid cell costs about 0.02 ms in a step of typing, and
no result of any suite changed. The measure is in
`plan/done/computed-cell-stop-measure.md`.

The reason for `===` of plain data, and not `==`, is simplicity and
predictability. A `==` of an arbitrary document payload can cost as much as the
computation, and has no clear meaning for many payloads. The old value is in the
cell already, so the stop needs no memory more than a cell has, and a cell that
was never pulled has no reader that could need it. The cost model stays easy to
reason about: work is proportional to what is written, then pulled, and then
changed. The practical consequence to keep in mind is that writing a mutable
value to the cell that holds it is **not** free. For example, a printer that rewrites
`selection` every frame pays to recompute the whole subtree that reads it. See
[the reactive invariants](../package/kernel/cell.md#invariants-the-engine-relies-on).

---

## 11. The tool set is a layer of the kernel

**Decision:** the functions a language model can call live in `source/kernel/tool/`, beside the document, the projection and the editor layers, not in a package beside the editor.

**Why:** a model that changes data must make the same change a key press makes. A tool that sits outside the kernel can only reach the editor through whatever the editor exports, and the shortest path from there is text. Inside the kernel, a tool builds an `Operation` and hands it to `evaluate_operation`, which is what a reader does at the end of every key press. So a change by a model is the same kind of change as a change by a person: the same test covers both, and a projection that maps an edit back needs no second path.

**The cost:** the kernel carries the tool layer even when no model is loaded. It is small, and it holds no model and no network code: a backend package (`ProjecturedOllama`, `ProjecturedAnthropic`) brings those.

## 12. One tool set, for the assistant and for an external client

**Decision:** `ToolSet` is registered once, by `register_default_tools!`. The assistant in the window reads it, and `ProjecturedMCP` renders the same set for a client over MCP.

**Why:** the two clients ask the same questions — what is in this data, what function does this, change that. Two sets would answer them differently, and the difference would show up as a model that works in the window and fails over MCP. One set also means a tool that an application adds — a domain function, a guide root — is there for both clients with no second registration, if the application adds it before the MCP server starts.

**The cost:** the set is the widest surface either client needs, so a tool that only one of them can use is still offered to both. The tool says in its own description when it needs a running window.

## 13. The core tool runs Julia, instead of a fixed list of commands

**Decision:** `execute_julia_code` runs Julia in the process of the editor, with `editor` bound. There is no fixed list of "insert element", "rename field", "sort by key" tools.

**Why:** a fixed list is a second API that has to grow with the first one. The editor already has an API — the documents, the references, the operations — and a model that can read it can call it. `search_api` and `read_function_documentation` are what make that possible: the model finds the name and the signature, and then calls it.

**The cost:** the model can run anything the process can run, so this is not a sandbox. It is the right trade for a tool a developer runs on their own machine, and it is the reason the MCP server listens on the loopback address only.

## Key differences from the original ProjecturEd (Common Lisp)

| Aspect | Original (Lisp) | Julia reimplementation |
|---|---|---|
| Language | Common Lisp, CLOS | Julia, multiple dispatch |
| Reactivity | `computed-class` MOP slots | Explicit `Cell` with `@computation` |
| Struct magic | Computed slots via metaclass | `@document` macro + `Cell` wrapping |
| Projections | CLOS generic functions | Lightweight structs + `print_document` dispatch |
| Selection cells | Shared by reference | Shared by reference (same approach) |
| `ProjectionReferenceStep` | Different mechanism | `ProjectionReferenceStep` step in path |
| Scope | Dozens of domains | Complete end-to-end path + expanding |
