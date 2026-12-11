# Fragment of `LanguageServerModule` — the language servers of one editor: one
# connection for each command, made at the first file that needs it, and stopped
# when the loop of the editor ends.

"""
    LanguageServers(compile_command = nothing)

The language servers of one editor, a part of the editor that the wrapper
`language_server` makes: one `LanguageServerConnection` for each command, by its
command. A server is per editor, because it holds one text of each file, and two
editors can hold two texts of one file.

`compile_command` is the function from a path to its compile command
(`LanguageServerConnection`), or `nothing`; each connection that
`get_language_server!` makes gets it.
"""
struct LanguageServers
    connections::Dict{Vector{String}, LanguageServerConnection}
    lock::ReentrantLock
    compile_command::Any
end

LanguageServers(compile_command = nothing) =
    LanguageServers(Dict{Vector{String}, LanguageServerConnection}(), ReentrantLock(), compile_command)

"""
    get_language_server!(editor, command) -> LanguageServerConnection
    get_language_server!(servers::LanguageServers, command) -> LanguageServerConnection

The connection of `editor` to the server that `command` starts, made at the
first call for that command, with the compile command function of the editor. It
starts nothing: the connection starts its process at its first use, off the loop.
The acquire of a source file has only the editor, so it reads the servers as a
part of the editor.
"""
get_language_server!(editor, command::AbstractVector{<:AbstractString}) =
    get_language_server!(get_editor_part(editor, LanguageServers), command)

function get_language_server!(servers::LanguageServers, command::AbstractVector{<:AbstractString})
    key = String.(command)
    lock(() -> get!(() -> LanguageServerConnection(key; compile_command = servers.compile_command),
                       servers.connections, key), servers.lock)
end

"""
    stop_language_servers!(editor)
    stop_language_servers!(servers::LanguageServers)

Stop every language server of `editor` (`stop_language_server!`). The stop step
of the wrapper `language_server` of `build_editor` calls it when the loop of
the editor ends.
"""
stop_language_servers!(editor) = stop_language_servers!(get_editor_part(editor, LanguageServers))

function stop_language_servers!(servers::LanguageServers)
    connections = lock(() -> collect(values(servers.connections)), servers.lock)
    foreach(stop_language_server!, connections)
    nothing
end

"""
The wrapper of `build_editor` that gives the editor its [`LanguageServers`](@ref),
and stops them when its loop ends. It is on by default, because an editor with no
source file starts no server and its stop does nothing.

The argument `(; compile_command = f)` gives each server of the editor the
function `f` from the path of a file to its compile command, or to `nothing`
(`LanguageServerConnection`). With the argument `true` there is none.
"""
function wrap_editor!(::Val{:language_server}, layer::Symbol, argument, parts::EditorParts)
    compile_command = argument isa NamedTuple ? get(argument, :compile_command, nothing) : nothing
    servers = add_editor_part!(parts, LanguageServers(compile_command))
    push!(parts.stop_steps, _ -> stop_language_servers!(servers))
    parts
end

get_wrapper_layers(::Val{:language_server}) = (:screen => 20,)
is_wrapper_default(::Val{:language_server}) = true
