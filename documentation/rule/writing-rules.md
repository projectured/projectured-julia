# Writing

> **Kind:** rule · **For:** developer · **Status:** current · **Stands on:** [code-quality-rules.md](code-quality-rules.md)

How every document of this repository is written: plain technical English, no
marketing, no personification, and the present state only. It applies to each
file under `documentation/`, to the Markdown files at the root, and to
docstrings. `test_documentation()` checks the part of it that a program can
check.

## Plain technical English

The rules follow Simplified Technical English (ASD-STE100).

- Use one word for one thing. Do not use a synonym for variety.
- Use the active voice, and name who acts.
- Use simple tenses: the present, the past, the future, the imperative.
- Keep an instruction to 20 words, and a description to 25 words.
- Keep a paragraph to six sentences, with one topic. Put the topic first.
- Write "must" for a requirement, and "can" for a possibility.
- Do not use a contraction, an idiom or a metaphor.
- Give the full form of an abbreviation at its first use.
- Number the steps of a procedure, and put a condition before its instruction.
- Do not put more information between dashes or in parentheses. Write a new
  sentence.

## No slop and no marketing

The reader is an engineer who wants to know what the program does. Do not sell.

**Do not use these words and phrases**: seamless, powerful, robust, elegant,
first-class, out of the box, batteries included, under the hood, it's not X —
it's Y, not bolted on, by construction as a claim, literally, customers, value
proposition.

- Do not use an emoji in a heading or in a list item.
- Use bold for a term where the document defines it, or for the first words of
  a list item. Nothing else.
- Do not group items in threes for rhythm.
- A claim names the code that makes it true, or a measurement that shows it.

## No personification

The subject of a sentence is a person — you, the user, the developer — or a
part of the program that computes, returns, stores or calls something. An
object does not know, want, ask, decide, refuse, offer, promise or tell.

| Do not write | Write |
| --- | --- |
| A domain knows nothing about how it is displayed. | A domain has no reference to a projection. |
| A card folds only from its chevron. | A click on the chevron folds the card. A click elsewhere on the card does not. |
| A flow breaks at the width it is offered. | The flow layout breaks a line at the width that its parent gives it. |
| The reader declines the gesture. | The reader returns `nothing` for the gesture, so the next reader gets it. |
| The assistant is not bolted on. | The tool set is a layer of the kernel. The assistant and an MCP client use it. |

## The present state only

A document says what is. It does not say what was, what moved, or what a
refactor did. History goes into a plan under `plan/done/` and into the commit
message. The same rule holds for a comment and a docstring; see
[code-quality-rules.md](code-quality-rules.md).

## No private name

A document names no repository, product or company of the work that is not
published here. It names the thing by what it is: "the C++ original", "a
downstream program", "a simulation analysis tool". A ported file keeps the
name of the C++ class it came from, because that name carries the algorithm.

A plan, a commit message, a test and an example may keep a private name. The
guard reads none of those, and `private_name_violations` in
`test/projectured/guard/DocumentationGuard.jl` checks every document.

## Honest status

A feature that exists only in a plan is not written in the present tense. State
a limit where a reader looks for the feature, not in a list at the end.

## The header and the summary

Each document starts with three things, in this order:

1. The title, as a level-one heading.
2. The header line: `> **Kind:** <kind> · **Status:** <status> · **Stands on:**
   <link>`. The kinds are `why`, `what`, `decision`, `rule`, `design`,
   `reference` and `procedure`, and [README.md](../README.md) says what each one
   answers.
3. One paragraph of at most three sentences that says what the document
   answers.

The assistant shows that paragraph in its list of guides, so it must read on
its own.

## The docstrings that the editor shows

The editor shows some docstrings to a person who uses it:

- the first paragraph of the docstring of a theme type and of a settings group
  type, at the top of its card in the appearance tab and in the settings tab;
- the docstring of each field of a theme, under the name of the field, and the
  text of each setting after its label, under the label.

Write these for that person. Say what the value changes on the screen or in the
behaviour, in the words of the editor: "The colors and the fonts of a JSON
document: its values, its keys, its brackets and its separators." Name no type,
field, function or macro, and use no code mark. One or two sentences. The text
for a programmer, such as how a projection reads the theme, goes in the
paragraphs after the first one.

## The words of a tooltip

A tooltip is a `TooltipNote`, and each piece of it has one job. Write each piece
for the person who rests the pointer on the part:

1. The title is the name of the part, as the person sees it. It is not a
   sentence. A control of an action takes the label of the action.
2. The keys come from where they are bound: the `shortcut` of the action, a
   constant such as `HELP_GESTURE`, or `collect_command_keys(type, command)` for a
   key of a `@gestures` table. A string never holds a key.
3. The text says what happens, or what the part shows. It does not repeat the
   title. It is one sentence of no more than 20 words, and it ends with a
   period.
4. The facts give what the part does not show: the full path, the count, the
   time, a value with its unit.
5. The hint gives a second gesture, or the reason that a command is off and
   what turns it on.
6. A button with only an icon has a tooltip. A label that says all of it has
   none.

Before: `tooltip = "Go back to the page before (Ctrl+[)."`. After:
`TooltipNote(; title = "Back", keys = collect_command_keys(Navigator, GoToPreviousPageCommand()),
text = "Go to the page before.")`.

When a fact changes often, such as the position of a running task, give the
tooltip as a function with no argument that makes the note: it runs only when
the pointer rests, and the part is not drawn again at each change.

## The name of a guide

The assistant reads the guides by name, and the name comes from the path:
`documentation/guide/x.md` is `guide/x`, and
`documentation/package/<group>/<slice>/x.md` is `<group>/<slice>/x`. A new name or a move
changes `resource://guide/<name>`, so every such string in `source/` and in
`documentation/` must name a guide that exists. `test_documentation()` checks
that.

## Links

A link to another document of this repository is relative, and its target must
exist. A link to a heading must name a heading that is in the target file.
