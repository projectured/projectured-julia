# What Giulia has, and the reasons for what it does not have.
#
# The table follows documentation/package/compiler/language.md of the repository of
# Giulia. It has only the language: `GiuliaLibrary.jl` reads what the library of Giulia
# has. The report gives each definition to Giulia too, so a row that is old or that is
# missing shows as a difference.

"""
Why Giulia refuses a definition. `kind` is a row of `REASON_ROWS`. `detail` names the
function, the type or the macro that is missing, and it is empty for a form.
"""
struct Reason
    kind::Symbol
    detail::String
end

Reason(kind::Symbol) = Reason(kind, "")

"""
One kind of reason: the words of the report, and the plan of Giulia that brings the
feature. The names of the plans are those of the plan of the port, and `operations` is the
plan `an-operation-is-a-call-of-a-function.md`. Four other values say that no plan brings
it:

- `the converter`: Giulia has a form for it, and the converter does not write it yet.
- `another form`: the program gets another form at these places, or a replacement.
- `a rule of Giulia`: the plans of Giulia say that the language refuses it.
- `no plan`: no plan names it.
"""
struct ReasonRow
    text::String
    plan::String
end

const REASON_ROWS = Dict{Symbol, ReasonRow}(
    :closure_form => ReasonRow("a closure or a local function in a form that Giulia does not have", "no plan"),
    :function_as_value => ReasonRow("a function of the language that is no value", "no plan"),
    :function_type => ReasonRow("the type of a function that has no name in the program", "no plan"),
    :type_assertion => ReasonRow("a variable with a written type", "the converter"),
    :type_parameter => ReasonRow("a type parameter in a form that Giulia does not have", "B, step 4"),
    :value_parameter => ReasonRow("a type with a value in its braces", "B, step 4"),
    :open_type_parameter => ReasonRow("a value with an open type in a call or a test that needs a type with parameters", "B, step 4"),
    :field_without_value => ReasonRow("a `new` that leaves a field without a value in a struct that can not change", "a rule of Giulia"),
    :type_as_value => ReasonRow("a union, a computed type, or a type without the types in its braces, as a value", "B, step 4"),
    :type_as_argument => ReasonRow("an argument or a field with the type `Type{T}`", "B, step 4"),
    :open_tuple_call => ReasonRow("a call that selects its method by a tuple in a value with an open type", "A, step 3"),
    :named_tuple_call => ReasonRow("a call of the type of a named tuple", "no plan"),
    :named_tuple => ReasonRow("a named tuple or a keyword whose name is a value", "no plan"),
    :open_parts => ReasonRow("parts of a value with an open type, in an assignment to several names", "the converter"),
    :held_value => ReasonRow("the value of a `Ref`, in an assignment to one name such as `(value,) = place`", "the converter"),
    :variable_arguments => ReasonRow("a variable number of arguments", "A, step 3"),
    :splat => ReasonRow("`f(items...)`", "A, step 3"),
    :keyword_splat => ReasonRow("`f(; options...)` or `(; options...)`", "A, step 3"),
    :splat_in_list => ReasonRow("`[items..., x]`", "no plan"),
    :splat_in_tuple => ReasonRow("`(items..., x)` with a value that is no tuple and no array", "the converter"),
    :splat_in_target => ReasonRow("`a, rest... = items`", "no plan"),
    :comprehension => ReasonRow("a list from a rule", "A, step 4"),
    :broadcast => ReasonRow("a call with a point, `f.(items)`", "A, step 4"),
    :regular_expression => ReasonRow("a regular expression", "A, step 4"),
    :range => ReasonRow("a range as a value", "A, step 4"),
    :open_list => ReasonRow("a list `[a, b]` of values with an open type", "no plan"),
    :mixed_list => ReasonRow("a list `[a, b]` of values with different types", "no plan"),
    :matrix => ReasonRow("a matrix", "A, step 4"),
    :library_function => ReasonRow("a function of the library of Julia", "A, step 5"),
    :library_method => ReasonRow("a function of the library of Giulia with values that it does not take", "A, step 5"),
    :library_type => ReasonRow("a type of the library of Julia", "A, step 5"),
    :library_value => ReasonRow("a value of the library of Julia", "A, step 5"),
    :library_macro => ReasonRow("a macro of the library of Julia", "A, step 5"),
    :library_supertype => ReasonRow("a type below a type of the library of Julia", "A, step 5"),
    :dictionary => ReasonRow("a dictionary or a set", "C, step 4"),
    :weak_reference => ReasonRow("a weak reference", "C, step 4"),
    :scoped_value => ReasonRow("a scoped value in another form than `with(NAME => value)` and `NAME[]`", "the converter"),
    :computed_constant => ReasonRow("a constant with a computed value", "no plan"),
    :changed_constant => ReasonRow("a change of a constant that is a function in Giulia", "the converter"),
    :closure_before_value => ReasonRow("a closure that reads a variable before it has a value", "another form"),
    :global_state => ReasonRow("a global variable", "a rule of Giulia"),
    :open_loop => ReasonRow("a loop over a value with an open type", "C, step 4"),
    :open_count => ReasonRow("a new array whose count has an open type", "C, step 4"),
    :open_splat => ReasonRow("a call of a constructor with a list whose count only the run knows", "C, step 4"),
    :open_zip => ReasonRow("a `zip` with a list of an open type behind its first list", "C"),
    :open_text_zip => ReasonRow("a `zip` with a text of an open type behind its first list", "C"),
    :open_text => ReasonRow("a text from a value with an open type", "A, step 4"),
    :open_operation => ReasonRow("an operation that Giulia does not have for a value with an open type", "no plan"),
    :text_operation => ReasonRow("the power of a text", "A, step 4"),
    :open_field_name => ReasonRow("the name of a field that is a value with an open type", "D"),
    :character_output => ReasonRow("a character that `write` gets", "A, step 5"),
    :tuple_order => ReasonRow("a comparison of two tuples or of two texts with `<` or `>`", "operations"),
    :open_name => ReasonRow("`nameof` of a value with an open type", "operations"),
    :open_part => ReasonRow("a part of a value that is a tuple with names or `nothing`", "another form"),
    :text_places => ReasonRow("`eachindex` of a text", "the converter"),
    :named_values => ReasonRow("a list of pairs or a dictionary behind a `;`", "another form"),
    :tuple_in_list => ReasonRow("a tuple with parts of an open type in a list of tuples", "A, step 3"),
    :tuple_in_field => ReasonRow("a tuple with parts of an open type in a field", "the converter"),
    :tuple_at_place => ReasonRow("a tuple with parts of an open type at a place of a list with an open type", "the converter"),
    :present_value => ReasonRow("a function of the language with a value that can be `nothing`", "the converter"),
    :empty_function => ReasonRow("a call of a function without a method", "the converter"),
    :open_wait => ReasonRow("`wait`, `fetch`, `notify` or `sleep` for a value with an open type", "the converter"),
    :open_type_value => ReasonRow("a question about a type that only the run knows", "the converter"),
    :known_result => ReasonRow("a value of an open type as the result of a method of `hash`", "the converter"),
    :own_list_parts => ReasonRow("`[items...]` with a list of the program", "the converter"),
    :named_tuple_part => ReasonRow("a tuple with names as a part of a tuple with names", "the converter"),
    :joined_pairs => ReasonRow("`vcat` of lists with two types of pairs", "the converter"),
    :tuple_places => ReasonRow("`eachindex` of a tuple", "the converter"),
    :text_part => ReasonRow("a part of a text at a place that takes only a `String`", "the converter"),
    :emptied_list => ReasonRow("`String(bytes)`, which takes the bytes out of the list", "the converter"),
    :text_value => ReasonRow("a text from a value such as a type or a list", "A, step 4"),
    :value_operation => ReasonRow("an operation that Giulia does not have for these types", "no plan"),
    :converted_value => ReasonRow("a value that does not fit the type of its place", "no plan"),
    :default_value => ReasonRow("a default value with an open type for an argument with a type", "the converter"),
    :type_of_variable => ReasonRow("a variable with values of two types", "a rule of Giulia"),
    :open_result => ReasonRow("a method with results of two types, whose result type Julia does not know", "a rule of Giulia"),
    :no_value => ReasonRow("the value of a function that gives none", "a rule of Giulia"),
    :result_type => ReasonRow("a method that calls itself, without a written result type", "the converter"),
    :closure_circle => ReasonRow("a method that gets a closure and comes back to the method that gives it, without a written result type", "the converter"),
    :field_by_name => ReasonRow("a field whose name is a value, or a question about the fields of a type", "D"),
    :task => ReasonRow("a task, a lock or a timer", "E"),
    :file_or_process => ReasonRow("a file, a process or the network", "E"),
    :c_call => ReasonRow("a call of C in a form that Giulia does not have, such as `@cfunction`", "another form"),
    :own_macro => ReasonRow("a macro of the program", "macros"),
    :unexpanded_macro => ReasonRow("a macro that does not expand after the load", "macros"),
    :code_as_value => ReasonRow("code as a value", "macros"),
    :evaluation => ReasonRow("`eval`", "no plan"),
    :generated => ReasonRow("a method that makes its code for each type", "`generated_types` in the rules"),
    :reflection => ReasonRow("a question about a type, such as its name or the type above it", "operations, step 6"),
    :question_for_method => ReasonRow("`hasmethod` of a function or with types that only the run knows", "no plan"),
    :program_question => ReasonRow("a question about the methods or the modules of the program", "another form"),
    :outside_catch => ReasonRow("`rethrow()` or `catch_backtrace()` outside of a `catch` block", "another form"),
    :method_of_library => ReasonRow("a method of a function of the library of Julia", "A, step 5"),
    :method_of_language => ReasonRow("a method of a function of the language that takes none", "a rule of Giulia"),
    :method_of_abstract_type => ReasonRow("a method with the name of an abstract type", "no plan"),
    :module_as_value => ReasonRow("a module as a value", "a rule of Giulia"),
    :jump_in_value => ReasonRow("a `return` inside the default value of an argument", "the converter"),
    :try_in_value => ReasonRow("a `try` that gives a variable its value, with a jump out of it", "the converter"),
    :top_level_code => ReasonRow("code at the top level", "the converter"),
    :old_replacement => ReasonRow("a replacement that is older than its definition", "the converter"),
    :other_form => ReasonRow("another form of Julia", "the converter"),
    :known_gap => ReasonRow("a form that Giulia does not have yet, as the rules say", "no plan"),
)

