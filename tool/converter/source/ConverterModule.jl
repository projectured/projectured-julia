"""
    ConverterModule

Reads the sources of a Julia program, writes its definitions in the language Giulia, and
puts each one that Giulia accepts into a branch of a store. A report has all reasons for each
definition that Giulia refuses. This is the general part of the converter, and it names no
program that it reads. A program gives its own rules as a `ProgramRules`.

The work has these steps, one fragment or more for each:

- [`DefinitionReader.jl`](DefinitionReader.jl) — reads the files of the packages in
  the order of a load, and gives each definition with the module that evaluates it. Of
  code such as `if VERSION < v"1.11"`, it takes the branch that Julia takes.
- [`MacroExpansion.jl`](MacroExpansion.jl) — expands the macros of the program with
  Julia, and marks each macro of a library.
- [`CodeValue.jl`](CodeValue.jl) — gives a quoted code of a method as the calls that make it.
- [`LanguageTable.jl`](LanguageTable.jl) — what Giulia has, and the reasons for what
  it does not have.
- [`LibraryBranch.jl`](LibraryBranch.jl) — the functions that Giulia has in a branch of its own, such as its parser.
- [`GiuliaLibrary.jl`](GiuliaLibrary.jl) — the functions of Julia that the library of Giulia has,
  and the support functions that the converter puts beside it.
- [`VariableScope.jl`](VariableScope.jl) — finds the variables of a method with the scopes of
  Julia, and gives each one its name in Giulia.
- [`ElementType.jl`](ElementType.jl) — finds the types of the values of the lists from a rule.
- [`TypeText.jl`](TypeText.jl), [`ValueText.jl`](ValueText.jl), [`TupleText.jl`](TupleText.jl),
  [`ClosureText.jl`](ClosureText.jl), [`StatementText.jl`](StatementText.jl) and
  [`DefinitionText.jl`](DefinitionText.jl) — write a definition in the language of Giulia, and
  collect the reasons on the way.
- [`JumpText.jl`](JumpText.jl) — gives a method with a `@goto` to a last call that throws a form without the jump.
- [`LocalType.jl`](LocalType.jl) — converts each value of a local variable with a written type.
- [`ForeignCallText.jl`](ForeignCallText.jl) — writes the calls of C, with their types and the libraries
  that they name.
- [`ForeignDeclaration.jl`](ForeignDeclaration.jl) — takes the declarations of C that the program uses from
  a package, and gives a struct with an array or a union the form that Giulia has.
- [`SessionCode.jl`](SessionCode.jl) — writes the texts of a session, which the program runs with
  `eval`, as the code of a method.
- [`TestCheck.jl`](TestCheck.jl) — writes the checks of a test, and gives a test set a
  function of its own.
- [`SourceFile.jl`](SourceFile.jl) — reads the statements of a source file with their comments.
- [`SourceText.jl`](SourceText.jl) — gives the text of a definition the form of its source: its comments, its line breaks and its short forms.
- [`Replacement.jl`](Replacement.jl) — the definitions that Giulia has in a form of its own.
- [`ComputedConstant.jl`](ComputedConstant.jl) — finds the constants that become a function without
  arguments.
- [`StoredValue.jl`](StoredValue.jl) — writes the value that Julia computed into such a function, when
  Giulia can not run the computation.
- [`TestPart.jl`](TestPart.jl) — takes the part of the program that some tests reach.
- [`SlotName.jl`](SlotName.jl) — finds the name that Giulia gives a method.
- [`GiuliaAnswer.jl`](GiuliaAnswer.jl), [`RunnableCount.jl`](RunnableCount.jl) and
  [`ReportWriter.jl`](ReportWriter.jl) — give the text to a new store of Giulia, count
  the methods that can run, compare the answer with the table, and write the report.
- [`ListConstructor.jl`](ListConstructor.jl) — the methods that make a value of a struct from a
  list, which the Julia program does not have.
- [`NameConstructor.jl`](NameConstructor.jl) — the same methods for a list and a dictionary with names, for a
  struct that has a constructor with keywords.
- [`OpenType.jl`](OpenType.jl) — the methods for a type with a part that only the run knows, such as
  `CellVector{eltype(input)}`.
- [`UnionMethod.jl`](UnionMethod.jl) — the methods for a type argument such as `Union{Nothing,T}`, one for each union that the package names.
- [`TypeCallMethod.jl`](TypeCallMethod.jl) — the methods for a call of a type parameter such as `T(value)`, one for each type of the package below its limit.
- [`ModuleTable.jl`](ModuleTable.jl) — a module as a value of the program, with a table of its names.
- [`MethodQuestion.jl`](MethodQuestion.jl) — the methods that answer whether a function of Julia has a
  method for some values.
- [`ThingNumber.jl`](ThingNumber.jl) and [`StoreProgram.jl`](StoreProgram.jl) — give each
  definition the same number in each run, and put the program into a branch of a store.
- [`TestOutcome.jl`](TestOutcome.jl), [`DayRecord.jl`](DayRecord.jl) and
  [`DayReport.jl`](DayReport.jl) — run the tests in both languages, keep the result of a run,
  and compare it with the run before.
- [`MethodList.jl`](MethodList.jl) — the lists of methods that one use of the program runs, with
  their counts and reports.

The packages of the program must be loaded, because the converter asks Julia what a
name means and what a macro makes.
"""
module ConverterModule

