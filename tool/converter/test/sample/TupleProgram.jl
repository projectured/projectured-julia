# A program whose methods of `iterate` have the types of a tuple in their signature, as the packages for tables do.
module TupleProgram

struct Skipper
    items::Vector{Int}
end

Base.iterate(skipper::Skipper) = iterate(skipper.items)
Base.iterate(skipper::Skipper, (_, place)::Tuple{Nothing, Any}) = iterate(skipper.items, place)
Base.iterate(skipper::Skipper, state::Tuple) = iterate(skipper.items, last(state))

struct Indices
    items::Vector{Int}
end

Base.iterate(indices::Indices, (_, place)::Tuple{Nothing, Any}) = iterate(indices.items, place)
Base.iterate(indices::Indices, (_, place)::Tuple{Union{Nothing, Int}, Any}) = iterate(indices.items, place)
Base.iterate(indices::Indices, state::Tuple) = iterate(indices.items, last(state))

"A method with a default value is two methods, and a call without the last argument goes to no other one."
find_place(skipper::Skipper, (first, last)::Tuple{Int, Int}, count::Int = 1) = first + last + count
find_place(skipper::Skipper, place, count) = count

"No other method takes the calls of this one."
find_end((first, last)::Tuple{Int, Int}) = last

end
