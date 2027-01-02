# Gives the converted text of a definition the form of its source: its comments, its docstring, its line breaks and its short forms.
#
# The converter writes its text without a look at the form of the source. This file compares the two texts as trees of the parser of
# Julia, which gives the place of each part. A part with the same tree gets the text of the source. A part with the same shape keeps the
# source around the values that differ, and each other part gets the converted text. The result has the tree of the converted text, or it
# is not used. So a fault here can cost a comment, and it changes no method.

# The statement of a definition.

"The statement of the source that makes the definition, or `nothing` for one that the converter adds."
function find_source_part(names::ProgramNames, definition::Definition)
    definition.macro_name !== ADDED && isfile(definition.file) || return nothing
    file = get!(() -> read_source_file(definition.file), names.source_files, definition.file)
    found = filter(part -> definition.line in part.lines, file.parts)
    is_same(part) = remove_lines(Expr(get_documented_node(part.node))) == remove_lines(definition.written)
    has_same_name(part) = definition.macro_name !== nothing || get_defined_code(Expr(get_documented_node(part.node))) == get_defined_code(definition.written)
    place = something(findfirst(is_same, found), findlast(has_same_name, found), Some(nothing))
    return place === nothing ? nothing : found[place]
end

"The head of a definition with the code that says what it defines: the function of a method, the head of a type, or the name of a constant."
function get_defined_code(x)
    get_head(x) in (:function, :(=)) && (call = get_signature_call(x.args[1]); return (:method, get_head(call) === :call ? remove_lines(call.args[1]) : call))
    return (get_head(x), get_head(x) === :struct ? x.args[2] : get_head(x) === :const ? find_constant_name(x) : nothing)
end

"The definition behind a docstring, or the node itself."
get_documented_node(node::SourceNode) = kind(node) == K"doc" ? get_documented_node(last(get_parts(node))) : node

"Choose the definition of each statement of the source that gets its comments: a type before a method, and else the first one."
function choose_carriers!(names::ProgramNames, definitions)
    for definition in definitions
        part = find_source_part(names, definition)
        part === nothing && continue
        (part.carrier === nothing || makes_type(definition) && !makes_type(part.carrier)) && (part.carrier = definition)
    end
    return nothing
end

# The long form of a text.

"""
The marks of Julia that Giulia keeps in a text. The converter drops each other one of `HINT_MACROS`. `GC.@preserve items value` is no hint in Giulia:
it keeps an array alive while the program uses the address of it.
"""
const KEPT_MARKS = Set{Symbol}(Symbol.(("@inline", "@noinline", "@inbounds", "@propagate_inbounds", "@simd", "@nospecialize", "@preserve")))

"The signs with a second form."
const SECOND_SIGNS = Dict{Symbol, Symbol}(:≤ => :<=, :≥ => :>=, :≠ => :!=, :÷ => :div, :% => :rem)

"""
The code `x` with each short form in its long one, as Giulia reads it. Two texts with one long form have the same meaning in Giulia. `is_used` says
whether something uses the value of `x`.
"""
function make_long_form(x, is_used::Bool = true)
    x isa Union{UInt8, UInt16, UInt32} && return Expr(:call, Symbol(typeof(x)), Int(x))
    x isa Float32 && return Expr(:call, :Float32, Float64(x))
    x isa Symbol && return get(SECOND_SIGNS, x, x)
    x isa Expr || return x
    head = x.head
    items = filter(item -> !(item isa LineNumberNode), x.args)
    head in (:quote, :inert) && return Expr(head, map(remove_lines, items)...)
    if head === :macrocall
        get_macro_name(items[1]) in HINT_MACROS && return make_long_form(items[end], is_used)
        # A read of an atomic field is a plain read in the converted text.
        get_macro_name(items[1]) === Symbol("@atomic") && length(items) == 2 && is_field(items[2]) && return make_long_form(items[2], is_used)
        get_macro_name(items[1]) === Symbol("@r_str") && return Expr(:call, :Regex, items[2:end]...)
        get_macro_name(items[1]) === Symbol("@cmd") && return Expr(head, items[1], replace(items[2], r"\$([A-Za-z_]\w*)" => s"$(\1)"))      # `$name` and `$(name)` are one form
        return Expr(head, items[1], map(make_long_form, items[2:end])...)
    elseif head === :comparison && length(items) > 3
        pairs = [Expr(:call, items[place], items[place-1], items[place+1]) for place in 2:2:length(items)]
        return make_long_form(foldr((left, right) -> Expr(:&&, left, right), pairs))
    elseif haskey(COMPOUND_OPERATORS, head)
        return make_long_form(Expr(:(=), items[1], Expr(:call, COMPOUND_OPERATORS[head], items...)))
    elseif head === :function && length(items) == 2 || is_short_method(x) || head === :->
        signature = head === :-> && get_head(items[1]) !== :tuple ? Expr(:tuple, items[1]) : items[1]
        body = Expr(:block, items[2].args[2:end]...)                   # the first part is the line of the function itself
        return Expr(:function, make_long_signature(signature), head === :function ? make_long_form(body, false) : make_given_value(body, :value))
    elseif head === :do
        call = items[1]
        options, values = filter(is_options, call.args[2:end]), filter(!is_options, call.args[2:end])
        closure = Expr(:function, items[2].args[1], Expr(:block, LineNumberNode(0), items[2].args[2].args...))
        return make_long_form(Expr(call.head, call.args[1], options..., closure, values...))
    elseif head === :for
        lists = get_loop_parts(items[1])
        length(lists) > 1 && return make_long_form(Expr(:for, lists[1], Expr(:for, Expr(:block, lists[2:end]...), items[2])))
        return Expr(:for, make_long_form(lists[1]), make_long_form(items[2], false))
    elseif head === :while
        return Expr(:while, make_long_form(items[1]), make_long_form(items[2], false))
    elseif head === :block
        return make_statement_list([make_long_form(item, is_used && place == length(items)) for (place, item) in enumerate(items)])
    elseif head in (:if, :elseif)
        return Expr(:if, make_long_form(items[1]), (make_long_form(item, is_used) for item in items[2:end])...)
    elseif head === :try                                                                                          # the fourth part is the `finally`
        return Expr(:try, (make_long_form(item, is_used && place != 4) for (place, item) in enumerate(items))...)
    elseif head === :let
        return Expr(:let, make_long_form(items[1]), make_long_form(items[2], is_used))
    elseif head === :return && !isempty(items)
        return make_given_value(items[1], :return)
    elseif head in (:&&, :||) && !is_used
        test = make_long_form(items[1])
        return Expr(:if, head === :&& ? test : Expr(:call, :!, test), make_long_form(items[2], false))
    elseif head === :call
        keywords = filter(item -> get_head(item) === :kw, items)
        options = [keywords; reduce(vcat, (item.args for item in items if is_options(item)); init = Any[])]
        options = [option isa Symbol ? Expr(:kw, option, option) : option for option in options]
        values = filter(item -> !(get_head(item) in (:kw, :parameters)), items)
        if length(values) > 3 && isempty(options) && values[1] in (:+, :*) && !any(value -> get_head(value) === :..., values)
            return make_long_form(foldl((left, right) -> Expr(:call, values[1], left, right), values[2:end]))      # `a + b + c` adds from the left
        end
        return Expr(:call, map(make_long_form, values)..., (Expr(:parameters, map(make_long_form, options)...) for _ in 1:!isempty(options))...)
    elseif head === :tuple && length(items) == 1 && is_options(items[1])
        return Expr(:tuple, map(make_named_part, items[1].args)...)
    end
    return Expr(head, map(make_long_form, items)...)
