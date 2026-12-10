"""
    ProjecturedPrecompile

The one mechanism that compiles a package ahead of time. The slice is
`PrecompileModule`, in `source/tool/precompile/`; this package includes it and
exports every name it exports.
"""
module ProjecturedPrecompile

include("../../../source/tool/precompile/PrecompileModule.jl")

using .PrecompileModule
export @compile_ahead, DEFAULT_JULIA_LOAD_PATH, PRECOMPILE_CALLS_VALUES,
       PRECOMPILE_FAILURE_VALUES, PRECOMPILE_STALE_SHARE, collect_compiling_packages,
       collect_package_closures, collect_traced_calls, compare_display_recordings,
       compile_recorded_calls, compute_call_owners, find_call_owner, find_repository_root,
       get_precompile_calls, get_precompile_failure, has_package_workload,
       is_compiling_package, measure_binary_build, measure_folder_bytes,
       measure_package_images, measure_process_median, print_measurement_row,
       read_recorded_calls, record_application_calls!, record_package_calls!,
       record_repository_calls!, report_precompile_failure!, sort_packages_for_recording,
       trace_package_calls, write_recorded_calls!

end # module ProjecturedPrecompile