get_reason_text(reason::Reason) =
    isempty(reason.detail) ? REASON_ROWS[reason.kind].text : string(REASON_ROWS[reason.kind].text, ": `", reason.detail, "`")

"The message about a value for which Giulia has no `write`: a character, a number, or a list with bytes or with numbers. It asks for another form, and not for a method of the program."
const CHARACTER_MESSAGE = r"^there is no write\(\w+, (?:Char|Int32|Vector\{Float32\}|\w+\{UInt8(?:,\w+)?\})\);"

"The message about a tuple that does not fit into its list, with the type of the list and the name of the value. A call has the name of its function."
const LIST_ITEM_MESSAGE = r"^(?:this array needs|the element is) ((?:Tuple|Union|@NamedTuple)\{\S*\}), (the value|[^\s(]+)(?:\(.*\)(?: where \{.*\})?)? gives (?:Tuple|@NamedTuple)\{"

"The message about the only part of a variable that has a `Ref`."
const HELD_VALUE_MESSAGE = r"^only a tuple, a pair or an array gives its parts, (\w+) gives (?:<:)?Ref\b"

"The message about a tuple that does not fit into a field, with the name of the field and with its type."
const FIELD_TUPLE_MESSAGE = r"^field (\S+) is ((?:Tuple|Union)\{\S*\}), .+ gives Tuple\{"

