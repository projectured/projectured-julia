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

is_watch_file(path::String) = islink(path) && readlink(path) == "anon_inode:inotify"

"The count of the watches of Linux that this process has open."
count_open_watches() = count(name -> is_watch_file(joinpath("/proc/self/fd", name)), readdir("/proc/self/fd"))

"The count of the open watches with a monitor of the first folder, and the count with a monitor of each folder."
function compare_watch_counts(first_folder::String, second_folder::String)
    first_monitor = FolderMonitor(first_folder)
    first_count = count_open_watches()
    second_monitor = FolderMonitor(second_folder)
    second_count = count_open_watches()
    stop_watch!(first_monitor)
    stop_watch!(second_monitor)
    return (first_count, second_count)
end

end
