# Written by `ProjecturedBuilder`: a stand-in for the JLL package
# `Cairo_jll` 1.18.7. It has the same name and uuid, and
# no library of its own.
module Cairo_jll
const artifact_dir = ""
const PATH_list = String[]
const LIBPATH_list = String[]
is_available() = false
# Opens the libraries of the packages that it keeps, as the real one does.
function eager_mode()
    return nothing
end
end
