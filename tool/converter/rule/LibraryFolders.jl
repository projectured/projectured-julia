# The folders in which Giulia looks for the libraries of C that a test needs.

"""
The folders of `listed`, and those of the package files that this process of Julia has loaded, as a text for `LD_LIBRARY_PATH`.
Giulia finds a library only in these folders and in those of the system. A library can need another one that `listed` does not
have: SDL needs `libiconv`. In Julia it is there, because another package loaded it before.
"""
function find_library_folders(listed::String)
    loaded = [dirname(file) for file in Libc.Libdl.dllist() if contains(file, "/artifacts/")]
    return join(unique([split(listed, ':'); loaded]), ':')
end
