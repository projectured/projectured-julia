# The store of the whole editor

One request of Giulia with the whole text of the editor made this store. The branch `main` has the program. `giulia-commit` names the commit of Giulia.

- Open it: `./giulia start store`. Use the file `giulia` of this folder, because a store keeps the server that made it.
- `LD_LIBRARY_PATH` must name the folders of the C libraries. `library-path.txt` has those of the machine that made the store.
- **Do not use this store for live work.** With the commit 80d367721 of Giulia, a second check of a program can need time without an end, when the program has a circle of calls,
  an open call and an error (fault 790 of Giulia). So an edit in the editor that runs can wait for ever.
- With the same commit, each new store gives other exact codes, so the lists of callers and one warning can be different between two stores (fault 783).
