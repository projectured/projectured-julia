# A change runs only the tests that it reaches

Status: APPROVED, in progress. The owner, 2026-12-01: "implement the plan in worktree". The work
runs on the branch `tests-from-tested-commit`, in the worktree
`../projectured-julia-tests-from-tested-commit`.

## 1. The purpose

The owner, 2026-11-30: "I want to speed up running the projectured test suite. I'd like to make
testing incremental by default. There would be a baseline where we would know that all tests pass
at a given git hash. The test suite should automatically know what tests need to be run for a
given set of changes relative to the baseline. Then every now and then the baseline would be
updated, preferable also using incremental techniques. There could be multiple baselines at
multiple locations for supporting git branches. Just to be on the safe side, every once in a
while a full test and a full baseline generation can also be done. The test selection resolution
should be good enough, so that the amount of unnecessary testing is smaller than or comparable to
the amount of necessary testing in an ideal world."

The "baseline" of these words is the tested commit of this plan (O7).

When this plan is done:

- A run of the tests selects, with no option, the parts that the changes since a tested commit
  reach.
- GitHub runs all parts for each push to `main` of projectured-julia and of omnet-julia. It
  stores the data of the run in a repository of tested commits.
- A land needs only the selected parts on this machine. The run of all parts is the run of GitHub
  after the push.
- GitHub lists each part that the selection missed, so the error of the selection is a measured
  number.

## 2. The words of this plan

- **Part.** One test function of a suite, for example `test_text()`. projectured-julia has about
  790 parts.
- **Runner.** `tool/run-tests.jl`. It runs the parts in worker processes, each with a time limit
  and a memory limit.
- **Record.** One line for each part of a run: the result, the counts, the time, the memory.
- **Map.** For each source line, the parts that executed it. It comes from a run with
  `--coverage`: a worker clears the line counters of Julia before a part and writes them after it.
- **Tested commit.** A commit on which GitHub ran all parts and stored the data: the map, the
  record and the other files of this plan. It is green or red (P1). "Tested" does not mean that
  the parts passed, and a run on this machine makes no tested commit.
- **Selection.** The parts that the runner chooses for the changes since a tested commit.
- **Rule of the folders.** The coarse selection of today for a change that the map can not place:
  the tests of the package of the changed file and of every package that uses it.

## 3. What exists

Measured on 2026-11-30 in the main checkout, unless a line gives another date.

- **The selection by a map exists.** `test/kernel/runner/CoverageMap.jl` and the option
  `--changed BASE` (plan `agents-work-fast`, decision A11, 2026-11-20). The runner selects each
  part that executed a changed line. For a changed signature or a new method, it selects each part
  that executed a method of that name. For a changed test file, a new file and a changed line
  outside a function, it uses the rule of the folders.
- **No tested commit exists yet.** One map is stored, of commit `7cd53ced0` (2026-11-21). It is
  349 commits behind `main`. `fork_commits` walks back 200 commits, so the lookup finds no map,
  and each `--changed main` run selects by the rule of the folders.
- **A run with coverage is costly on this machine.** The code of the repository compiles again,
  because the images of the packages hold no line counters. The map run of 2026-11-21 took
  1 h 47 min on 10 cores, with a peak of 19 GB.
- **The run before a land.** Four runs of all parts in the last days took 64 to 140 min on 10
  cores. `main` gets about 3 lands each day.
- **CI of projectured-julia.** The repository is public. One run has 42 jobs and takes 1 h 15 min
  to 2 h 10 min. A new push cancels the run in progress, so 4 runs ended in the last 8 days. Each
  job calls its suite as one function with `--code-coverage=@.`, so the coverage is for a package
  and not for a part.
- **omnet-julia.** The repository `omnetpp/omnetpp-julia` is private and has no CI workflow. Its
  tests name projectured-julia by the folder beside it. One part needs up to 12 GB.

The kinds of changes, from the parsed code of each changed file of the last 300 commits of `main`:

| Fact | Commits |
|---|---|
| Commits that change code outside `test/` | 122 |
| Only functions change | 37 (30 %) |
| Something outside a function changes | 85 (70 %) |
| An `export` list changes | 41 |
| A type changes | 37 |
| A constant changes | 37 |
| A `using` or `import` line changes | 28 |
| Only the docstring of a type changes | 22 |
| A new file comes | 13 |
| Only comments, blank lines or moved code change | 0 |

