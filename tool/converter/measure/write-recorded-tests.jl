# Writes the tests of the converted text as a file that runs against the original packages.
#
#     julia --project=<package> write-recorded-tests.jl <converted text> <file>
#
# The converter makes most tests of the text from recorded calls, so the packages have no file with them. A test calls the functions of the editor by their
# names. This program finds the module of each name and writes the imports. The converter puts the name of the module behind a name that two modules have.

using ProjecturedKernel, ProjecturedPlatform, ProjecturedJSON

const TEST_HEADS = ["function test_recorded_calls_", "function test_small_calls_", "function test_key_press_", "function has_same_parts(", "function has_same_items("]

"The names that the two tests of the key press use. They stand in a file of the program, and not in a package of the editor."
const KEY_PRESS_NAMES = ["make_example_projection", "open_example", "get_name_text", "press_key!", "draw_again!", "measure_key_press"]

function read_test_parts(text)
    parts, place = String[], 1
    while place <= ncodeunits(text)
        _, next = Meta.parse(text, place)
        part = strip(SubString(text, place, prevind(text, next)))
        any(head -> startswith(part, head), TEST_HEADS) && push!(parts, part)
        place = next
    end
    return parts
end

collect_names!(names, expression) = expression isa Symbol ? push!(names, expression) : expression isa Expr ? foreach(part -> collect_names!(names, part), expression.args) : nothing

function collect_modules!(modules, mod)
    mod in modules && return modules
    push!(modules, mod)
    for name in names(mod; all = true)
        isdefined(mod, name) || continue
        value = getglobal(mod, name)
        value isa Module && parentmodule(value) === mod && collect_modules!(modules, value)
    end
    return modules
end

"The line that imports `name`, or nothing for a name that no module of the editor has. A local variable of a test is such a name."
function make_import(modules, name)
    isdefined(Base, name) && Base.isexported(Base, name) && return nothing
    owner = findfirst(mod -> isdefined(mod, name) && Base.binding_module(mod, name) === mod, modules)
    owner === nothing || return "using $(modules[owner]): $name"
    long = match(r"^(.+)_([A-Z][A-Za-z]*Module)$", string(name))
    long === nothing && return nothing
    owner = findfirst(mod -> string(nameof(mod)) == long[2], modules)
    return owner === nothing ? nothing : "using $(modules[owner]): $(long[1]) as $name"
end

function main()
    parts = read_test_parts(read(ARGS[1], String))
    found = Set{Symbol}()
    foreach(part -> collect_names!(found, Meta.parse(part)), parts)
    modules = Module[]
    foreach(mod -> collect_modules!(modules, mod), [mod for (key, mod) in Base.loaded_modules if startswith(key.name, "Projectured")])
    imports = filter(!isnothing, [make_import(modules, name) for name in sort!(collect(found))])
    push!(imports, "using ..EditorKeyPress: $(join(KEY_PRESS_NAMES, ", "))")
    write(ARGS[2], join(["module RecordedTests"; imports; parts; "end\n"], "\n\n"))
    println(length(parts), " functions of the tests, ", length(imports), " imports")
    return nothing
end

main()
