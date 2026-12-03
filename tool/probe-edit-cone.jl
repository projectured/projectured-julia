# The probe of the cone of an edit.
#
# The claim: after an edit of the body of a function, the typed code of a caller
# is new only where the caller holds a copy of the body, so an edit gives few
# new pieces of machine code. Julia ends the typed code of each caller of the
# edited function, and of each caller of such a caller: that set is the cone.
#
# The probe loads the packages of this repository from their text and runs the
# fast parts of test suites, so that the process holds typed code and machine
# code. Then it takes commits of the history that change only the bodies of
# functions and that hold at the checked out commit. For each one it makes three
# edits in the process: back to the bodies of before the commit, forward to the
# bodies of the commit, and the bodies of the commit again, which changes
# nothing and shows the noise of the measure. For each edit it counts
#
#   - the method instances whose typed code Julia ends (the cone),
#   - the ones whose typed code is new: it infers each one in the world of
#     before the edit and in the world after it, and compares the two, as they
#     are and with no number in a generated name,
#   - the ones that had machine code,
#   - the time of the inference of each group, as the code instances record it,
#     and in the forward edit the time of the machine code of each group.
#
#   julia --project=environment/all tool/probe-edit-cone.jl list [--commits COUNT]
#   julia --project=environment/all tool/probe-edit-cone.jl measure FOLDER [--commits COUNT] [--edits COUNT]
#         [--commit COMMIT]... [--compare COUNT] [--compile COUNT] [--show-new COUNT] [--same-names]
#         [--late PACKAGE] [--test PACKAGE NAME]... [--parts PACKAGE NAME TEXT,TEXT]... [--skip PART]...
#         PACKAGE...
#
# `list` reads the last COUNT commits that change a file under `source` (300)
# and prints, for each one, whether it is an edit of function bodies. `measure`
# writes `FOLDER/cone.tsv` (one line for each edit) and `FOLDER/members.tsv` (one
# line for each compared method instance of each cone).
#
#   --edits COUNT       the largest count of commits to measure
#   --commit COMMIT     measure only the commits whose name starts with the text
#   --compare COUNT     the largest count of callers of one cone whose typed code
#                       the probe compares, taken at random (2000)
#   --compile COUNT     the largest count of callers with the same typed code
#                       that the forward edit compiles (300)
#   --show-new COUNT    write the typed code of before and after of the first
#                       COUNT callers with new typed code of each edit to
#                       `FOLDER/shown`
#   --same-names        give the three edits of a commit the same counter of the
#                       module for each form, so that the body function of
#                       keyword arguments keeps its name
#   --late PACKAGE      load PACKAGE and each package that needs it last
#   --test PACKAGE NAME run the fast parts of the suite NAME of PACKAGE
#   --parts PACKAGE NAME TEXT,TEXT
#                       run the fast parts of the suite whose name holds one of
#                       the texts
#   --skip PART         run no part of this name

include(joinpath(@__DIR__, "probe-lowered-forms.jl"))

using Random

const Compiler = Base.Compiler
const REPOSITORY = dirname(@__DIR__)

# ── The forms of a source file ──────────────────────────────────────────────

# A top-level form of a file: the module blocks of the file around it, the
# signature when it defines a function, the form with no line number, and the
# form as the parser gives it.
struct SourceForm
    modules::Vector{Symbol}
    key::Any
    plain::Any
    form::Any
end

strip_lines(@nospecialize(value)) = value
function strip_lines(expression::Expr)
    arguments = Any[]
    for (index, argument) in enumerate(expression.args)
        if argument isa LineNumberNode
            expression.head === :macrocall && index == 2 && push!(arguments, nothing)
            continue
        end
        push!(arguments, strip_lines(argument))
    end
    stripped = Expr(expression.head)
    stripped.args = arguments
    stripped
end

# The macros that can stand before a function definition and leave it a
# definition of that function.
const DEFINITION_MACROS = Set(Symbol.(("@doc", "@inline", "@noinline", "@propagate_inbounds", "@constprop",
                                       "@assume_effects", "@nospecializeinfer")))

function get_macro_name(@nospecialize(name))
    name isa Symbol && return name
    name isa GlobalRef && return name.name
    name isa Expr && name.head === :. || return nothing
    last_name = name.args[end]
    last_name isa QuoteNode ? last_name.value : last_name