What one changed line selects, from the map of `7cd53ced0` and its record, for the 74,381
executed lines of `source/`:

| Fact | Value |
|---|---|
| Parts that one changed line selects, middle case | 6 of 782 |
| The same, mean | 26 |
| The same, 90th percentile | 60 |
| Time of those parts, middle case | 4 % of the time of all parts |
| The same, mean | 11 % |
| Share of the mean that 12 parts carry | 53 % |

The 12 parts walk over all the examples, for example `test_catalog`, `test_printers` and
`test_repls`. Each of them executes 15 % to 40 % of the lines, so almost every change selects them.

Other facts:

- **A rule by names is fine.** Computed from the same map: a change of the struct `TaskOutput`
  selects 31 parts, of the constant `EDITOR_SYSTEM` 7 parts, of the struct `SequenceChartTheme`
  23 parts, and of the kernel struct `Collection` 201 parts. The rule of the folders selects more
  than 400 parts for the first two and all parts for the last.
- **The constructor of a type is in the map.** 1610 of the 1635 type definitions of `source/` have
  a part that executed a line of the definition.
- **Few results change.** Between two full records of `main`, the counts of 2 to 60 parts change,
  with a middle case of 32.
- **Two gaps of the rule of today.** With a map, a changed file that is not Julia selects no part.
  A changed test helper file selects only the parts that it defines.
- **A map packs well.** The map is 7.3 MB as text and 0.56 MB with `gzip`.
- **The organization `omnetpp` has the GitHub Team plan and no runner of its own.** Its 50
  workflow files name only standard runners of GitHub, and each job of the latest runs is in the
  runner group `GitHub Actions`. The plan lets a private repository use the standard and the
  larger runners, and it includes $18 of runner time each month for all the private repositories
  together. Each size of runner costs $0.18 for one core for one hour.
- **A standard runner is too small for omnet-julia.** In a private repository it has 2 cores,
  8 GB of memory and 14 GB of disk. In the record of omnet-julia at `93f2fa087bf2`, with 265
  parts and no line count, the largest peak of one part is 7.9 GB (`test_routing_topology_graph`)
  and the next is 6.0 GB (`test_campaign_greeting`). Each other part stays at 4.9 GB or less. The
  4-core larger runner has 16 GB of memory and 150 GB of disk.
- **GitHub limits a job.** One job runs for 6 hours at most, and the Team plan runs 60 standard
  jobs at the same time.

## 4. Decisions

### 4.1 Decisions of the owner

- **O1. The plan covers omnet-julia too.** The owner, 2026-11-30: "yes, cover omnet-julia too".
- **O2. GitHub makes each tested commit, and a repository holds the data.** The owner, 2026-11-30:
  "why don't we do this on github CI and store the results in a separate coverage repository where
  agents can access the data? we could even store historic data for other git hashes on the main
  repo, so agents could pick the most recent for their worktrees". This replaces a job on this
  machine that derives the data of a commit after each land.
- **O3. omnet-julia gets its tested commits on GitHub runners too.** The owner, 2026-11-30: "It's
  option B". The option was: GitHub runners, with paid minutes and the larger runners.
- **O4. The run before a land is incremental.** The owner, 2026-11-30: "incrementa, A". Before a
  land, the session runs the selected parts for the changes since the newest tested commit, fast
  and slow. The run of all parts is the run of GitHub after the push. The rule for a red run on
  `main` stays: the session that pushed fixes it before more work lands.
- **O5. A change outside a function selects by names.** The owner, 2026-11-30: "I agree, it's A".
  The rule, as the owner read it:
  - A change of a type, a constant, an `export` list or an `import` line has a name. The rule
    selects each part that executed a line of a function whose code holds the name.
  - For a type, it also selects each part that executed a line of its definition, because the
    constructor counts there.
  - It does the same for each other definition outside a function that holds the name, for
    example a constant made from the type.
  - It selects each part with a mark that says that the part reads the code itself.
  - The rule is a guess. It is wrong for a part that uses a value of a changed type that was made
    at load and that the part reaches through a table. It is wrong for code that finds a name at
    run time, in a part with no mark.
  - Two nets catch a wrong case. A land loads every package. GitHub compares each run of all
    parts with the tested commit before it, and lists each part whose result changed but that
    the rule did not select.
