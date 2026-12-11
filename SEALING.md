# Sealed files — audit state and rules

This file is the authoritative sealing state of the repository: which files
passed the audit below and are locked, and the order in which the rest follow.
The inventory covers the kernel's source folder (`source/kernel/`), in the order
the files load. The files are reviewed and sealed one at a time.

## 🔒 What sealed means — DO NOT MODIFY

**A sealed file MUST NOT be modified by an AI in any way — no edits, no
reformatting, no "while I'm here" cleanups, no incidental changes as part of a
larger task — unless the user gives explicit permission for that specific file
in the current conversation.** This overrides every other instruction, including
a broad task that would otherwise touch a sealed file. If a change you are asked
to make would require editing a sealed file, STOP and tell the user the file is
sealed and ask for explicit permission before proceeding.

## The audit protocol

**Audit a file the moment you introduce it as the next file — before inviting
review and before offering to seal.** An audit has four checks. Report the result
of all four first. Never say "seal as-is", and never ask whether to seal, until
the audit has been reported.

A file is sealed only when it passes the four checks, or when the user accepts a
specific gap explicitly in the conversation. If a violation is found in an
already-sealed file, report it and ask permission before fixing (the seal still
holds until permission is given).

### 1. The architecture check

Check the file against
[documentation/rule/architecture-invariants.md](documentation/rule/architecture-invariants.md).
Give a verdict for each requirement that applies to the file. For each fail, give
the smallest change that fixes it.

### 2. The test check

Every public name that the file defines must have a test that calls it and asserts
what it gives. A public name is a name that the module of the file exports, or a
method that the file adds to a public function of another module, for example a
method of `Base.peek`.

- **Assert the answer.** A test asserts the value that the call gives, the state
  that it changes, or the exception that it throws. A call that only does not
  throw is not a test of the name.
- **Test each promise.** Each case that the docstring of the name promises has a
  test: each branch, each exception that it names, and each edge that it names
  (an empty collection, `nothing`, the first and the last index).
- **Report the coverage.** The audit lists each public name with the test file
  and the line that covers it. Then it lists the gaps.

To find the exported names that no test names, run
`julia tool/survey-interface.jl <ModuleName>`. For a domain, name its module
under `source/domain/`, for example `JsonModule`. A name in the list has no test.
A name that is not in the list can still have a weak test, so read the tests that
name it. The survey reads exports only, so find the tests of the methods by hand.

### 3. The example check

Do this check once for each kernel layer and once for each domain, at the audit
of the last file of the layer or the domain in the audit order.

- **A domain** has examples in its example package, `Projectured<Name>Example`.
  The examples together show each document type and each projection of the
  domain.
  - A person can run each example from the REPL. An example in the `examples`
    registry runs with `run_example("<name>")`, and `print_example("<name>")`
    prints its view as text. An example outside the registry runs with
    `run_example(<name>_example)`, and a comment beside it says why it is outside.
  - Each example has a test. `test_domain_examples()` sweeps `domain_examples`,
    `test_printers()` sweeps `examples`, and an example outside both has a test
    of its own.
- **A kernel layer** has a walkthrough in `ProjecturedKernelExample` if a REPL
  session can show the layer. A walkthrough is a function that runs the lines that
  a person types to try the layer, and prints each line with the value that it
  gives. `print_cell_example()` is the walkthrough of the cell layer. A test
  asserts the full text that the walkthrough prints. If a REPL session can not
  show the layer, the audit gives the reason. For example, the only interface of
  the layer is a seam that a backend fills.

### 4. The guide check

Do this check once for each kernel layer and once for each domain, at the audit
of the last file of the layer or the domain in the audit order.

- **One guide.** Each kernel layer has a guide of its own,
  `documentation/package/kernel/<layer>.md`. A domain has the guide of its slice,
  `documentation/package/domain/<name>/<name>.md`.
- **Coverage.** The guide describes each part of the layer: each fragment of its
  module, and what each public name is for.