end

is_call_signature(@nospecialize(signature)) =
    signature isa Expr && (signature.head === :call ||
                           (signature.head in (:where, :(::)) && is_call_signature(signature.args[1])))

# The definition of a function inside the macros that can stand before it, or
# `nothing` when the form defines no function.
function find_definition(@nospecialize(expression))
    expression isa Expr || return nothing
    if expression.head === :macrocall
        get_macro_name(expression.args[1]) in DEFINITION_MACROS || return nothing
        return find_definition(expression.args[end])
    end
    (expression.head === :function || expression.head === :(=)) && length(expression.args) == 2 &&
        is_call_signature(expression.args[1]) || return nothing
    expression
end

function find_definition_key(@nospecialize(expression))
    definition = find_definition(expression)
    definition === nothing ? nothing : strip_lines(definition.args[1])
end

function collect_forms!(found::Vector{SourceForm}, @nospecialize(expression), modules::Vector{Symbol})
    expression isa LineNumberNode && return found
    if expression isa Expr && expression.head === :toplevel
        foreach(argument -> collect_forms!(found, argument, modules), expression.args)
    elseif expression isa Expr && expression.head === :module
        inner = vcat(modules, expression.args[end - 1]::Symbol)
        foreach(argument -> collect_forms!(found, argument, inner), (expression.args[end]::Expr).args)
    else
        push!(found, SourceForm(modules, find_definition_key(expression), strip_lines(expression), expression))
    end
    found
end

read_forms(text::AbstractString, file::AbstractString) =
    collect_forms!(SourceForm[], Meta.parseall(String(text); filename = String(file)), Symbol[])

get_form_identity(form::SourceForm) = (form.modules, form.plain)

# The forms of `forms` that `others` does not hold, each as many times as it is
# more often in `forms`.
function subtract_forms(forms::Vector{SourceForm}, others::Vector{SourceForm})
    counts = Dict{Any, Int}()
    for other in others
        key = get_form_identity(other)
        counts[key] = get(counts, key, 0) + 1
    end
    left = SourceForm[]
    for form in forms
        key = get_form_identity(form)
        count = get(counts, key, 0)
        count > 0 ? (counts[key] = count - 1) : push!(left, form)
    end
    left
end

# ── The edits of the history ────────────────────────────────────────────────

# One function whose body a commit changes: the form of before the commit and
# the form of the checked out file.
struct FormEdit
    file::String
    before::SourceForm
    after::SourceForm
end

# A commit as an edit. `reason` is empty when the commit changes only bodies of
# functions and each changed function has the form of the commit in the checked
# out file.
struct CommitEdit
    commit::String
    subject::String
    edits::Vector{FormEdit}
    reason::String
end

read_git(arguments::String...) = read(Cmd(`git $(collect(arguments))`; dir = REPOSITORY), String)

function read_commit_edit(commit::String)
    subject = String(strip(read_git("log", "-1", "--format=%s", commit)))
    edits = FormEdit[]
    give(reason) = CommitEdit(commit, subject, edits, reason)
    changed = split(read_git("diff-tree", "--no-commit-id", "--name-status", "-r", commit, "--", "source"), '\n'; keepempty = false)
    for line in changed
        fields = split(line, '\t')
        status, file = String(fields[1]), String(fields[end])
        endswith(file, ".jl") || return give("a file that is no Julia source changes")
        status == "M" || return give("a source file comes or goes")
        before = read_forms(read_git("show", "$commit^:$file"), file)
        after = read_forms(read_git("show", "$commit:$file"), file)
        removed, added = subtract_forms(before, after), subtract_forms(after, before)
        all(form -> form.key !== nothing, removed) && all(form -> form.key !== nothing, added) ||
            return give("a form that defines no function changes")
        length(removed) == length(added) || return give("a function comes or goes")
        path = joinpath(REPOSITORY, file)
        isfile(path) || return give("the file is gone at the checked out commit")
        head = read_forms(read(path, String), path)
        for form in added
            partners = [other for other in removed if other.modules == form.modules && other.key == form.key]
            length(partners) == 1 || return give("a function comes or goes")
            now = [other for other in head if get_form_identity(other) == get_form_identity(form)]
            length(now) == 1 || return give("a function of the commit changed again later")
            # A change of the docstring alone is no edit of the function.
            strip_lines(get_evaluated_form(only(partners))) == strip_lines(get_evaluated_form(form)) ||
                push!(edits, FormEdit(file, only(partners), only(now)))
        end
    end
    give(isempty(changed) ? "no source file changes" : isempty(edits) ? "no code of a function changes" : "")
