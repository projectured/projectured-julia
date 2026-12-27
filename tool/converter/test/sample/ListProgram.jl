"A small program with a list of all its formats, for the tests of the parts of a program."
module ListProgram

abstract type Format end

struct PlainFormat <: Format end

struct TableFormat <: Format end

"A file of one format. The type of each file has a name of its own."
struct FormatFile{F <: Format}
    format::F
end

const PlainFile = FormatFile{PlainFormat}
const TableFile = FormatFile{TableFormat}

get_ending(::PlainFormat) = "txt"
get_ending(::TableFormat) = get_table_ending()

get_table_ending() = "csv"

"The first type in the signature of a method of `get_ending`."
get_format_type(method::Method) = method.sig.parameters[2]

"Each format that has an ending."
collect_formats() = Format[type() for type in sort!([get_format_type(method) for method in methods(get_ending)]; by = string)]

"The type of a format, from its name in a file."
find_format_type(name::Symbol) = getglobal(@__MODULE__, name)

find_endings() = String[get_ending(format) for format in collect_formats()]

end
