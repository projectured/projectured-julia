# ═══════════════════════════════════════════════════════════════════════════
# ProjecturedREPL — the leaf a person loads to work.
#
#     julia --project=environment/all -e 'using Revise, ProjecturedREPL; use_every_module!()'
#
# One call gives the session a person expects. The code of the session is
# compiled ahead of time in the images of the packages below, as their
# preferences `precompile_calls` say; see documentation/design/compile-ahead.md.
#
# Revise stays in the alias rather than in the dependencies here: it has to be
# loaded before the packages it tracks, and as a dependency its position in the
# load order is the resolver's business.
# ═══════════════════════════════════════════════════════════════════════════

module ProjecturedREPL

using ProjecturedAll
using ProjecturedExample
using ProjecturedSDL
using ProjecturedTest

export use_every_module!

"""
    use_every_module!(target::Module = Main) -> target

Run a `using` line in `target` for each loaded package of projectured and for
each module right below one, so that a person at the prompt can call each name
that one of them exports: `run_example`, `test_all`, the document and projection
constructors, and `SdlBackend`. The sources hold no such namespace; the call
makes it in the session that asks for it.

A name that two modules export with different bindings would be ambiguous;
`test_export_collisions` is the guard that keeps that from happening.
"""
function use_every_module!(target::Module = Main)
    for loaded in _collect_session_modules()
        Core.eval(target, Expr(:using, Expr(:., fullname(loaded)...)))
    end
    target
end

# Each loaded package of projectured, and each module that one of them defines
# right below it, in the order of their names.
function _collect_session_modules()
    found = Module[]
    for (id, package) in Base.loaded_modules
        startswith(id.name, "Projectured") || continue
        push!(found, package)
        for name in names(package; all = true)
            isdefined(package, name) || continue
            value = getglobal(package, name)
            value isa Module && value !== package && parentmodule(value) === package &&
                push!(found, value)
        end
    end
    sort!(found; by = loaded -> join(String.(fullname(loaded)), "."))
end

end # module ProjecturedREPL