"The message about a call that lacks a keyword without a default value, with the name of the keyword."
const KEYWORD_MESSAGE = r"^\S+\(\) needs the keyword (\w+)$"

"The message about the part of a tuple with names, when the value can also be `nothing`, with the name of the part."
const OPEN_PART_MESSAGE = r"^a value of Union\{.*NamedTuple.* can be no struct with a field (\S+); "

"The message about a default value that does not fit the type of its argument, with the name of the argument."
const DEFAULT_MESSAGE = r"^the (?:argument|keyword) (\S+) needs \S+, .+ gives "

"The message about a value that can be `nothing` too, with the name of the function that takes the value and with the other type of the value."
const PRESENT_MESSAGE = r"^(\w+!?) needs a value of an exact type, .+ gives Union\{Nothing,([^,]+)\};"

"The message about a value of an open type that a question about a type takes, with the name of the function, such as `fieldnames`."
const TYPE_VALUE_MESSAGE = r"^`((?!nameof`)\w+)` needs a type, .+ gives Any; test it with `isa Type` first$"

"The message about a call of a function that has no method in the program, with its name. The function has a method that takes no value of a run."
const EMPTY_FUNCTION_MESSAGE = r"^(?|there is no (\S+)\(.+\); \S+ exists as \S+\(Never, Vararg\{Any\}\)|(\S+)\(Never, Vararg\{Any\}\) has no keyword \S+)$"

"The message about a variable that a local function reads too early, or that has a value before a local function with its name, with the name of the variable."
const EARLY_NAME_MESSAGE = r"^(?|a path reads (\S+) before it has a value|`.+`: (\S+) has a value before this place, so a local function needs another name)$"

"The message about a method that gives a closure to methods that come back to it, with these methods. Only a written result type of these methods ends the circle."
const CLOSURE_CIRCLE_MESSAGE = r" gives a closure of its own to (.+), which needs a written result type"

"The message about a method of a function such as `hash`, whose values have one type, with this type."
const RESULT_MESSAGE = r"^a method of `\S+` gives an? (\S+), .+ gives Any(?:; write .+)?$"

"""
The message about a part of a text at a place that takes only a `String`, with the place and with the value. The value is the
name of a variable, the name of the function that a call calls, or `the value`. A group that a pattern found is a part of the text or `nothing`.
`Symbol` takes the text of each value in Julia, but it takes a list of bytes as the letters.
"""
const TEXT_PART_MESSAGE = Regex(string("^(?|(.+?) (?:needs|is) String, (the value|[^\\s({]+).* gives (?:Union\\{Nothing,SubString\\{String\\}\\}|SubString\\{String\\})",
    "|(field \\S+) is Union\\{Nothing,String\\}, (the value|[^\\s({]+).* gives SubString\\{String\\}",
    "|(parse|tryparse) needs a value of an exact type, (the value|[^\\s({]+).* gives Union\\{Nothing,SubString\\{String\\}\\}; test it with `isa` first",
    "|(Symbol) needs String, (the value|[^\\s({]+).* gives (?!.*Vector\\{UInt8\\}).+",
    "|(parse|tryparse) needs String, (the value|[^\\s({]+).* gives Char)\$"))

