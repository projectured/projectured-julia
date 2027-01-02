# The store and the executable of the whole editor

One request of Leia with the whole text of the editor made this store, in an empty folder. The branch `main` has the program. `leia-commit` names the commit of Leia.

- Start the editor: `program/bin/window`. The file runs on each x86-64 processor. The folder `share` must stay beside `bin`.
- New code in the editor needs the store that has this build: the file `complete-built-store` of the run, and not `complete-store`, which is from before the build. On another
  computer, say once where it stands: `python3 set-store-folder.py program/bin/window store`. The script is in `.github/complete-check`.
- Open the store: `./leia start store`. Use the file `leia` of this folder, because a store keeps the server that made it.
- `LD_LIBRARY_PATH` must name the folders of the C libraries, for the editor and for the store. `library-path.txt` has those of the machine that made the store.
