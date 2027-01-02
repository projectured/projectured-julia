"""set-store-folder.py <executable> <folder>: says to an executable where its store stands now.

An executable that runs new code has the folder of the store that built it. After a copy of both to another computer, this script writes the new folder.
The end of the file has the folder, the size of this text, the number of the build, a mark, and the 16 bytes of each executable. The number of the build does not
count the folder, so the store still knows the build.
"""
import sys; sys.excepthook = sys.__excepthook__
import os

STORE_MARK, FILE_MARK, END_SIZE = b'leia:00s', b'leia:001', 40
path, folder = sys.argv[1], os.path.realpath(sys.argv[2]).encode()
if not os.path.isfile(os.path.join(folder, b'store.sqlite')):
    sys.exit('the folder %s has no store' % folder.decode())
with open(path, 'r+b') as file:
    size = file.seek(0, os.SEEK_END)
    file.seek(size - END_SIZE)
    end = file.read()
    if end[16:24] != STORE_MARK or end[32:] != FILE_MARK:
        sys.exit('%s names no store' % path)
    start = size - END_SIZE - int.from_bytes(end[:8], 'little')
    file.seek(start)
    old = file.read(size - END_SIZE - start).decode()
    file.seek(start)
    file.write(folder + len(folder).to_bytes(8, 'little') + end[8:])
    file.truncate()
print('the store of %s is %s, and it was %s' % (path, folder.decode(), old))
