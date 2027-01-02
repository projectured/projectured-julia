"Constants whose value only the load of the package makes, for the rule that gives a start the constants of a package."
module LoadProgram

const NAMES = String[]
const SIZES = Dict("small" => 1, "large" => 9)
const SIZE_LOCK = ReentrantLock()
const LIMIT = Ref{Int}()
const EDGE_COUNT = 4
const FILLED_NAMES = String[]
push!(FILLED_NAMES, "first")
const NAME_LISTS = [NAMES, String[]]
const OPEN_SIZES = Vector{Int}(undef, 3)
const OPEN_COUNT = Ref{Int}()
const PLACES = Int[]
const STEP = Ref(1)
const OTHER_NAMES = String[]

function __init__()
    count = 3
    LIMIT[] = max(EDGE_COUNT, 16)
    STEP[] = count
    append!(PLACES, 1:count)
    if haskey(ENV, "LOAD_PROGRAM_NAMES")
        for name in split(ENV["LOAD_PROGRAM_NAMES"], ',')
            push!(OTHER_NAMES, name)
        end
    end
    return
end

add_name!(name::String) = (push!(NAMES, name); length(NAMES) < LIMIT[])
get_size(name::String) = lock(() -> get(SIZES, name, 0), SIZE_LOCK)

end
