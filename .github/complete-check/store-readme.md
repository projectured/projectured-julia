# The store and the executable of the whole editor

One request of Leia with the whole text of the editor made this store, in an empty folder. The branch `main` has the program. `leia-commit` names the commit of Leia.

- Start the editor: `program/bin/window`. The file runs on each x86-64 processor. The folder `share` must stay beside `bin`.
- Open the store: `./leia start store`. Use the file `leia` of this folder, because a store keeps the server that made it.
- `LD_LIBRARY_PATH` must name the folders of the C libraries, for the editor and for the store. `library-path.txt` has those of the machine that made the store.
