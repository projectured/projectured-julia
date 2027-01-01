# Fragment of `NaturalModule`.
#
# The tables the **natural projection** is built from.
#
# A domain declares its notation with a method of `make_syntax_projection`. What
# is here is the keyed form, which a domain uses when one key carries several
# rows, and the fallback — plus the three `*_entries` functions, of which the
# syntax one also gives a row for each method of that seam.
#
# The natural projection renders almost any document to graphics. To do that it
# needs one dispatch entry per domain — a `JsonDocument` goes to `JsonToSyntax`, a
# `GraphGraph` goes to the two graph stages — and a table that named every domain
# would put the renderer above all of them. So the renderer declares the tables
# and each domain adds its own rows, in a file it already has. This is the same
# seam `NaturalModule` uses for natural text, one level up: a
# type key instead of an instance key.
#
# There are three tables. Two are the ways a domain becomes graphics:
#
# - **to-syntax** — the domain has a `*ToSyntax` projection and the shared
#   `Syntax → Text → Graphics` tail draws it. This is most domains.
# - **to-graphics** — the domain draws itself, because a page of blocks or a
#   diagram is not a syntax tree. Its rows also get the backend's text measure.
#
# The third is the **fallback**: what to draw for a document no row claimed.
# Nothing in this slice gives one, so a renderer draws what it was taught and an
# error message for the rest. `ProjecturedPlatform` gives the reflection tail, and
# a session that never loads it never carries it.
#
# Each table is a function with a method for each domain, for the key of the
# domain: `make_natural_graphics_rows(::Val{:chart}; measure, appearance)`. A
# reader calls the method of each key, in the order of the keys
# (`collect_method_keys`), on every table build with the `Appearance` of the
# editor, so each table has its own projection instances and each instance takes
# the scaled theme of its domain from that editor. The renderers of one window share
# one table (`make_natural_rows`), and two windows share none.

"""
    make_natural_syntax_rows(::Val{key}; appearance) -> Vector{Pair{Type,Any}}

The to-syntax rows of the domain `key`: how its documents become syntax for the
natural renderer. A domain adds a method for its key. The rows serve the renderer
only: the notation that [`make_natural_projection`](@ref) reads is
[`make_syntax_projection`](@ref).
"""
function make_natural_syntax_rows end

"""
    make_natural_graphics_rows(::Val{key}; measure, appearance) -> Vector{Pair{Type,Any}}

The to-graphics rows of the domain `key`: how its documents become graphics
**directly**, without the syntax tail — a page of blocks, a diagram, a typeset
formula. `measure::TextMeasure` is the backend's text measure, and `appearance`
the `Appearance` of the editor. A domain adds a method for its key.
"""
function make_natural_graphics_rows end

"""
    make_natural_fallback_rows(::Val{key}; measure, font, wrap, appearance) -> Vector{Pair{Type,Any}}

The rows of the fallback `key`: what to draw for a document that no row of the
other two tables claims. What a fallback covers is its own decision —
`ProjecturedPlatform` gives the reflection tail under `Any`, and the placeholder
types that only its leaves can draw.

**This slice has no method, and that is the point.** With no fallback the
renderer draws what it was taught and an error message for everything else. A
session that wants a document of any shape drawn as reflected syntax loads the
package that can do it.
"""
function make_natural_fallback_rows end

"""
    get_natural_syntax_entries(; appearance) -> Vector{Pair{Type,Any}}

Every to-syntax row, built now with `appearance`: the rows of each key of
[`make_natural_syntax_rows`](@ref) in the order of the keys, then a row for each
type that has a method of `make_syntax_projection` ([`get_natural_entries`](@ref)).
"""
function get_natural_syntax_entries(; appearance::Appearance)
    out = Pair{Type,Any}[]
    for key in collect_method_keys(make_natural_syntax_rows)
        for pr in make_natural_syntax_rows(Val(key); appearance = appearance)
            push!(out, Pair{Type,Any}(first(pr), last(pr)))
        end
    end
    append!(out, get_natural_entries(; appearance = appearance))
    out
end

"""
    get_natural_graphics_entries(; measure, appearance) -> Vector{Pair{Type,Any}}

Every to-graphics row, built now against `measure` and `appearance`: the rows of
each key of [`make_natural_graphics_rows`](@ref), in the order of the keys.
"""
function get_natural_graphics_entries(; measure::TextMeasure, appearance::Appearance)
    out = Pair{Type,Any}[]
    for key in collect_method_keys(make_natural_graphics_rows)
        for pr in make_natural_graphics_rows(Val(key); measure = measure, appearance = appearance)
            push!(out, Pair{Type,Any}(first(pr), last(pr)))
        end
    end
    out
end

"""
    get_natural_fallback_entries(; measure, font, wrap, appearance) -> Vector{Pair{Type,Any}}

Every fallback row, built now: the rows of each key of
[`make_natural_fallback_rows`](@ref), in the order of the keys. Empty when no
loaded package gives a fallback.
"""
function get_natural_fallback_entries(; measure::TextMeasure, font, wrap, appearance::Appearance)
    out = Pair{Type,Any}[]
    for key in collect_method_keys(make_natural_fallback_rows)
        for pr in make_natural_fallback_rows(Val(key); measure = measure, font = font, wrap = wrap,
                                             appearance = appearance)
            push!(out, Pair{Type,Any}(first(pr), last(pr)))
        end
    end
    out
end
