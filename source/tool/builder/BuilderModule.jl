"""
    BuilderModule

The builder of native binaries. The core makes one binary from a list of
packages and the body of `julia_main`: it writes a package for the binary under
`build/app/<name>/`, compiles it with PackageCompiler into `build/<name>/`, and
can make a distribution archive from that bundle. The core knows no program of
this repository.

`ProjecturedProgram.jl` names the binaries of this repository:

    using ProjecturedBuilder
    build_projectured_executable()                    # build/projectured/
    build_projectured_executable(compile = false)     # the package only
    build_projectured_distribution()                  # build/projectured-*.tar.xz

`BuildCommand.jl` is the same builds from a shell, which `tool/build-binary.jl`
runs. `PackageRelease.jl` writes the other form a user can install: a copy of the
packages in which each package folder holds everything it reads, for a registry.
`build_projectured_package_release!(output)` writes the one of this repository.

`ReactiveBuild.jl` is the build that founds a store under the bundle and then
compiles the edit and no more, through the branch `reactive` of the fork of
PackageCompiler and the reactive Julia.

`CompilerServerBuild.jl` is the build through CompilerServer.jl, with a Julia
that has its hooks: the first build writes the image, and a later build writes a
file of changes beside it.
"""
module BuilderModule

import Dates
import Pkg
import TOML
using SHA: sha256
using Preferences: set_preferences!
using ProjecturedPrecompile: PRECOMPILE_CALLS_VALUES, is_compiling_package

export BuildContext, get_package_directory, has_package_directory, collect_missing_sources,
       get_package_uuid, make_projectured_build_context
export run_with_slow_output
export Preference, make_baked_preference, make_exposed_preferences,
       is_performance_counters_requested, write_preferences
export Usage, format_usage, format_version_line, collect_option_flags
export get_app_module_name, prepare_program_start!, LOG_LEVEL_NAMES, EDITOR_STANDARD_LIBRARIES, write_app_package,
       StandIn, check_stand_ins, write_if_changed
export INCREMENTAL_MARK, PORTABLE_CPU_TARGET, STRIP_UNCOMPILED_FORMS, resolve_app_project, build_executable,
       compile_app!, get_smoke_flag, build_info, bundle_fonts!, bundle_assets!,
       print_build_report!
export UNUSED_RUNTIME_LIBRARIES, collect_product_paths, remove_unread_files!
export LAUNCHER, get_object_archive, compile_linked_app!, compile_launcher_app!,
       REACTIVE_HEADROOM, link_executable!, link_launcher!, is_launcher_stale,
       prelink_executable!, strip_bundle!
export REACTIVE_STORE, collect_tracked_sources, write_trace_workload,
       print_reactive_status!, stop_reactive_server, watch_reactive_store!,
       has_reactive_julia, describe_reactive_build
export has_compiler_server_julia, get_compiler_server_state, describe_compiler_server_build,
       get_workload_trace, trace_workload!
export build_distribution, ARCHIVE_FORMATS, DEFAULT_ARCHIVE, check_archive_format,
       write_distribution_archive, GLIBC_LIBRARIES, collect_missing_libraries,
       get_staging_root, get_hidden_directories, make_hidden_command, check_relocation,
       write_readme, report_distribution
export bundle_licence_texts!
export SourceOffer, build_source_archive
export build_package_release!, collect_outside_paths
export PROJECTURED_BACKENDS, PROJECTURED_STAND_INS, ENVIRONMENT_STAND_INS,
       write_environment_stand_ins!, PROJECTURED_SOURCE_OFFERS,
       APPLICATION_OPTIONS, make_application_usage, PROJECTURED_REQUIREMENTS,
       PROJECTURED_LICENCES, PROJECTURED_CREDITS, PROJECTURED_EXTRA_TEXTS,
       PROJECTURED_DATA_TEXTS, PROJECTURED_SOURCE, PROJECTURED_ASSETS,
       make_projectured_usage, PROJECTURED_APPLICATION_IMPORTS,
       build_projectured_executable, build_projectured_distribution,
       PROJECTURED_RELEASE_EXCLUSIONS, PROJECTURED_PACKAGE_ASSETS,
       PROJECTURED_JULIA_COMPAT, PROJECTURED_CI_JULIA_VERSIONS, PROJECTURED_REGISTRY_URL,
       PROJECTURED_RELEASE_URL, AUTOINTEGRATION_URL, AGENT_CLIENT_PROTOCOL_URL,
       MODEL_CONTEXT_PROTOCOL_URL, CLAUDE_CODE_ACP_URL, GENERAL_REGISTRY_URL,
       MOZILLA_PUBLIC_LICENSE_URL, PROJECTURED_JOINED_PACKAGE_URLS,
       PROJECTURED_PACKAGE_READMES, collect_projectured_release_packages,
       build_projectured_package_release!, check_projectured_copy
export get_fixed_build_binary, get_build_invocation, BUILD_BINARIES,
       REACTIVE_BUILD_OPTIONS, BUILD_OPTIONS, format_build_usage,
       apply_reactive_build_option!, run_reactive_build_action!, parse_build_arguments,
       run_build_command, is_build_refusal

include("BuildContext.jl")
include("LauncherOutput.jl")
include("Preference.jl")
include("Usage.jl")
include("AppPackage.jl")
include("Executable.jl")
include("UnreadFiles.jl")
include("LinkedExecutable.jl")
include("ReactiveBuild.jl")
include("CompilerServerBuild.jl")
include("Distribution.jl")
include("LicenceTexts.jl")
include("SourceArchive.jl")
include("PackageRelease.jl")
include("ProjecturedProgram.jl")
include("BuildCommand.jl")

end # module BuilderModule
