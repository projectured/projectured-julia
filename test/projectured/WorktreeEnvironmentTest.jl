# The environment of a worktree, `environment/worktree`, against the packages of
# this repository. `julia-worktree run` puts it last on the load path of each
# process of a worktree, so that each package compiles there with
# `precompile_calls = "none"`. A package that it does not name compiles with its
# recorded calls in a worktree, and after an edit below that package a new process
# waits for the compile of its list.

"""
    test_worktree_environment()

`environment/worktree/Project.toml` names each package of `package/` under
`[extras]` with its UUID, and no other package. It gives each one the preference
`precompile_calls = "none"` and no other preference, and it declares no
dependency and no name, so that it loads nothing.
"""
function test_worktree_environment()
    @testset "the environment of a worktree names each package with no recorded calls" begin
        environment = TOML.parsefile(joinpath(_PACKAGE_ROOT, "environment", "worktree", "Project.toml"))
        packages = Dict{String,String}()
        for folder in readdir(joinpath(_PACKAGE_ROOT, "package"); join = true)
            file = joinpath(folder, "Project.toml")
            isfile(file) || continue
            project = TOML.parsefile(file)
            haskey(project, "name") && haskey(project, "uuid") || continue
            packages[project["name"]] = project["uuid"]
        end
        extras = get(environment, "extras", Dict{String,Any}())
        @test sort!(setdiff(collect(keys(packages)), keys(extras))) == String[]
        @test sort!(setdiff(collect(keys(extras)), keys(packages))) == String[]
        @test sort!([name for name in keys(extras) if get(packages, name, extras[name]) != extras[name]]) ==
              String[]
        preferences = get(environment, "preferences", Dict{String,Any}())
        @test sort!(collect(keys(preferences))) == sort!(collect(keys(extras)))
        @test sort!([name for (name, values) in preferences
                     if values != Dict{String,Any}("precompile_calls" => "none")]) == String[]
        @test !haskey(environment, "deps")
        @test !haskey(environment, "name")
    end
end