- **O6. Each job of omnet-julia runs on the 4-core larger runner.** The owner, 2026-11-30: "ok,
  4-core larger runner". It costs the same for each core as the standard runner, and its 16 GB
  hold each part of the record.
- **O7. The word is "tested commit".** The owner, 2026-11-30: "yes, tested commit, update the
  plan". It replaces "baseline", the word of the purpose. A baseline is a role: the commit that
  one change compares with. The thing that the repository holds is a commit with the data of its
  run. Other test tools use "baseline" for a stored expected output or for a list of accepted
  errors, and this repository uses it for the line that text stands on. The repositories are
  `projectured-julia-tested-commits` and `omnetpp-julia-tested-commits`.

### 4.2 Proposed decisions

The assistant proposes each of these. The owner approves them with the plan.

- **P1. A tested commit has one folder.** It holds the packed map, the packed table of names
  (P8), the record, and a status file. The status file gives the commit, the date, the count of
  parts, and each part with an unmarked `Fail`, an `Error`, or a result that is not `done`. A
  tested commit is green when that list is empty, or else it is red. The folder of a tested
  commit of omnet-julia also gives the commit of projectured-julia that the run used.
- **P2. A workflow of its own makes a tested commit.** `.github/workflows/TestedCommit.yml` runs
  on each push to `main`. It does not cancel a run in progress. GitHub then keeps only the newest
  push that waits, so a group of pushes gives one tested commit, its last commit. The test job
  of `CI.yml` then runs only for a pull request, so the tests do not run two times for a push.
  The upload to Codecov moves to `TestedCommit.yml`.
- **P3. Each job runs its suite through the runner.** A job calls `tool/run-tests.jl` with
  `--coverage`, `--record` and the environment of its test package, so the lines are for each
  part and each part has its time limit. A last job joins the files of all jobs into the folder
  of the tested commit and pushes one commit to the repository of tested commits.
- **P4. Two repositories of tested commits (O7).** `projectured/projectured-julia-tested-commits`
  is public, as projectured-julia is. `omnetpp/omnetpp-julia-tested-commits` is private, because
  its map holds the paths of private code. The description line of each repository says what a
  folder holds and that the runner reads it. The folder of a tested commit has the first 12
  characters of the commit as its name. The tree holds the 200 newest folders. A packed map is
  about 0.6 MB, and the size of the table of names is not known yet. The join job removes older
  folders from the tree, and the history keeps them.
- **P5. The local store is a clone.** `~/.cache/projectured-test-coverage/<repository>` becomes a
  clone of the repository of tested commits. The runner works with no network inside
  `julia-worktree run`, so `julia-worktree run` fetches the clones before it enters the sandbox,
  at most one time in 10 minutes. The record store stays local, because the memory limits of the
  workers come from the peaks of this machine.
- **P6. The lookup walks the first parents of `HEAD` with no limit.** It takes the newest commit
  that is a tested commit in the clone. So a branch uses the tested commit of `main` before its
  fork, and a branch with a tested commit of its own uses that one. A person starts
  `TestedCommit.yml` by hand for a pushed branch. When no ancestor is a tested commit, the rule
  of the folders selects, and the run says so.
- **P7. The runner is incremental with no option.** `tool/run-tests.jl PACKAGE SUITE` selects by
  the tested commit of P6. `--all` runs all parts. The first lines of the output give that
  commit, the count of commits between it and `HEAD`, and the count of parts that do not run.
  The functions of the REPL keep their meaning: `test_platform()` runs all its parts, and
  `test_changed()` selects.
- **P8. A table of names comes with the map.** A new command of the worker writes, for each
  method of the repository and for each definition outside a function, its file, its lines, the
  names that it defines and the names that it uses. A name is the module that owns the binding
  and the name in it. For a method, the names come from its lowered code and from the types of
  its signature, so a name that a macro writes counts. For a definition outside a function, they
  come from its parsed expression. `TestedCommit.yml` stores the table.
- **P9. A change is compared by its parsed code.** The runner parses the old and the new text of
  each changed file and compares the expressions at the top of the file. A comment, a blank line
  and moved code are no change. A changed body of a function keeps the rule of the lines. Each
  other changed expression has a kind and a name, and selects by O5:
  - a type, a constant, a name of an `export` list, a name of an `import` line: by O5;
  - a macro: each definition whose text calls the macro counts as changed;
  - a docstring of a type or of a module: only the parts with the mark for docstrings (P10);
  - a new file: each of its definitions counts as a definition that came;
  - a statement outside a function that defines no name: the rule of the folders.