- **Usage.** Code examples in the guide show how the parts are meant to be used,
  and the text explains them. An example can be short and leave out what does not
  matter. The examples do not have to use every public name, but together they
  show the main uses of the layer. For a complete session, the guide refers to the
  walkthrough of the layer or to the examples of the domain.

`julia tool/survey-interface.jl <ModuleName>` also lists the exported names that
the guide does not name, or says that the layer has no guide. Read the examples of
the guide yourself: the survey does not judge them.

## List conventions

- `🔒` = sealed, `⬜` = not yet sealed.
- When a file is sealed, flip its `⬜` to `🔒` **in the same commit**. Do not
  remove entries or reorder the list.
- When a file is deleted, its line goes out **in the commit that deletes the
  file**. The rule above keeps the audit order of the files that exist; a line
  for a file that does not exist makes the inventory false.
- The list is the ordered inventory of `source/kernel/`, in the order the files
  are loaded. The include order in `ProjecturedKernel.jl` is the authoritative
  load order.

## Inventory

### `source/kernel/` seal status

- ⬜ `ProjecturedKernel.jl` — module root, the layer diagram. It is the one entry
  that does not live under `source/kernel/`: a package root file belongs to its
  package, at `package/ProjecturedKernel/src/ProjecturedKernel.jl`. Every entry
  below is a path under `source/kernel/`.

The layer *numbers* below live only in this list and in `ProjecturedKernel.jl`'s
include order — the source files state their dependencies, never their index.

- **Layer 1 — immutable** (`immutable/`)
  - ⬜ `immutable/ImmutableModule.jl`
  - ⬜ `immutable/ImmutableTable.jl`
  - ⬜ `immutable/ImmutableList.jl`
  - ⬜ `immutable/ImmutableSet.jl`
- **Layer 2 — fault** (`fault/`)
  - 🔒 `fault/FaultModule.jl`
  - 🔒 `fault/FaultInterface.jl`
  - 🔒 `fault/FaultDefaults.jl`
  - 🔒 `fault/FaultRecord.jl`
  - 🔒 `fault/FaultStore.jl`
  - 🔒 `fault/FaultPolicy.jl`
  - 🔒 `fault/FaultCascade.jl`
  - 🔒 `fault/FaultBarrier.jl`
- **Layer 3 — performance** (`performance/`)
  - 🔒 `performance/PerformanceModule.jl`
  - 🔒 `performance/PerformanceCounter.jl`
  - 🔒 `performance/FrameMeasurement.jl`
- **Layer 4 — cell** (`cell/`)
  - 🔒 `cell/CellModule.jl`
  - ⬜ `cell/CellInterface.jl`
  - 🔒 `cell/CellComputation.jl`
  - ⬜ `cell/ReactiveCell.jl`
  - ⬜ `cell/CellWriterCheck.jl`
  - 🔒 `cell/CellFaultScope.jl`
  - 🔒 `cell/MutableCell.jl`
  - 🔒 `cell/ImmutableCell.jl`
  - 🔒 `cell/UntrackedCell.jl`
  - 🔒 `cell/CellDefaults.jl`
- **Layer 5 — struct** (`struct/`)
  - 🔒 `struct/CellStructModule.jl`
  - 🔒 `struct/CellStructPlan.jl`
  - 🔒 `struct/CellStruct.jl`
- **Layer 6 — clock** (`clock/`)
  - 🔒 `clock/ClockModule.jl`
  - 🔒 `clock/Clock.jl`
- **Layer 7 — event** (`event/`)
  - ⬜ `event/EventModule.jl`
  - ⬜ `event/EventInterface.jl`
  - ⬜ `event/ModifierKeys.jl`
  - ⬜ `event/KeyboardEvent.jl`
  - ⬜ `event/MouseEvent.jl`
  - ⬜ `event/WindowEvent.jl`
  - ⬜ `event/TimerEvent.jl`
  - ⬜ `event/DisplayEvent.jl`
  - ⬜ `event/SystemEvent.jl`
  - ⬜ `event/WindowInput.jl`
  - ⬜ `event/EventDefaults.jl`
