"""
    ProjecturedSQL

The SQL source domain.

The statement documents (select, insert, update, create), the text parser, and
the syntax projection. `ProjecturedODBC` runs these statements against a live
database; nothing here needs a driver.

The loop below binds every submodule of the packages below this one as a
`const`, so a source file here names a module exactly as the module names
itself. The `parentmodule` guard skips a package's re-exported aliases of a
lower package, so each module is bound once, under its own name.
"""
module ProjecturedSQL

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, GestureBindingModule, IoMapModule,
    OperationModule, ProjectionModule, ReferenceModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, NaturalModule,
    ProjectionAlgebraModule, SerializationModule, StyleModule, SyntaxModule, TextModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

for _src in (ProjecturedKernel, ProjecturedPlatform)
    for _n in names(_src; all = true)
        isdefined(_src, _n) || continue
        _m = getfield(_src, _n)
        # Every submodule of a Projectured package this source binds: the ones it
        # defines, and the ones it re-aliases from a package below it.
        (_m isa Module && _m !== _src && parentmodule(_m) !== Main) || continue
        Core.eval(@__MODULE__, Expr(:const, Expr(:(=), _n, _m)))
    end
end

include("../../../source/domain/sql/SqlModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedSQL`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .SqlModule
for _n in names(SqlModule)
    _n === :SqlModule || Core.eval(@__MODULE__, Expr(:export, _n))
end

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(SqlModule)
    run_file_workload(SqlModule.SqlFile)
end

end # module ProjecturedSQL