"""
The reasons that Giulia finds and the table does not. Most of them need the types of all
values. Each row has the form of the message and the kind of the reason.
"""
const MESSAGE_ROWS = Pair{Regex, Symbol}[
    r"^there is no function or struct get_type_without_braces$" => :type_parameter,
    CHARACTER_MESSAGE => :character_output,
    EMPTY_FUNCTION_MESSAGE => :empty_function,
    RESULT_MESSAGE => :known_result,
    TEXT_PART_MESSAGE => :text_part,
    PRESENT_MESSAGE => :present_value,
    TYPE_VALUE_MESSAGE => :open_type_value,
    r" with a list whose count only the run knows is not in the language yet|^a list fits |\.\.\.`: this is not in the language$" => :splat,
    r"^`\.\.\.` behind a `;` needs a tuple with names, " => :named_values,
    r"^`eachindex` needs an array, .+ gives (String|SubString|AbstractString)" => :text_places,
    r"^a method can only give its other keywords to a call, |^the call of `\w+` with keywords from a value " => :keyword_splat,
    r"\.\.\.`: write each argument as |^a function without a name .* have no argument with `\.\.\.` yet" => :variable_arguments,
    r"^the selection of setindex!\(.* for a value of the type (?:Tuple\b|@NamedTuple\{)" => :tuple_at_place,
    r" is not in the language yet: (part 3|a later part) of step 4 " => :open_type_parameter,
    r"^the type (Type|Val)\b.* is not in the language yet: " => :type_as_argument,
    r"^the type .* as a value is not in the language yet: |^a union is no value in the language|^\S+ is a variable here$" => :type_as_value,
    r": write a tuple with names as " => :named_tuple_call,
    r" without a type, and this place uses it|^the value of a keyword gives |^`new` needs a type for each type parameter " => :type_parameter,
    r" takes only a type below | accept the same calls, and Julia | the default constructor| in braces, because | gives types to a type that has a limit " => :type_parameter,
    r"^`for` needs a value of an exact type" => :open_loop,
    r"^the count of a new array needs a value of an exact type" => :open_count,
    KEYWORD_MESSAGE => :open_splat,
    r"^`zip` needs a value of an exact type, .* gives AbstractString;" => :open_text_zip,
    r"^`zip` needs a value of an exact type" => :open_zip,
    r"^(`string`|a text) needs a value of an exact type" => :open_text,
    r"^only a tuple, a pair or an array gives its parts, .* gives (<:)?Ref\b" => :held_value,
    r"^only a tuple, a pair or an array gives its parts, " => :open_parts,
    r"^this array needs a value of an exact type" => :open_list,
    r"^`\.\.\.` in a tuple needs a tuple or an array" => :splat_in_tuple,
    r"^`\.\.\.` needs a tuple, a pair, an array, " => :own_list_parts,
    r"^there is no vcat\(" => :joined_pairs,
    r"^there is no method eachindex\(Tuple|^`eachindex` needs a value of an exact type, .* gives Tuple\b" => :tuple_places,
    r"^the name of a field needs a value of an exact type" => :open_field_name,
    r"^`\^` needs a value of an exact type" => :text_operation,
    r"^(wait|fetch|notify) needs a value of an exact type, .* gives Any;" => :open_wait,
    r"^sleep needs a number of seconds, .* gives " => :open_wait,
    r"needs a value of an exact type" => :open_operation,
    r"^a part with the type .* in the type of a tuple with names is not in the language yet; write `Any`" => :named_tuple_part,
    r"^the result of " => :open_result,
    r"^the type of the constant " => :open_result,
    r" has no field |^\S+ is .+, .+ gives " => :type_of_variable,
    r"^an array takes the type of its values, " => :open_list,
    r"calls itself (and|through) " => :result_type,
    CLOSURE_CIRCLE_MESSAGE => :closure_circle,
    r" takes no values? yet[:;] " => :library_type,
    r" gives no value(;|$)" => :no_value,
    r"^(`string`|a text) takes " => :text_value,
    r", which has no part \d+$" => :type_of_variable,
    r"^only the run knows whether .* by the types in a tuple" => :open_tuple_call,
    r"only a variable, a field or an element can get a value" => :global_state,
    EARLY_NAME_MESSAGE => :closure_before_value,
    r"^write `String\(copy\(bytes\)\)`, because " => :emptied_list,
    r"`(rethrow|catch_backtrace)\(\)` is only in a `catch` block$" => :outside_catch,
    r"^`getfield` finds a field by its name" => :field_by_name,
    r"^field \S+ needs |^the value gives .*, which is never a " => :converted_value,
    r"`: write `object\[index\]` for `getindex`, " => :other_form,
    r"^`\^` needs .*, it gets (String|SubString|Char)" => :text_operation,
    r"^`[<>]` needs two numbers, it gets (Tuple|String|SubString)" => :tuple_order,
    r"^`nameof` needs a type, " => :open_name,
    OPEN_PART_MESSAGE => :open_part,
    LIST_ITEM_MESSAGE => :tuple_in_list,
    FIELD_TUPLE_MESSAGE => :tuple_in_field,
    DEFAULT_MESSAGE => :default_value,
    r"^this array needs \S+, .* gives " => :mixed_list,
    r" needs | compares no struct |^`Bool\(x\)` of a number " => :value_operation,
]

"The message about a call whose value the code uses, with the name of its function, which has a method without a `return`."
const NO_VALUE_MESSAGE = r"^(\w+!?)\(.*\) gives no value; a method that can fit has no `return` with a value"

"The kinds of messages that ask for another form of the definition, with the names of the forms."
const ANSWER_FORMS = Dict{Symbol, Symbol}(:result_type => :result_type, :closure_circle => :result_type, :open_result => :result_type, :open_parts => :by_index, :held_value => :held_value,
    :open_operation => :open_call, :value_operation => :open_call, :open_list => :open_list, :mixed_list => :mixed_list, :no_value => :stopping_call,
    :open_loop => :exact_range, :open_zip => :exact_lists, :open_text_zip => :exact_texts, :type_of_variable => :open_start, :text_operation => :open_product,
    :tuple_order => :tuple_order, :open_tuple_call => :exact_tuples, :tuple_in_list => :exact_tuples, :tuple_in_field => :tuple_in_field, :tuple_at_place => :open_tuple_place,
    :closure_before_value => :early_name, :open_field_name => :exact_field_name, :open_name => :open_name, :open_part => :open_part,
    :open_count => :exact_count, :open_splat => :counted_call, :splat => :counted_call, :default_value => :default_value,
    :text_part => :whole_text, :present_value => :present_value, :open_type_value => :type_value, :empty_function => :empty_function, :known_result => :known_result,
    :own_list_parts => :own_list_parts, :splat_in_tuple => :own_list_parts, :joined_pairs => :joined_pairs, :open_wait => :open_wait, :emptied_list => :emptied_list, :tuple_places => :tuple_places, :named_tuple_part => :open_named_parts,
    :converted_value => :converted_parts, :named_values => :named_values, :text_places => :text_places, :open_type_parameter => :named_types)