end

function read_commit_edits(count::Int)
    commits = split(read_git("log", "--no-merges", "--format=%H", "-n", string(count), "--", "source"), '\n'; keepempty = false)
    [read_commit_edit(String(commit)) for commit in commits]
end

function list_commits(count::Int)
    reasons = Dict{String, Int}()
    for edit in read_commit_edits(count)
        reason = isempty(edit.reason) ? "an edit of function bodies that holds at the checked out commit" : edit.reason
        reasons[reason] = get(reasons, reason, 0) + 1
        isempty(edit.reason) &&
            println("EDIT ", first(edit.commit, 9), " ", length(edit.edits), " functions in ",
                    join(unique(form.file for form in edit.edits), ", "), ": ", first(edit.subject, 100))
    end
    for (reason, number) in sort!(collect(reasons); by = last, rev = true)
        println("COMMITS ", number, " ", reason)
    end
    0
end

# ── The files that the load includes ────────────────────────────────────────

const INCLUDED_FILES = Dict{String, Vector{Module}}()

function include_and_note(mod::Module, path::AbstractString)
    previous = get(task_local_storage(), :SOURCE_PATH, nothing)
    full = previous === nothing ? abspath(path) : normpath(joinpath(dirname(previous::String), path))
    push!(get!(() -> Module[], INCLUDED_FILES, full), mod)
    Base.include(identity, mod, path)
end

# The module of a changed function: the one module that includes its file, and
# then the module blocks of the file around the form. `nothing` when the process
# did not load the file, or loaded it into more than one module.
function find_edit_module(edit::FormEdit)
    modules = unique(get(INCLUDED_FILES, normpath(joinpath(REPOSITORY, edit.file)), Module[]))
    length(modules) == 1 || return nothing
    mod = only(modules)
    for name in edit.after.modules
        Base.invokelatest(isdefined, mod, name) || return nothing
        mod = Base.invokelatest(getglobal, mod, name)
        mod isa Module || return nothing
    end
    mod
end

# ── The fields of the runtime objects ───────────────────────────────────────

read_field(@nospecialize(object), name::Symbol) =
    Base.isfieldatomic(typeof(object), name) ? getfield(object, name, :acquire) : getfield(object, name)
is_field_set(@nospecialize(object), name::Symbol) =
    Base.isfieldatomic(typeof(object), name) ? isdefined(object, name, :acquire) : isdefined(object, name)

decode_seconds(value::UInt16) = Float64(reinterpret(Float16, value))

# The code instances of the native compiler that `instance` holds.
function collect_codes(instance::Core.MethodInstance)
    codes = Core.CodeInstance[]
    is_field_set(instance, :cache) || return codes
    code = read_field(instance, :cache)
    while true
        code.owner === nothing && push!(codes, code)
        is_field_set(code, :next) || return codes
        code = read_field(code, :next)
    end
end

get_last_world(code::Core.CodeInstance) = UInt(read_field(code, :max_world))
get_first_world(code::Core.CodeInstance) = UInt(read_field(code, :min_world))
has_machine_code(code::Core.CodeInstance) = read_field(code, :invoke) != C_NULL

function find_code_at(instance::Core.MethodInstance, world::UInt)
    for code in collect_codes(instance)
        get_first_world(code) <= world <= get_last_world(code) && return code
    end
    nothing
end

# ── The typed code of a method instance ─────────────────────────────────────

# A hash of the typed code after optimization, with no line number; a hash of
# the same text with no number in a generated name and with a replaced type as
# the type of its name; and a hash of what a caller reads of the code with no
# copy: the type of the result, the type of the exception and the effects.
struct TypedCode
    code::UInt64
    loose::UInt64
    summary::UInt64
end