end

"The long form of a part of `(; count, box.width, height = 2)`, which is `(count = count, width = box.width, height = 2)`."
function make_named_part(x)
    name = get_head(x) === :. && x.args[2] isa QuoteNode ? x.args[2].value : x
    return name isa Symbol ? Expr(:(=), name, make_long_form(x)) : Expr(get_head(x) === :kw ? :(=) : x.head, map(make_long_form, x.args)...)
end

"The head of a method. A name behind its `;` is an argument without a default value, and in a call it is an argument with a value."
make_long_signature(x) = get_head(x) === :kw ? Expr(:kw, make_long_signature(x.args[1]), make_long_form(x.args[2])) : x isa Expr && x.head in (:call, :parameters, :tuple, :where, :(::)) ?
    Expr(x.head, map(make_long_signature, filter(item -> !(item isa LineNumberNode), x.args))...) : make_long_form(x)

"""
The long form of `x`, whose value the function gives. `head` is `:value` for one behind a `=` or a `->`, and `:return` for one behind a `return`. Behind a `=`, a
block of lines gives a value only with a `return`, and `(a; b)` gives its last one. The parser puts no line before the first statement of `(a; b)`.
"""
function make_given_value(x, head::Symbol)
    items = x isa Expr ? filter(item -> !(item isa LineNumberNode), x.args) : []
    if get_head(x) === :block && !isempty(items) && !has_first_line(x)
        steps = [make_long_form(item, false) for item in items[1:end-1]]
        return make_statement_list([steps; make_given_value(items[end], head)])
    elseif get_head(x) === :if && length(items) == 3 && !(has_first_line(items[2]) && (has_first_line(items[3]) || get_head(items[3]) === :elseif))
        return Expr(:if, make_long_form(items[1]), make_given_value(items[2], head), make_given_value(items[3], head))
    elseif get_head(x) === :macrocall && get_macro_name(items[1]) in HINT_MACROS
        return make_given_value(items[end], head)
    elseif get_head(x) === :let && head === :return
        return Expr(:let, make_long_form(items[1]), make_let_value(items[2]))
    elseif get_head(x) === :return || head === :value && get_head(x) in (:block, :if, :for, :while, :let, :try)
        return make_long_form(x, false)
    end
    return Expr(head, make_long_form(x))
end

"The long form of the body of a `let` behind a `return`: its last statement gives the value."
function make_let_value(x)
    items = get_head(x) === :block ? filter(item -> !(item isa LineNumberNode), x.args) : [x]
    isempty(items) && return Expr(:return, nothing)
    return make_statement_list([[make_long_form(item, false) for item in items[1:end-1]]; make_given_value(items[end], :return)])
end

has_first_line(x) = get_head(x) === :block && !isempty(x.args) && x.args[1] isa LineNumberNode

"The statements as one block, without the blocks between them."
function make_statement_list(parts)
    parts = reduce(vcat, (get_head(part) === :block ? part.args : Any[part] for part in parts); init = Any[])
    return length(parts) == 1 ? parts[1] : Expr(:block, parts...)
end

"The long form of the whole text, or `nothing` when Julia can not read it."
function read_long_form(text::String)
    try
        return make_long_form(Expr(parse_source(text)))
    catch exception
        exception isa JuliaSyntax.ParseError || rethrow()
        return nothing
    end
end

