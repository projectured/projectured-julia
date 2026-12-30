# A program that calls the type that one of its functions gives, as the parsers do that make one of two structs for each kind of a document.
module LayoutProgram

abstract type Record end

"The converter writes the methods of both, one for each struct below `Record`."
function make_from_list end
function make_from_names end

abstract type ACard <: Record end
struct Card <: ACard
    text::String
end

abstract type AMemo <: Record end
struct Note <: AMemo
    text::String
end
mutable struct Draft <: AMemo
    text::String
end

abstract type ARow <: Record end

abstract type APage <: Record end
struct Page <: APage
    text::String
    number::Int
end
mutable struct DraftPage <: APage
    text::String
    number::Int
end

"No code makes a value of it, and only a function without a call for its family names it."
abstract type ASketch <: Record end
struct Sketch <: ASketch
    text::String
end

abstract type Layout end
struct PlainLayout <: Layout end
struct DraftLayout <: Layout end

find_card_type(::Type{ACard}) = Card

find_plain_type(::Type{AMemo}) = Note
find_plain_type(::Type{APage}) = Page
find_plain_type(::Type{ASketch}) = Sketch
find_draft_type(::Type{AMemo}) = Draft
find_draft_type(::Type{APage}) = DraftPage
find_plain_type(::Type{ARow}) = Entry
find_draft_type(::Type{ARow}) = DraftEntry

"The type that a layout has for a family. For a family that only the run knows, Julia knows no type."
find_memo_type(::PlainLayout, family::Type) = find_plain_type(family)
find_memo_type(::DraftLayout, family::Type) = find_draft_type(family)

"The run gives the types, so Julia knows no list of them."
find_open_type(types::Vector{Type}, place::Int)::Type{<:Record} = types[place]
find_reader(name::String) = name == "upper" ? uppercase : lowercase

make_card(text::String) = find_card_type(ACard)(text)
make_memo(layout::Layout, text::String) = find_memo_type(layout, AMemo)(text)
list_memos(layout::Layout) = find_memo_type(layout, AMemo)[]
make_open(types::Vector{Type}, text::String) = find_open_type(types, 1)(text)
read_text(name::String, text::String) = find_reader(name)(text)

"A variable holds the type, also when each branch gives another one."
function make_held_memo(layout::Layout, text::String)
    type = find_memo_type(layout, AMemo)
    return type(text)
end
function make_memo_or_card(layout::Layout, text::String, is_card::Bool)
    type = is_card ? Card : find_memo_type(layout, AMemo)
    return type(text)
end
function make_known_memo(text::String)
    type = Note
    return type(text)
end

"The type can be each one below `Record`, or the variable can hold a function."
function make_held_open(types::Vector{Type}, text::String)
    type = find_open_type(types, 1)
    return type(text)
end
function read_or_make(name::String, text::String)
    action = isempty(name) ? Card : find_reader(name)
    return action(text)
end

"The names of the values stand in the call."
Base.@kwdef struct Entry <: ARow
    text::String
    size::Int = 1
end
Base.@kwdef mutable struct DraftEntry <: ARow
    text::String
    size::Int = 2
end
make_row(layout::Layout, text::String) = find_memo_type(layout, ARow)(; text = text, size = 3)
function make_held_row(layout::Layout, text::String)
    type = find_memo_type(layout, ARow)
    return type(; text)
end

"The type goes to another function, and this one calls it."
make_page(T::Type, text::String) = T(text, 1)
make_page_of_layout(layout::Layout, text::String) = make_page(find_memo_type(layout, APage), text)

describe(card::Card) = "card " * card.text
describe(memo::Note) = "note " * memo.text
describe(memo::Draft) = "draft " * memo.text
describe(memo::Sketch) = "sketch " * memo.text
describe(page::Page) = "page " * page.text
describe(page::DraftPage) = "draft of a page " * page.text
describe(row::Entry) = string("row ", row.text, " ", row.size)
describe(row::DraftEntry) = string("draft of a row ", row.text, " ", row.size)

"Two modules have a type with this name. Giulia has no modules, so the text there has a longer name for each one."
struct Seal
    text::String
end
module Old
    struct Seal
        number::Int
    end
end
name_type_of(value) = string(nameof(typeof(value)))

"The short text of a value, as in a cell of a table."
write_short_text(value) = sprint(print, value; context = (:compact => true, :limit => true))

"The parts of a tuple select the method, also when only the run knows their types."
find_end((_, place)::Tuple{Nothing, Any}) = place
find_end((first, last)::Tuple{Int, Int}) = first + last
find_end(place) = 0

function write_layouts()
    layouts = Layout[PlainLayout(), DraftLayout()]
    records = Record[make_card("a")]
    for layout in layouts
        append!(records, list_memos(layout))
        push!(records, make_memo(layout, "b"))
        push!(records, make_page_of_layout(layout, "c"))
        append!(records, Record[make_held_memo(layout, "f"), make_memo_or_card(layout, "g", true), make_memo_or_card(layout, "h", false)])
        append!(records, Record[make_row(layout, "i"), make_held_row(layout, "j")])
    end
    append!(records, Record[make_known_memo("l"), read_or_make("", "m")])
    return join([[describe(record) for record in records]; read_text("upper", "e"); read_or_make("upper", "n"); name_type_of(Seal("o")); name_type_of(Old.Seal(1)); name_type_of(records[1])], ", ")
end

end