# A text of typed code with no number in a generated name, as `#12#13` or
# `#name##4`; with a type that an evaluation replaced, which prints as
# `@world(name, worlds)`, as the type of its name; and with no worlds of a
# binding, which prints as `BindingPartition(for name: 12:∞ - constant binding)`.
remove_generated_numbers(text::AbstractString) =
    replace(text, r"@world\(([^()]*), [0-9∞]+:[0-9∞]+\)" => s"\1", r"#\d+" => "#N",
            r": \d+:(?:∞|\d+) (?=\[|-)" => ": W ")

# The text of a value of typed code. A value whose `show` gives an error, as a
# constant of a test type can, is its type and its object identity, which is the
# content for a value that can not change.
function write_text(@nospecialize(value))
    try
        return string(value)
    catch
    end
    value isa Expr && return string("Expr(", value.head, ", ", join((write_text(argument) for argument in value.args), ", "), ")")
    value isa QuoteNode && return string("QuoteNode(", write_text(value.value), ")")
    value isa Compiler.Const && return string("Const(", write_text(value.val), ")")
    value isa AbstractVector && return string("[", join((write_text(item) for item in value), ", "), "]")
    string(typeof(value), '#', objectid(value))
end

# The text of the typed code of `instance` in `world` and the text of its
# summary, or `nothing` when the inference gives no code.
function infer_typed_text(instance::Core.MethodInstance, world::UInt)
    frame = try
        Compiler.typeinf_frame(Compiler.NativeInterpreter(world), instance, true)
    catch
        nothing
    end
    frame === nothing && return nothing
    source = frame.src
    text = string(join((write_text(statement) for statement in source.code), '\n'), "\n\n",
                  join((write_text(type) for type in source.ssavaluetypes), '\n'), "\n\n", write_text(source.slottypes))
    summary = string(write_text(frame.bestguess), '\n', write_text(frame.exc_bestguess), '\n', write_text(frame.ipo_effects))
    (text, summary)
end

function infer_typed_code(instance::Core.MethodInstance, world::UInt)
    texts = infer_typed_text(instance, world)
    texts === nothing ? nothing :
        TypedCode(hash(texts[1]), hash(remove_generated_numbers(texts[1])), hash(remove_generated_numbers(texts[2])))
end

# The folder that gets the typed code of before and after of the first callers
# with new typed code of each control edit, and how many of them.
const SHOWN_FOLDER = Ref("")
const SHOWN_COUNT = Ref(0)

function write_shown_members(members, commit::String, step::String, first_world::UInt, last_world::UInt)
    shown = first([member for member in members if get_member_class(member) == "new"], SHOWN_COUNT[])
    for (index, member) in enumerate(shown)
        before, after = infer_typed_text(member.instance, first_world), infer_typed_text(member.instance_now, last_world)
        before === nothing || after === nothing || for (name, texts) in (("before", before), ("after", after))
            write(joinpath(SHOWN_FOLDER[], string(first(commit, 9), "-", step, "-", index, "-", name, ".txt")),
                  string(write_text(member.instance), "\ndepth ", member.depth, "\n\n", texts[2], "\n\n", texts[1], "\n"))
        end
    end
    nothing
end

# ── One edit in the process ─────────────────────────────────────────────────

# A method instance of the cone. `old` is its code instance of before the edit,
# `instance_now` is the instance that takes its place after the edit: itself for
# a caller, and the instance of the new method for an edited function.
mutable struct Member
    instance::Core.MethodInstance
    old::Core.CodeInstance
    depth::Int
    is_edited::Bool
    instance_now::Union{Core.MethodInstance, Nothing}
    had_machine_code::Bool
    is_analyzed::Bool
    before::Union{TypedCode, Nothing}
    after::Union{TypedCode, Nothing}
end

# The class of a member: `edited` for an instance of an edited function; for a
# caller `same` when its typed code is the same, `named` when it differs only in
# the number of a generated name or in a replaced type of the same name, and
# `new` when it differs in more.
get_member_class(member::Member) =
    member.is_edited ? "edited" :
    member.before === nothing || member.after === nothing ? "unknown" :
    member.before.code == member.after.code ? "same" :
    member.before.loose == member.after.loose ? "named" : "new"

has_new_summary(member::Member) =
    member.before === nothing || member.after === nothing || member.before.summary != member.after.summary