"""
Whether the long form `source` has the meaning of the long form `written` of a converted text. A value behind a `=` or a `->` is the same as one behind a `return`. When
the converted text has only a call there, the call gives no value, so the call behind a `=` gives none either.
"""
function has_same_meaning(source, written)
    head, written_head = get_head(source), get_head(written)
    if head === :value && !(written_head in (:value, :return))
        return written_head in (:call, :(=)) && has_same_meaning(source.args[1], written)
    elseif head in (:value, :return) && written_head in (:value, :return)
        return all(splat(has_same_meaning), zip(source.args, written.args))
    end
    source isa Expr && written isa Expr || return isequal(source, written) && typeof(source) == typeof(written)
    return head === written_head && length(source.args) == length(written.args) && all(splat(has_same_meaning), zip(source.args, written.args))
end

has_same_form(source::SourceNode, written::SourceNode, is_used::Bool = true) =
    has_same_meaning(make_long_form(Expr(source), is_used), make_long_form(Expr(written), is_used))

# The parts of a source text and of a converted text that belong together.

"The statements of a block of the converted text. `gives_value` says that the last one is the value behind a `->`, which has no `return`."
struct WrittenStatements
    nodes::Vector{SourceNode}
    gives_value::Bool
end

"A part of the source with the part of the converted text that says what stands there."
const PartPair = Tuple{SourceNode, Union{SourceNode, WrittenStatements}}

list_statements(node::SourceNode) = WrittenStatements(kind(node) == K"block" ? get_parts(node) : SourceNode[node], false)

"The statements of the body of the function `node`."
function list_body_statements(node::SourceNode)
    body = get_parts(node)[2]
    is_block = kind(body) == K"block"
    return WrittenStatements(is_block ? get_parts(body) : SourceNode[body], kind(node) == K"->" && (!is_block || has_flags(body, JuliaSyntax.PARENS_FLAG)))
end

is_closure_node(node::SourceNode) = kind(node) == K"->" || kind(node) == K"function" && length(get_parts(node)) == 2 && kind(get_parts(node)[1]) == K"tuple"
is_infix(node::SourceNode) = kind(node) == K"call" && JuliaSyntax.is_infix_op_call(node)
is_prefix_operator(node::SourceNode) = kind(node) == K"call" && JuliaSyntax.is_prefix_op_call(node)

"""
The parts of the source `source` that can differ from the converted text `written` of the same shape, or `nothing` for another shape. This is the table of the short
forms: each branch says how the parts of a short form belong to those of its long one.
"""
function match_parts(source::SourceNode, written::SourceNode)::Union{Vector{PartPair}, Nothing}
    from, to = kind(source), kind(written)
    parts, texts = get_parts(source), get_parts(written)
    (is_leaf(source) || is_open_operator_call(source)) && return nothing
    if from == K"function" && length(parts) == 2 && to == K"function" && length(texts) == 2 || is_closure_node(source) && is_closure_node(written)
        body = match_body(parts[2], list_body_statements(written))
        return body === nothing ? nothing : PartPair[(parts[1], texts[1]), body]
    elseif from == K"call" && !isempty(parts) && kind(parts[end]) == K"do"
        return match_do_block(parts, texts)
    elseif from == K"op=" && to == K"=" && length(parts) == 3 && is_infix(texts[2]) && length(get_parts(texts[2])) == 3
        place, sign, value = get_parts(texts[2])
        is_same = has_same_form(texts[1], place) && make_long_form(Expr(sign)) == make_long_form(Expr(parts[2]))
        return is_same ? PartPair[(parts[1], texts[1]), (parts[3], value)] : nothing
    elseif from in KSet"&& ||" && to == K"if" && length(texts) == 2
        test, statements = texts[1], list_statements(texts[2]).nodes
        length(statements) == 1 || return nothing
        from == K"&&" && return PartPair[(parts[1], test), (parts[2], statements[1])]
        is_negated = is_prefix_operator(test) && get_text(get_parts(test)[1]) == "!"
        return is_negated ? PartPair[(parts[1], get_parts(test)[2]), (parts[2], statements[1])] : nothing
    elseif from == K"comparison" && length(parts) == 5 && to == K"&&" && all(is_infix, texts)
        (first_value, _, middle), (same, _, last_value) = map(get_parts, texts)
        return has_same_form(middle, same) ? PartPair[(parts[1], first_value), (parts[3], middle), (parts[5], last_value)] : nothing
    elseif from == K"call" && is_infix(source) && length(parts) > 3 && is_infix(written)
        values = list_operands(written, length(parts) - 1)
        return length(values) == length(parts) - 1 && has_same_form(parts[2], texts[2]) ? PartPair[(parts[1], values[1]), zip(parts[3:end], values[2:end])...] : nothing
    elseif from == K"call" && to == K"call" && any(part -> kind(part) == K"=", parts) && !isempty(texts) && kind(texts[end]) == K"parameters"
        return match_keywords(parts, texts)
    elseif from == K"for" && to == K"for" && length(get_parts(parts[1])) > 1
        return match_loops(parts, texts)
    elseif from == K"elseif" && to == K"block" && length(texts) == 1
        return match_parts(source, texts[1])
    elseif from == K"return" && to == K"if" && length(parts) == 1 && kind(parts[1]) == K"?"
        return match_parts(parts[1], written)
    elseif from == K"?" && to in KSet"if elseif" && length(texts) == 3
        return match_choice(parts, texts)
    end
    has_same_kind = from == to || from == K"elseif" && to == K"if"
    has_same_kind && length(parts) == length(texts) && is_infix(source) == is_infix(written) && is_prefix_operator(source) == is_prefix_operator(written) || return nothing
    from == K"struct" && has_flags(source, JuliaSyntax.MUTABLE_FLAG) != has_flags(written, JuliaSyntax.MUTABLE_FLAG) && return nothing
    return PartPair[(part, kind(part) == K"block" && kind(text) == K"block" ? list_statements(text) : text) for (part, text) in zip(parts, texts)]