- **P10. A part says what it reads from the code itself.** `TestPart` gets a keyword that lists
  what the part reads other than by a call: the names of modules, the method tables, the
  docstrings, or the text of files. The runner selects a part with the mark when a thing of that
  kind changes. The static guards, `test_export_collisions`, and the parts of `test_repository`
  are the first parts with a mark. The name of the keyword follows the naming rules.
- **P11. A test helper file selects by its lines, and a file that is not Julia by a table.** A
  changed line of a file under `test/` selects each part that executed it, and the parts that the
  file defines. A short table in the runner gives the rule for each kind of other file:
  - `plan/`, `documentation/` and `*.md`: only the parts that read the text of files;
  - a `Project.toml` and a file of `environment/`: the rule of the folders;
  - a list of recorded calls, `precompile/workload.txt`: no part, because the load of the package
    reads it;
  - each other file, for example of `asset/` or of `example/`: the rule of the folders for a file
    in the folder of a package, or else all parts.
- **P12. A red tested commit adds its failed parts.** When the tested commit is red, each run
  selects the parts that failed in it too, and the first lines of the output name them.
- **P13. A walk over the examples is one part for each domain.** Some walks have groups already,
  for example `test_catalog_clicks(appearance)`. The other large walks get one part for each
  domain, by the names of the examples, so a change in one domain selects one group of each walk.
- **P14. GitHub checks the selection at each tested commit.** Each job also asks the runner
  which parts it selects for the changes since the tested commit before. The join job writes a
  check file: the count and the time of the selected parts, the parts whose result or counts
  changed, and the misses. A miss is a part that changed but was not selected. A miss does not
  fail the run. A missed part that fails makes the tested commit red by P1. Each miss gets a fix
  of the rule or a mark on the part.
- **P15. The land becomes incremental after the check ran.** The texts of the land rule change
  when 10 tested commits in a row have a check file and each miss in them has a fix or a mark.
- **P16. omnet-julia.** Its `TestedCommit.yml` checks out projectured-julia at `main` beside it,
  and its coverage holds the files of both repositories. It runs on each push to `main` of
  omnet-julia, and one time each day when `main` of projectured-julia moved. A land of
  projectured-julia then selects the parts of omnet-julia by the lines of the projectured files
  in the map of the newest tested commit of omnet-julia, in place of all its fast parts. Each
  job runs on the 4-core larger runner (O6). The record that gave this size has no line count,
  so step 8 first measures the peak of each part with the line count on. If a part then needs
  more than 16 GB, the step stops and asks the owner.

## 5. Steps

Do the work in worktrees that `workspace/bin/julia-worktree` makes, on the branch
`tests-from-tested-commit` in each repository. Make one commit for each step. A workflow file runs
only after a push, so each step that changes a workflow needs the approval of the owner for the
push of its branch, and runs first with a start by hand on that branch.

- [ ] 1. **The workflow `TestedCommit.yml` of projectured-julia (P1, P2, P3).** First measure: run
  one small and one large test package through the runner in a job, and compare the time with
  the job of today. Then write `TestedCommit.yml`: the jobs of the matrix of `CI.yml`, each
  through the runner, and the join job. Change `CI.yml` so that its test job runs for a pull
  request only. **Done when:** a push to `main` gives one commit in the repository of tested
  commits with the map, the record and the status of the pushed commit, and a second push does
  not cancel the first run.
  - [x] The code (commit of this line). `test/kernel/runner/TestedCommit.jl` makes the folder of a
    tested commit (`make_tested_commit_folder!`), and `tool/make-tested-commit.jl` calls it in
    the last job. `CoverageMap.jl` reads and writes a map packed with gzip, joins the maps of
    the jobs (`join_coverage_maps!`), and writes the file for Codecov (`write_coverage_lcov!`).
  - [x] The test of the code on this machine: `test_supervised_runs` and `test_changed_parts`,
    143 checks pass (2026-12-01).
  - [ ] The run on GitHub, after the owner approves the push of the branch. A push of the branch
    alone starts no run: the workflow runs on a push to `main`, and GitHub starts a workflow by
    hand only when its file is on the default branch. So the first run needs one commit that
    adds the branch to `on.push.branches`, and a commit before the land removes it. With no
    deploy key, that run keeps the folder as an artifact and pushes to no repository.
    The owner approved the push on 2026-12-01. The trigger is commit `7bf6e3c3b`, and the run is
    https://github.com/projectured/projectured-julia/actions/runs/46615930461. The join job
    pushes a tested commit only for a run on `main` (commit `09488dd29`), so a run on the
    branch never stores a commit of the branch, also when the key exists.
  - Decisions of the work:
    - The last job reads the end of each job from the API of GitHub. A job that did not end
      with `success` makes the tested commit red, also when it kept no file.
    - With no deploy key, the folder of the tested commit stays an artifact of the run. So the
      first run on GitHub needs no repository of tested commits yet.
    - A worker writes the lines that the load of the packages executed before its first part,
      into `load/`. The map leaves them out. The file for Codecov adds them, so Codecov counts
      the lines that run at load, as it does now.
    - Codecov gets the coverage of `main` from `TestedCommit.yml`. The test job of `CI.yml`
      keeps its upload for a pull request, so Codecov can still compare a pull request.
    - A part that names no limit gets 1800 s in the run of GitHub, because each worker
      compiles the code again with line counters. The run of step 1 shows if this is enough.
