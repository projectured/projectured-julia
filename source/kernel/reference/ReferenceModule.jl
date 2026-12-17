"""
    ReferenceModule

References: paths into documents, and the searches that find a document or the place
of one. A reference is a linked list of typed steps (`RangeReferenceStep`,
`FieldReferenceStep`, …), forming a `Reference` (an `EmptyReference` or a
`ConcreteReference`) that addresses one location inside a document tree.
Domain-specific step types live in their own layers and register their
navigation and DSL behaviours through this module's extension seams. The two
searches of the documents also live here, `search_documents` and
`search_references`: they walk an arbitrary document with the walk of the document
layer and answer each match, or its place as a reference, so they belong with the
references they make.

The reference types/values, the `@reference_case` pattern-matching DSL, and the
`@reference` / `@reference_step` construction DSL are one module, because they are
imported together.

The module lives in twelve fragments that share this namespace:

- [`ReferenceInterface.jl`](ReferenceInterface.jl) — the contract: the `ReferenceStep` and
  `Reference` abstract types (a document's `selection` field holds a `Reference`
  or `nothing`), and the open generics higher packages add methods to
  (`get_reference_step_kind`, `evaluate_reference_step`, and the reference-step DSL
  seams).
- [`ReferenceStep.jl`](ReferenceStep.jl) — the kernel's step vocabulary
  (`RangeReferenceStep`, `FieldReferenceStep`, `TypeReferenceStep`, the `Position` a cursor
  evaluates to), each step type packaged with its own `show`, `==`, and seam
  methods.
- [`ReferencePath.jl`](ReferencePath.jl) — the path structure and its
  document-free algebra: the two path types, their constructors/accessors/
  iteration, the equality and prefix predicates, and `extend_reference` /
  `concat_references` / `get_reference_steps`.
- [`ReferenceEvaluation.jl`](ReferenceEvaluation.jl) — walking a path against a
  document (`evaluate_reference`, `get_valid_reference_prefix`,
  `is_valid_reference`) and the "types always present" invariant
  (`annotate_reference_types`, `strip_reference_types`, `fold_reference_types`,
  `get_reference_node_type`, `is_fully_typed_reference`).
- [`ReferenceSearch.jl`](ReferenceSearch.jl) — the two searches of the documents:
  `search_documents`, which answers the matches or each with its place, and
  `search_references`, which answers the places.
- [`ReferenceSyntax.jl`](ReferenceSyntax.jl) — the **Julia surface grammar of the
  DSLs**, parsed once into one step AST (`ReferenceSyntaxStep`). `@reference`,
  `@reference_case` and `@reference_rules` are *lowerings* of that AST. The string
  spelling in `ReferencePatternString.jl` has a parser of its own.
- [`ReferenceGlob.jl`](ReferenceGlob.jl) — the **glob language** (`glob_matches`):
  `*`, `?`, `{a-e}`, `{^a-e}`, `{38..47}` over a single name. It knows nothing
  about references; it is a fragment here because this is where its callers are.
- [`ReferenceCase.jl`](ReferenceCase.jl) — the `@reference_case`
  pattern-matching DSL (destructures a path against a series of
  `pattern => result` rules) plus the `when` guard.
- [`ReferenceRules.jl`](ReferenceRules.jl) — the `@reference_rules` DSL: the same
  block of arms kept as a **value** (`ReferenceRules`), which is stored, compared,
  printed and applied later with `apply_reference_rules`. Its patterns are the
  `PatStep` data `ReferenceCase.jl` lowers to, matched by an interpreter rather
  than compiled, since a rule set may be built where no macro ran.
- [`ReferencePair.jl`](ReferencePair.jl) — the **pairs** of a map between the places
  of two documents (`ReferencePair`): two patterns of the `@reference_rules` grammar,
  a relation between the values that they bind, and a kind of rest. One list of pairs
  gives the map in each direction (`find_output_reference`, `find_input_reference`).
- [`ReferencePatternString.jl`](ReferencePatternString.jl) — the **string spelling**
  of a pattern (`reference_pattern"…"`, `parse_reference_pattern`): a dotted,
  glob-style key of the kind a configuration file is written in, parsed into the
  same `PatStep` data the Julia surface lowers to. A front end, not a second
  pattern language.
- [`ReferenceBuilder.jl`](ReferenceBuilder.jl) — the `@reference` / `@reference_step`
  construction DSL (compact surface syntax for building paths).
- [`ReferencedDocument.jl`](ReferencedDocument.jl) — `ReferencedDocument`, a
  document together with the reference that reached it, which acts like the
  document; `DocumentLocator`, the address of a document; `get_parent`, the
  document that holds a part; and `get_edited_document`, which follows
  `get_edited_field` to the document a person edits.

A new node in front of a path reuses its tail; `extend_reference`, which appends
at the far end, builds a new node for each node of the base. A path node and a C
step store their dynamic values (indices, positions, the head/tail links) in
reactive `Cell`s, so callers can update those cells in place without rebuilding
the chain — a caller shifts an index in place and the change propagates to
every reader of it.

The step types are `@document [C, M]` LAYOUT FAMILIES: the values of the
kernel's run path hold no reactivity, and reactivity is for a caller that must
see a step update live. The bare name binds the C (reactive) layout, which
such a caller builds; the `M…` variants are the plain VALUES a hot path
constructs, compares and hashes — a trimmed binary resolves those statically.
The `A…` stems carry `show`/`==`/
`hash`/the seam methods, and the matchers, `fold_reference_types` and the
selection walk test the `A…` stems, so a reactive step equals and matches a
plain step holding the same values. Steps are still not addressable CONTENT —
nothing navigates into one — the document machinery is used for its layouts
alone.
"""
module ReferenceModule

