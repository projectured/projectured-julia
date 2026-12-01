# ============================================================================
# The expressions of a Julia file, compared by their parsed code.
#
# The runner chooses the parts of a change. A comment, a blank line and code
# that only moved change the text of a file but not its code, so they reach no
# part that runs the code. This file parses the two texts of a changed file into
# their source units, the expressions at the top of the file and of each module
# in it, and compares the units by their parsed form with no line numbers.
# ============================================================================

"""
    SourceUnit

One expression at the top of a Julia file, or at the top of a module in it:

- `kind`: `:function`, `:macro`, `:type`, `:constant`, `:export`, `:import`, `:include`,
  `:module`, or `:statement` for any other expression;
- `key`: the text that finds the same unit in the other text of a changed file: the kind,
  the module, and the name, or the signature of a method, or the whole code of a
  statement;
- `name`: the name that the unit defines, or `Symbol("")`;
- `scope`: the names of the modules around the unit in the file, each with a `.` after
  it, such as `"Outer.Inner."`, or `""` at the top of the file;
- `first` and `last`: its lines, up to the line before the next unit;
- `code`: its parsed form with no docstring and no line numbers;
- `docstring`: the parsed form of its docstring, or `nothing`.
"""
struct SourceUnit
    kind::Symbol
    key::String
    name::Symbol
    scope::String
    first::Int
    last::Int
    code::Any
    docstring::Any
end

# The parsed form `expression` with no line numbers: a line number in a block goes, and
# the line of a macro call becomes `nothing`.
function _remove_line_numbers(expression)
    expression isa LineNumberNode && return nothing
    expression isa Expr || return expression
    arguments = Any[]
    for (k, argument) in enumerate(expression.args)
        if argument isa LineNumberNode
            expression.head === :macrocall && k == 2 && push!(arguments, nothing)
            continue
        end
        push!(arguments, _remove_line_numbers(argument))
    end
    Expr(expression.head, arguments...)
end

# The name of the function that a signature defines, or `nothing`. The signature of
# `function f end` is the name alone.
function _signature_name(signature)
    signature isa Symbol && return signature
    signature isa Expr || return nothing
    signature.head === :where && return _signature_name(signature.args[1])
    signature.head === :(::) && length(signature.args) == 2 && return _signature_name(signature.args[1])
    signature.head === :call || return nothing
    callee = signature.args[1]
    callee isa Symbol && return callee
    callee isa Expr && callee.head === :. && callee.args[end] isa QuoteNode && return callee.args[end].value
    nothing
end

# The name of the type that the head of a `struct`, or of an abstract or primitive
# type, defines.
function _type_name(head)
    head isa Symbol && return head
    head isa Expr && head.head in (:<:, :curly) && return _type_name(head.args[1])
    head isa Expr && head.head === :(::) && return _type_name(head.args[1])
    Symbol("")
end

# The names that the left side of an assignment binds.
function _assigned_names(left)
    left isa Symbol && return [left]
    left isa Expr && left.head === :(::) && return _assigned_names(left.args[1])
    left isa Expr && left.head === :tuple && return reduce(vcat, map(_assigned_names, left.args); init = Symbol[])
    Symbol[]
end

_is_function_definition(expression) =
    expression isa Expr && (expression.head === :function ||
        (expression.head === :(=) && expression.args[1] isa Expr &&
         expression.args[1].head in (:call, :where, :(::)) && _signature_name(expression.args[1]) !== nothing))

# The kind, the key word and the name of the definition `expression`, with the macros
# around it, as `(kind, key, name)`; `nothing` for an expression that defines nothing.
function _definition_of(expression)
    expression isa Expr || return nothing
    head = expression.head
    if head === :macrocall && length(expression.args) >= 3
        # A macro that wraps a definition, such as `Base.@kwdef struct` or `@inline function`.
        inner = _definition_of(expression.args[end])
        inner === nothing || return inner
        return nothing
    end
    if _is_function_definition(expression)
        signature = expression.args[1]
        name = something(_signature_name(signature), Symbol(""))
        return (:function, string(_remove_line_numbers(signature)), name)
    elseif head === :macro
        name = _signature_name(expression.args[1])
        return (:macro, string(name), something(name, Symbol("")))
    elseif head === :struct
        name = _type_name(expression.args[2])
        return (:type, string(name), name)
    elseif head in (:abstract, :primitive)
        name = _type_name(expression.args[1])
        return (:type, string(name), name)
    elseif head === :const || head === :global
        names = reduce(vcat, (a isa Expr && a.head === :(=) ? _assigned_names(a.args[1]) : _assigned_names(a)
                              for a in expression.args); init = Symbol[])
        return (:constant, join(names, ","), isempty(names) ? Symbol("") : first(names))
    elseif head === :(=)
        names = _assigned_names(expression.args[1])
        isempty(names) || return (:constant, join(names, ","), first(names))
    elseif head in (:export, :public)
        return (:export, string(head, " ", join(string.(expression.args), " ")), Symbol(""))
    elseif head in (:using, :import)
        return (:import, string(_remove_line_numbers(expression)), Symbol(""))
    elseif head === :call && expression.args[1] === :include && length(expression.args) == 2
        return (:include, string(expression.args[2]), Symbol(""))
    end
    nothing
