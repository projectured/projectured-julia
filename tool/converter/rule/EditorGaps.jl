# The methods of the editor whose form Leia does not have yet. The rules of each program with the packages of the editor can name this table in `known_gaps`.

include(joinpath(@__DIR__, "..", "test", "package", "KnownGaps.jl"))

"""
The methods of the editor that only stop, and a constant that gets its exact type. The call of the first two fails in Julia too: the default value uses the type parameter `F`, and a call without
braces gives it no type. The others give a type that is no exact one, such as `Any`.
"""
const EDITOR_GAPS = ["no gap: the call fails in Julia too" => [string("ProjecturedPlatform.SerializationModule.", name) for name in (
    "File(; filename, content = make_document_seed(get_file_format_domain(F())), disk = FileDiskState(), selection = nothing, mouse_target = nothing)",
    "MFile(; filename, content = make_document_seed(get_file_format_domain(F())), disk = FileDiskState(), selection = nothing)")],
    TYPE_RESULT => ["Base.eltype(value::CellVectorView)", "Base.eltype(value::ListNode)", "Base.eltype(value::Reference)"],
    "`reinterpret` of an array" => ["ProjecturedKernel.ToolModule._read_meaning_record(io::IO)"],
    "764: `write` of a list whose type is no `Vector`" => ["ProjecturedKernel.ToolModule._append_meaning_records!(store::_MeaningStore, texts, vectors)"],
    "the type of a constructor with braces, called with a value of an open type" => ["ProjecturedPlatform.StyleModule._TAILWIND_SHADES"],
    "the fields of the hash table in a `Dict` of Julia" => ["ProjecturedPlatform.MemoryModule._get_graph_table_bytes(graph::_MemoryGraph)"],
    "an index of the type `Int32` into a `BitVector`" => ["ProjecturedPlatform.MemoryModule._make_postorder(graph::_MemoryGraph)"]]
