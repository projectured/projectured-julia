"""
    ProjecturedXML

The XML source domain.

The element and attribute documents, the text parser, the syntax projection,
and the `XmlFile` wrapper that reads and writes `.xml`.

The written `using` lines below bind each module of a lower package that a file of
this package names, so `..XxxModule` in a submodule resolves to it.
"""
module ProjecturedXML

using ProjecturedKernel
using ProjecturedPlatform

using ProjecturedKernel: CellModule, DocumentModule, EventModule, GestureBindingModule,
    ImmutableModule, ProjectionModule, ReferenceModule, SelectionModule
using ProjecturedPlatform: CollectionModule, DisplayModule, DomainModule, NaturalModule,
    PrimitiveModule, ProjectionAlgebraModule, SerializationModule, StyleModule,
    SyntaxModule, TextModule, TooltipModule

using ProjecturedPlatform.ApplicationModule: run_file_workload
using ProjecturedPlatform.DisplayModule: run_natural_rows_workload

include("../../../source/domain/xml/XmlModule.jl")

# The names of the domain at the level of the package, so that `using ProjecturedXML`
# gives them, as `using ProjecturedPlatform` gives the names of the platform.
using .XmlModule
export ACXmlAttribute, ACXmlElement, ACXmlInsertion, ACXmlNothing, ACXmlText, ACXmlTheme,
       AXmlAttribute, AXmlElement, AXmlInsertion, AXmlNothing, AXmlText, AXmlTheme,
       DCXmlAttribute, DCXmlElement, DCXmlInsertion, DCXmlNothing, DCXmlText, DCXmlTheme,
       ICXmlAttribute, ICXmlElement, ICXmlInsertion, ICXmlNothing, ICXmlText, ICXmlTheme,
       MCXmlAttribute, MCXmlElement, MCXmlInsertion, MCXmlNothing, MCXmlText, MCXmlTheme,
       MXmlAttribute, MXmlElement, MXmlInsertion, MXmlNothing, MXmlText, MXmlTheme,
       PRED_REF_ELEMENT_TAG, RCXmlAttribute, RCXmlElement, RCXmlInsertion, RCXmlNothing,
       RCXmlText, RCXmlTheme, ScaledXmlTheme, XmlAttribute, XmlAttributeToSyntaxNode,
       XmlDocument, XmlElement, XmlElementToSyntaxNode, XmlFile, XmlFileFormat,
       XmlInsertion, XmlInsertionToSyntaxLeaf, XmlNothing, XmlText, XmlTextToSyntaxLeaf,
       XmlTheme, XmlToSyntax, get_xml_style, parse_xml, parse_xml_file

# The workload of this package: the natural rows of this domain, which every
# first window of the display builds, and the open of a file of this domain in
# the application window, a click, a key, a save, an undo and the name buffer.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead begin
    run_natural_rows_workload(XmlModule)
    run_file_workload(XmlModule.XmlFile)
end

end # module ProjecturedXML
