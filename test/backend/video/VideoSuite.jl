"""
    test_video_layering()

Static layered-architecture guard for `ProjecturedVideo`.

It also runs the guard of PAR-TOP-LEVEL-DECLARES over `ProjecturedVideo`, its example
package and its test package (`check_projectured_top_level`).
"""
function test_video_layering()
    main = get_package_source_root(ProjecturedVideo)
    check_layering(main, pathof(ProjecturedVideo);
                   name = "video",
                   extra_aliases = Set{Symbol}(
                       n for n in names(ProjecturedVideo; all = true)
                         if isdefined(ProjecturedVideo, n) &&
                            getfield(ProjecturedVideo, n) isa Module &&
                            getfield(ProjecturedVideo, n) !== ProjecturedVideo &&
                            parentmodule(getfield(ProjecturedVideo, n)) !== ProjecturedVideo))
    check_projectured_top_level("ProjecturedVideo")
end

"Run this package's whole suite: the layering guard and every video test."

const test_video = TestSuite("ProjecturedVideo", [
    test_video_layering,
    test_record_video,
    test_video_pointer_shape,
    test_video_restamp_event,
    test_video_render_settings,
    test_json_build_live,
    test_application_video,
])

export test_video, test_video_layering, test_record_video, test_video_pointer_shape, test_video_restamp_event,
       test_video_render_settings, test_json_build_live,
       test_application_video