"The form in which a call that lacks the keyword `name` gets its keywords in the run. So it throws an `UndefKeywordError` there, as in Julia."
make_keyword_form(name) = Symbol("a call without the keyword ", name)
const KEYWORD_FORM = r"^a call without the keyword (.+)$"

"The form in which the default value of the argument `name` gets the written type of the argument."
make_default_form(name) = Symbol("the default value of ", name, " has the type of its argument")

"The form in which the first value of a call of the function `name` has the type `type`, without `nothing`, or is a type for the text `Type`."
make_present_form(type, name) = Symbol("a value of ", type, " for ", name)
const PRESENT_FORM = r"^a value of (.+) for (\S+)$"

"""
The form in which the value with the name `value` becomes a `String` at the place `place`, which takes no part of a text. The place is
the name of a function or of a variable, `this array`, `the element`, `a field` or `the result`.
"""
make_text_form(value, place) = Symbol("a `String` of ", value, " for ", place)

"The form in which a test of the type `type` stands around each result of the method."
make_result_form(type) = Symbol("each result is ", type)
const RESULT_FORM = r"^each result is (.+)$"

"The form in which a call of the function `name`, which has no method in the program, selects its method in the run. So it throws a `MethodError` there, as in Julia."
make_empty_function_form(name) = Symbol("a call in the run of ", name)

"The form of a method in which a result without a written type has the type `Any`, because Giulia does not take the type that Julia finds."
const WIDE_RESULT = :wide_result

"The form of a method in which the name of a field has the type `Symbol` also at `getfield` and `isdefined`."
const EXACT_READ_NAME = :exact_read_name

"The form of a method in which each list from a rule takes each value, because Giulia knows a wider type for an item than Julia."
const OPEN_RULE_LIST = :open_rule_list

"The form of a constant with a computed value in which the value gets the type of the constant."
const EXACT_VALUE = :exact_value

"The kinds of messages that give a constant with a computed value the same form as a method."
const CONSTANT_KINDS = (:own_list_parts, :joined_pairs)

"The form in which each branch of a conditional has a variable of its own for the variable `name`."
make_branch_form(name) = Symbol("a variable in each branch for ", name)

"The form in which the first value of the variable `name` has an open type."
make_open_form(name) = Symbol("open the variable ", name)

"The form in which a value whose part has the name `name` has an open type at the read of this part."
make_part_form(name) = Symbol("open the value for its part ", name)

"The form in which the variable `name` has an open value from the start of the method, because a closure names it before its first value."
make_early_form(name) = Symbol("start the variable ", name)
const EARLY_FORM = r"^start the variable (.+)$"

"The place of [`make_text_form`](@ref) for a character that the function `name` takes, as in `parse(Int, letter)`."
name_character_place(name) = string("the character of ", name)


"The form of the table of a module in which the row of a name has a `LostValue`. `name` is the text of the name in the row, such as `:Box`."
make_lost_form(name) = Symbol("no value for ", name)

"The form in which the variable `name` gives its only part as the value of a `Ref`."
make_held_form(name) = Symbol("read the value of the place ", name)

"The text form that the message `found` asks for."
function read_text_form(found::RegexMatch)
    place, value = found[1], found[2] == "getindex" ? "the value" : found[2]
    place in ("parse", "tryparse") && endswith(found.match, "gives Char") && return make_text_form(value, name_character_place(place))
    return make_text_form(value, startswith(place, "field ") ? "a field" : startswith(place, "the result of ") ? "the result" : place)
end

"The forms that have the name of a variable, of a part, of an argument or of a function. Each one has the message with this name, and the function that makes the form from the match."
const NAMED_FORMS = Dict{Symbol, Tuple{Regex, Function}}(
    :early_name => (EARLY_NAME_MESSAGE, found -> make_early_form(found[1])),
    :open_part => (OPEN_PART_MESSAGE, found -> make_part_form(found[1])), :default_value => (DEFAULT_MESSAGE, found -> make_default_form(found[1])),
    :whole_text => (TEXT_PART_MESSAGE, read_text_form), :present_value => (PRESENT_MESSAGE, found -> make_present_form(found[2], found[1])),
    :type_value => (TYPE_VALUE_MESSAGE, found -> make_present_form("Type", found[1])),
    :empty_function => (EMPTY_FUNCTION_MESSAGE, found -> make_empty_function_form(found[1])),
    :counted_call => (KEYWORD_MESSAGE, found -> make_keyword_form(found[1])),
    :held_value => (HELD_VALUE_MESSAGE, found -> make_held_form(found[1])),
    :known_result => (RESULT_MESSAGE, found -> make_result_form(found[1])), :tuple_in_field => (FIELD_TUPLE_MESSAGE, found -> make_field_form(found[1], found[2])))

