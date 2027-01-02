# The methods and the structs of the packages whose form Giulia does not have yet, for the `known_gaps` of the rules. The rules files in this folder include it.
#
# The name of a gap is its number in the list of the faults of Giulia, or its plan. A gap without a number has some words. When
# Giulia takes the form, its rows go away: a conversion without the rows then accepts these methods.

const LOST_PARAMETER = "decision 381: a call can leave a type parameter without a type"
const TYPE_RESULT = "step 4 of a-call-selects-its-method-when-the-program-runs.md: the type `Type{<:X}`"
const OPEN_PART_OF_TEXT = "no number: `SubString` of a value with an open type or of a `SubString`, with a range"
const COLON_TYPE = "no number: the type `Colon` and the function `~` as a type"
const LAZY_PARSE = "step 4 of a-call-selects-its-method-when-the-program-runs.md: `JSON.parse` of a lazy value has an argument `::Type{O}`"

"The gaps of each package, by the name of its module."
const PACKAGE_GAPS = [
    :LoggingExtras => ["step 4 of a-call-selects-its-method-when-the-program-runs.md: the types of the arguments as a value" => ["Base.CoreLogging.shouldlog(logger::EarlyFilteredLogger, args...)"]],
    :StructUtils => [
        COLON_TYPE => ["Base.getindex(x::List, ::typeof(~), key, val)", "StructUtils.Selectors._getindex(x, ::typeof(~), key::Union{KeyInd, Colon})",
            "StructUtils.Selectors._getindex(x, ::typeof(~), key::Union{KeyInd, Colon}, values, keymatched)"]],
    :JSON => [
        COLON_TYPE => ["Base.getindex(x::LazyValues, ::typeof(~), key, val)"],
        LAZY_PARSE => ["JSON.parse(x::LazyValue, ::Type{T} = Any; dicttype::Type{O} = DEFAULT_OBJECT_TYPE, null = nothing, style::StructStyle = StructUtils.DefaultStyle(), unknown_fields::Symbol = :ignore)",
            "Base.getindex(x::LazyValues)", "Base.show(io::IO, x::LazyValue)"],
        LOST_PARAMETER => ["JSON.Object(pairs::Pair{K, V}...)"],
        "no number: an array without a dimension" => ["StructUtils.lower(::JSONStyle, x::AbstractArray{<:Any, 0})"],
        "no number: `InexactError` with its arguments" => ["JSON.parseexactintegerlong(buf, first, nextpos, ::Type{T})"]],
    :OrderedCollections => [LOST_PARAMETER => ["OrderedCollections.OrderedDict(kv::Tuple{Vararg{Pair{K, V}}})", "OrderedCollections.OrderedDict(ps::Pair{K, V}...)"]],
    :DataStructures => [
        LOST_PARAMETER => ["DataStructures.DefaultDict(default::F, ps::Pair{K, V}...; kwargs...)", "DataStructures.DefaultDictBase(default::F, ps::Pair{K, V}...; kwargs...)",
            "DataStructures.DefaultOrderedDict(default::F, ps::Pair{K, V}...; kwargs...)", "DataStructures.DefaultOrderedDict(default::F, pairs...; kwargs...)",
            "DataStructures.RobinDict(ps::Pair{K, V}...)", "DataStructures.list(elts::T...)"],
        TYPE_RESULT => ["Base.eltype(value::IntDisjointSet)"],
        "no number: a struct that holds itself" => ["DataStructures.DequeBlock", "DataStructures.ListNode", "DataStructures.MutableLinkedList"],
        "no number: a `BitVector` as the value of a field" => ["DataStructures.IntSet"],
        "no number: a type parameter with the limit `DefaultDictBase`" => ["Base.empty(d::DefaultDictBase{K, V, F})"]],
    :HTTP => [
        OPEN_PART_OF_TEXT => ["HTTP.Cookies.readsetcookies(h::Headers)", "HTTP.Cookies.splithostport(hostport)"],
        "no number: `rand` of a number with 128 bits" => ["HTTP.Forms.Form(d; boundary = string(rand(UInt128), base = 16))"]],
    :ModelContextProtocol => [
        TYPE_RESULT => ["ModelContextProtocol.get_result_type(id::RequestId)", "ModelContextProtocol.parse_success_response(raw::JSONObject)"],
        "no number: `Float64` of a `BigInt`" => ["ModelContextProtocol.normalize_number(value::Union{BigInt, BigFloat})"]]]

"The known gaps of the packages `packages`."
list_known_gaps(packages::Vector{Module}) = reduce(vcat, [gaps for (name, gaps) in PACKAGE_GAPS if any(package -> nameof(package) === name, packages)]; init = Pair{String, Vector{String}}[])