end

"""
The parts of a call with keywords that stand in front of its `;`, or that have no `;` at all, as in `f(size = 1)`. The converted text has each keyword behind the `;`.
"""
function match_keywords(parts, texts)::Union{Vector{PartPair}, Nothing}
    is_keyword(part) = kind(part) == K"="
    has_options = kind(parts[end]) == K"parameters"
    listed = has_options ? parts[1:end-1] : parts
    options = get_parts(texts[end])
    keywords = [filter(is_keyword, listed); has_options ? get_parts(parts[end]) : SourceNode[]]
    values = filter(!is_keyword, listed)
    length(values) == length(texts) - 1 && length(keywords) == length(options) || return nothing
    return sort!(PartPair[zip(values, texts[1:end-1])...; zip(keywords, options)...]; by = pair -> get_first(pair[1]))
end

"The values of `(a + b) + c`, where the source has `a + b + c`. The list has at most `count` values."
function list_operands(node::SourceNode, count::Int)
    values = get_parts(node)
    count > 2 && is_infix(values[1]) && get_text(get_parts(values[1])[2]) == get_text(values[2]) || return [values[1]; values[3:end]]
    return [list_operands(values[1], count - length(values) + 2); values[3:end]]
end

"The parts of `test ? a : b` as the value of a function, where each branch of the converted text has a `return`."
function match_choice(parts, texts)::Union{Vector{PartPair}, Nothing}
    pairs = PartPair[(parts[1], texts[1])]
    for (part, text) in zip(parts[2:3], texts[2:3])
        pair = match_body(part, list_statements(text))
        pair === nothing && return nothing
        push!(pairs, pair)
    end
    return pairs
end

"The body of a function, or another part that gives its value. A body of one expression gives its value without a `return`, so the converted text must have one statement."
function match_body(source::SourceNode, statements::WrittenStatements)::Union{PartPair, Nothing}
    kind(source) == K"block" && return (source, statements)
    length(statements.nodes) == 1 || return nothing
    statement = statements.nodes[1]
    kind(statement) == K"return" && return isempty(get_parts(statement)) ? nothing : (source, get_parts(statement)[1])
    is_choice = kind(source) == K"?" && kind(statement) in KSet"if elseif" && match_parts(source, statement) !== nothing
    is_same_block = kind(source) == kind(statement) && kind(source) in KSet"let if try"         # its `return` stands inside
    return statements.gives_value || is_choice || is_same_block || kind(statement) in KSet"call =" ? (source, statement) : nothing
end

"The parts of `f(a) do x … end`, where the converted text has the function as the first value of the call."
function match_do_block(parts, texts)::Union{Vector{PartPair}, Nothing}
    length(parts) == length(texts) && length(texts) > 1 || return nothing
    place = findfirst(is_closure_node, texts)
    place === nothing && return nothing
    values = [texts[1:place-1]; texts[place+1:end]]
    closure = get_parts(texts[place])
    signature, body = get_parts(parts[end])
    return PartPair[zip(parts[1:end-1], values)..., (signature, closure[1]), (body, list_body_statements(texts[place]))]
end

"The parts of a loop over more than one list, where the converted text has one loop in the other."
function match_loops(parts, texts)::Union{Vector{PartPair}, Nothing}
    pairs = PartPair[]
    lists = get_parts(parts[1])
    for (place, list) in enumerate(lists)
        iteration, body = texts
        length(get_parts(iteration)) == 1 || return nothing
        push!(pairs, (list, get_parts(iteration)[1]))
        place == length(lists) && return push!(pairs, (parts[2], list_statements(body)))
        statements = get_parts(body)
        length(statements) == 1 && kind(statements[1]) == K"for" || return nothing
        texts = get_parts(statements[1])
    end
    return nothing
end

# The text of the parts.

"""
One definition on its way to the form of its source. `words` has the words of each statement that the search for equal statements compared.
`changes` says what the text has in another form than the source.
"""
struct SourceForm
    words::IdDict{SourceNode, Dict{String, Int}}
    changes::Vector{String}
end

SourceForm() = SourceForm(IdDict{SourceNode, Dict{String, Int}}(), String[])

const NEW_RETURN = "a `return` in front of a value"
const NEW_LINE = "a line that the converter adds"
const EMPTY_RETURN = "a new line with `return` at the end"
const FULL_RETURN = "a `return nothing` for a `return`"

"The changes that only say with a `return` what the function gives."
const RETURN_CHANGES = [NEW_RETURN, EMPTY_RETURN, FULL_RETURN]

const LOST_STATEMENT = "a statement that goes away"
const LOST_MARK = "a mark of Julia that goes away"
const LONG_METHOD = "the long form of a short method"
get_added_line(statement::SourceNode) = strip(get_text(statement)) in ("return nothing", "return true", "return false") ? EMPTY_RETURN : NEW_LINE
get_change(source::SourceNode) = kind(source) == K"return" && isempty(get_parts(source)) ? FULL_RETURN : string("another text for a part: `", kind(source), "`")

"The parts of a statement that no other text can take the place of, because the keyword of the statement around them stands in them."
const BOUND_KINDS = KSet"block elseif else catch finally do parameters"

