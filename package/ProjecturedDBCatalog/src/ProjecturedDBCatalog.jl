"""
    ProjecturedDBCatalog

The database catalog domain.

The schema, table and column documents, the projection that turns a catalog
query into SQL, and the syntax projection. It depends on `ProjecturedSQL`
because its output is a SQL statement.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedDBCatalog

using ProjecturedKernel
using ProjecturedPlatform
using ProjecturedSQL

using ProjecturedKernel: CellModule, DocumentModule, GestureBindingModule, IoMapModule,
    ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, ProjectionAlgebraModule, StyleModule,
    SyntaxModule, TextModule
using ProjecturedSQL: SqlModule

for _src in (ProjecturedKernel, ProjecturedPlatform, ProjecturedSQL)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
    end
end

include("../../../source/domain/dbcatalog/DbCatalogModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedDBCatalog`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .DbCatalogModule
for _n in names(DbCatalogModule)
    _n === :DbCatalogModule || Core.eval(@__MODULE__, Expr(:export, _n))
end

# This package has no workload of its own. It compiles the calls that an
# application records for it, as its preferences say.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedDBCatalog
