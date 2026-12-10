# ═══════════════════════════════════════════════════════════════════════════
# layering/ProjecturedTopLevel.jl
#
# The lists of the guard of PAR-TOP-LEVEL-DECLARES (`CheckTopLevel.jl`) for this
# repository: the files whose `__init__` holds only work of a process, and the
# forms of main that break the rule, each with its reason. The steps of
# `plan/pending/the-top-level-of-the-sources-only-declares.md` empty the second
# list.
# ═══════════════════════════════════════════════════════════════════════════

"""The folder of this repository."""
const PROJECTURED_REPOSITORY_ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))

"""
The files of this repository whose `__init__` holds only work of a process, as
`file => what it does`.
"""
const PROJECTURED_PROCESS_INITS = Pair{String,String}[
    "source/backend/sdl/SdlBackend.jl" =>
        "resets the probes of the machine and the table of the replaced key methods, and sets two variables of the environment",
    "source/kernel/reference/ReferenceModule.jl" =>
        "puts a hint for an error into a table of `Base`",
    "source/tool/precompile/PrecompileFailure.jl" =>
        "reports the failures of the packages that loaded, and puts a callback into a table of `Base`",
]

"""
The forms of main that break PAR-TOP-LEVEL-DECLARES, as `form => reason`. A
form is its file and what it does, with no line (`KnownViolations.jl`).
"""
const PROJECTURED_TOP_LEVEL_KNOWN = Pair{String,String}[
    "source/projectured/Projectured.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedACP/src/ProjecturedACP.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedAdaptagrams/src/ProjecturedAdaptagrams.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/all/ProjecturedAll.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedAnthropic/src/ProjecturedAnthropic.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedBook/src/ProjecturedBook.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedBook/src/ProjecturedBook.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/book/BookToSyntax.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedBookExample/src/ProjecturedBookExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedBookTest/src/ProjecturedBookTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedBuilder/src/ProjecturedBuilder.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedChart/src/ProjecturedChart.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedChart/src/ProjecturedChart.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/chart/ChartModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedChartExample/src/ProjecturedChartExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedChartTest/src/ProjecturedChartTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedConsole/src/ProjecturedConsole.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedConsole/src/ProjecturedConsole.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedConsoleTest/src/ProjecturedConsoleTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedConversationExample/src/ProjecturedConversationExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDBCatalog/src/ProjecturedDBCatalog.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDBCatalog/src/ProjecturedDBCatalog.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDBCatalogExample/src/ProjecturedDBCatalogExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDBCatalogTest/src/ProjecturedDBCatalogTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDataFrames/src/ProjecturedDataFrames.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDataFrames/src/ProjecturedDataFrames.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "source/adapter/dataframes/DataFramesModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedDatabase/src/ProjecturedDatabase.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDatabase/src/ProjecturedDatabase.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDatabaseExample/src/ProjecturedDatabaseExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedDatabaseTest/src/ProjecturedDatabaseTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedExample/src/ProjecturedExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedFSM/src/ProjecturedFSM.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedFSM/src/ProjecturedFSM.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedFSMExample/src/ProjecturedFSMExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedFSMTest/src/ProjecturedFSMTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedFormula/src/ProjecturedFormula.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedFormula/src/ProjecturedFormula.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/formula/FormulaModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedFormulaExample/src/ProjecturedFormulaExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedFormulaTest/src/ProjecturedFormulaTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedGit/src/ProjecturedGit.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedGit/src/ProjecturedGit.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/git/GitModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedGitExample/src/ProjecturedGitExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedGitTest/src/ProjecturedGitTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedGraph/src/ProjecturedGraph.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedGraph/src/ProjecturedGraph.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/graph/GraphLayoutToGraphics.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedGraphExample/src/ProjecturedGraphExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedGraphTest/src/ProjecturedGraphTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/integrations/ProjecturedIntegrations.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedJSON/src/ProjecturedJSON.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedJSON/src/ProjecturedJSON.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/json/JsonModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedJSONExample/src/ProjecturedJSONExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedJSONTest/src/ProjecturedJSONTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedJulia/src/ProjecturedJulia.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedJulia/src/ProjecturedJulia.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/julia/JuliaModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/domain/julia/JuliaParser.jl a `for` loop" =>
        "makes methods from a fixed list; step 3 writes the methods",
    "package/ProjecturedJuliaExample/src/ProjecturedJuliaExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedJuliaTest/src/ProjecturedJuliaTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedKernel/src/ProjecturedKernel.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/kernel/editor/Editor.jl a docstring that documents nothing" =>
        "a comment separates the docstring from its definition; step 3 joins them",
    "source/kernel/KernelModule.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedLanguageServer/src/ProjecturedLanguageServer.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedLanguageServer/src/ProjecturedLanguageServer.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMCP/src/ProjecturedMCP.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMCP/src/ProjecturedMCP.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "source/adapter/mcp/McpServer.jl a docstring that documents nothing" =>
        "a comment separates the docstring from its definition; step 3 joins them",
    "package/ProjecturedMCPTest/src/ProjecturedMCPTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMarkdown/src/ProjecturedMarkdown.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMarkdown/src/ProjecturedMarkdown.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/markdown/MarkdownModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/domain/markdown/MarkdownToSyntax.jl a `for` loop" =>
        "makes methods from a fixed list; step 3 writes the methods",
    "package/ProjecturedMarkdownExample/src/ProjecturedMarkdownExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMarkdownTest/src/ProjecturedMarkdownTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMath/src/ProjecturedMath.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMath/src/ProjecturedMath.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/math/MathToSyntax.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedMathExample/src/ProjecturedMathExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMathTest/src/ProjecturedMathTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMermaid/src/ProjecturedMermaid.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMermaid/src/ProjecturedMermaid.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/mermaid/MermaidModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedMermaidExample/src/ProjecturedMermaidExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedMermaidTest/src/ProjecturedMermaidTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedODBC/src/ProjecturedODBC.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedODBCTest/src/ProjecturedODBCTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedOllama/src/ProjecturedOllama.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedOpenRouter/src/ProjecturedOpenRouter.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPDF/src/ProjecturedPDF.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPDF/src/ProjecturedPDF.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedPDFTest/src/ProjecturedPDFTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPivot/src/ProjecturedPivot.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPivot/src/ProjecturedPivot.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/pivot/PivotModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedPivotExample/src/ProjecturedPivotExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPivotTest/src/ProjecturedPivotTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatform/src/ProjecturedPlatform.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatform/src/ProjecturedPlatform.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatform/src/ProjecturedPlatform.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/serialization/FileProject.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/style/RadixPalette.jl a call of `register_palette!`" =>
        "fills the table of the palettes when the package loads; step 2",
    "source/platform/style/TailwindPalette.jl a call of `register_palette!`" =>
        "fills the table of the palettes when the package loads; step 2",
    "source/platform/style/SolarizedPalette.jl a call of `register_palette!`" =>
        "fills the table of the palettes when the package loads; step 2",
    "source/platform/style/OklchPalette.jl a call of `register_palette!`" =>
        "fills the table of the palettes when the package loads; step 2",
    "source/platform/style/Theme.jl a `for` loop" =>
        "makes methods from a fixed list; step 3 writes the methods",
    "source/platform/widget/WidgetToGraphics.jl a `for` loop" =>
        "fills the table of the icons when the package loads; step 2",
    "source/platform/natural/TooltipContentToLayout.jl a docstring that documents nothing" =>
        "a comment separates the docstring from its definition; step 3 joins them",
    "source/platform/natural/TooltipNoteToLayout.jl a docstring that documents nothing" =>
        "a comment separates the docstring from its definition; step 3 joins them",
    "source/platform/roster/RosterModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/settingsmanaging/SettingsManagingModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/terminal/TerminalToWidget.jl defines `__init__`" =>
        "fills a table of the program at each start, and calls `atexit`; step 2 leaves only the `atexit` call",
    "source/platform/conversation/ConversationToWidget.jl a `for` loop" =>
        "makes methods from a fixed list; step 3 writes the methods",
    "source/platform/conversation/ConversationToWidget.jl a `for` loop" =>
        "makes methods from a fixed list; step 3 writes the methods",
    "source/platform/conversation/EvaluatorToWidget.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/inspector/InspectorModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/appearance/AppearanceModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/appearance/AppearanceDocument.jl a `for` loop" =>
        "makes methods from a fixed list; step 3 writes the methods",
    "source/platform/fault/FaultLogToSyntax.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/fileformat/FileToContent.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/undo/UndoModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/filesystem/FileSystemToSyntax.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/help/HelpModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/log/MessageLogToSyntax.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/statistics/FrameStatisticsModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/navigator/NavigatorModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/task/TaskGroupToWidget.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/assistant/AssistantToWidget.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/mcplog/McpLogToWidget.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/platform/PlatformModule.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformExample/src/ProjecturedPlatformExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformExample/src/ProjecturedPlatformExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformExample/src/ProjecturedPlatformExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformTest/src/ProjecturedPlatformTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformTest/src/ProjecturedPlatformTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformTest/src/ProjecturedPlatformTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformTest/src/ProjecturedPlatformTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPlatformTest/src/ProjecturedPlatformTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedPrecompile/src/ProjecturedPrecompile.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedProcess/src/ProjecturedProcess.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedProcess/src/ProjecturedProcess.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedProcessExample/src/ProjecturedProcessExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedProcessTest/src/ProjecturedProcessTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedREPL/src/ProjecturedREPL.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedRST/src/ProjecturedRST.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedRST/src/ProjecturedRST.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/rst/RstModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "source/domain/rst/RstToSyntax.jl a `for` loop" =>
        "makes methods from a fixed list; step 3 writes the methods",
    "package/ProjecturedRSTExample/src/ProjecturedRSTExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedRSTTest/src/ProjecturedRSTTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedResearch/src/ProjecturedResearch.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedResearch/src/ProjecturedResearch.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/research/ResearchModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedResearchExample/src/ProjecturedResearchExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedResearchTest/src/ProjecturedResearchTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSDL/src/ProjecturedSDL.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSDL/src/ProjecturedSDL.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedSDLExample/src/ProjecturedSDLExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSQL/src/ProjecturedSQL.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSQL/src/ProjecturedSQL.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSQLExample/src/ProjecturedSQLExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSQLTest/src/ProjecturedSQLTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSequenceChart/src/ProjecturedSequenceChart.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSequenceChart/src/ProjecturedSequenceChart.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSequenceChartExample/src/ProjecturedSequenceChartExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedSequenceChartTest/src/ProjecturedSequenceChartTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedTulip/src/ProjecturedTulip.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedTulip/src/ProjecturedTulip.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedVideo/src/ProjecturedVideo.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedVideo/src/ProjecturedVideo.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedVideoTest/src/ProjecturedVideoTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedWeb/src/ProjecturedWeb.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedWeb/src/ProjecturedWeb.jl a call of `Core.eval`" =>
        "exports each name of another module; step 4 writes the lines",
    "package/ProjecturedWebTest/src/ProjecturedWebTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedWorkflow/src/ProjecturedWorkflow.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedWorkflow/src/ProjecturedWorkflow.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "source/domain/workflow/WorkflowModule.jl defines `__init__`" =>
        "fills a table of the program at each start; step 2 makes the table a function with a method for each part",
    "package/ProjecturedWorkflowExample/src/ProjecturedWorkflowExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedWorkflowTest/src/ProjecturedWorkflowTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedXML/src/ProjecturedXML.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedXML/src/ProjecturedXML.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedXMLExample/src/ProjecturedXMLExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedXMLTest/src/ProjecturedXMLTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedYAML/src/ProjecturedYAML.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedYAML/src/ProjecturedYAML.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedYAMLExample/src/ProjecturedYAMLExample.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
    "package/ProjecturedYAMLTest/src/ProjecturedYAMLTest.jl a `for` loop" =>
        "passes the names of a module to another module; step 4 writes the lines",
]