"The form in which a tuple for the field `name` has the type `type` of the field."
make_field_form(name, type) = Symbol("the field ", name, " takes ", type)

"The form in which `item`, a variable or the code of a tuple, has the type `type` where a list takes it."
make_item_form(type, item) = Symbol("a list of ", type, " takes ", item)
const ITEM_FORM = r"^a list of ((?:Tuple|Union|@NamedTuple)\{.*\}) takes (.+)$"

"""
The messages that say only that another definition is not there. An abstract type stands for a
missing struct, and it has no fields. So Giulia says about a field of such a value that no struct
has it. A call can also give a keyword that only a missing method has, and `hasmethod` can ask
for a missing function. A function whose other methods are missing can give only `()`, so Giulia
says that a loop over its result never runs.
"""
const NEED_MESSAGES = r"^there is no |has no method$|exists as | has \d+ fields, it gets | can be no struct with a field | has no keyword |^\S+ is no function$|^`\(\)` has no part, so this loop never runs$"

"The functions of the language that the converter writes and a definition of the program can not give."
const LANGUAGE_NAMES = r"^there is no function or struct get_type_without_braces$"

"The message about a form that Giulia does not have, or about a name that is not there, with the name."
const LASTING_MESSAGE = r"^there is no (?:variable or constant|function or struct) (\S+)$| is not in the language yet"

"The message that a function is not there, with its name."
const MISSING_FUNCTION = r"^there is no function or struct (\S+)$"

"The types of Julia that Giulia has, with their names there."
const GIULIA_TYPES = Dict{Any, String}(
    Int64 => "Int", Int32 => "Int32", Int16 => "Int16", Int8 => "Int8",
    UInt64 => "UInt64", UInt32 => "UInt32", UInt16 => "UInt16", UInt8 => "UInt8",
    Float64 => "Float64", Float32 => "Float32", Char => "Char", Symbol => "Symbol",
    Bool => "Bool", String => "String", Nothing => "Nothing", DataType => "DataType", Missing => "Missing", Colon => "Colon", Type => "Type", UnionAll => "UnionAll", Union => "Union", Val => "Val",
    Number => "Number", Real => "Real", Integer => "Integer", Signed => "Signed", Unsigned => "Unsigned",
    AbstractFloat => "AbstractFloat", AbstractString => "AbstractString", AbstractChar => "AbstractChar",
    Function => "Function", WeakRef => "WeakRef", IO => "IO", IOBuffer => "IOBuffer", IOContext => "IOContext",
    Array => "Array",
    AbstractArray => "AbstractArray", Any => "Any", Exception => "Exception", ErrorException => "ErrorException",
    BoundsError => "BoundsError", StringIndexError => "StringIndexError", DivideError => "DivideError",
    InexactError => "InexactError", DomainError => "DomainError", ArgumentError => "ArgumentError",
    MethodError => "MethodError", UndefKeywordError => "UndefKeywordError", UndefVarError => "UndefVarError",
    StackOverflowError => "StackOverflowError", FieldError => "FieldError", TypeError => "TypeError",
    UndefRefError => "UndefRefError", OverflowError => "OverflowError", InterruptException => "InterruptException",
    Task => "Task", TaskFailedException => "TaskFailedException", Base.Condition => "Base.Condition",
    Ptr{UInt8} => "Ptr{UInt8}")

"The types of Julia that the library of Giulia has with another name, because a definition there has no module."
const LIBRARY_TYPE_NAMES = Dict{Any, String}(Threads.Condition => "LockedCondition", Base.RefValue => "Ref", Ref => "Ref",
    OutOfMemoryError => "OutOfMemoryError", AssertionError => "AssertionError", Base.CanonicalIndexError => "CanonicalIndexError",
    Threads.Atomic => "Atomic", Base.BufferStream => "BufferStream",
    # Julia has one type above the servers of libuv, for a server that a package makes itself.
    Base.IOServer => "LibuvServer", Iterators.Reverse => "ReverseIterator")

"""
The packages of Julia whose types and functions the library of Giulia has, with no module in front of a name. So `Dates.format` is the function
`format` there. An own function `format` of the program gets another name.
"""
const LIBRARY_PACKAGES = (Dates, FileWatching, Sockets)

"Whether the module belongs to Julia itself or to one of these packages."
is_library_module(owner::Module) = find_root_module(owner) in (Base, Core, LIBRARY_PACKAGES...)

"The operators of Julia that Giulia has. The number is the count of the values."
const GIULIA_OPERATORS = Dict{Any, String}(
    (+) => "+", (-) => "-", (*) => "*", (/) => "/", (^) => "^", (<) => "<", (>) => ">",
    (<=) => "<=", (>=) => ">=", (==) => "==", (!=) => "!=", (===) => "===", (!==) => "!==",
    (&) => "&", (|) => "|", (<<) => "<<", (>>) => ">>", (>>>) => ">>>", in => "in")

