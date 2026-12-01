# A repository of four packages under `root`: a kernel, a platform of three slices,
# a JSON domain on the platform, and a test package for each, where the platform
# tests use the JSON domain as a fixture. It gives the table of the slices.
function _changed_parts_fixture(root::AbstractString)
    write_file(path, text) =
        (mkpath(dirname(joinpath(root, path))); write(joinpath(root, path), text))
    package(name, deps, includes) = begin
        lines = ["name = \"$name\"", "uuid = \"$(string(hash(name); base = 16))\"", "", "[deps]"]
        append!(lines, ["$dep = \"0\"" for dep in deps])
        write_file("package/$name/Project.toml", join(lines, "\n") * "\n")
        write_file("package/$name/src/$name.jl",
                   join(("include(\"../../../$path\")" for path in includes), "\n") * "\n")
    end
    package("Kernel", String[], ["source/kernel/KernelModule.jl"])
    package("Platform", ["Kernel"], ["source/platform/text/TextModule.jl",
                                     "source/platform/widget/WidgetModule.jl",
                                     "source/platform/tree/TreeModule.jl"])
    package("Json", ["Kernel", "Platform"], ["source/domain/json/JsonModule.jl"])
    package("KernelTest", ["Kernel"], ["test/kernel/CellTest.jl"])
    package("PlatformTest", ["Kernel", "Platform", "Json"],
            ["test/platform/text/TextTest.jl", "test/platform/widget/WidgetTest.jl",
             "test/platform/tree/TreeTest.jl"])
    package("JsonTest", ["Json"], ["test/domain/json/JsonTest.jl"])
    Dict("source/platform" => Dict("text" => String[], "widget" => ["text"], "tree" => ["widget"]))
end

# A repository with one module, one test helper, a map of four parts, and other files:
# its root, and a function that writes a file, reads the parts that the change since the
# commit chooses, and puts the text of the commit back.
function _parsed_change_fixture()
    root = mktempdir()
    git(words...) = run(pipeline(`git -C $root $words`; stdout = devnull, stderr = devnull))
    write_file(path, text) = (mkpath(dirname(joinpath(root, path))); write(joinpath(root, path), text))
    source = """
        module Lib
        export alpha
        \"\"\"
            alpha(x)
        The double of x plus 2.
        \"\"\"
        function alpha(x)
            y = x + 1
            return y * 2
        end
        beta(x) = x - 1
        struct Point
            x::Int
        end
        macro twice(e)
            :(\$(esc(e)) * 2)
        end
        gamma(x) = @twice x
        end
        """
    files = Dict("source/Lib.jl" => source,
                 "test/LibTest.jl" => "helper(x) = x + 100\nlib_part() = helper(1)\n",
                 "documentation/guide.md" => "# A guide\n",
                 "package/LibTest/Project.toml" => "name = \"LibTest\"\n",
                 "environment/all/Project.toml" => "[deps]\n",
                 "asset/picture.png" => "\x89PNG\x00\x01")
    foreach(((path, text),) -> write_file(path, text), files)
    git("init", "-q", "-b", "main")
    git("config", "user.email", "test@example.com")
    git("config", "user.name", "test")
    git("add", "-A")
    git("commit", "-q", "-m", "base")
    map_file = joinpath(mktempdir(), "map.tsv")
    write(map_file, join(["#parts\ts/alpha_part\ts/beta_part\ts/gamma_part\ts/helper_part",
                          "source/Lib.jl\t8\t9\t1", "source/Lib.jl\t11\t11\t2",
                          "source/Lib.jl\t18\t18\t3", "test/LibTest.jl\t1\t1\t4"], "\n") * "\n")
    map = read_coverage_map(map_file)
    function chosen(path, text)
        write_file(path, text)
        try
            select_covered_parts(map, root, "HEAD")
        finally
            write_file(path, files[path])
        end
    end
    (; root, source, chosen)
end

