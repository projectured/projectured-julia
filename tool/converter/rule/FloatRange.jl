"""
    FloatRanges

A range of numbers of the type `Float64` for the program of Leia, which has ranges of whole numbers only. The replacements of
[ApplicationReplacements.leia](ApplicationReplacements.leia) make one in the place of `first:step:last`.
"""
module FloatRanges

export FloatRange

"The two ends of a range and its step. Nothing goes through its values, so it computes none."
struct FloatRange <: AbstractRange{Float64}
    start::Float64
    step::Float64
    stop::Float64
end

Base.step(range::FloatRange) = range.step

end
