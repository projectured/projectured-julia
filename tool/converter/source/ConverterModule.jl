"""
    ConverterModule

Reads the sources of a Julia program and says which of its definitions the language
Giulia accepts, with all reasons for each definition that it refuses. This is the
general part of the converter: it knows Julia and Giulia, and it names no program.
A program gives its own rules as a `ProgramRules`.

The work has five steps, one fragment for each:

- [`DefinitionReader.jl`](DefinitionReader.jl) — reads the files of the packages in
  the order of a load, and gives each definition with the module that evaluates it.
- [`MacroExpansion.jl`](MacroExpansion.jl) — expands the macros of the program with
  Julia, and marks each macro of a library.
- [`LanguageTable.jl`](LanguageTable.jl) — what Giulia has, and the reasons for what
  it does not have.
- [`TypeText.jl`](TypeText.jl), [`ValueText.jl`](ValueText.jl),
  [`StatementText.jl`](StatementText.jl) and [`DefinitionText.jl`](DefinitionText.jl)
  — write a definition in the language of Giulia, and collect the reasons on the way.
- [`GiuliaAnswer.jl`](GiuliaAnswer.jl), [`RunnableCount.jl`](RunnableCount.jl) and
  [`ReportWriter.jl`](ReportWriter.jl) — give the text to a new store of Giulia, count
  the methods that can run, compare the answer with the table, and write the report.

The packages of the program must be loaded, because the converter asks Julia what a
name means and what a macro makes.
"""
module ConverterModule

export ProgramRules, convert_program, ask_giulia, write_report

include("LanguageTable.jl")
include("DefinitionReader.jl")
include("MacroExpansion.jl")
include("TypeText.jl")
include("ValueText.jl")
include("StatementText.jl")
include("DefinitionText.jl")
include("GiuliaAnswer.jl")
include("RunnableCount.jl")
include("ReportWriter.jl")

end # module