- **Layer 8 — device** (`device/`)
  - ⬜ `device/DeviceModule.jl`
  - ⬜ `device/DeviceInterface.jl`
  - ⬜ `device/Keyboard.jl`
  - ⬜ `device/Mouse.jl`
  - ⬜ `device/Display.jl`
- **Layer 9 — gesture** (`gesture/`)
  - ⬜ `gesture/GestureModule.jl`
  - ⬜ `gesture/GestureInterface.jl`
  - ⬜ `gesture/MouseGesture.jl`
  - ⬜ `gesture/KeyboardGesture.jl`
  - ⬜ `gesture/GesturePattern.jl`
  - ⬜ `gesture/GestureRecognition.jl`
  - ⬜ `gesture/ClickRecognition.jl`
  - ⬜ `gesture/ChordRecognition.jl`
  - ⬜ `gesture/DwellRecognition.jl`
- **Layer 10 — backend** (`backend/`)
  - ⬜ `backend/BackendModule.jl`
  - ⬜ `backend/BackendInterface.jl`
  - ⬜ `backend/HeldFrameState.jl`
  - ⬜ `backend/BackendDefaults.jl`
- **Layer 11 — document** (`document/`)
  - ⬜ `document/DocumentModule.jl`
  - ⬜ `document/DocumentInterface.jl`
  - ⬜ `document/DocumentDefaults.jl`
  - ⬜ `document/DocumentCopy.jl`
  - ⬜ `document/DocumentSync.jl`
  - ⬜ `document/DeclaredType.jl`
  - ⬜ `document/DocumentMacro.jl`
  - ⬜ `document/SelectionDocument.jl`
  - ⬜ `document/DocumentWalk.jl`
  - ⬜ `document/ForwardProtocol.jl`
  - ⬜ `document/StandardLibrary.jl`
- **Layer 12 — reference** (`reference/`)
  - ⬜ `reference/ReferenceModule.jl`
  - ⬜ `reference/ReferenceInterface.jl`
  - ⬜ `reference/ReferenceStep.jl`
  - ⬜ `reference/ReferencePath.jl`
  - ⬜ `reference/ReferenceEvaluation.jl`
  - ⬜ `reference/ReferenceSearch.jl`
  - ⬜ `reference/ReferenceSyntax.jl`
  - ⬜ `reference/ReferenceGlob.jl`
  - ⬜ `reference/ReferenceCase.jl`
  - ⬜ `reference/ReferenceRules.jl`
  - ⬜ `reference/ReferencePair.jl`
  - ⬜ `reference/ReferencePatternString.jl`
  - ⬜ `reference/ReferenceBuilder.jl`
  - ⬜ `reference/ReferencedDocument.jl`
- **Layer 13 — selection** (`selection/`)
  - ⬜ `selection/SelectionModule.jl`
  - ⬜ `selection/SelectionInterface.jl`
  - ⬜ `selection/SelectionDefaults.jl`
- **Layer 14 — operation** (`operation/`)
  - ⬜ `operation/OperationModule.jl`
  - ⬜ `operation/OperationInterface.jl`
  - ⬜ `operation/OperationDefaults.jl`
  - ⬜ `operation/Operations.jl`
  - ⬜ `operation/PathChain.jl`
  - ⬜ `operation/Rerooting.jl`
  - ⬜ `operation/Inversion.jl`
  - ⬜ `operation/Description.jl`
- **Layer 15 — intent** (`intent/`)
  - ⬜ `intent/IntentModule.jl`
  - ⬜ `intent/Intent.jl`
- **Layer 16 — binding** (`binding/`)
  - ⬜ `binding/GestureBindingModule.jl`
  - ⬜ `binding/GestureBindingInterface.jl`
  - ⬜ `binding/GestureBinding.jl`
  - ⬜ `binding/Gestures.jl`