# The instances that had machine code before an edit of the probe ended their
# code. The probe gives a member its typed code again after each edit, and
# machine code only where it measures the compile, so this set keeps the fact.
const HAD_MACHINE_CODE = Base.IdSet{Core.MethodInstance}()

# The largest count of callers of one cone whose typed code the probe compares,
# and the largest count of callers with the same typed code that it compiles.
const ANALYSIS_LIMIT = Ref(2000)
const COMPILE_LIMIT = Ref(300)

# The methods that the edit defines: each method whose first world is after
# `first_world`.
function collect_new_methods(first_world::UInt)
    found = Method[]
    Base.visit(Core.methodtable) do method
        UInt(read_field(method, :primary_world)) > first_world && push!(found, method)
    end
    found
end

# The cone of the edit that the invalidation log `record` holds. An entry is a
# method instance and then a depth, for a caller whose code ends, or a method
# instance and then a text, for an instance of a method that the edit replaces.
function read_cone(record::Vector{Any}, first_world::UInt, last_world::UInt, new_methods::Vector{Method})
    depths = IdDict{Core.MethodInstance, Int}()
    replaced = Base.IdSet{Core.MethodInstance}()
    for index in 1:length(record) - 1
        item, mark = record[index], record[index + 1]
        item isa Core.MethodInstance && item.def isa Method || continue
        if mark isa Int32
            depths[item] = min(get(depths, item, typemax(Int)), Int(mark))
        elseif mark isa String && mark == "jl_method_table_disable"
            push!(replaced, item)
        end
    end
    members = Member[]
    for instance in replaced
        old = find_code_at(instance, first_world)
        old === nothing && continue
        method = instance.def::Method
        index = findfirst(candidate -> candidate.sig == method.sig, new_methods)
        instance_now = index === nothing ? nothing :
            Compiler.specialize_method(new_methods[index], instance.specTypes, instance.sparam_vals)
        had_machine_code = has_machine_code(old) || instance in HAD_MACHINE_CODE
        push!(members, Member(instance, old, 0, true, instance_now, had_machine_code, true, nothing, nothing))
    end
    for (instance, depth) in depths
        instance in replaced && continue
        codes = [code for code in collect_codes(instance) if first_world <= get_last_world(code) < last_world]
        isempty(codes) && continue
        had_machine_code = any(has_machine_code, codes) || instance in HAD_MACHINE_CODE
        push!(members, Member(instance, first(codes), depth, false, instance, had_machine_code, false, nothing, nothing))
    end
    members
end

# The method instances that the code instance `code` names as its callees.
function collect_callees(code::Core.CodeInstance)
    callees = Core.MethodInstance[]
    is_field_set(code, :edges) || return callees
    for edge in read_field(code, :edges)
        edge isa Core.CodeInstance && (edge = edge.def)
        edge isa Core.ABIOverride && (edge = edge.def)
        edge isa Core.MethodInstance && push!(callees, edge)
    end
    callees
end

# The time that the inference of `instance` itself took, as its code instance
# of `world` records it.
function get_inference_seconds(instance::Union{Core.MethodInstance, Nothing}, world::UInt)
    instance === nothing && return 0.0
    code = find_code_at(instance, world)
    code === nothing ? 0.0 : decode_seconds(read_field(code, :time_infer_self))
end

function compile_members!(members, world::UInt)
    start = time()
    for member in members
        try
            precompile(member.instance_now, world)
        catch error
            println("COMPILE failed for ", write_text(member.instance_now), ": ", first(sprint(showerror, error), 200))
        end
    end
    time() - start
end