"The functions of Julia that Giulia has."
const GIULIA_FUNCTIONS = Dict{Any, String}(
    length => "length", push! => "push!", pop! => "pop!", copy => "copy",
    codeunit => "codeunit", ncodeunits => "ncodeunits", div => "div", rem => "rem",
    xor => "xor", typeof => "typeof", error => "error", objectid => "objectid",
    sqrt => "sqrt", round => "round", reinterpret => "reinterpret", throw => "throw",
    rethrow => "rethrow", GC.gc => "GC.gc", popfirst! => "popfirst!", isless => "isless", string => "string",
    parse => "parse", tryparse => "tryparse", time => "time", time_ns => "time_ns", sleep => "sleep",
    yield => "yield", current_task => "current_task", schedule => "schedule", wait => "wait", fetch => "fetch",
    notify => "notify", errormonitor => "errormonitor", catch_backtrace => "catch_backtrace",
    print => "print", println => "println", show => "show", showerror => "showerror", repr => "repr", write => "write",
    unsafe_load => "unsafe_load", unsafe_store! => "unsafe_store!", unsafe_string => "unsafe_string",
    ismutable => "ismutable", isbits => "isbits", isbitstype => "isbitstype", isequal => "isequal", hash => "hash", iterate => "iterate",
    getfield => "getfield", setfield! => "setfield!", isdefined => "isdefined", hasfield => "hasfield",
    fieldtype => "fieldtype", fieldnames => "fieldnames", fieldcount => "fieldcount", promote_type => "promote_type",
    nameof => "nameof", supertype => "supertype", isabstracttype => "isabstracttype", isconcretetype => "isconcretetype",
    isstructtype => "isstructtype", ismutabletype => "ismutabletype",
    getproperty => "getproperty", setproperty! => "setproperty!", hasproperty => "hasproperty", propertynames => "propertynames", rand => "rand")

"The names of these functions. An own function `parse` of a program is another one, so it can not have this name in Giulia. A variable can."
const LANGUAGE_FUNCTION_NAMES = Set{String}(values(GIULIA_FUNCTIONS))

"The functions of Julia that give no value in Giulia, and `nothing` in Julia."
const SILENT_FUNCTIONS = Set{Any}([sleep, yield, GC.gc, print, println, show, showerror, Base.CoreLogging.handle_message])

"The functions of Julia that print a value, and that take methods of a program for the print of its own types."
const PRINT_FUNCTIONS = Set{Any}([print, show, showerror])

"""
The functions and the types of Julia that Giulia has, and that take methods of a program for its own types. A method of a type, such as
`Base.Int(value::Level)`, makes a value of this type.
"""
const OWN_METHOD_FUNCTIONS = Set{Any}([
    Int8, Int16, Int32, Int64, UInt8, UInt16, UInt32, UInt64, Float32, Float64, Bool, Char, String, Symbol,
    setdiff(keys(GIULIA_OPERATORS), (===, !==))..., !, getindex, setindex!, length, push!, pop!, popfirst!, copy,
    isless, div, rem, xor, sqrt, round, codeunit, ncodeunits, wait, fetch, notify, print, show, showerror, write,
    isequal, hash, iterate, convert, getproperty, setproperty!, hasproperty, propertynames])

"""
The functions of the language that Giulia calls with one count of arguments, which has the object
too. `iterate` has the count 0, because it has two. In Julia, some of them take more arguments, and
the checker of Giulia refuses such a call.
"""
const LANGUAGE_COUNTS = Dict{Any, Int}(length => 1, lastindex => 1, eachindex => 1, copy => 1, pop! => 1, popfirst! => 1,
    push! => 2, getindex => 2, setindex! => 3, iterate => 0)

"The functions of Julia that only go through the values of a list, so another list with the same values gives the same result."
const ITERATING_FUNCTIONS = Set{Any}([foreach, collect, sum, all, any, count])

"The functions of Julia that only compare a value with a mark such as `missing`, or give it back."
const MARK_FUNCTIONS = Set{Any}([===, !==, ismissing, something, get])

"The functions of Julia that only read the values of a list. `append!` reads the list that it adds."
const READING_FUNCTIONS = Set{Any}([findfirst, findlast, sum, all, any, count, join, maximum, minimum, searchsortedfirst, searchsortedlast, append!])

"The functions of Julia that call their first argument, with the count of the values that it gets. For `map` and `foreach`, this is the count of the lists."
const CALLING_FUNCTIONS = Dict{Any, Int}(map => -1, foreach => -1, sum => 1, any => 1, all => 1, count => 1, filter => 1, maximum => 1, minimum => 1, get => 0, get! => 0)

"The functions of Julia that belong to a feature with a plan of its own."
const FUNCTION_REASONS = Dict{Symbol, Symbol}()

for (kind, names) in (
        :reflection => (:subtypes,),
        :question_for_method => (:hasmethod,),
        :type_parameter => (:typename, :unwrap_unionall, :rewrap_unionall),
        :program_question => (:methods, :which, :parentmodule, :names, :return_types, :code_typed, :methodswith,
                              :invoke_in_world, :get_world_counter, :getglobal, :moduleroot, :typeintersect, :typejoin,
                              :pkgdir, :pathof),
        :field_by_name => (:fieldtypes, :fieldname, :nfields),
        :evaluation => (:eval, :include_string, :parseall, :evalfile, :include),
        :task => (:schedule, :wait, :notify, :yield, :lock, :unlock, :trylock, :islocked, :current_task,
                  :task_local_storage, :istaskdone, :istaskfailed, :istaskstarted, :fetch, :put!, :take!, :bind,
                  :errormonitor, :threadid, :nthreads, :sleep, :timedwait, :maybe_wait),
        :scoped_value => (:with, :with_logger),
        :file_or_process => (:open, :read, :readdir, :readline, :readlines, :eachline, :mkpath, :mkdir, :rm, :cp,
                             :mv, :isfile, :isdir, :stat, :lstat, :mtime, :run, :pipeline, :joinpath, :pwd,
                             :homedir, :tempname, :tempdir, :mktempdir, :mktemp, :close, :flush, :ispath, :islink,
                             :watch_folder, :watch_file, :abspath, :realpath, :normpath, :dirname, :basename,
                             :splitext, :splitdir, :splitpath, :relpath, :isabspath, :expanduser, :kill, :getpid,
                             :filesize, :touch, :readchomp, :process_running, :process_exited, :connect, :listen),
        :weak_reference => (:finalizer, :finalize)), name in names
    FUNCTION_REASONS[name] = kind
