# The undo joins typed keys by their times

Status (2026-12-07): DONE. The owner, 2026-12-07: "yes, change the undo package". The work
runs on the branch `undo-key-times`, in the worktree `../projectured-julia-undo-key-times`.

## 1. The problem

A run of typed characters is one step of the undo. A pause of `TYPING_PAUSE` (1.0 s) between
two keys ends the run. The undo measures that pause with `time()` when it evaluates the step,
not with the time of the key. So the count of steps depends on how fast the process is, not
on how fast the user types:

- `test_json_view_root_write` presses each key on a plain buffer, then on a buffer that a view
  shows, and compares the counts of steps. Each key of the test has the time 0.0. When the first
  presses of one side compile for more than 1.0 s, that side gets one step more, and the test
  fails. Whether it fails depends on the load of the machine.
- A slow frame of the editor has the same effect for a user: two keys that the user typed
  fast can make two steps.

## 2. The design

A typing run is about how fast the user types, so the undo compares the times of the keys.
Each backend gives a `KeyPress` the time of the key on the clock of `time()` (SDL and the
console convert their stamps; the web client sends its clock), and a script gives the times
that it wants.

1. `RecordUndoOperation` gets a field `time`: for a step of typing, the time of the key that
   typed it; 0.0 for any other step. The projection of a buffer sets it from the `KeyPress`
   when it reads the step. The copy in an outer buffer keeps it.
2. `UndoEntry.time` holds the time of the key that typed the last character of a run; 0.0
   for any other step. Only the check of a run reads it.
3. A run is open when the time of the new key minus the time of the last entry is less than
   `TYPING_PAUSE`. Nothing in the undo reads `time()` any more.

## 3. Steps

- [x] 1. **The undo compares the times of the keys.** The three changes of §2, and the check
  of a pause in `UndoBufferTest` types a key that is `TYPING_PAUSE` or more after the last,
  in place of a change of the time of the last entry. **Done when:** the undo part of
  `test_platform` and `test_json_view_root_write` pass. **Done 2026-12-07:**
  `test_undo_buffer` 145 pass, `test_json_view_root_write` 130 pass and
  `test_json_undo_buffer_view` 39 pass, each with 0 fail and 0 error. The copy of a step in
  an outer buffer keeps the time of the key, also when it begins a new run below.
  `documentation/package/platform/undo/undo.md` says that a run compares the times of the
  keys. omnet-julia and inet-julia use none of the changed names.
- [x] 2. **The checks before a land.** All the parts of projectured-julia, and the fast parts
  of omnet-julia against the branch. **Done when:** each gives no unmarked fail and no error.
  **Done 2026-12-07, with a smaller scope by the word of the owner:** "we talked about only
  testing the package that is changed and we should not test packages which depend on that".
  The run of all the parts was stopped after 737 of its 801 parts, with no fail and no error
  in them. The 302 parts of the changed package, `ProjecturedPlatform`, were all among them:
  239 548 pass, 0 fail, 0 error. The fast parts of omnet-julia `5878ae4fc` against the branch
  gave 265 parts, all `done`: 43 039 pass, 0 fail, 0 error and 264 broken (the count of
  `test_task_group_pane` changes from run to run). The changed test packages hold no list of
  recorded calls (`ProjecturedPlatformTest` has none), so no record follows the land.
- [x] 3. **The land**, with the word of the owner: "if both pass, land and push". Landed on
  `main` 2026-12-07 with a fast-forward.