# Make the edit `evaluations` (a module and a form each) and write one line of
# counts to `table` and one line for each compared member of the cone to
# `detail`. With `compile`, measure the time of the machine code of the members
# that had machine code: each one with new typed code, and at most
# `COMPILE_LIMIT[]` of the ones with the same typed code.
function measure_edit!(table::IO, detail::IO, commit::String, step::String, evaluations::Vector{Tuple{Module, Any}};
                       compile::Bool, counters::Union{Vector{Int}, Nothing} = nothing)
    first_world = Base.get_world_counter()
    record = ccall(:jl_debug_method_invalidation, Any, (Cint,), 1)::Vector{Any}
    start = time()
    for (index, (mod, form)) in enumerate(evaluations)
        counters === nothing || set_module_counter!(mod, counters[index])
        Core.eval(mod, form)
    end
    evaluate_seconds = time() - start
    record = copy(record)
    ccall(:jl_debug_method_invalidation, Any, (Cint,), 0)
    last_world = Base.get_world_counter()
    new_methods = collect_new_methods(first_world)
    members = read_cone(record, first_world, last_world, new_methods)
    for member in members
        member.had_machine_code && member.instance_now !== nothing && push!(HAD_MACHINE_CODE, member.instance_now)
    end

    # Give each member its typed code again, as Julia does at its next call. Each
    # new code instance records the time of its own inference.
    start = time()
    interpreter = Compiler.NativeInterpreter(last_world)
    for member in members
        member.instance_now === nothing && continue
        try
            Compiler.typeinf_ext(interpreter, member.instance_now, Compiler.SOURCE_MODE_NOT_REQUIRED)
        catch error
            println("INFERENCE failed for ", write_text(member.instance_now), ": ", first(sprint(showerror, error), 200))
        end
    end
    infer_seconds = time() - start

    # Compare the typed code of before and after, for each edited instance and
    # for a random part of the callers when they are more than the limit.
    callers = filter(member -> !member.is_edited, members)
    for member in first(shuffle!(MersenneTwister(1), copy(callers)), ANALYSIS_LIMIT[])
        member.is_analyzed = true
    end
    analyzed = filter(member -> member.is_analyzed, members)
    start = time()
    for member in analyzed
        member.before = infer_typed_code(member.instance, first_world)
        member.instance_now === nothing || (member.after = infer_typed_code(member.instance_now, last_world))
    end
    compare_seconds = time() - start

    # What the design must infer again: each member with new typed code, and each
    # caller that names a member whose summary is new.
    by_instance = IdDict{Core.MethodInstance, Member}(member.instance => member for member in analyzed)
    names_new_summary(member) = any(collect_callees(member.old)) do callee
        named = get(by_instance, callee, nothing)
        named !== nothing && has_new_summary(named)
    end
    classes = Dict(class => Member[] for class in ("edited", "new", "named", "same", "unknown"))
    for member in analyzed
        push!(classes[get_member_class(member)], member)
    end
    is_new(member) = !(get_member_class(member) in ("same", "named"))
    read_again = filter(member -> is_new(member) || names_new_summary(member), analyzed)
    new_members = filter(is_new, analyzed)
    new_with_code = filter(member -> member.had_machine_code && member.instance_now !== nothing, new_members)
    same_with_code = filter(member -> member.had_machine_code, vcat(classes["named"], classes["same"]))
    compiled_same = first(same_with_code, COMPILE_LIMIT[])
    # A compile of one member also compiles each callee of it that has no machine
    # code, so the count of members with machine code after each group tells how
    # many pieces the time of the group made.
    count_pieces() = count(members) do member
        code = member.instance_now === nothing ? nothing : find_code_at(member.instance_now, last_world)
        code !== nothing && has_machine_code(code)
    end
    pieces_before = count_pieces()
    compile_new_seconds = compile ? compile_members!(new_with_code, last_world) : 0.0
    pieces_after_new = count_pieces()
    compile_same_seconds = compile ? compile_members!(compiled_same, last_world) : 0.0
    pieces_after_same = count_pieces()
    new_method_instances = sum(method -> count(instance -> find_code_at(instance, last_world) !== nothing,
                                               Base.specializations(method)), new_methods; init = 0)
    sum_inference(selected) = sum((get_inference_seconds(member.instance_now, last_world) for member in selected); init = 0.0)
    println(table, join((commit, step, length(evaluations), length(new_methods), new_method_instances, length(members),
                         length(classes["edited"]), length(callers), length(analyzed) - length(classes["edited"]),
                         length(classes["new"]), length(classes["named"]), length(classes["same"]), length(classes["unknown"]),
                         count(has_new_summary, filter(member -> !member.is_edited, analyzed)), length(read_again),
                         count(member -> member.had_machine_code, members), length(new_with_code), length(same_with_code),
                         maximum((member.depth for member in members); init = 0),
                         maximum((member.depth for member in classes["new"]); init = 0),
                         round(evaluate_seconds; digits = 3), round(infer_seconds; digits = 3), round(compare_seconds; digits = 3),
                         round(sum_inference(members); digits = 4), round(sum_inference(read_again); digits = 4),
                         round(sum_inference(new_members); digits = 4),
                         compile ? length(new_with_code) : 0, round(compile_new_seconds; digits = 3),
                         compile ? length(compiled_same) : 0, round(compile_same_seconds; digits = 3),
                         pieces_before, pieces_after_new, pieces_after_same), '\t'))
    flush(table)
    for member in analyzed
        println(detail, join((commit, step, get_member_class(member), member.depth, member.had_machine_code,
                              has_new_summary(member), names_new_summary(member),
                              replace(write_text(member.instance), '\t' => ' ', '\n' => ' ')), '\t'))
    end
    flush(detail)
    SHOWN_COUNT[] > 0 && write_shown_members(analyzed, commit, step, first_world, last_world)
    println("EDIT ", first(commit, 9), " ", step, ": cone ", length(members), " (edited ", length(classes["edited"]),
            ", callers ", length(callers), "); of ", length(analyzed) - length(classes["edited"]), " callers: new ",
            length(classes["new"]), ", named ", length(classes["named"]), ", same ", length(classes["same"]),
            ", unknown ", length(classes["unknown"]),
            "; with machine code ", count(member -> member.had_machine_code, members), ", new with machine code ",
            length(new_with_code), "; inference ", round(infer_seconds; digits = 2), " s, compare ",
            round(compare_seconds; digits = 2), " s, compile new ", round(compile_new_seconds; digits = 2), " s, compile ",
            compile ? length(compiled_same) : 0, " same ", round(compile_same_seconds; digits = 2), " s; pieces ",
            pieces_before, " then ", pieces_after_new, " then ", pieces_after_same, "; resident ",
            read_resident_megabytes(), " MB")
    nothing