- [ ] 2. **The clone, the lookup, and the default (P4, P5, P6, P7, P12).** Change the store to a
  clone, the lookup to the walk with no limit, and the runner to select with no option. Add the
  fetch to `julia-worktree run`. **Done when:** in a new worktree, a run with no option prints the
  tested commit that it uses, that commit is the newest tested commit at or before the fork, and
  `--all` runs all parts.
  - [x] The code of the runner (commit of this line). `find_tested_commit` walks the first
    parents of `HEAD` with no limit. The worker chooses the parts in `_select_listed_parts!`
    and prints the tested commit, green or red, its distance from `HEAD`, and the count of the
    parts that run and that do not run. The supervisor has `--all`.
  - [x] The test of the code on this machine: the choice by a tested commit, a red tested
    commit, `--all`, and a repository with no clone, in `test_supervised_runs`.
  - [x] The fetch of the clone in `julia-worktree run` (`fetch_tested_commits`, in
    `workspace/bin/julia-worktree`, which is in no repository, so the change is live for each
    session at once). For each mounted repository `OWNER/NAME`, it clones or fetches
    `OWNER/NAME-tested-commits` with depth 1 into `~/.cache/projectured-tested-commits/NAME`,
    at most one time in 10 minutes, under a lock. It uses the `core.sshCommand` of the
    repository: the default key of this machine belongs to `projectured`, which can not read
    the private repositories of `omnetpp`, and the checkout of omnet-julia names the key of
    `levy` there. A fetch that fails stops no run. Measured on
    2026-12-01 with no repository of tested commits yet: the first run took 3.0 s for the two
    clones that failed, and a run within the 10 minutes 0.15 s. The runner of `main` does not
    read this folder.
  - Decisions of the work:
    - A repository with no clone of a repository of tested commits runs all the parts. So
      omnet-julia, which runs this runner from projectured-julia, keeps the run of all parts
      until step 8, and so does projectured-julia until the owner makes its repository. P6
      holds when the clone is there.
    - The land command of `CLAUDE.md` and of the testing guide gets `--all` in this step. So
      the land still runs all the parts until step 7 changes the rule.
    - `--changed BASE` stays as an explicit base: the folders of the changes, or the map
      that `--coverage-map PATH` names. `--coverage-map none` means the folders, and
      `--coverage-map auto` is refused with the reason.
    - The clones are in `~/.cache/projectured-tested-commits/<repository>`, or under
      `PROJECTURED_TESTED_COMMITS`. The runner no longer reads the old store
      `~/.cache/projectured-test-coverage`.
    - A suite outside git runs all its parts.