end

"The functions of Julia whose place the language takes, so that no library can give them a method."
const LANGUAGE_FUNCTIONS = Set{Any}([keys(GIULIA_OPERATORS)..., keys(GIULIA_FUNCTIONS)..., getindex, setindex!, convert])

"""
The functions that Julia itself calls for each argument of a call of C. The support function `convert_to_address` has the methods of the
program for `unsafe_convert`, and nothing in Giulia calls a method for `cconvert`. So neither becomes a function of the program.
"""
const FOREIGN_ARGUMENT_FUNCTIONS = Set{Any}([Base.unsafe_convert, Base.cconvert])

"The types of Julia that belong to a feature with a plan of its own."
const TYPE_REASONS = Dict{Symbol, Symbol}(
    :Dict => :dictionary, :Set => :dictionary, :IdDict => :dictionary,
    :WeakKeyDict => :weak_reference, :BitSet => :dictionary,
    :AbstractDict => :dictionary, :AbstractSet => :dictionary, :ImmutableDict => :dictionary,
    :Regex => :regular_expression,
    :RegexMatch => :regular_expression, :ScopedValue => :scoped_value,
    :Channel => :task, :ReentrantLock => :task, :Condition => :task, :GenericCondition => :task, :Event => :task,
    :Timer => :task, :Task => :task, :Semaphore => :task, :AbstractLock => :task, :Atomic => :task,
    :Process => :file_or_process, :Cmd => :file_or_process, :TCPSocket => :file_or_process,
    :IOStream => :file_or_process, :Module => :module_as_value, :GlobalRef => :code_as_value,
    :Method => :program_question, :TypeVar => :type_parameter, :UnitRange => :range,
    :StepRange => :range, :AbstractRange => :range, :AbstractUnitRange => :range)

"""
The macros of Julia whose call only gives a hint to the compiler. The converter takes the code inside. So it
does with `GC.@preserve`, because in Giulia the address of a value of the program goes only to a call of C.
"""
const HINT_MACROS = Set{Symbol}(Symbol.((
    "@inline", "@noinline", "@nospecialize", "@specialize", "@inbounds", "@propagate_inbounds",
    "@assume_effects", "@constprop", "@nospecializeinfer", "@max_methods", "@doc", "@__doc__", "@preserve",
    "@boundscheck", "@simd")))

"The macros of Julia that are a statement in the body of a method and only tell the compiler of Julia how to compile the method."
const BODY_HINTS = Set{Symbol}(Symbol.(("@_inline_meta", "@_noinline_meta", "@_propagate_inbounds_meta", "@_nospecializeinfer_meta")))

"The macros of Julia that make a value of a type from a text and from some letters, such as a regular expression. The value is a call of the type when the library of Giulia has the type."
const PATTERN_MACROS = Dict{Symbol, Any}(Symbol("@r_str") => Regex, Symbol("@s_str") => SubstitutionString)

"The macros of Julia that belong to a feature with a plan of its own."
const MACRO_REASONS = Dict{Symbol, Symbol}(
    Symbol("@async") => :task, Symbol("@spawn") => :task, Symbol("@lock") => :task, Symbol("@sync") => :task,
    Symbol("@atomic") => :task, Symbol("@atomicswap") => :task, Symbol("@atomicreplace") => :task,
    Symbol("@threads") => :task, Symbol("@r_str") => :regular_expression, Symbol("@ccall") => :c_call,
    Symbol("@cfunction") => :c_call, Symbol("@eval") => :evaluation, Symbol("@generated") => :generated, Symbol("@cmd") => :file_or_process)

"The words that name a function of the language and that a variable can have too."
const FUNCTION_WORDS = Set(["length", "copy", "new", "error", "round", "div", "rem", "xor", "sqrt", "typeof", "throw", "rethrow", "codeunit", "ncodeunits", "objectid", "hasmethod", "reinterpret"])

"The form of a definition where no variable has a name of `FUNCTION_WORDS`."
const OTHER_NAMES = :other_names

"The words that no name of a program can be. A variable can have those of `FUNCTION_WORDS`."
const RESERVED_NAMES = Set{String}(split(
    "baremodule begin break catch const continue do else elseif end export false finally for function global if import let " *
    "local macro module quote return struct true try using while new requires provides declares keeps maintains restrictions isa in nothing Inf NaN " *
    "Inf32 NaN32 length push! pop! copy codeunit ncodeunits div rem xor typeof error fix_address! free_address! objectid " *
    "hasmethod undef reinterpret sqrt round ccall cglobal throw rethrow Int Any Vector Tuple NamedTuple Ptr Union Cvoid " *
    "C_NULL unsafe_load unsafe_store! unsafe_string"))