"""
    test_changed_parts()

The parts of what changed: a changed test file reaches itself, a changed file of
a package reaches its tests and those of each package that uses it, a changed
slice reaches its tests and those of the slices that use it, a change of the
kernel reaches every package, and the suite keeps the parts in what is reached.
"""
function test_changed_parts()
    @testset "a change reaches the tests of its code and of the code that uses it" begin
        root = mktempdir()
        edges = _changed_parts_fixture(root)
        reached(files...) =
            sort(collect(reached_test_paths(root, collect(files); slice_edges = edges)))
        @test reached("test/platform/widget/WidgetTest.jl") ==
              ["test/platform/widget/WidgetTest.jl"]
        @test reached("README.md") == String[]
        @test reached("source/platform/text/TextLine.jl") ==
              ["test/domain/json", "test/platform/text", "test/platform/tree",
               "test/platform/widget"]
        @test reached("source/platform/tree/TreeNode.jl") ==
              ["test/domain/json", "test/platform/tree"]
        @test reached("source/domain/json/JsonParse.jl") == ["test/domain/json", "test/platform"]
        @test reached("package/Json/Project.toml") == ["test/domain/json", "test/platform"]
        # A file of a test package outside `test/` reaches the folder of the test package.
        @test reached("package/JsonTest/Project.toml") == ["test/domain/json"]
        @test reached("package/PlatformTest/Project.toml") == ["test/platform"]
        @test reached("source/kernel/Cell.jl") ==
              ["test/domain/json", "test/kernel", "test/platform"]
    end

    @testset "a change is compared by its parsed code" begin
        fixture = _parsed_change_fixture()
        source, chosen = fixture.source, fixture.chosen
        lib(old, new) = chosen("source/Lib.jl", replace(source, old => new))
        names(selection) = sort([last(split(part, '/')) for part in selection.parts])
        # A comment, a blank line and moved code choose no part.
        selection = lib("    return y * 2\n", "    # a comment\n\n    return y * 2\n")
        @test isempty(selection.parts) && isempty(selection.fallback)
        @test selection.kinds == Set([:file_texts]) && !selection.is_all
        # A line at the top of a file that is there is no new file.
        selection = chosen("source/Lib.jl", "# The library.\n" * source)
        @test isempty(selection.parts) && isempty(selection.fallback)
        selection = lib("beta(x) = x - 1\n", "")
        @test names(selection) == ["beta_part"]                # a method that went
        moved = replace(replace(source, "beta(x) = x - 1\n" => ""), "gamma(x)" => "beta(x) = x - 1\ngamma(x)")
        selection = chosen("source/Lib.jl", moved)
        @test isempty(selection.parts) && isempty(selection.fallback)
        # A changed body chooses the parts that executed its changed lines.
        @test names(lib("return y * 2", "return y * 3")) == ["alpha_part"]
        # A changed docstring of a function chooses the parts of its name, and says so.
        selection = lib("The double of x plus 2.", "Two times x, plus 2.")
        @test names(selection) == ["alpha_part"] && :docstrings in selection.kinds
        # A new method chooses the parts of its name, and changes a method table.
        selection = lib("beta(x) = x - 1\n", "beta(x) = x - 1\nalpha(x, y) = x + y\n")
        @test names(selection) == ["alpha_part"] && :method_tables in selection.kinds
        # `function f end` is a method table of its name.
        selection = lib("beta(x) = x - 1\n", "beta(x) = x - 1\nfunction beta end\n")
        @test names(selection) == ["beta_part"] && isempty(selection.fallback)
        # A changed macro chooses each definition that calls it.
        @test names(lib(":(\$(esc(e)) * 2)", ":(\$(esc(e)) * 3)")) == ["gamma_part"]
        # A changed struct and a changed export list go by the folders of the file.
        @test lib("    x::Int\n", "    x::Float64\n").fallback == ["source/Lib.jl"]
        selection = lib("export alpha\n", "export alpha, beta\n")
        @test selection.fallback == ["source/Lib.jl"] && :module_names in selection.kinds
        # A text that does not parse goes by the folders of the file.
        @test lib("struct Point", "struct Point(").fallback == ["source/Lib.jl"]
        # A changed test helper chooses the parts that executed it and the parts of its file.
        selection = chosen("test/LibTest.jl", "helper(x) = x + 101\nlib_part() = helper(1)\n")
        @test names(selection) == ["helper_part"] && selection.fallback == ["test/LibTest.jl"]
        # The other files: a text, the project of a package, an environment, a picture.
        selection = chosen("documentation/guide.md", "# The guide\n")
        @test isempty(selection.parts) && isempty(selection.fallback) && !selection.is_all
        @test selection.kinds == Set([:file_texts])
        @test chosen("package/LibTest/Project.toml", "name = \"LibTest\"\nversion = \"0.1.0\"\n").fallback ==
              ["package/LibTest/Project.toml"]
        @test chosen("environment/all/Project.toml", "[deps]\nA = \"0\"\n").is_all
        @test chosen("asset/picture.png", "\x89PNG\x00\x02").others == ["asset/picture.png"]
    end

    @testset "the suite keeps the parts whose file is reached" begin
        root = mktempdir()
        holder = Module(:ChangedPartsFixture)
        Core.eval(holder, :(using Test))
        for (path, name) in (("test/platform/text/TextTest.jl", :test_text),
                             ("test/platform/tree/TreeTest.jl", :test_tree),
                             ("test/domain/json/JsonTest.jl", :test_json))
            mkpath(dirname(joinpath(root, path)))
            Base.include_string(holder, "$name() = @test true", joinpath(root, path))
        end
        part(name) = Base.invokelatest(getglobal, holder, name)
        # A part that a closure over a test function runs belongs to the file of that function.
        walk = part(:test_tree)
        suite = TestSuite("all", [part(:test_text), TestSuite("json", [part(:test_json)]),
                                  TestPart(() -> walk(); name = "test_tree(json)")])
        names(chosen) = chosen === nothing ? String[] :
            [entry isa TestSuite ? entry.name * "/" * join(names(entry), ",") : entry.name
             for entry in chosen.entries]
        @test names(select_changed_parts(suite, root, ["test/platform/tree"])) == ["test_tree(json)"]
        chosen = select_changed_parts(suite, root, ["test/domain/json", "test/platform/text"])
        @test names(chosen) == ["test_text", "json/test_json"]
        @test select_changed_parts(suite, root, ["test/kernel"]) === nothing
    end
end