- [ ] 3. **The parsed change, the marks, and the other files (P9 without the names, P10, P11).** A
  change outside a function still uses the rule of the folders in this step. **Done when:** a
  commit that changes only comments selects no part; a changed test helper selects the parts that
  executed its changed lines; a changed `Project.toml` selects the tests of its package; and the
  tests of the runner hold each case on a fixture repository.
  - [x] The code (commit of this line). `test/kernel/runner/SourceUnit.jl` parses the two texts
    of a changed file into source units and compares them (`read_source_units`,
    `compare_source_units`). `select_covered_parts` gives the parts, the files for the folders,
    the kinds of the change, the other files, and whether all parts run. `TestPart` has the
    keyword `reads`. `other_file_rule` is the table of P11.
  - [x] The marks: the 38 layering guards, `test_tree`, `test_naming`, `test_arguments`,
    `test_exports`, `test_documentation`, `test_style`, `test_package_graph`,
    `test_packages_declare_triggers` and `test_essential_names` read `:file_texts`;
    `test_export_collisions` reads `:module_names`.
  - [x] The test of the code on this machine (`test_changed_parts`, `test_supervised_runs`).
  - Decisions of the work:
    - The type of a parsed expression is `SourceUnit`, not `CodeUnit`. The kernel exports
      `CodeUnit`, a unit of code that the editor runs, and `ProjecturedKernelTest` uses its
      module, so a type of the same name hid it from `test_background_work`. The run of all
      parts on the branch found this.
    - The code of the program reads docstrings too, not only the tests: the help, the
      settings, the appearance, the roster and the tool marks of the assistant. In the map of
      2026-11-21, 240 of 782 parts execute a file that reads docstrings. So a changed
      docstring keeps the rule of today in this step: the parts of the name for a function,
      the folders of the file for another unit, and the parts with the mark `:docstrings`.
      Step 4 replaces it: the table of names shows each function that calls a docstring
      function of Julia, and a changed docstring chooses each part that executed one of them.
    - `:module_names` means the names that a module exports or makes public, as `names(m)`
      gives them. So a new function that no `export` names does not run
      `test_export_collisions`, which takes 26 minutes.
    - A part with `:file_texts` runs for each change of a file, also of a comment. The layering
      guards take less than 2 s each, so this costs little.
    - The table of the other files: a file at the top of the repository and a file of
      `.github/` read as text too. A file of `environment/` reaches all parts, because the rule
      of the folders gives no test there.
    - The rule of the folders now places a file of a test package or of an example package
      outside `test/`, such as its `Project.toml` or a document of an example: the folder of
      the test package, and the tests of each package that uses it.
    - A changed file with no lines in the diff, such as a picture, is a change too.
- [ ] 4. **The table of names and the rule by names (P8, P9, O5).** Add the command of the worker,
  store the table in `TestedCommit.yml`, and select by names. **Done when:** on a fixture
  repository, a changed type selects the part that constructs it, the part that runs a function
  that names it, and the part that reads a constant made from it. One more fixture part reads a
  value of the type through a table made at load, and the test states that the rule misses it.
  - [x] The code (commit of this line). `test/kernel/runner/NameTable.jl` computes the table in a
    worker (`compute_name_table`, worker command `names`), writes, reads and joins it. At the
    end of a run with `--coverage`, the supervisor starts one more worker with no coverage,
    which loads the packages of the run and writes `FOLDER/names.tsv`. The folder of a tested
    commit holds the joined table, `names.tsv.gz`. `select_covered_parts` takes the table
    with the keyword `names`.
  - [x] The fixture test in `test_supervised_runs`: "a changed type chooses its users by the
    table of names".
  - [x] The test of the code on this machine: the fixture test passes, 11 checks.
  - Decisions of the work:
    - The table keeps the names of the modules of the repository, and of the functions of
      Julia that read the code itself (`NAME_TABLE_READERS`): the docstring functions of
      `Base.Docs`, `methods`, `hasmethod`, `which`, `applicable`, `Base.visit`, and `names`.
      A unit that uses one of them is a reader of that kind.
    - With a table, a changed docstring chooses each part that executed a reader of
      docstrings, in place of the rule of step 3. A method that came or went chooses the
      readers of method tables that use a name of that function, or `Base.visit`. A changed
      `export` line or module chooses the readers of `names`.
    - A changed `export` or `import` line chooses by the names that differ between the old
      and the new lines of the file, so one new name in a long list chooses only its users.
      A name that the table does not define, such as a whole module in `using X`, goes by the
      folders.
    - A new type or constant chooses no part: no unit of the tested commit uses its name.
      This is a guess too. It misses a new name that hides an imported one in its module.
    - A module is no row of the table: its units are.
