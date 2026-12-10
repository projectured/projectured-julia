using ProjecturedJSON.JsonModule: JsonArray, JsonArrayToSyntaxNode, JsonBool,
    JsonBoolToSyntaxLeaf, JsonInsertion, JsonInsertionToSyntaxLeaf, JsonNull,
    JsonNullToSyntaxLeaf, JsonNumber, JsonNumberToSyntaxLeaf, JsonObject, JsonObjectEntry,
    JsonObjectEntryToSyntaxNode, JsonObjectToSyntaxNode, JsonString, JsonStringToSyntaxLeaf
using ProjecturedKernel.CellModule: Cell
using ProjecturedPlatform.ProjectionAlgebraModule: ChainingProjection, CopyingProjection,
    RecursiveProjection, TypeDispatchingProjection
using ProjecturedPlatform.StyleModule: FontFileMeasure
using ProjecturedPlatform.SyntaxModule: SyntaxToText
using ProjecturedPlatform.TextModule: TextToGraphics
using ProjecturedXML.XmlModule: XmlAttribute, XmlAttributeToSyntaxNode, XmlElement,
    XmlElementToSyntaxNode, XmlText, XmlTextToSyntaxLeaf

function JsonXmlToSyntax()
    RecursiveProjection(TypeDispatchingProjection(
        JsonNull        => JsonNullToSyntaxLeaf(),
        JsonBool        => JsonBoolToSyntaxLeaf(),
        JsonNumber      => JsonNumberToSyntaxLeaf(),
        JsonString      => JsonStringToSyntaxLeaf(),
        JsonArray       => JsonArrayToSyntaxNode(),
        JsonObject      => JsonObjectToSyntaxNode(),
        JsonInsertion   => JsonInsertionToSyntaxLeaf(),
        JsonObjectEntry => JsonObjectEntryToSyntaxNode(),
        Vector{Cell}    => CopyingProjection(),
        XmlText         => XmlTextToSyntaxLeaf(),
        XmlAttribute    => XmlAttributeToSyntaxNode(),
        XmlElement      => XmlElementToSyntaxNode(),
    ))
end

function make_mixed_projection_example(; measure=FontFileMeasure())
    ChainingProjection(
        JsonXmlToSyntax(),
        RecursiveProjection(SyntaxToText()),
        TextToGraphics(measure=measure),
    )
end
