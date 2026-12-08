#!/usr/bin/env julia
# julia-rename.jl — rename a Julia identifier with the parser, not with text.
#
# A text substitution can not tell a call from a field access, a local variable
# or a word in prose. This walks the syntax tree that Julia's own parser builds
# and rewrites only the byte ranges that are real references to the name.
#
# What it skips, always:
#   x.name          a field access
#   :name           a quoted symbol
#   name::T         a field declaration inside a struct
#   f(name = 1)     a keyword argument name
#
# It also tells a prefix call `name(x)` from an infix one. In `name >= 3` the
# left operand is the first child of a call node too, and reading that as the
# function being called renames a local variable.
#   "name", # name  a string or a comment, which are never Identifier leaves
#
# Usage
#   julia tool/julia-rename.jl [options] <old> <new> [path ...]
#
#   --apply         write the files; without it the run only reports
#   --calls-only    rewrite a definition, a call, an export and an import only,
#                   and leave every other reference alone. Use this when a local
#                   variable somewhere shares the name.
#   --report        print a count per syntactic role and stop
#   --show-other    list every reference whose role is `other`, with its file,
#                   line and source line. Read this before you trust a rename
#                   whose `other` count is not zero: an `other` is a local
#                   variable, a parameter, a value reference, or a symbol in a
#                   multi-line import list, and only the first two must be left
#                   alone.
#   path            a file or a directory; the default is the working directory
#
# Examples
#   julia tool/julia-rename.jl --report title get_title source test
#   julia tool/julia-rename.jl --apply db_close! close_db! source test package
#   julia tool/julia-rename.jl --apply --calls-only content get_content source

const JS = Base.JuliaSyntax

const ROLE_DEF, ROLE_CALL, ROLE_EXPORT, ROLE_IMPORT, ROLE_OTHER =
    :definition, :call, :export, :import, :other

"""
    references(source, name, file) -> Vector{Tuple{UnitRange{Int},Symbol}}

Every byte range in `source` that is a real reference to `name`, with the
syntactic role of each. Returns an empty vector when the file does not parse.
"""
function references(source::AbstractString, name::AbstractString, file::AbstractString)
    found = Tuple{UnitRange{Int},Symbol}[]
    tree = try
        JS.parseall(JS.SyntaxNode, String(source); filename = file)
    catch
        return found, false
    end
    function visit(node, parent, grandparent, index)
        if JS.is_leaf(node)
            JS.kind(node) === JS.K"Identifier" || return
            JS.sourcetext(node) == name || return
            parent === nothing && return
            pkind = JS.kind(parent)
            # a field access, a quoted symbol and a keyword argument name are
            # different things that happen to share a spelling
            if pkind === JS.K"." && index == 2
                # `x.name` is a field access and must not move, but
                # `Module.name` is a qualified reference to the very function
                # being renamed and must. Julia spells a module in CamelCase and
                # a variable in lower case, so the case of the left side tells
                # them apart.
                left = JS.children(parent)[1]
                qualified = JS.is_leaf(left) && JS.kind(left) === JS.K"Identifier" &&
                            !isempty(JS.sourcetext(left)) &&
                            isuppercase(first(JS.sourcetext(left)))
                qualified || return
            end
            pkind === JS.K"quote" && return
            if pkind === JS.K"::" && index == 1 && grandparent !== nothing &&
               JS.kind(grandparent) === JS.K"block"
                return
            end
            if pkind === JS.K"=" && index == 1 && grandparent !== nothing &&
               JS.kind(grandparent) in (JS.K"call", JS.K"parameters")
                return
            end
            role = if pkind === JS.K"." && index == 2
                # a qualified reference: `Module.name(x)` is a call, a bare
                # `Module.name` is a value reference
                (grandparent !== nothing && JS.kind(grandparent) === JS.K"call") ?
                    ROLE_CALL : ROLE_OTHER
            elseif pkind === JS.K"call" && index == 1 && JS.is_prefix_call(parent)
                # `function f(x)::T` puts a `::` between the function and the
                # call, so a return type annotation must still read as a
                # definition and not as a call.
                gkind = grandparent === nothing ? JS.K"toplevel" : JS.kind(grandparent)
                gkind in (JS.K"function", JS.K"=", JS.K"::") ? ROLE_DEF : ROLE_CALL
            elseif pkind === JS.K"function" && index == 1
                # `function f end` declares an interface method with a docstring
                # and no body. It has no call node, so it must be recognised here
                # or it reads as an ordinary reference.
                ROLE_DEF
            elseif pkind === JS.K"export"
                ROLE_EXPORT
            elseif pkind in (JS.K"import", JS.K"using", JS.K"importpath")
                ROLE_IMPORT
            else
                ROLE_OTHER
            end
            push!(found, (JS.byte_range(node), role))
            return
        end
        for (i, child) in enumerate(JS.children(node))
            visit(child, node, parent, i)
        end
    end
    visit(tree, nothing, nothing, 0)
    found, true