"""
    check_projectured_top_level(package_name; name)
    check_projectured_top_level(; name = "projectured")

The guard of PAR-TOP-LEVEL-DECLARES for the package `package_name` of this
repository, for its example package and for its test package: the three
packages whose suite is the suite of the test package. With no package, the
guard reads each package of the repository.
"""
function check_projectured_top_level(package_name::AbstractString; name = package_name)
    names = [candidate for candidate in (package_name, package_name * "Example", package_name * "Test")
             if isdir(joinpath(PROJECTURED_REPOSITORY_ROOT, "package", candidate))]
    check_top_level(PROJECTURED_REPOSITORY_ROOT, names; name,
                    process_inits = PROJECTURED_PROCESS_INITS,
                    known = PROJECTURED_TOP_LEVEL_KNOWN)
end

function check_projectured_top_level(; name = "projectured")
    folder = joinpath(PROJECTURED_REPOSITORY_ROOT, "package")
    names = sort([candidate for candidate in readdir(folder)
                  if isfile(joinpath(folder, candidate, "src", candidate * ".jl"))])
    check_top_level(PROJECTURED_REPOSITORY_ROOT, names; name,
                    process_inits = PROJECTURED_PROCESS_INITS,
                    known = PROJECTURED_TOP_LEVEL_KNOWN)
end