- **Layer 17 — iomap** (`iomap/`)
  - ⬜ `iomap/IoMapModule.jl`
  - ⬜ `iomap/IoMapInterface.jl`
  - ⬜ `iomap/IoMapDefaults.jl`
  - ⬜ `iomap/IoMapReconcile.jl`
- **Layer 18 — projection** (`projection/`)
  - ⬜ `projection/ProjectionModule.jl`
  - ⬜ `projection/PrinterContext.jl`
  - ⬜ `projection/ProjectionReferenceStep.jl`
  - ⬜ `projection/ProjectionInterface.jl`
  - ⬜ `projection/ProjectionDefaults.jl`
  - ⬜ `projection/OutputPaths.jl`
  - ⬜ `projection/ProjectionMacro.jl`
  - ⬜ `projection/ProjectionGestureBindings.jl`
  - ⬜ `projection/ProjectionTemplate.jl`
  - ⬜ `projection/ProvisionalOutput.jl`
- **Layer 19 — tool** (`tool/`)
  - ⬜ `tool/ToolModule.jl`
  - ⬜ `tool/Tool.jl`
  - ⬜ `tool/ToolSet.jl`
  - ⬜ `tool/CodeUnit.jl`
  - ⬜ `tool/BackgroundWork.jl`
  - ⬜ `tool/CodeExecution.jl`
  - ⬜ `tool/SearchQuery.jl`
  - ⬜ `tool/Documentation.jl`
  - ⬜ `tool/DocstringSummary.jl`
  - ⬜ `tool/MeaningSearch.jl`
  - ⬜ `tool/RelevanceSearch.jl`
  - ⬜ `tool/AssistantMark.jl`
  - ⬜ `tool/DefaultTools.jl`
- **Layer 20 — llm** (`llm/`)
  - ⬜ `llm/LlmModule.jl`
  - ⬜ `llm/LlmInterface.jl`
  - ⬜ `llm/LlmDefaults.jl`
  - ⬜ `llm/Llm.jl`
  - ⬜ `llm/LlmMessage.jl`
  - ⬜ `llm/LlmEvent.jl`
- **Layer 21 — agent** (`agent/`)
  - ⬜ `agent/AgentModule.jl`
  - ⬜ `agent/AgentInterface.jl`
  - ⬜ `agent/AgentDefaults.jl`
  - ⬜ `agent/EditorCallTimeoutException.jl`
  - ⬜ `agent/Agent.jl`
  - ⬜ `agent/AgentLoop.jl`
  - ⬜ `agent/AgentConnectionInterface.jl`
  - ⬜ `agent/AgentConnectionDefaults.jl`
  - ⬜ `agent/AgentConnectionEvent.jl`
- **Layer 22 — feed** (`feed/`)
  - ⬜ `feed/FeedModule.jl`
  - ⬜ `feed/FeedInterface.jl`
  - ⬜ `feed/FeedDefaults.jl`
- **Layer 23 — editor** (`editor/`)
  - ⬜ `editor/EditorModule.jl`
  - ⬜ `editor/BackgroundCellState.jl`
  - ⬜ `editor/Editor.jl`
  - ⬜ `editor/Inbox.jl`
  - ⬜ `editor/Feeds.jl`
  - ⬜ `editor/ReadEvaluatePrint.jl`
  - ⬜ `editor/DocumentEdits.jl`
  - ⬜ `editor/SafeMode.jl`
  - ⬜ `editor/FaultBarriers.jl`
  - ⬜ `editor/HeldFrames.jl`
  - ⬜ `editor/BackgroundCells.jl`
  - ⬜ `editor/EditorLoop.jl`
  - ⬜ `editor/BackendChoice.jl`
  - ⬜ `editor/EditorBuild.jl`
- **Layer 24 — playback** (`playback/`)
  - ⬜ `playback/PlaybackModule.jl`
  - ⬜ `playback/Playback.jl`