end

const TABLE_COLUMNS = "commit\tstep\tforms\tnew_methods\tnew_method_instances\tcone\tedited\tcallers\tcompared_callers\t" *
    "new\tnamed\tsame\tunknown\tcallers_with_new_summary\tread_again\twith_machine_code\tnew_with_machine_code\t" *
    "same_with_machine_code\tdepth\tdepth_of_new\tevaluate_s\tinfer_cone_s\tcompare_s\tinfer_self_cone_s\t" *
    "infer_self_read_again_s\tinfer_self_new_s\tcompiled_new\tcompile_new_s\tcompiled_same\tcompile_same_s\t" *
    "pieces_before\tpieces_after_new\tpieces_after_same"

# The definition of a function with no docstring around it: an evaluation of the
# docstring again gives a warning and changes no code.
function get_evaluated_form(form::SourceForm)
    expression = form.form
    while expression isa Expr && expression.head === :macrocall && get_macro_name(expression.args[1]) === Symbol("@doc")
        expression = expression.args[end]
    end
    expression
end

# ── The command ─────────────────────────────────────────────────────────────

read_resident_megabytes() =
    parse(Int, split(only(line for line in eachline("/proc/self/status") if startswith(line, "VmRSS:")))[2]) ÷ 1024

function take_option!(rest::Vector{String}, name::String, count::Int)
    found = Vector{String}[]
    while (index = findfirst(==(name), rest)) !== nothing
        push!(found, rest[index + 1:index + count])
        deleteat!(rest, index:index + count)
    end
    found
end

