# The suite of ProjecturedSDL3Library.

"""
    test_sdl3library_layering()

Static layered-architecture guard for `ProjecturedSDL3Library`.
"""
function test_sdl3library_layering()
    main = get_package_source_root(ProjecturedSDL3Library)
    check_layering(main, pathof(ProjecturedSDL3Library); name = "sdl3library")
end

"Run the suite of the bindings of SDL 3. It loads no SDL 3 library."
const test_sdl3library = TestSuite("ProjecturedSDL3Library", [
    test_sdl3_layout,
])

export test_sdl3library, test_sdl3library_layering, test_sdl3_layout