- [ ] 5. **The check of the selection on GitHub (P14).** **Done when:** the folder of the tested
  commit of a push holds the check file, and a test push that changes a type gives a check with
  the selected parts and the list of misses.
  - [x] The code (commit of this line). The runner has `--list PATH`: it writes the chosen parts
    and runs none. Each job of `TestedCommit.yml` clones the repository of tested commits over
    https, writes its chosen parts before the run of all parts, and keeps them with its name.
    `tool/make-tested-commit.jl` finds the tested commit before this one among the first
    parents of its parent, and writes `check.tsv` (`compute_selection_check`,
    `write_selection_check!`).
  - [x] The test of the code on this machine: the check and `--list`.
  - [ ] The run on GitHub.
  - Decisions of the work:
    - The jobs and the last job check out the whole history, so the runner walks to the
      tested commit before.
    - A job whose choice failed is `unchecked` in the check file, and its parts are left out
      of the check, so they give no false miss.
    - `actionlint` is not on this machine, and its download was refused. So the first run on
      GitHub is the first check of the workflow.
- [ ] 6. **The walks by domain (P13).** Take the walks from the record of step 1 that take the
  most time. **Done when:** a change of one line of the JSON domain selects no group of another
  domain of these walks, and each walk gives the same counts as before.
  - [x] The code (commit of this line). The record of step 1 is not there yet, so the walks
    come from the local records and the map of 2026-11-21: the parts that take the most time
    and that execute the most lines. `make_example_walk_parts` splits `test_printers`,
    `test_text_runs_hold_no_break`, `test_text_blocks_hold_only_lines`, `test_readers`,
    `test_repls`, `test_position_navigations`, `test_tree_navigations`, `test_mouse_clicks` and
    `test_domain_examples` into one part for each domain of the examples, such as
    `test_printers(json)`. `make_catalog_walk_parts` splits `test_catalog` and
    `test_natural_renders_every_atom` into one part for each domain of the atomic documents.
    The regexes of the integration jobs of `CI.yml` and `TestedCommit.yml` accept the domain
    after a name, so each part stays in its job.
  - [x] The run that shows the same counts. The run of all parts on the branch on 2026-12-01
    (1307 parts, each `done`) gives each split walk the counts of the record of
    `d9987e424af2`, the newest full record of an ancestor: `test_printers` 1128911 passes,
    `test_readers` 32660, `test_repls` 31833 and 369 broken, `test_position_navigations` 9410
    and 13 broken, `test_tree_navigations` 96, `test_domain_examples` 1243342. `test_catalog`
    has 845972 passes, 9 more, and the same 2527 broken: it checks only for each example, so
    the 9 come from the 13 newer commits of `main`, which changed the menus of the widgets.
    `test_natural_renders_every_atom` has 126 passes, 2 for each of its 63 parts.
  - [ ] The choice for a change of the JSON domain. It needs a map that holds the new parts:
    the map of the first tested commit. Then `tool/run-tests.jl --list` for a change of one line
    in `source/domain/json` shows the parts.
  - The run of all parts found 3 parts that did not pass:
    - `test_background_work`: a fault of the branch, fixed by the name `SourceUnit` (step 3).
    - `test_application` ("a press on the bar of an agent starts it…", `ApplicationTest.jl:1037`)
      and `test_history_sweep` (the widget example answers a move of the pointer over the bar
      with an open of a menu, which counts as an undo step): faults of `main`. The CI run of
      `main` at `d770567e2` fails with the same fault of `test_application`; the job of
      `test_history_sweep` was cancelled there. `5d03809e0` makes the bar answer a move. This
      branch changes no code of the widgets and neither test. The branch can land only after
      `main` is green again.
  - Decisions of the work:
    - The domain of an example is the word before the first `_` of its name. The parts come
      from the list of the examples when the suite loads, so a new example or a new domain gets
      a part with no change of the suite.
    - `test_natural_renders_every_atom` takes `domain`, and its list of known faults narrows to
      the same domain. Its two checks then run once for each domain, so its count of passes
      grows from 2 to 2 for each domain. The other walks test only inside their loop, so their
      counts stay.
    - `test_history_sweep` is one scenario of the application window and walks no examples,
      and `test_file_workloads` walks the file types of the workloads, not domains. Both stay
      one part.
- [ ] 7. **The land rule of projectured-julia (O4, P15).** Change "The cycle of a change" and
  "Main is green" in `CLAUDE.md` and the testing guide: before a land, a run with no option at
  both levels, and the load of every package; after the push, the run of GitHub for the tested
  commit is the run of all parts. **Done when:** the condition of P15 holds, the texts say it,
  and one land used the new rule.
