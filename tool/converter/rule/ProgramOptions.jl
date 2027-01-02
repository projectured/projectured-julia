"""
The command line of a program that opens a window. The program takes the options of the program of Julia that it can serve, and refuses each other one
with a text that says why. `parse_application_arguments` of the platform then reads the options that are left.
"""
module ProgramOptions

using ProjecturedPlatform.ApplicationModule: StartSettings
using ProjecturedPlatform.SettingsModule: Settings, get_settings_group!

"The lines of the help text for the options that every such program has."
get_option_text() = """
  --assistant=acp|none     an external agent, or no assistant (default: the
                           settings, or acp when they name a model)
  --agent-command=COMMAND  the command line of the external agent (default: the
                           settings, or claude-code-acp)
  --strict-fault-policy    stop at the first fault and print its stack, instead
                           of surviving it
  -h, --help               print this text and exit
"""

"What is wrong with the option `option`, or `nothing` when the program takes it. The program takes `--root=` only when `has_root` says so, and `--mcp=` only when `has_server` does."
function describe_wrong_option(option::String, has_root::Bool, has_server::Bool = false)::Union{Nothing, String}
    name = String(first(split(option, '=')))
    has_value = occursin('=', option)
    if name == "--strict-fault-policy" && !has_value || name == "--agent-command" && has_value || name == "--root" && has_value && has_root || name == "--mcp" && has_value && has_server
        return nothing
    elseif name == "--assistant" && has_value
        value = option[length("--assistant=") + 1:end]
        value == "acp" || value == "none" || return string("--assistant is acp or none in this program, not ", repr(value))
        return nothing
    elseif name in ("--mcp", "--backend", "--model", "--context")
        return string("this program does not have the option ", name, " yet")
    end
    return string("unknown option ", repr(option))
end

"""
Print the text `usage` when a person asks for it, and refuse an option that the program does not take. The result is the exit code, or `nothing` when the
program goes on. `name` begins the message.
"""
function check_program_options(arguments::Vector{String}, name::String, usage::String; has_root::Bool = false, has_server::Bool = false)::Union{Nothing, Int}
    if "-h" in arguments || "--help" in arguments
        print(usage)
        return 0
    end
    for argument in arguments
        startswith(argument, "-") || continue
        wrong = describe_wrong_option(argument, has_root, has_server)
        wrong === nothing && continue
        println(stderr, name, ": ", wrong, ". Start it with --help to see the options.")
        return 1
    end
    return nothing
end

"""
Set the assistant of the window when the command line names none. The program has no model of its own, so the external agent stands for the model that the settings
name, and it has no server.
"""
function choose_program_assistant!(settings::Settings)
    start = get_settings_group!(settings, StartSettings)
    start.assistant === :none || (start.assistant = :acp)
    start.mcp = false
    return settings
end

end