"""
The text of the source `source` with the values of the converted text `written`, or `nothing` when the two have no common shape. `is_used` says
whether something uses the value.
"""
function write_joined_form(form::SourceForm, source::SourceNode, written::SourceNode, is_used::Bool = true)::Union{String, Nothing}
    if kind(written) == K"return" && kind(source) != K"return" && !isempty(get_parts(written)) && kind(source) != K"doc" && !is_mark(source)
        value = write_joined_form(form, source, get_parts(written)[1])
        value === nothing || push!(form.changes, NEW_RETURN)
        return value === nothing ? nothing : string("return ", value)
    end
    if is_mark(source) && !is_kept_mark(source)
        push!(form.changes, LOST_MARK)
        return write_joined_form(form, last(get_parts(source)), written, is_used)
    end
    has_same_form(source, written, is_used) && !has_refused_text(source) && return get_text(source)
    is_short_keyword(source, written) && return get_text(source)
    has_refused_frame(source) && return nothing
    pairs = kind(source) == K"doc" || is_mark(source) ? PartPair[(last(get_parts(source)), written)] : match_parts(source, written)
    if is_short_method_node(source) && kind(written) == K"function" && !is_closure_node(written) && (pairs === nothing || has_typed_result(written) || needs_lines(last(pairs)...))
        return write_long_method(form, source, written)
    end
    pairs === nothing && return nothing
    change_count = length(form.changes)
    text = write_joined_parts(form, source, pairs, is_used)
    # A method in one line, as in `f(x) = (a; b)`, has no place for a statement of more than one line, and its block gives its value without a `return`.
    is_block = is_short_method_node(source) && kind(get_parts(source)[2]) == K"block"
    is_wide = is_block && (text === nothing || !occursin('\n', get_text(source)) && occursin('\n', text) || has_return(get_returned_node(last(list_body_statements(written).nodes))))
    (is_wide || text === nothing) && resize!(form.changes, change_count)
    return is_wide ? write_long_method(form, source, written) : text
end

"Whether the source has the short form `color` of the keyword `color = color` of a call."
is_short_keyword(source::SourceNode, written::SourceNode) = kind(source) == K"Identifier" && kind(written) == K"=" && all(part -> get_text(part) == get_text(source), get_parts(written))

"Whether a statement of `node` leaves the method that `node` belongs to."
has_return(node::SourceNode) = kind(node) == K"return" || !is_closure_node(node) && any(has_return, get_parts(node))

"The text of `source` with the text of each pair of `pairs` in its place, or `nothing` when a part of a statement has no common shape."
function write_joined_parts(form::SourceForm, source::SourceNode, pairs::Vector{PartPair}, is_used::Bool)::Union{String, Nothing}
    text = codeunits(get_text(source)); start = get_first(source)
    output = IOBuffer(); place = 1
    for (part, value) in pairs
        write(output, text[place:get_first(part)-start])
        piece = value isa WrittenStatements ? write_joined_statements(form, part, value) : write_joined_form(form, part, value, has_used_value(source, is_used))
        if piece === nothing
            (value isa WrittenStatements || kind(part) in BOUND_KINDS || kind(value) in BOUND_KINDS) && return nothing
            push!(form.changes, get_change(part))
        end
        write(output, piece === nothing ? write_value_text(source, part, value) : piece)
        place = get_last(part) - start + 2
    end
    write(output, text[place:end])
    return String(take!(output))
end

is_short_method_node(node::SourceNode) = kind(node) == K"function" && has_flags(node, JuliaSyntax.SHORT_FORM_FUNCTION_FLAG)

"Whether the body `value` of a short method is a block of lines in the place of another code. Behind the `=`, such a block needs a `return` of its own."
needs_lines(source::SourceNode, value::Union{SourceNode, WrittenStatements}) = value isa SourceNode && !(kind(source) in (kind(value), K"?")) &&
    (kind(value) in KSet"let if try" || kind(value) == K"block" && !has_flags(value, JuliaSyntax.PARENS_FLAG))

"Whether the head of a method is `f(x)::T where {T}`. In a short method, the `where` belongs to the type."
has_typed_result(node::SourceNode) = (signature = get_parts(node)[1]; kind(signature) == K"where" && kind(get_parts(signature)[1]) == K"::")

"""
The long form of a short method whose converted text has more than one statement: the head of the source, and the statements of the converted text.
"""
function write_long_method(form::SourceForm, source::SourceNode, written::SourceNode)
    signature = write_joined_form(form, get_parts(source)[1], get_parts(written)[1])
    push!(form.changes, LONG_METHOD)
    head = signature === nothing ? get_text(get_parts(written)[1]) : signature
    return string("function ", head, chopprefix(get_text(written), string("function ", get_text(get_parts(written)[1]))))
end

"Whether something uses the value of the parts of `node`: a statement in the place of a value uses those of its branches."
has_used_value(node::SourceNode, is_used::Bool) = is_used || !(kind(node) in KSet"if elseif && || doc macrocall")

"The name of the macro that `node` calls, without the module in front of it: `@preserve` for `GC.@preserve`."
get_mark_name(node::SourceNode) = Symbol(replace(get_text(get_parts(node)[1]), r"^.*[.@]" => "@"))
is_mark(node::SourceNode) = kind(node) == K"macrocall" && length(get_parts(node)) > 1 && kind(get_parts(node)[1]) in KSet"macro_name ." &&
    (name = get_mark_name(node); name in HINT_MACROS && name !== Symbol("@doc"))

"Whether Giulia has the mark `node` at its place. It takes `@noinline` before a method, and not before a function inside of a method."
is_kept_mark(node::SourceNode) = (name = get_mark_name(node)) in KEPT_MARKS && !(name === Symbol("@noinline") && kind(last(get_parts(node))) == K"function" && is_inside_method(node))
is_inside_method(node::SourceNode) = (around = node.parent; around !== nothing && (kind(around) in KSet"function do ->" || is_inside_method(around)))