- [ ] 8. **omnet-julia (O1, O3, O6, P16).** Measure the peak of each part with the line count on,
  on this machine. Then write its `TestedCommit.yml` on the 4-core larger runner, make the clone
  of its repository of tested commits, and change its `CLAUDE.md` in the same way. **Done
  when:** a push to `main` of omnet-julia gives a tested commit whose folder names the commits
  of both repositories, a land of projectured-julia selects the parts of omnet-julia from it,
  and the condition of P15 holds for omnet-julia.
  - Rights, checked 2026-12-01: members of `omnetpp` can make a private repository, and its
    maker can add its deploy key. The secret `TESTED_COMMITS_DEPLOY_KEY` of
    `omnetpp/omnetpp-julia` needs an admin of that repository, and `levy` is not one.
  - Before the owner makes `omnetpp/omnetpp-julia-tested-commits`, the land command in the
    `CLAUDE.md` of omnet-julia gets `--all`. Its runner is the runner of projectured-julia, and
    `julia-worktree run` clones the new repository, so with no `--all` its land would choose
    parts by the folders before any tested commit of omnet-julia exists. Checked on
    2026-12-01: omnet-julia calls none of the functions of the runner that this plan changes
    or removes, and it makes each `TestPart` with keywords.

### 5.1 The review of steps 1 to 6

A review agent read the diff of steps 1 to 6 on 2026-12-01 and found nine faults. Each one
holds, and each fix has a test where a test can show it:

- [x] Two new docstrings stood between an old docstring and its function, so `ProjecturedTest`
  did not load. The new helpers now come before the docstring of the old ones.
- [x] A part that a closure runs, such as `test_mouse_clicks(json)`, belonged to the file of the
  closure. Now it belongs to the file of the test function that the closure holds.
- [x] An insertion before line 1 made a file new. Now a file is new when its old side in the
  diff is `/dev/null`.
- [x] A constant or a statement with no method took the module of the first method of its
  file. Now each source unit knows its scope, the modules around it in the file, and takes the
  module of the methods of the same scope. A unit with no such module gives no names, so a
  change of it goes by the folders.
- [x] The workers of the fixtures of `test_supervised_runs` wrote their parts into the coverage
  of the job that runs it. Now the part clears `PROJECTURED_TEST_COVERAGE` for them.
- [x] `function f end` got no name. Now it chooses the parts of `f`. The old parser of the
  definitions in `CoverageMap.jl` is gone; `parts_of_name` reads the source units.
- [x] The dates of the tested commits sorted as texts with offsets. Now the date is in UTC.
- [x] A run with `--coverage` outside git wrote a table of every loaded file. Now it writes
  none.
- [ ] A test job reads the repository of tested commits over https with no key, so for a
  private repository the check sees no choice. Step 8 gives the jobs of omnet-julia the key.

## 6. What only the owner can do

- Make the two repositories of tested commits (P4), with a deploy key that `TestedCommit.yml` of
  each repository can push with.
  - 2026-12-01: `omnetpp/omnetpp-julia-tested-commits` is made, with its deploy key with write
    access and the secret in `omnetpp/omnetpp-julia`, and it clones on this machine.
    `projectured/projectured-julia-tested-commits` is made too, by the account `projectured`,
    with its deploy key with write access and the secret in `projectured/projectured-julia`
    (09:36 UTC), and it clones on this machine. A first try made the repository under the
    active `gh` account `levy`: `gh repo create OWNER/NAME` with a user `OWNER` that is not the
    active account makes the repository under the active account. Only the owner can delete
    `levy/projectured-julia-tested-commits`.
- Add the 4-core larger Linux runner to the organization `omnetpp`, and set a limit for the cost
  (O6). Only an owner of the organization can do this, and the account that this machine uses is
  a member. The usage of this month and the limit of today are also visible only to an owner.
- Approve each push of a branch that holds a workflow, and each land.

## 7. Rules of the work

- Every Julia process on this machine runs with `bounded-run`, in `julia-worktree run`, so no
  part reaches a model.
- A session does not land and does not push without the word of the owner.
- A time from a record is no measurement for a report. The count of selected parts and the list
  of misses do not depend on the load of the machine.

## 8. Not in this plan

- Data of a commit that this machine derives from the tested commit before it.
- Line counters in the images of the packages, which is a change of Julia.
- A runner of our own for GitHub.
- One part for each single example.
- The compile time of the parts, which is the plan `the-tests-start-from-a-compiled-image`.