end

"Every `.jl` file under `paths`."
function julia_files(paths)
    files = String[]
    for p in paths
        if isdir(p)
            for (root, _dirs, names) in walkdir(p), n in names
                endswith(n, ".jl") && push!(files, joinpath(root, n))
            end
        elseif isfile(p) && endswith(p, ".jl")
            push!(files, p)
        end
    end
    sort!(files)
end

function rename(paths, old::AbstractString, new::AbstractString;
                apply::Bool = false, calls_only::Bool = false)
    wanted = calls_only ? (ROLE_DEF, ROLE_CALL, ROLE_EXPORT, ROLE_IMPORT) :
                          (ROLE_DEF, ROLE_CALL, ROLE_EXPORT, ROLE_IMPORT, ROLE_OTHER)
    counts = Dict(r => 0 for r in (ROLE_DEF, ROLE_CALL, ROLE_EXPORT, ROLE_IMPORT, ROLE_OTHER))
    touched, unparsed = String[], String[]
    for path in julia_files(paths)
        source = read(path, String)
        occursin(old, source) || continue
        found, ok = references(source, old, path)
        ok || (push!(unparsed, path); continue)
        isempty(found) && continue
        for (_r, role) in found
            counts[role] += 1
        end
        chosen = [r for (r, role) in found if role in wanted]
        isempty(chosen) && continue
        push!(touched, path)
        if apply
            io, last_byte = IOBuffer(), 0
            for r in sort(chosen, by = first)
                write(io, SubString(source, last_byte + 1, first(r) - 1))
                write(io, new)
                last_byte = last(r)
            end
            write(io, SubString(source, last_byte + 1, lastindex(source)))
            write(path, String(take!(io)))
        end
    end
    (; counts, touched, unparsed)
end

function main(argv)
    apply = "--apply" in argv
    calls_only = "--calls-only" in argv
    report = "--report" in argv
    rest = filter(a -> !startswith(a, "--"), argv)
    if length(rest) < 2
        println("usage: julia julia-rename.jl [--apply] [--calls-only] [--report] <old> <new> [path ...]")
        return 2
    end
    old, new = rest[1], rest[2]
    paths = length(rest) > 2 ? rest[3:end] : ["."]
    if "--show-other" in argv
        for path in julia_files(paths)
            source = read(path, String)
            occursin(old, source) || continue
            found, ok = references(source, old, path)
            ok || continue
            lines = split(source, '\n')
            starts = Int[]; acc = 0
            for l in lines
                push!(starts, acc + 1); acc += ncodeunits(l) + 1
            end
            for (r, role) in found
                role === ROLE_OTHER || continue
                ln = searchsortedlast(starts, first(r))
                println("  $path:$ln  ", strip(lines[ln]))
            end
        end
        return 0
    end
    result = rename(paths, old, new; apply = apply && !report, calls_only = calls_only)
    c = result.counts
    total = sum(values(c))
    println("$old -> $new")
    println("  definition $(c[ROLE_DEF])   call $(c[ROLE_CALL])   export $(c[ROLE_EXPORT])" *
            "   import $(c[ROLE_IMPORT])   other $(c[ROLE_OTHER])   total $total")
    println("  files $(length(result.touched))" *
            (apply && !report ? " — written" : " — not written, this was a report"))
    if !isempty(result.unparsed)
        println("  DID NOT PARSE, left alone: $(length(result.unparsed))")
        for p in result.unparsed
            println("    $p")
        end
    end
    return 0
end

abspath(PROGRAM_FILE) == abspath(@__FILE__) && exit(main(ARGS))