function measure_edits(folder::String, rest::Vector{String})
    commits = take_option!(rest, "--commits", 1)
    limit = take_option!(rest, "--edits", 1)
    late = take_option!(rest, "--late", 1)
    tests = vcat([(package, suite, String[]) for (package, suite) in take_option!(rest, "--test", 2)],
                 [(package, suite, String.(split(texts, ','))) for (package, suite, texts) in take_option!(rest, "--parts", 3)])
    skipped = String[only(skip) for skip in take_option!(rest, "--skip", 1)]
    wanted_commits = String[only(commit) for commit in take_option!(rest, "--commit", 1)]
    same_names = !isempty(take_option!(rest, "--same-names", 0))
    COUNTER_WORD[] = find_counter_word()
    compared = take_option!(rest, "--compare", 1)
    isempty(compared) || (ANALYSIS_LIMIT[] = parse(Int, only(only(compared))))
    shown = take_option!(rest, "--show-new", 1)
    isempty(shown) || (SHOWN_COUNT[] = parse(Int, only(only(shown))); SHOWN_FOLDER[] = mkpath(joinpath(folder, "shown")))
    compiled = take_option!(rest, "--compile", 1)
    isempty(compiled) || (COMPILE_LIMIT[] = parse(Int, only(only(compiled))))
    mkpath(folder)
    all_packages = read_packages()
    run = make_run(:plain, nothing, nothing, Dict(get_package_key(package) => package for package in values(all_packages)))
    RUN[] = run
    roots = [root for root in rest if haskey(all_packages, root)]
    isempty(late) || (roots = order_roots(all_packages, roots, only(only(late))))
    start = time()
    for package in order_packages(all_packages, roots)
        load_package!(run, package)
    end
    println("LOAD ", round(time() - start; digits = 1), " s, ", length(INCLUDED_FILES), " files")
    for (package_name, suite_name, selected) in tests
        start = time()
        count = Base.invokelatest(run_fast_parts, run, package_name, suite_name, joinpath(folder, "tests-$suite_name.tsv"), skipped;
                                  selected)
        println("TESTS ", suite_name, ": ", count, " parts in ", round(time() - start; digits = 1), " s, resident ",
                read_resident_megabytes(), " MB")
    end
    edits = read_commit_edits(isempty(commits) ? 300 : parse(Int, only(only(commits))))
    measured, wanted = 0, isempty(limit) ? typemax(Int) : parse(Int, only(only(limit)))
    open(joinpath(folder, "cone.tsv"), "w") do table
        open(joinpath(folder, "members.tsv"), "w") do detail
            println(table, TABLE_COLUMNS)
            println(detail, "commit\tstep\tclass\tdepth\thad_machine_code\tnew_summary\tnames_new_summary\tinstance")
            for edit in edits
                isempty(edit.reason) || continue
                isempty(wanted_commits) || any(commit -> startswith(edit.commit, commit), wanted_commits) || continue
                measured < wanted || break
                modules = [find_edit_module(form) for form in edit.edits]
                if any(isnothing, modules)
                    println("SKIP ", first(edit.commit, 9), ": the process did not load a file of the commit into one module")
                    continue
                end
                back = Tuple{Module, Any}[(mod, get_evaluated_form(form.before)) for (mod, form) in zip(modules, edit.edits)]
                forward = Tuple{Module, Any}[(mod, get_evaluated_form(form.after)) for (mod, form) in zip(modules, edit.edits)]
                println("COMMIT ", first(edit.commit, 9), " ", length(edit.edits), " functions in ",
                        join(unique(form.file for form in edit.edits), ", "), ": ", first(edit.subject, 100))
                # With the same names, each of the three edits evaluates a form with
                # the counter of its module that the first edit had, so the functions
                # that the form makes by itself keep their names.
                counters = same_names ? Int[get_module_counter(mod) + 1000 * index for (index, mod) in enumerate(modules)] : nothing
                try
                    Base.invokelatest(measure_edit!, table, detail, edit.commit, "back", back; compile = false, counters)
                    Base.invokelatest(measure_edit!, table, detail, edit.commit, "forward", forward; compile = true, counters)
                    Base.invokelatest(measure_edit!, table, detail, edit.commit, "again", forward; compile = false, counters)
                    measured += 1
                catch error
                    println("FAILED ", first(edit.commit, 9), ": ", first(sprint(showerror, error, catch_backtrace()), 1500))
                    try
                        for (mod, form) in forward
                            Core.eval(mod, form)
                        end
                    catch
                    end
                end
            end
        end
    end
    println("MEASURED ", measured, " commits")
    0
end

function run_cone_command(arguments::Vector{String})
    rest = copy(arguments[2:end])
    if arguments[1] == "list"
        commits = take_option!(rest, "--commits", 1)
        return list_commits(isempty(commits) ? 300 : parse(Int, only(only(commits))))
    end
    arguments[1] == "measure" || error("the command is `list` or `measure`")
    measure_edits(abspath(popfirst!(rest)), rest)
end

# The `include` of each module goes through the probe, which notes the file.
(into::Base.IncludeInto)(path::AbstractString) = include_and_note(into.m, path)

exit(run_cone_command(ARGS))
