# Functions with lists from a rule in many kinds of code. The value of each rule is a literal of its own type, so a test can compare the order in which the
# converter reads the rules with the order in which Julia computes them.

take(items...; options...) = (items, options)
take(f::Function, items...; options...) = (f, items, options)

"The type of the values of a rule, as the literal in its code gives it. The outer loop of a rule with two loops has the inner rule as its value, so its type is open."
function find_literal_type(rule::Expr)
    value = rule.args[1]
    return get_head(value) === :comprehension ? Vector : get_head(value) === :generator ? Any : typeof(value)
end

"Whether the converter reads the rules in the function `form` in the order in which Julia computes them."
function has_same_order(form::Expr)
    Core.eval(@__MODULE__, form)
    value = Base.invokelatest(getglobal, @__MODULE__, get_signature_call(form.args[1]).args[1])
    method = argmax(method -> method.nargs, collect(Base.invokelatest(methods, value)))
    code = Base.invokelatest(macroexpand, @__MODULE__, form)
    found = Base.invokelatest(visit_generators!, Pair{Int, RuleType}[], Set{Any}(), Base.unwrap_unionall(method.sig), method)
    written = [find_literal_type(rule) for (_, rule) in list_generators(Definition(:method, @__MODULE__, "", 1, code, code, nothing))]
    return length(written) == length(found) && all(((type, rule),) -> last(rule).element <: type, zip(written, found))
end

