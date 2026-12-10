"""
    ProjecturedBuilder

The builder of native binaries, a tool of this repository: it loads in the
environment `environment/build`, or in `environment/build-compiler-server` with
a Julia that has the hooks of CompilerServer.jl, and no package of the editor
depends on it.
The slice is `BuilderModule`, in `source/tool/builder/`; this package includes
it and exports every name it exports.
"""
module ProjecturedBuilder

include("../../../source/tool/builder/BuilderModule.jl")

# A person loads this package by name, so its names are exported here.
using .BuilderModule
export AGENT_CLIENT_PROTOCOL_URL, APPLICATION_OPTIONS, ARCHIVE_FORMATS, AUTOINTEGRATION_URL,
       BUILD_BINARIES, BUILD_OPTIONS, BuildContext, CLAUDE_CODE_ACP_URL,
       COMPILER_SERVER_BUILD_OPTIONS, DEFAULT_ARCHIVE, EDITOR_STANDARD_LIBRARIES,
       ENVIRONMENT_STAND_INS, GENERAL_REGISTRY_URL, GLIBC_LIBRARIES, INCREMENTAL_MARK,
       LAUNCHER, LOG_LEVEL_NAMES, MODEL_CONTEXT_PROTOCOL_URL, MOZILLA_PUBLIC_LICENSE_URL,
       PORTABLE_CPU_TARGET, PROJECTURED_APPLICATION_IMPORTS, PROJECTURED_ASSETS,
       PROJECTURED_BACKENDS, PROJECTURED_CI_JULIA_VERSIONS, PROJECTURED_CREDITS,
       PROJECTURED_DATA_TEXTS, PROJECTURED_EXTRA_TEXTS, PROJECTURED_JOINED_PACKAGE_URLS,
       PROJECTURED_JULIA_COMPAT, PROJECTURED_LICENCES, PROJECTURED_PACKAGE_ASSETS,
       PROJECTURED_PACKAGE_READMES, PROJECTURED_REGISTRY_URL,
       PROJECTURED_RELEASE_EXCLUSIONS, PROJECTURED_RELEASE_URL, PROJECTURED_REQUIREMENTS,
       PROJECTURED_SOURCE, PROJECTURED_SOURCE_OFFERS, PROJECTURED_STAND_INS, Preference,
       SourceOffer, StandIn, UNUSED_RUNTIME_LIBRARIES, Usage,
       apply_compiler_server_build_option!, build_distribution, build_executable,
       build_info, build_package_release!, build_projectured_distribution,
       build_projectured_executable, build_projectured_package_release!,
       build_source_archive, bundle_assets!, bundle_fonts!, bundle_licence_texts!,
       check_archive_format, check_projectured_copy, check_relocation, check_stand_ins,
       collect_missing_libraries, collect_missing_sources, collect_option_flags,
       collect_outside_paths, collect_product_paths, collect_projectured_release_packages,
       compile_app!, compile_launcher_app!, describe_compiler_server_build,
       format_build_usage, format_usage, format_version_line, get_app_module_name,
       get_build_invocation, get_compiler_server_state, get_fixed_build_binary,
       get_hidden_directories, get_package_directory, get_package_uuid, get_smoke_flag,
       get_staging_root, has_compiler_server_julia, has_package_directory, is_build_refusal,
       is_launcher_stale, is_performance_counters_requested, link_launcher!,
       make_application_usage, make_baked_preference, make_exposed_preferences,
       make_hidden_command, make_projectured_build_context, make_projectured_usage,
       parse_build_arguments, prepare_program_start!, print_build_report!,
       remove_unread_files!, report_distribution, resolve_app_project, run_build_command,
       run_with_slow_output, write_app_package, write_distribution_archive,
       write_environment_stand_ins!, write_if_changed, write_preferences, write_readme

# The calls of the command that a build after an edit compiles, in
# `precompile/rebuild.txt`, so that such a build compiles none of them. There
# is no workload: a build can not run while the package precompiles.
using ProjecturedPrecompile: @compile_ahead
@compile_ahead

end # module ProjecturedBuilder
