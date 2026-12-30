"A small program that waits for the changes of a folder."
module WatchProgram

using FileWatching: FolderMonitor

"The monitor of the folder, or `nothing` for a path that is no folder."
start_watch(folder::String) = try
    FolderMonitor(folder)
catch exception
    exception isa Base.IOError || rethrow()
    nothing
end

"Stop the watcher when it is a monitor."
stop_watch!(watcher) = (watcher isa FolderMonitor && close(watcher); nothing)

"The name of the first entry of the folder that `change` makes or changes."
function find_changed_entry(change, folder::String)
    monitor = FolderMonitor(folder)
    change()
    entry = wait(monitor).first
    stop_watch!(monitor)
    return entry
end

"Whether the monitor still gives changes."
function is_watching(monitor::FolderMonitor)
    try
        wait(monitor)
        return true
    catch exception
        exception isa EOFError || rethrow()
        return false
    end
end

end