import Test
using Base.JuliaSyntax: JuliaSyntax, @K_str, @KSet_str, kind, byte_range, sourcetext, has_flags
using Base.Libc: Libdl
using Base.ScopedValues: ScopedValues, ScopedValue
using Base64: base64encode
using Dates: Dates, today
using FileWatching: FileWatching
using InteractiveUtils: subtypes
using SHA: sha256

export ProgramRules, ProgramPart, ListConstructor, NameConstructor, MethodQuestion, make_start_constant, read_giulia_library, convert_program, ask_giulia, write_report, put_program_into_store, write_day_reports,
    find_run_methods, write_method_list, includes_file_of

include("LanguageTable.jl")
include("DefinitionReader.jl")
include("MacroExpansion.jl")
include("RefusedCheck.jl")
include("GiuliaLibrary.jl")
include("SourceFile.jl")
include("TypeText.jl")
include("VariableScope.jl")
include("ValueText.jl")
include("ListCallText.jl")
include("TupleText.jl")
include("ClosureText.jl")
include("LocalSignature.jl")
include("LocalModule.jl")
include("LogLine.jl")
include("CodeValue.jl")
include("StatementText.jl")
include("SessionCode.jl")
include("TestCheck.jl")
include("Replacement.jl")
include("ComputedConstant.jl")
include("ListConstructor.jl")
include("NameConstructor.jl")
include("MethodQuestion.jl")
include("OpenType.jl")
include("UnionMethod.jl")
include("TypeCallMethod.jl")
include("ModuleTable.jl")
include("MissingType.jl")
include("JumpText.jl")
include("LocalType.jl")
include("DefinitionText.jl")
include("UsedValue.jl")
include("SourceText.jl")
include("ForeignCallText.jl")
include("ChangingConstant.jl")
include("StartConstant.jl")
include("JuliaProcess.jl")
include("ForeignDeclaration.jl")
include("TestPart.jl")
include("ElementType.jl")
include("SlotName.jl")
include("GiuliaAnswer.jl")
include("LibraryBranch.jl")
include("StoppingMethod.jl")
include("StoredValue.jl")
include("RunnableCount.jl")
include("ReportWriter.jl")
include("ThingNumber.jl")
include("StoreProgram.jl")
include("TestOutcome.jl")
include("DayRecord.jl")
include("MethodList.jl")
include("DayReport.jl")

end # module
