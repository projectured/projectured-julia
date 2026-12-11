"""
    ProjecturedJSON

The JSON source domain: the document types (`JsonObject`, `JsonArray`,
`JsonString`, …), the text parser, the syntax projection that renders and edits
them, and the `JsonFile` wrapper that reads and writes `.json`.

Depends only on the three engine packages, and on no other domain.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedJSON

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    ImmutableModule, OperationModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: AssistantModule, CollectionModule, DisplayModule, DomainModule,
    FileFormatModule, FocusModule, NaturalModule, PrimitiveModule, ProjectionAlgebraModule,
    SerializationModule, StyleModule, SyntaxModule, TextModule, TooltipModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/json/JsonModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedJSON`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .JsonModule
export ACJsonArray, ACJsonArrayView, ACJsonBool, ACJsonBoolView, ACJsonInsertion,
       ACJsonInsertionView, ACJsonNothing, ACJsonNothingView, ACJsonNull, ACJsonNullView,
       ACJsonNumber, ACJsonNumberView, ACJsonObject, ACJsonObjectEntry,
       ACJsonObjectEntryView, ACJsonObjectView, ACJsonString, ACJsonStringView, ACJsonTheme,
       AJsonArray, AJsonArrayView, AJsonBool, AJsonBoolView, AJsonInsertion,
       AJsonInsertionView, AJsonNothing, AJsonNothingView, AJsonNull, AJsonNullView,
       AJsonNumber, AJsonNumberView, AJsonObject, AJsonObjectEntry, AJsonObjectEntryView,
       AJsonObjectView, AJsonString, AJsonStringView, AJsonTheme, DCJsonArray,
       DCJsonArrayView, DCJsonBool, DCJsonBoolView, DCJsonInsertion, DCJsonInsertionView,
       DCJsonNothing, DCJsonNothingView, DCJsonNull, DCJsonNullView, DCJsonNumber,
       DCJsonNumberView, DCJsonObject, DCJsonObjectEntry, DCJsonObjectEntryView,
       DCJsonObjectView, DCJsonString, DCJsonStringView, DCJsonTheme, ICJsonArray,
       ICJsonArrayView, ICJsonBool, ICJsonBoolView, ICJsonInsertion, ICJsonInsertionView,
       ICJsonNothing, ICJsonNothingView, ICJsonNull, ICJsonNullView, ICJsonNumber,
       ICJsonNumberView, ICJsonObject, ICJsonObjectEntry, ICJsonObjectEntryView,
       ICJsonObjectView, ICJsonString, ICJsonStringView, ICJsonTheme, JsonArray,
       JsonArrayToSyntaxNode, JsonArrayView, JsonBool, JsonBoolToSyntaxLeaf, JsonBoolView,
       JsonDocument, JsonFile, JsonFileFormat, JsonInsertion, JsonInsertionToSyntaxLeaf,
       JsonInsertionView, JsonNothing, JsonNothingView, JsonNull, JsonNullToSyntaxLeaf,
       JsonNullView, JsonNumber, JsonNumberToSyntaxLeaf, JsonNumberView, JsonObject,
       JsonObjectEntry, JsonObjectEntryToSyntaxNode, JsonObjectEntryView,
       JsonObjectToSyntaxNode, JsonObjectView, JsonString, JsonStringToSyntaxLeaf,
       JsonStringView, JsonTheme, JsonToSyntax, JsonView, MCJsonArray, MCJsonArrayView,
       MCJsonBool, MCJsonBoolView, MCJsonInsertion, MCJsonInsertionView, MCJsonNothing,
       MCJsonNothingView, MCJsonNull, MCJsonNullView, MCJsonNumber, MCJsonNumberView,
       MCJsonObject, MCJsonObjectEntry, MCJsonObjectEntryView, MCJsonObjectView,
       MCJsonString, MCJsonStringView, MCJsonTheme, MJsonArray, MJsonArrayView, MJsonBool,
       MJsonBoolView, MJsonInsertion, MJsonInsertionView, MJsonNothing, MJsonNothingView,
       MJsonNull, MJsonNullView, MJsonNumber, MJsonNumberView, MJsonObject,
       MJsonObjectEntry, MJsonObjectEntryView, MJsonObjectView, MJsonString,
       MJsonStringView, MJsonTheme, RCJsonArray, RCJsonArrayView, RCJsonBool,
       RCJsonBoolView, RCJsonInsertion, RCJsonInsertionView, RCJsonNothing,
       RCJsonNothingView, RCJsonNull, RCJsonNullView, RCJsonNumber, RCJsonNumberView,
       RCJsonObject, RCJsonObjectEntry, RCJsonObjectEntryView, RCJsonObjectView,
       RCJsonString, RCJsonStringView, RCJsonTheme, ScaledJsonTheme, get_json_style,
       parse_json, parse_json_file

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(JsonModule)
    run_file_workload(JsonModule.JsonFile)
end

end # module ProjecturedJSON