"""
Whether Giulia refuses `node` for another reason than a part of it, so that the converted text takes the place of the whole node: a number such as
`0x1p63` or `-0x1p63`, and a text with a name right before a sign such as `→`, as in `"\$name→"`.
"""
function has_refused_frame(node::SourceNode)
    text = get_text(node)
    is_leaf(node) && return kind(node) == K"Float" && startswith(text, r"[-+]?0x")
    kind(node) == K"string" || return false
    code = node.source.code
    is_open_name(part) = kind(part) == K"Identifier" && codeunit(code, get_first(part) - 1) == UInt8('$') && codeunit(code, get_last(part) + 1) >= 0x80
    return any(is_open_name, get_parts(node))
end

"Whether `node` is a call such as `+(first, others...)`, with a list behind an operator without brackets."
is_open_operator_call(node::SourceNode) = kind(node) == K"call" && !is_infix(node) && any(part -> kind(part) == K"...", get_parts(node)) &&
    is_leaf(get_parts(node)[1]) && !Base.isidentifier(get_text(get_parts(node)[1])) && startswith(get_text(node), get_text(get_parts(node)[1]))

"""
Whether Giulia refuses the text of `node` or of a part of it, where the converted text has another one with the same tree: a mark that Giulia does not have, a sign
of a string such as `\\e`, `+(first, others...)`, which is `(+)(first, others...)`, and a node with a refused frame.
"""
function has_refused_text(node::SourceNode)
    is_text = kind(node) in KSet"String Char" && is_leaf(node) && !has_flags(node, JuliaSyntax.RAW_STRING_FLAG)
    is_refused = is_text && match(r"^(?:[^\\]|\\[\\ntreabfv\"'$xu\n])*$", get_text(node)) === nothing || is_mark(node) && !is_kept_mark(node) ||
        is_open_operator_call(node) || has_refused_frame(node)
    return is_refused || any(has_refused_text, get_parts(node))
end

"The text of a value of the converted text in the place of the part `part` of the source `around`."
function write_value_text(around::SourceNode, part::SourceNode, value::SourceNode)
    text = move_lines(value, get_indentation(part))
    needs_brackets(value) && !is_short_method_node(around) && !(kind(around) in KSet"struct abstract") || return text
    kind(around) == K"where" && kind(value) == K"::" && return text                 # the head of a method, as in `function f(x)::T where {T}`
    before, after = get_neighbor(part, -1), get_neighbor(part, 1)
    is_closed = kind(around) == K"function" || before in "(,[{;=\n" && after in "),]};\n#" || kind(around) in KSet"block return ="
    return is_closed ? text : string("(", text, ")")
end

"Whether a value changes its meaning beside an operator without brackets around it."
needs_brackets(node::SourceNode) = is_infix(node) || is_prefix_operator(node) || kind(node) in KSet"&& || ? -> :: <: >: comparison = function macrocall if let try where ..."

"The kinds of a list, which has brackets of its own."
const LIST_KINDS = KSet"vect ref comprehension typed_comprehension"

"""
The converted text without the brackets that no reader needs. The converter writes them around each operator, as in `if (a < b)`. They go away when nothing stands
beside them that could take a part of the value.
"""
function drop_brackets(text::String)
    dropped = Int[]
    function visit(node)
        before, after = get_first(node) - 1, get_last(node) + 1
        if checkbounds(Bool, codeunits(text), before:after) && codeunit(text, before) == UInt8('(') && codeunit(text, after) == UInt8(')') &&
                (needs_brackets(node) && kind(node) != K"=" || kind(node) in KSet"Integer Float" || kind(node) in LIST_KINDS)
            is_start = match(r"(?:^|[(,\[{;\n]|[^=<>!]=|->|\b(?:return|if|elseif|while))[ \t]*$", SubString(text, 1, prevind(text, before))) !== nothing
            is_end = match(r"^[ \t]*(?:$|[),\]};\n#]|for )", SubString(text, after + 1)) !== nothing || kind(node) in LIST_KINDS && startswith(SubString(text, after + 1), "...")
            is_start && is_end && push!(dropped, before, after)
        end
        foreach(visit, get_parts(node))
    end
    visit(parse_source(text))
    short = String([byte for (place, byte) in enumerate(codeunits(text)) if !(place in dropped)])
    form = read_long_form(short)
    return form !== nothing && has_same_meaning(form, read_long_form(text)) ? short : text
end

"The next letter of the source before (`step` is -1) or behind the part `node` that is no space, or a new line."
function get_neighbor(node::SourceNode, step::Int)
    text = node.source.code
    place = step < 0 ? prevind(text, get_first(node)) : get_last(node) + 1
    while checkbounds(Bool, text, place) && isvalid(text, place) && text[place] in " \t"
        place += step
    end
    return checkbounds(Bool, text, place) && isvalid(text, place) ? text[place] : '\n'
end

"The spaces at the start of the line where `node` starts."
function get_indentation(node::SourceNode)
    text = node.source.code
    start = something(findprev('\n', text, prevind(text, get_first(node))), 0) + 1
    return String(match(r"^[ \t]*", SubString(text, start)).match)
end

"Whether `node` is the first code of its line."
is_first_in_line(node::SourceNode) = get_neighbor(node, -1) == '\n'