using ..CellModule
using ..CellStructModule
using ..DocumentModule
using ..FaultModule
using ..ImmutableModule

# Imported to extend: a referenced document is read by these as its document.
import ..DocumentModule: get_wrapped_document, get_document

export ReferenceStep, ElementReferenceStep, PositionReferenceStep, TypeReferenceStep,
       FieldReferenceStep, Position,
       RangeReferenceStep, Reference,
       # a reference is a linked list, and these read its two ends
       get_reference_head, get_reference_tail,
       # the step layout families: the A… stems carry the shared methods, the
       # M… variants are the plain values a hot path constructs
       ARangeReferenceStep, AFieldReferenceStep, ATypeReferenceStep,
       MRangeReferenceStep, MFieldReferenceStep, MTypeReferenceStep,
       MElementReferenceStep, MPositionReferenceStep,
       make_range_reference_step, get_range_direction, get_range_ends,
       EmptyReference, ConcreteReference, extend_reference, concat_references, get_reference_steps,
       evaluate_reference, copy_reference,
       is_valid_reference, is_element_reference_step,
       is_position_reference_step, is_reference_equal, is_reference_prefix,
       ReferenceTypeMismatchException, ReferenceNotReachedException,
       get_valid_reference_prefix, annotate_reference_types, strip_reference_types,
       fold_reference_types, get_reference_node_type, is_fully_typed_reference,
       search_documents, search_references,
       get_reference_step_kind, evaluate_reference_step,
       build_reference_step, match_reference_step, match_reference_step_value,
       get_reference_step_subpath_args,
       ReferenceRules, ReferenceRule, ReferenceRuleAnswer,
       apply_reference_rules, match_reference_pattern, split_reference_by_pattern,
       build_reference_from_pattern,
       # the pairs of a map between the places of two documents
       ValueRelation, SameValueRelation, ShiftValueRelation, TableValueRelation,
       find_output_values, find_input_values,
       ReferencePair, find_output_reference, find_input_reference, find_shadowed_pair,
       glob_matches,
       parse_reference_pattern, @reference_pattern_str,
       parse_reference_path, ReferenceSyntaxField, ReferenceSyntaxIndex,
       @reference_case, @reference_rules, @reference_pattern, @reference, @reference_step,
       # a document with the reference that reached it, and the address of one
       ReferencedDocument, get_reference, DocumentLocator, find_referenced_document,
       get_edited_document, get_parent

include("ReferenceInterface.jl")
include("ReferenceStep.jl")
include("ReferencePath.jl")
include("ReferenceEvaluation.jl")
include("ReferenceSearch.jl")
include("ReferenceSyntax.jl")
include("ReferenceGlob.jl")
include("ReferenceCase.jl")
include("ReferenceRules.jl")
include("ReferencePair.jl")
include("ReferencePatternString.jl")
include("ReferenceBuilder.jl")
include("ReferencedDocument.jl")

# A `MethodError` for a plain document where a function takes a part says how to
# get a part.
__init__() = Base.Experimental.register_error_hint(_print_part_hint, MethodError)

end # module