"The forms of the functions. Each one gets a count, and some have default values."
const RULE_FORMS = [
    :(keywords_behind(n::Int) = take(["a" for _ in 1:n], [1.0 for _ in 1:n]; size = [1 for _ in 1:n], name = ['c' for _ in 1:n])),
    :(keywords_inside(n::Int) = take(["a" for _ in 1:n], size = [1 for _ in 1:n], name = ['c' for _ in 1:n])),
    :(keywords_mixed(n::Int) = take(name = ['c' for _ in 1:n], ["a" for _ in 1:n]; size = [1 for _ in 1:n])),
    :(nested_keywords(n::Int) = take(take(["a" for _ in 1:n]; size = [1 for _ in 1:n]), [1.0 for _ in 1:n]; name = ['c' for _ in 1:n])),
    :(splat_keywords(n::Int) = take(["a" for _ in 1:n]...; (; size = [1 for _ in 1:n])..., name = ['c' for _ in 1:n])),
    :(function do_block(n::Int)
        take([1.0 for _ in 1:n]; size = [1 for _ in 1:n]) do value
            ["a" for _ in 1:n]
        end
    end),
    :(function do_plain(n::Int)
        take([1.0 for _ in 1:n]) do value
            ["a" for _ in 1:n]
        end
    end),
    :(function closure_argument(n::Int)
        take(value -> ["a" for _ in 1:n], [1.0 for _ in 1:n])
    end),
    :(function closure_behind(n::Int)
        take([1.0 for _ in 1:n], value -> ["a" for _ in 1:n], [1 for _ in 1:n])
    end),
    :(function write_place(n::Int)
        table = Dict{Any, Any}()
        table[["a" for _ in 1:n]] = [1.0 for _ in 1:n]
        table[["a" for _ in 1:n], ['c' for _ in 1:n]] = [1 for _ in 1:n]
        table
    end),
    :(function write_field(n::Int)
        box = Ref{Any}(1)
        take(["a" for _ in 1:n]; box)[1][1].x = [1.0 for _ in 1:n]
    end),
    :(function add_place(n::Int)
        table = Dict{Any, Any}()
        table[["a" for _ in 1:n]] += [1.0 for _ in 1:n]
        table
    end),
    :(named_values(n::Int) = (; first = ["a" for _ in 1:n], last = [1 for _ in 1:n])),
    :(tuple_and_names(n::Int) = (["a" for _ in 1:n], (; last = [1 for _ in 1:n]), [1.0 for _ in 1:n])),
    :(function local_defaults(n::Int)
        inner(first = ["a" for _ in 1:n]; last = [1 for _ in 1:n]) = (first, last, [1.0 for _ in 1:n])
        inner(['c' for _ in 1:n])
    end),
    :(function local_place_default(n::Int)
        inner(first = ["a" for _ in 1:n]) = (first, [1.0 for _ in 1:n])
        inner(['c' for _ in 1:n])
    end),
    :(function local_two_defaults(n::Int)
        inner(first = ["a" for _ in 1:n], last = [1 for _ in 1:n]) = (first, last, [1.0 for _ in 1:n])
        inner(['c' for _ in 1:n])
    end),
    :(function local_keyword_default(n::Int)
        inner(first; last = [1 for _ in 1:n]) = (first, last, [1.0 for _ in 1:n])
        inner(['c' for _ in 1:n])
    end),
    :(function local_two_keywords(n::Int)
        inner(first; size = ["a" for _ in 1:n], last = [1 for _ in 1:n]) = (first, size, last, [1.0 for _ in 1:n])
        inner(['c' for _ in 1:n])
    end),
    :(top_place_default(n::Int, first = ["a" for _ in 1:n]) = (first, [1.0 for _ in 1:n])),
    :(top_keyword_default(n::Int; last = [1 for _ in 1:n]) = (last, [1.0 for _ in 1:n])),
    :(top_both_defaults(n::Int, first = ["a" for _ in 1:n]; last = [1 for _ in 1:n]) = (first, last, [1.0 for _ in 1:n])),
    :(function try_no_catch(n::Int)
        try
            ["a" for _ in 1:n]
        finally
            [1.0 for _ in 1:n]
        end
    end),
    :(function try_in_finally(n::Int)
        try
            ["a" for _ in 1:n]
        finally
            take([1.0 for _ in 1:n]; size = [[1 for _ in 1:k] for k in 1:n])
        end
    end),
    :(function write_two(n::Int)
        table = Dict{Any, Any}()
        table[["a" for _ in 1:n]], other = [1.0 for _ in 1:n], [1 for _ in 1:n]
        table[1] = table[['c' for _ in 1:n]] = ["a" for _ in 1:n]
    end),
    :(function do_with_keywords_and_function(n::Int)
        take(take, [1.0 for _ in 1:n]; name = ['c' for _ in 1:n]) do value
            take([1 for _ in 1:n]; name = ["a" for _ in 1:n])
        end
    end),
    :(function local_body(n::Int)
        inner(size) = ["a" for _ in 1:size]
        (inner(1), [1.0 for _ in 1:n], inner(2))
    end),
    :(function conditions(n::Int)
        value = n > 1 ? ["a" for _ in 1:n] : [1 for _ in 1:n]
        isempty([1.0 for _ in 1:n]) || return value
        ['c' for _ in 1:n]
    end),
    :(points(n::Int) = take.(["a" for _ in 1:n], [1 for _ in 1:n]; name = [1.0 for _ in 1:n])),
    :(texts(n::Int) = string("x", ["a" for _ in 1:n], [1 for _ in 1:n]) * "$([1.0 for _ in 1:n])"),
    :(pairs_and_filters(n::Int) = Dict([1 for _ in 1:n] => ["a" for _ in 1:n], ['c' for _ in 1:n if n > length([1.0 for _ in 1:n])] => 2)),
    :(two_loops(n::Int) = [["a" for _ in 1:x] for x in [1 for _ in 1:n] for y in [1.0 for _ in 1:x]]),
    :(function in_try(n::Int)
        try
            ["a" for _ in 1:n]
        catch
            [1 for _ in 1:n]
        finally
            [1.0 for _ in 1:n]
        end
    end),
    Meta.parse(raw"""quoted_code(n::Int) = (["a" for _ in 1:n], :(take($(["b" for _ in 1:n]), $([1.0 for _ in 1:n]))), ['c' for _ in 1:n])"""),
    :(function in_test(n::Int)
        @testset "one" begin
            @test ["a" for _ in 1:n] == [1 for _ in 1:n]
            @test length([1.0 for _ in 1:n]) == length(['c' for _ in 1:n])
            @test isequal(["a" for _ in 1:n], [1 for _ in 1:n])
            @test_throws ErrorException take([1.0 for _ in 1:n]; name = ['c' for _ in 1:n])
            @test isapprox([1 for _ in 1:n], [1.0 for _ in 1:n]; atol = length(["a" for _ in 1:n]))
        end
    end)]

# An older Julia computes the second part of a chain of comparisons first.
VERSION < v"1.14-" || push!(RULE_FORMS, :(chain(n::Int) = length(["a" for _ in 1:n]) < length([1 for _ in 1:n]) <= length([1.0 for _ in 1:n])))
