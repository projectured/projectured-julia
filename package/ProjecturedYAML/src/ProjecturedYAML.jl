"""
    ProjecturedYAML

The YAML source domain.

The document types, the text parser, the syntax projection that renders and
edits them, and the `YamlFile` wrapper that reads and writes `.yaml`/`.yml`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedYAML

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    ImmutableModule, IntentModule, IoMapModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, NaturalModule,
    PrimitiveModule, ProjectionAlgebraModule, SerializationModule, StyleModule,
    SyntaxModule, TextModule, TooltipModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/yaml/YamlModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedYAML`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .YamlModule
export ACYamlBool, ACYamlInsertion, ACYamlMapping, ACYamlMappingEntry, ACYamlNothing,
       ACYamlNull, ACYamlNumber, ACYamlSequence, ACYamlString, ACYamlTheme, AYamlBool,
       AYamlInsertion, AYamlMapping, AYamlMappingEntry, AYamlNothing, AYamlNull,
       AYamlNumber, AYamlSequence, AYamlString, AYamlTheme, DCYamlBool, DCYamlInsertion,
       DCYamlMapping, DCYamlMappingEntry, DCYamlNothing, DCYamlNull, DCYamlNumber,
       DCYamlSequence, DCYamlString, DCYamlTheme, ICYamlBool, ICYamlInsertion,
       ICYamlMapping, ICYamlMappingEntry, ICYamlNothing, ICYamlNull, ICYamlNumber,
       ICYamlSequence, ICYamlString, ICYamlTheme, MCYamlBool, MCYamlInsertion,
       MCYamlMapping, MCYamlMappingEntry, MCYamlNothing, MCYamlNull, MCYamlNumber,
       MCYamlSequence, MCYamlString, MCYamlTheme, MYamlBool, MYamlInsertion, MYamlMapping,
       MYamlMappingEntry, MYamlNothing, MYamlNull, MYamlNumber, MYamlSequence, MYamlString,
       MYamlTheme, RCYamlBool, RCYamlInsertion, RCYamlMapping, RCYamlMappingEntry,
       RCYamlNothing, RCYamlNull, RCYamlNumber, RCYamlSequence, RCYamlString, RCYamlTheme,
       ScaledYamlTheme, YamlBool, YamlBoolToSyntaxLeaf, YamlDocument, YamlFile,
       YamlFileFormat, YamlInsertion, YamlInsertionToSyntaxLeaf, YamlMapping,
       YamlMappingEntry, YamlMappingToSyntaxNode, YamlNothing, YamlNull,
       YamlNullToSyntaxLeaf, YamlNumber, YamlNumberToSyntaxLeaf, YamlSequence,
       YamlSequenceToBlockSyntaxNode, YamlSequenceToSyntaxNode, YamlString,
       YamlStringToSyntaxLeaf, YamlTheme, YamlToSyntax, get_yaml_style, parse_yaml,
       parse_yaml_file

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(YamlModule)
    run_file_workload(YamlModule.YamlFile)
end

end # module ProjecturedYAML