"The text of a part of the converted text, with its lines behind the spaces `indentation`. A converted text has no string of more than one line."
move_lines(node::SourceNode, indentation::String) = replace(get_text(node), string("\n", get_indentation(node)) => string("\n", indentation))

"""
The text of a block of the source with the statements `statements` of the converted text. A line that the converter adds stands before the statement that needs
it. A statement of the source that has no counterpart goes away with the line break before it, and the comments around it stay.
"""
function write_joined_statements(form::SourceForm, source::SourceNode, written::WrittenStatements)::Union{String, Nothing}
    statements = written.nodes
    parts = get_parts(source)
    isempty(parts) && return isempty(statements) ? get_text(source) : write_first_statements(form, source, statements)
    text = codeunits(get_text(source)); start = get_first(source)
    indentation = get_indentation(parts[1])
    is_first_in_line(parts[1]) || (indentation = string(indentation, "    "))
    separator = occursin('\n', get_text(source)) ? string("\n", indentation) : "; "
    counterparts = find_counterparts(form, parts, statements)
    is_value_block = has_flags(source, JuliaSyntax.PARENS_FLAG) && last(counterparts) == length(statements)
    output = IOBuffer(); place = 1; next = 1
    for (part, counterpart) in zip(parts, counterparts)
        gap = String(text[place:get_first(part)-start])
        next == 1 && place > 1 && (gap = replace(gap, r"^\s*;[ \t]*" => ""))            # no statement stands before the `;`
        place = get_last(part) - start + 2
        if counterpart === nothing
            write(output, replace(gap, r"[;\s]*$" => ""))
            push!(form.changes, LOST_STATEMENT)
            continue
        end
        write(output, gap)
        append!(form.changes, fill(NEW_LINE, counterpart - next))
        for statement in statements[next:counterpart-1]
            write(output, write_statement_text(statement, indentation, separator), separator)
        end
        next = counterpart + 1
        statement = statements[counterpart]
        is_value = written.gives_value && counterpart == length(statements)
        is_used = is_value || kind(statement) == K"return"
        # The last statement of `(a; b)` gives its value without a `return`, and that of another block with one.
        is_used && is_value_block && part === last(parts) && (statement = get_returned_node(statement))
        # An `if` with a `return` in each branch gives no value to the block `(a; b)`.
        is_value_block && part === last(parts) && kind(part) != K"return" && has_return(statement) && return nothing
        is_value && !is_value_block && kind(part) != K"return" && (write(output, "return "); push!(form.changes, NEW_RETURN))
        # An `if` with a `return` in each branch is no value, so a `test ? a : b` can not have the form of it.
        leaves_method = !is_value_block && kind(part) == K"?" && kind(statement) == K"if" && has_return(statement)
        piece = leaves_method ? nothing : write_joined_form(form, part, statement, is_used)
        piece === nothing && push!(form.changes, get_change(part))
        write(output, something(piece, write_statement_text(statement, indentation, separator)))
    end
    rest = String(text[place:end])
    if next <= length(statements)
        append!(form.changes, map(get_added_line, statements[next:end]))
        close = match(r"^\(|^begin\b", String(text)) === nothing ? "" : match(r"\s*(\)|end)\s*$", rest).match      # the end of the block itself
        write(output, rstrip(chopsuffix(rest, close)))
        added = statements[next:end]
        has_flags(source, JuliaSyntax.PARENS_FLAG) && (added[end] = get_returned_node(added[end]))
        foreach(statement -> write(output, separator, write_statement_text(statement, indentation, separator)), added)
        rest = !isempty(close) ? close : separator == "; " ? " " : string("\n", indentation[1:max(end - 4, 0)])
    end
    return string(String(take!(output)), rest)
end

"The text of a block of the source without a statement, as that of `function visit(box) end`, with the statements that the converter adds."
function write_first_statements(form::SourceForm, source::SourceNode, statements::Vector{SourceNode})
    text = get_text(source)
    startswith(text, r"begin|\(") && return nothing
    append!(form.changes, map(get_added_line, statements))
    outside = get_indentation(source); inside = string(outside, "    ")
    occursin('\n', text) || return string(" ", join((write_statement_text(statement, inside, "; ") for statement in statements), "; "), " ")
    return string(rstrip(text), (string("\n", inside, write_statement_text(statement, inside, "\n")) for statement in statements)..., "\n", outside)
end

"The text of a converted statement. Between brackets, as in `((a, b) = pair; a + b)`, the names on the left side need brackets of their own."
function write_statement_text(statement::SourceNode, indentation::String, separator::String)
    text = move_lines(statement, indentation)
    is_pair = separator == "; " && kind(statement) == K"=" && kind(get_parts(statement)[1]) == K"tuple" && !startswith(text, "(")
    names = is_pair ? get_text(get_parts(statement)[1]) : ""
    return is_pair ? string("(", names, ")", chopprefix(text, names)) : text
end

"For each statement of the source, the place of the converted statement that says the same, or `nothing`. The places rise."
function find_counterparts(form::SourceForm, parts, statements)
    found = Vector{Union{Int, Nothing}}(nothing, length(parts))
    first_place, last_part, last_place = 1, length(parts), length(statements)
    while first_place <= min(last_part, last_place) && has_same_statement(parts[first_place], statements[first_place])
        found[first_place] = first_place; first_place += 1
    end
    while min(last_part, last_place) >= first_place && has_same_statement(parts[last_part], statements[last_place])
        found[last_part] = last_place; last_part -= 1; last_place -= 1
    end
    rows, columns = first_place:last_part, first_place:last_place
    (isempty(rows) || isempty(columns)) && return found
    scores = zeros(length(rows) + 1, length(columns) + 1)
    likeness = [compute_likeness(form, parts[row], statements[column]) for row in rows, column in columns]
    for row in length(rows):-1:1, column in length(columns):-1:1
        both = likeness[row, column] > 0 ? scores[row+1, column+1] + likeness[row, column] : 0.0
        scores[row, column] = max(both, scores[row+1, column], scores[row, column+1])
    end
    row, column = 1, 1
    while row <= length(rows) && column <= length(columns)
        if likeness[row, column] > 0 && scores[row, column] == scores[row+1, column+1] + likeness[row, column]
            found[rows[row]] = columns[column]; row += 1; column += 1
        elseif scores[row, column] == scores[row+1, column]
            row += 1
        else
            column += 1
        end
    end
    return found
