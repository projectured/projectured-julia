"""
    ProjecturedGit

The git domain: the commits of a range, a commit, the change of one file and a
file at a revision as documents that the `git` program reads, their pages, and
the values of the output of git with the functions that read that output.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedGit

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EditorModule, EventModule,
    GestureBindingModule, GestureModule, ImmutableModule, IntentModule, IoMapModule, OperationModule,
    ProjectionModule, ReferenceModule, SelectionModule, ToolModule
using ProjecturedPlatform: ArrangementModule, AssistantModule, CollectionModule,
    DomainModule, FileChangeModule, GraphicsModule, LayoutModule, LinkModule,
    PrimitiveModule, ProjectionAlgebraModule, RosterModule, SerializationModule,
    StyleModule, TextModule, TooltipModule, TreeModule, WidgetModule

using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/git/GitModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedGit`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .GitModule
export ACGitChangedFolder, ACGitCommit, ACGitCommitRange, ACGitDiffText, ACGitFileChange,
       ACGitFileRevision, ACGitFileText, ACGitTheme, AGitChangedFolder, AGitCommit,
       AGitCommitRange, AGitDiffText, AGitFileChange, AGitFileRevision, AGitFileText,
       AGitTheme, ApplyGitCommitRangeOperation, DCGitChangedFolder, DCGitCommit,
       DCGitCommitRange, DCGitDiffText, DCGitFileChange, DCGitFileRevision, DCGitFileText,
       DCGitTheme, GitChangedFolder, GitCommit, GitCommitHeader, GitCommitRange,
       GitCommitRangeToWidget, GitCommitToWidget, GitDiffFile, GitDiffHunk, GitDiffLine,
       GitDiffText, GitDocument, GitException, GitFileChange, GitFileChangeToWidget,
       GitFileRevision, GitFileRevisionToWidget, GitFileSummary, GitFileText, GitLinePlace,
       GitText, GitTextLine, GitTextToText, GitTheme, ICGitChangedFolder, ICGitCommit,
       ICGitCommitRange, ICGitDiffText, ICGitFileChange, ICGitFileRevision, ICGitFileText,
       ICGitTheme, MCGitChangedFolder, MCGitCommit, MCGitCommitRange, MCGitDiffText,
       MCGitFileChange, MCGitFileRevision, MCGitFileText, MCGitTheme, MGitChangedFolder,
       MGitCommit, MGitCommitRange, MGitDiffText, MGitFileChange, MGitFileRevision,
       MGitFileText, MGitTheme, RCGitChangedFolder, RCGitCommit, RCGitCommitRange,
       RCGitDiffText, RCGitFileChange, RCGitFileRevision, RCGitFileText, RCGitTheme,
       ScaledGitTheme, get_git_style, parse_git_commit_text, parse_git_diff_text,
       parse_git_log_text, read_git_document!

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(GitModule)
end

end # module ProjecturedGit
