include("McpTest.jl")
# After the file above: it uses the editor that the file above makes.
include("McpFrameGuardTest.jl")

"""
    test_mcp_layering()

Static layered-architecture guard for `ProjecturedMCP`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedMCP`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_mcp_layering()
    main = get_package_source_root(ProjecturedMCP)
    check_layering(main, pathof(ProjecturedMCP);
                   name = "mcp",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedMCP; all = true)
                         if isdefined(ProjecturedMCP, n) &&
                            getfield(ProjecturedMCP, n) isa Module &&
                            getfield(ProjecturedMCP, n) !== ProjecturedMCP &&
                            parentmodule(getfield(ProjecturedMCP, n)) !== ProjecturedMCP))
    check_projectured_top_level("ProjecturedMCP")
end

"""
    test_mcp()

Run the whole suite of `ProjecturedMCP`: the layering guard and every test of the package.
"""
const test_mcp = TestSuite("ProjecturedMCP", [
    test_mcp_layering,
    test_mcp_resources,
    test_mcp_tools,
    test_mcp_frame_guards,
])

export test_mcp, test_mcp_layering, test_mcp_frame_guards
