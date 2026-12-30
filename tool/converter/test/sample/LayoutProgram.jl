# A program that calls the type that one of its functions gives, as the parsers do that make one of two structs for each kind of a document.
module LayoutProgram

abstract type Record end

"The converter writes its methods, one for each struct below `Record`."
function make_from_list end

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

"The type goes to another function, and this one calls it."
make_page(T::Type, text::String) = T(text, 1)
make_page_of_layout(layout::Layout, text::String) = make_page(find_memo_type(layout, APage), text)

describe(card::Card) = "card " * card.text
describe(memo::Note) = "note " * memo.text
describe(memo::Draft) = "draft " * memo.text
describe(memo::Sketch) = "sketch " * memo.text
describe(page::Page) = "page " * page.text
describe(page::DraftPage) = "draft of a page " * page.text

function write_layouts()
    layouts = Layout[PlainLayout(), DraftLayout()]
    records = Record[make_card("a")]
    for layout in layouts
        append!(records, list_memos(layout))
        push!(records, make_memo(layout, "b"))
        push!(records, make_page_of_layout(layout, "c"))
    end
    push!(records, make_open(Type[Note], "d"))
    return join([[describe(record) for record in records]; read_text("upper", "e")], ", ")
end

end