end

# Whether `expression` is a docstring around a definition: `Core.@doc "text" definition`.
function _is_documented(expression)
    expression isa Expr && expression.head === :macrocall && length(expression.args) == 4 || return false
    macro_name = expression.args[1]
    macro_name isa GlobalRef && macro_name.name === Symbol("@doc") && return true
    macro_name === Symbol("@doc") || (macro_name isa Expr && macro_name.head === :. &&
                                      macro_name.args[end] == QuoteNode(Symbol("@doc")))
end

# Whether the parsed code holds a syntax error.
function _has_syntax_error(expression)
    expression isa Expr || return false
    expression.head in (:error, :incomplete) && return true
    any(_has_syntax_error, expression.args)
end

"""
    read_source_units(text) -> Union{Vector{SourceUnit}, Nothing}

The source units of the Julia text `text`, in the order of the text; `nothing` when the
text does not parse. The units of a module follow the unit of the module, with the name
of the module in their keys.
"""
function read_source_units(text::AbstractString)
    tree = try
        Meta.parseall(text)
    catch
        return nothing
    end
    _has_syntax_error(tree) && return nothing
    units = SourceUnit[]
    seen = Dict{String, Int}()
    last_line = count(==('\n'), text) + 1
    function add!(kind, key, name, scope, first, last, code, docstring)
        key = string(kind, " ", scope, key)
        occurrence = seen[key] = get(seen, key, 0) + 1
        occurrence > 1 && (key = string(key, " #", occurrence))  # the same key again, by its order
        push!(units, SourceUnit(kind, key, name, scope, first, last, code, docstring))
    end
    function walk(block, stop, prefix)
        arguments = block.args
        for (k, expression) in enumerate(arguments)
            expression isa LineNumberNode && continue
            first = k > 1 && arguments[k - 1] isa LineNumberNode ? arguments[k - 1].line : 0
            first == 0 && continue
            next = findnext(a -> a isa LineNumberNode, arguments, k + 1)
            last = next === nothing ? stop : arguments[next].line - 1
            docstring = nothing
            if _is_documented(expression)
                docstring = _remove_line_numbers(expression.args[3])
                expression = expression.args[4]
            end
            if expression isa Expr && expression.head === :module
                name = expression.args[2]
                add!(:module, string(name), name isa Symbol ? name : Symbol(""), prefix, first, last,
                     nothing, docstring)
                walk(expression.args[3], last, string(prefix, name, "."))
                continue
            end
            code = _remove_line_numbers(expression)
            definition = _definition_of(expression)
            if definition === nothing
                add!(:statement, string(code), Symbol(""), prefix, first, last, code, docstring)
            else
                kind, key, name = definition
                add!(kind, key, name, prefix, first, last, code, docstring)
            end
        end
    end
    tree isa Expr && walk(tree, last_line, "")
    units
end

"""
    compare_source_units(old, new) -> NamedTuple

The difference of two lists of source units ([`read_source_units`](@ref)) of one file:
`removed`, the units of `old` whose key `new` has not; `added`, the units of `new` whose
key `old` has not; and `changed`, the pairs `(old, new)` with the same key whose code or
docstring differs. A unit that only moved, or whose comments or blank lines changed, is in
none of them.
"""
function compare_source_units(old::Vector{SourceUnit}, new::Vector{SourceUnit})
    by_key = Dict(unit.key => unit for unit in new)
    old_keys = Set(unit.key for unit in old)
    removed = [unit for unit in old if !haskey(by_key, unit.key)]
    added = [unit for unit in new if !(unit.key in old_keys)]
    changed = Tuple{SourceUnit, SourceUnit}[]
    for unit in old
        other = get(by_key, unit.key, nothing)
        other === nothing && continue
        (unit.code == other.code && unit.docstring == other.docstring) || push!(changed, (unit, other))
    end
    (; removed, added, changed)
end

# Whether the parsed code `expression` calls the macro `name`.
function _calls_macro(expression, name::Symbol)
    expression isa Expr || return false
    if expression.head === :macrocall
        callee = expression.args[1]
        callee === name && return true
        callee isa Expr && callee.head === :. && callee.args[end] == QuoteNode(name) && return true
    end
    any(argument -> _calls_macro(argument, name), expression.args)
end