end

has_same_statement(source::SourceNode, written::SourceNode) = has_same_form(source, written, false) || kind(written) == K"return" && has_same_form(source, get_returned_node(written))
get_returned_node(node::SourceNode) = kind(node) == K"return" && !isempty(get_parts(node)) ? get_parts(node)[1] : node

"""
How much two statements have in common, from 0 to 2: the share of the words in both of them, and 1 more for the same shape. Two statements with
other words and the same shape have nearly nothing in common, so they belong together only when nothing else does. Two statements with another shape
belong together only when they share many words.
"""
function compute_likeness(form::SourceForm, source::SourceNode, written::SourceNode)
    left, right = count_words(form, source), count_words(form, written)
    common = sum(((word, number),) -> min(number, get(right, word, 0)), left; init = 0)
    share = 2 * common / max(sum(values(left); init = 0) + sum(values(right); init = 0), 1)
    plain = get_returned_node(written)
    is_alike = kind(get_returned_node(source)) == kind(plain) || match_parts(source, plain) !== nothing
    return is_alike ? (share < 0.2 ? 0.05 : share + 1) : share < 0.4 ? 0.0 : share
end

"The names and the literals of a statement, each with its count."
function count_words(form::SourceForm, node::SourceNode)
    return get!(form.words, node) do
        words = Dict{String, Int}()
        function visit(part)
            is_leaf(part) && (word = String(strip(get_text(part))); isempty(word) || (words[word] = get(words, word, 0) + 1))
            foreach(visit, get_parts(part))
        end
        visit(node)
        return words
    end
end

# The text of a definition.

"The form of a definition whose code has nothing of the form of the source."
const CONVERTED_TEXT = :converted_text

"The form of a definition that has the text of the converter, also without the comments and the docstring above it."
const PLAIN_TEXT = :plain_text

"The text of a definition for Giulia, with the form of the source."
function write_source_form(names::ProgramNames, converted::ConvertedDefinition)
    definition = converted.definition
    part = find_source_part(names, definition)
    part === nothing && return SourceResult(converted.text, :added, [])
    STOPPING_BODY in converted.forms && return SourceResult(add_comments(part, converted.text, part.carrier === definition), :stopped, [])
    PLAIN_TEXT in converted.forms && return SourceResult(converted.text, :refused, [])
    CONVERTED_TEXT in converted.forms && return SourceResult(add_comments(part, converted.text, part.carrier === definition), :refused, [])
    return get!(names.source_results, (definition.file, definition.line, converted.text)) do
        is_carrier = part.carrier === definition
        :replacement in converted.forms && return SourceResult(add_comments(part, converted.text, is_carrier), :added, [])
        written = read_long_form(converted.text) === nothing ? converted.text : drop_brackets(converted.text)
        joined = join_with_source(part.node, written)
        joined === nothing && return SourceResult(add_comments(part, written, is_carrier), :converted, [])
        text, changes = joined
        state = text == get_text(get_documented_node(part.node)) ? :source : :joined
        return SourceResult(add_comments(part, text, is_carrier), state, unique(changes))
    end
end

"""
The converted text with the form of the source and without the docstring, and the changes against the source. It is `nothing` when the two have no common shape, or
when the result has another meaning.
"""
function join_with_source(source::SourceNode, text::String)
    source = get_documented_node(source)
    meaning = read_long_form(text)
    meaning === nothing && return nothing
    definitions = get_parts(parse_source(text))
    # A macro of the program stands before the definition that it changes.
    kind(source) == K"macrocall" && !is_mark(source) && length(get_parts(source)) > 1 && (source = last(get_parts(source)))
    for (place, written) in enumerate(definitions)
        form = SourceForm()
        joined = write_joined_form(form, source, written, false)
        joined === nothing && continue
        result = join([map(get_text, definitions[1:place-1]); joined; map(get_text, definitions[place+1:end])], "\n\n")
        return has_same_meaning(read_long_form(result), meaning) ? (result, form.changes) : nothing
    end
    return nothing
end

"The text of a definition with the comments and the docstring of its statement in the source. A docstring with a value is no text for Giulia."
function add_comments(part::SourcePart, text::String, is_carrier::Bool)
    is_carrier || return text
    behind = isempty(part.behind) ? "" : string("   ", part.behind)
    return string(keep_group_lines(part.comment), get_description(part.node), text, behind)
end

"A line that starts with `# group` starts a group of definitions in a text for Giulia, so such a line of a comment gets one space more."
keep_group_lines(comment::String) = replace(comment, r"^# group "m => "#  group ")

"The docstring above a definition with the new line behind it, or an empty text."
function get_description(node::SourceNode)
    kind(node) == K"doc" || return ""
    description = get_parts(node)[1]
    all(part -> kind(part) == K"String", get_parts(description)) || return ""
    return string(get_text(description), "\n")
end
