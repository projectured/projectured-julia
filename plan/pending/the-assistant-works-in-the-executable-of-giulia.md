# The assistant works in the executable of Giulia

> **Status (2026-12-29):** approved by the owner on this day, with the start of step 1. The measure of step 1 is done, and the end of section 3 has its result. Section 4 says which decision comes from the owner and which one is a proposal of the assistant, which the owner approved with the plan.

## 1. The problem

`projectured` runs as an executable of Giulia. Its Assistant tab opens, but it cannot connect to a model, so a person cannot use it.

**The goal:** a person writes a message in the Assistant tab of the executable, and an agent such as Claude Code answers there. Later, the agent also works with the documents of the window.

## 2. How the assistant works

```
   the window (one process)                              the agent (a process of its own)
   ┌─────────────────────────────┐   standard input      ┌──────────────────────────┐
   │ the Assistant tab           │ ────────────────────► │ for example              │
   │   the ACP adapter           │ ◄──────────────────── │ claude-code-acp          │──► the model
   │                             │   standard output     │                          │
   │ the tool server             │ ◄──────────────────── │                          │
   │   search, guides, code      │   HTTP at 127.0.0.1   └──────────────────────────┘
   └─────────────────────────────┘
```

- **The chat** is the upper connection. It speaks the Agent Client Protocol (ACP), one line of JSON for each message. It needs no network. `--agent-command=COMMAND` names the agent, and
  [AcpConnection.jl](../../source/adapter/acp/AcpConnection.jl) starts it.
- **The tools** are the lower connection. With them, the agent finds the functions of the editor, reads its guides, and runs code in the window. It speaks the Model Context Protocol (MCP).
  A session of the agent also works without this connection.

In Julia, an empty command starts an agent inside the process of the editor, the package ClaudeCodeACP. It gives the same chat, but it is not necessary for it.

## 3. What is missing

| Part | Lines of Julia | Which step needs it | State in Giulia |
|---|---:|---|---|
| start of a program, its input and its output | | 1 | done |
| tasks, locks and channels | | 1 | done, on one thread |
| read and write JSON: the package JSON, with StructUtils below it | 3,200 and 2,400 | 1 | Giulia takes 363 of 498 methods; the others are the reader and the writer |
| the client side of ACP: the package AgentClientProtocol | 900, and 11,000 of generated types | 1 | Giulia takes 1,066 of 1,071 methods |
| the ACP adapter, `source/adapter/acp` | 1,800 | 1 | Giulia takes 121 of 124 methods |
| the agent inside the editor: the package ClaudeCodeACP | 3,800 | none | stays out |
| network connections at 127.0.0.1 | | 2 | part 4 of step 4 of [the plan for tasks, files and processes](https://github.com/projectured/giulia/blob/main/plan/pending/a-program-has-tasks-files-and-processes.md), in work since 2026-12-29 |
| an HTTP server and MCP: the packages HTTP and ModelContextProtocol | 8,700 and 4,500 | 2 | not measured; the converter takes them, as section 4 says |
| the MCP adapter, `source/adapter/mcp` | 600 | 2 | 5 of its 24 methods could run in the same older count |
| the names and the docstrings of the modules, types and functions | | 2 and 3 | done: a table of 3.4 MB in the program, `ToolNames.jl` of the converter |
| code that comes while the program runs | | 4 | [a program runs new code in its own process](https://github.com/projectured/giulia/blob/main/plan/pending/a-program-runs-new-code-in-its-own-process.md), step 1 in work |

The documents of the conversation and the view of the tab are already in the program.

### The measure of step 1

**The protocol and the adapter are almost ready. The open work is in the package JSON.** Measured on 2026-12-29 with the converter 8f0175e70 and Giulia abf590486.

- **Taken:** the converter wrote a text for the method, and the checker of Giulia took it.
- **Called:** the method ran in the tests of the adapter, against the fake agent and a small child process. All 367 checks passed in Julia. No real agent started, so the case of the agent inside the editor did not run.
- **Reached:** a search by names from the 18 functions that the editor calls for an agent finds the method. This is an upper limit.

| | methods | taken | called | called and taken | reached | reached and taken |
|---|---:|---:|---:|---:|---:|---:|
| the ACP adapter | 124 | 121 | 123 | 121 | 123 | 120 |
| AgentClientProtocol, the connection | 96 | 91 | 64 | 59 | 93 | 88 |
| AgentClientProtocol, the generated types | 975 | 975 | 106 | 106 | 684 | 684 |
| JSON | 289 | 217 | 90 | 67 | 268 | 205 |
| StructUtils, which JSON uses | 209 | 146 | 33 | 23 | 180 | 126 |

**The generated types** are 264 types. The search reaches 204 of them. The tests called methods of 46 names, and Giulia takes each method. The build of the program shows how large they are.

**The open methods of the adapter and the protocol:**

| Method | Cause | What we do |
|---|---|---|
| `start_agent_connection!` | `pkgversion(@__MODULE__)` | a rule gives the version as a text |
| `_open_builtin_agent`, `_make_agent_invocation` | the package ClaudeCodeACP is not in the program | decision 4: the empty command starts a program from the `PATH` |
| `convert_from_json` and `_convert_member_to_json` for `Union{Nothing,T}`, and `convert_from_json` for each other type | a type parameter that a call can leave without a type, and a question for `Union` | a rule for each |
| `read_json` | a keyword of `JSON.parse` | the work on JSON in section 4 gives this form |
| `_is_request_served` | the question `which` for a method | a question for a method, as the converter has for other functions |

**The constants:** 20 tables of the protocol say which type a text names. They never change, so they need a rule that says so, and the start computes none of them.

**The causes in JSON and StructUtils,** by the number of reached methods without a text: types such as `BigInt`, `Enum`, `Colon` and those of `Dates` (58), functions such as `pointer` and those of the package Parsers (42), `@goto` and `@label` (6), and others. Giulia did not take 21 more methods that have a text.
33 of the 123 called methods do not go through, and both directions need some of them. The reader works on addresses in the memory and uses Parsers for each number that is not an integer.

**"Taken" is not a complete check.** Giulia found no error in these methods, but it can not judge a method that uses a definition with an error. Section 4 gives the complete check for JSON and StructUtils. The same check gave one more open method of the protocol: `wait_for_answer` makes a value from a type that only the run knows. It needs a rule. The adapter did not get this check yet: 25 of its 121 taken methods are not judged.

**The tests** use two things that Giulia does not have: `Base.BufferStream` for the fake agent inside the process, and JSON3 for its messages. The child process of the tests is a line of Julia, so the test in Giulia needs a small program of its own.

## 4. The decisions

| | Decision | Source |
|---|---|---|
| 1 | The plan has the five steps of section 5, in this order. | the owner, 2026-12-29 |
| 2 | The agent is a separate process that speaks ACP. The first agent is the ACP agent for Claude Code. | the owner, 2026-12-29 |
| 3 | The code that the assistant writes is Giulia. | the owner, 2026-12-26 |
| 4 | An empty command starts `claude-code-acp` from the `PATH`, because the program has no agent inside. When this program is not there, the tab says how a person installs it, and where the command stands in the Settings tab. | proposal of the assistant |
| 5 | The folder for a person does not hold an agent. Its README says how to install one. | proposal of the assistant |
| 6 | JSON and AgentClientProtocol go through the converter, so other programs can use these rules later. The rules stand in `tool/converter/library/`, one file for each package. | the owner for JSON, 2026-12-29: "I approve", after "It's better to be able to convert more packages on the long term" |
| 7 | The source of the editor does not change for a gap of Giulia. | the owner, 2026-12-27 |
| 8 | No test reaches a model. The tests talk to the agent of the test suite, [FakeAcpAgent.jl](../../test/adapter/acp/FakeAcpAgent.jl). A person tries the real agent. | the rule of the tests |
| 9 | The tool server listens only at 127.0.0.1 on a free port, and it answers only a request with its secret, as in Julia. | as in Julia |
| 10 | The tools ask for a docstring as in Julia, through the same functions. In Julia, the answer comes from the tables of `Base.Docs`. An executable of Giulia has no such tables, so the converter reads them one time, when it makes the program, and puts the texts into the program. There is no separate file. | the owner asked for this on 2026-12-29; the converter does it already |

### JSON goes through the converter

The owner chose this way on 2026-12-29. The tests of the adapter called 123 methods of JSON and StructUtils. Giulia took 67 of them after a complete check. It could not judge 23, because they use a definition that is not there. 33 are open. The work has a fixed limit: these 33 methods, and the six gaps below. 31 methods are in these five groups, and the other 2 are in the table of the six gaps.

| What is missing | Methods | What we do |
|---|---:|---|
| functions of the library such as `keytype`, `valtype`, `ndims`, `isone`, `prod`, `oftype` and `unsigned`; questions about types such as `nonmissingtype` and `issingletontype`; small forms | 14 | Most of the functions go into the library of Giulia, with the results of Julia. A form gets a general rule of the converter, or a repair in the checker of Giulia. |
| `@goto invalid`, a jump to one last call that always throws an exception | 5 | a general rule: the call stands at the place of the jump |
| an address into the memory of a text: `pointer(text)`, and the type `PtrString` that holds it | 3 | a rule for this package: `PtrString` holds the text, a place and a length, and it has the same functions |
| numbers: the package Parsers reads those with a decimal point, internal functions of Julia print them, and the struct `NumberResult` holds each number | 6 | a rule for this package: the functions of Giulia read and print them |
| two methods for dates and one for a macro | 3 | nothing, because no message uses them |

- **A number that is too large** for `Int64` or `Float64` throws an exception that names the number. Julia gives a `BigInt` or a `BigFloat`, and Giulia does not have them.
- **An array with more than one dimension** is no part of this work. A message has only lists.
- **The limit holds.** If the work finds a gap that is in neither table, the session stops and asks the owner.
- **The small functions come first,** because other packages need them too. The gaps of the 33 methods also occur in 331 of the 1,621 methods of DataFrames.jl and the packages below it that have no text for Giulia. For 139 of them there is no other gap.
- **A method that Giulia takes can still give a wrong result.** So the tests of the package JSON run in Giulia, as far as they use only these methods. The plan names each test that cannot run, with its cause.
- **The source of the editor and of AgentClientProtocol does not change,** and the dependencies in Julia stay as they are.

**The check of the groups, on 2026-12-29.** A copy of JSON and StructUtils got a form without the known gaps. The adapter ran with the copy in Julia: all 367 checks passed, and 182 lines of results for texts and values were the same as with the original package. Then the converter and Giulia checked the copy, and each method that Giulia did not take got a body that only stops. So no gap hides behind another one.

- Giulia took 105 of the 117 methods of the copy that the tests called. All 23 methods without a judgement are among them.
- 4 of the 12 others are for dates and for a macro, and no message uses them.
- The last 8 need small things: `repeat` and `sizeof` for one more type, a local variable with a type (3), the name `parse`, a type as the value of a keyword, and `Enum`.
- The table had the wrong group for some methods, and its rows are correct now. The numbers have 6 methods: `isint`, `isfloat`, `parsefloat64`, `parsenumber`, `_number` and a method of `lift`. Two methods of the writer, `json!` and the call of `WriteClosure`, belong to no group.

**Six gaps are not in the table above.** The 33 methods and the messages for their errors need them. **The owner approved them on 2026-12-29,** with the proposals of the last column, and the limit grew by exactly these six.

| | What is missing | Where | Proposal |
|---|---|---|---|
| 1 | Code outside of a function that asks for the version of Julia, and defines a function in one of two forms | `_in!`, `mem`, `_tostr`, `stringvec` | a general rule: the converter takes the form that Julia uses |
| 2 | An address of a counter: the writer keeps `Ptr{Int}` to a `Ref` | `json!`, `WriteClosure` | a rule for this package: the writer keeps the `Ref` |
| 3 | A number type that the package makes itself, with `primitive type` | `JSONTypes.T` | a rule for this package: a struct with one byte |
| 4 | A function that makes its code from the types, with `@generated` | `_typename`, for the messages of errors | a rule for this package: the text of the type |
| 5 | A struct whose fields stay without a value, with `BigInt` and `BigFloat` | `NumberResult` | a part of the rule for the numbers |
| 6 | Four lists and tables that never change, and one question for the version of Parsers | `JSONTypes.names`, `NEEDESCAPE`, `ESCAPECHARS`, `ESCAPELENS`, `SCANFLOATTAIL` | the rules say that they never change; the rule for the numbers replaces the question |

**The state of the work.** Each part is on a branch, and nothing is on `main`.

- [x] **The functions of the library of Giulia:** `keytype`, `valtype`, `ndims`, `isone`, `prod`, `oftype`, `unsigned`, and `sizeof` of a type and of a list of numbers. A test compares each one with stock Julia.
- [x] **The general rules of the converter.** Any program can use them:
  - A definition that depends on the version of Julia: the converter takes the form that Julia uses.
  - `@goto` to a last call that always throws: the call stands at the place of the jump.
  - A local variable with a written type, such as `size::Int = 3`.
  - A replacement names the types, the constants and the functions of the program as Julia does.
  - A value of an `@enum` has the text of its name. Before, the text was `State(1)`, also in the editor. The messages of JSON showed this fault.
- [x] **The rules for the packages** are in the folder `tool/converter/library/`, with one file for each package. A person wrote 50 definitions: 41 for JSON, 8 for StructUtils and 1 for AgentClientProtocol.
- [x] **The check of the methods.** Giulia takes all methods of JSON and StructUtils that the tests of the adapter called, without the two for dates and the one for a macro. Of AgentClientProtocol, four methods are open: `convert_from_json` for a union and for a type, `_convert_member_to_json`, and `_is_request_served`. They are part of the build of the chat.
- [x] **The function `wait_for_answer`** needs one rule for this one method. It has the same result as in Julia.
- [x] **`resize!` to a larger length.** The writer makes its buffer longer with it when a text is longer than the first buffer. This gap was in neither table, so the work stopped there. **The owner approved it on 2026-12-29:** a list of numbers becomes longer, and each new place has the value 0. Julia gives any bits there.

**The tests of the package JSON in Giulia.** The five test files become 343 small tests. 166 of them pass in both languages, and 177 do not. No failed test uses a feature that the program needs. A name such as `parse` 291 is line 291 of the test file `parse.jl` of the package.

| Tests | Cause | Names of the tests |
|---|---|---|
| 60 | a struct or a named tuple as a value of JSON | `parse`: 291, 765, 801, 803, 848, 849, 864, 922, 924, 925, 926, 928, 929, 930, 931, 932, 933, 934, 935, 950; `escaped_keys`: 55, 117, 124, 167; `json`: 261, 310, 311, 312, 313, 369, 370, 371, 373, 374, 375, 378, 379, 381, 382, 385, 386, 388, 389, 404, 405, 406, 407, 408, 409, 412, 420, 421, 422, 423, 426, 434, 435, 436, 744, 750 |
| 39 | the type `Object` of the package | `object`: 6, 23, 49, 68, 80, 90, 102, 113, 135, 149, 152, 155, 164, 252, 297, 364, 377, 388, 397, 406, 412; `parse`: 277, 286, 294, 297, 496, 509, 520, 940, 945, 954; `escaped_keys`: 98, 103; `json`: 545, 651, 441, 699, 733, 735 |
| 25 | a number of another type: `BigInt`, `BigFloat`, `Int128`, `UInt128`, `Float16`, `Rational` | `lazy`: 148; `parse`: 541, 542, 568, 581, 584, 586, 590, 600, 601, 602, 603, 606, 607, 610, 611, 614, 615, 771, 792, 312, 469, 869; `json`: 48, 308 |
| 15 | a value of the type `LazyValue` as an argument of `parse`, and its functions | `lazy`: 38, 86, 180, 71; `parse`: 260, 262, 264, 266, 267, 270, 271, 273, 274, 292, 487 |
| 10 | a list with more than one dimension | `parse`: 787, 788, 790, 807, 812, 817, 822, 827, 831, 840 |
| 10 | a dictionary with other types than `Dict{String,Any}` | `parse`: 855, 857, 858, 859, 860, 861, 862, 490; `escaped_keys`: 99, 100 |
| 8 | a date or a version | `lazy`: 42, 55; `parse`: 775, 779, 780, 781, 782; `json`: 283 |
| 2 | fails in Julia too, because the tests stand in a module of their own | `json`: 126, 267 |
| 2 | another `float_style` | `json`: 315, 316 |
| 2 | the function `parse!`, which fills a value that exists | `parse`: 643, 796 |
| 2 | the error of a macro as a value, `LoadError` | `json`: 392, 393 |
| 1 | the value `missing` | `parse`: 785 |
| 1 | the test itself writes a file with `mktemp`, and the converter does not read this form | `lazy`: 27 |

**A test with many texts.** The editor reads and writes JSON only as `Dict{String,Any}`, lists, texts, numbers, `true`, `false` and `nothing`. So one more test takes each text of the five test files in this form. It reads the text, writes the value, and compares both results with stock Julia. All results are equal. The test leaves out three kinds of texts, where the two readers differ and the program does not depend on it: a number that Julia rounds as a `BigFloat`, a list so deep that Julia has no room for it, and a decimal number with an `f` after it, such as `1.5f3`.

**What the converter does itself, and what a person writes.** 49 definitions get their text by hand, in the rules for the two packages. The two packages have 498 methods. When a new version of a package changes one of these definitions, the converter reports it.

**Rejected:**

- **A rule that replaces the three calls of AgentClientProtocol** with a small reader and writer. It is less work before the chat runs, but no other package gets anything from it.
- **A small package of our own** for the text of JSON, which the JSON domain, the adapters and AgentClientProtocol use. It takes JSON out of the dependencies of several packages in Julia. But it is one more public package, and each program that uses JSON needs a change.

### The build of the chat

**The open methods of the protocol and the adapter** now have these forms. The first five are general rules of the converter, so other programs get them too.

| What was missing | What the program has now |
|---|---|
| `convert_from_json(::Type{Union{Nothing,T}}, value)`: Giulia does not take a union apart | the converter adds one method for each union that the package names |
| `convert_from_json(::Type{T}, value) where {T<:ProtocolObject} = T(value)`, when only the run knows `T` | the converter adds one method for each struct below the limit, about 240 for this package |
| `for message in channel`, `Base.BufferStream()`, and `merge` of a `Dict{String,Any}` with a `Dict{String,Int}` | functions in the support code of the converter |
| `string(something(pkgversion(...), v"0.0.0"))` | the version that the package had at the conversion |
| two types with one name, such as `Position` of the editor and of the protocol | the type of the program keeps its name, and that of the package gets an ending |
| `_is_request_served`: the question `which` for a method | a replacement with the list of the request types that the editor answers |
| `_open_builtin_agent` and `_make_agent_invocation` | replacements, as decision 4 says |
| `send_fake_message` and `_read_fake_messages` of the tests use JSON3 | replacements that use the package JSON of the client |

**The tests of the adapter in Giulia.** They become 65 small tests. 62 give the result of Julia. Two of these wait up to 5 seconds for the end of a process, and `giulia test` gives each test one second, so they ran in an executable. The other three have these causes:

| Test | Cause |
|---|---|
| an empty command starts the built-in agent in this process | the program has no agent inside (decision 4) |
| an agent that needs a sign in says how | for the empty command, the program answers `claude-code-acp --login`, and Julia answers `claude auth login`, which is the command of the agent inside. The test stops at this check, so the checks behind it did not run. |
| two plans, a Markdown plan and a removal reach the prompt | the fake agent of this test loops over its keywords, as in `for (key, value) in meta`, and Giulia does not have this form. The program does not use it. |

**The conversion of the editor with the chat** has 33,577 definitions. 33,495 have their code, 2 are stored values, and 80 only stop when a call reaches them. 45 of the 80 were there before the chat. The other 35 come with it:

| Package | Count | What they do |
|---|---|---|
| StructUtils | 22 | most of them write their code from the fields of a type (`@generated`), and some read a date from a text. The chat makes its messages without them. |
| JSON | 7 | whole numbers with more than 64 bits, numbers in a rare form, an object from pairs, and the read of a text into a type of the caller |
| `Base` | 6 | `list[~, …]`, `value[]` and `show` for the lazy values of JSON |

**The window without a screen.** 81 cases give a picture, and the picture must be the one of Julia. 78 are equal. The other three were different before the chat too: the documents of a new tab, the file graph, and a new tab with a cell vector.
The new case `chat` starts a small agent in a process of its own. It gets a message, streams an answer, asks for permission, and is stopped. The close of the window ends the process.
The same chat also ran in the program folder for a person, on a virtual screen, with the small agent under the name `claude-code-acp`. When this program is not installed, the chat says how to install it.

**The program before and after the chat,** on 2026-12-29. Both programs start with the file `person.json`, five times each, in turn.

| Measure | Before the chat | With the chat |
|---|---|---|
| size of the program | 83.9 MB | 88.4 MB |
| time to the window | 0.32 to 0.49 s | 0.30 to 0.42 s |
| memory 3 s after the start | 505 MB | 514 MB |

**A key press during an answer that streams.** The agent sends a part of its answer each 50 ms. The test presses 100 keys in the draft of the next message, three times in each language. The time of a key is that of the slowest frame before the next key.

| Measure | Giulia | Julia |
|---|---|---|
| median of 100 keys | 6.0, 7.0 and 7.8 ms | 5.3, 5.3 and 5.4 ms |
| slowest key | 26 to 33 ms | 86 to 165 ms |

So a key press needs 1.3 times the time of Julia, and the limit is 2 times.

**The save of a JSON file,** from Ctrl+S until the program is quiet, two saves each. The program with the chat also has the repair of the watch of the own save.

| File | Before the chat | With the chat |
|---|---|---|
| 26 kB | 3.8 and 4.1 s, at most 2.8 GB | 0.6 and 0.4 s, at most 1.0 GB |
| 104 kB | not measured | 2.4 and 2.9 s, at most 3.3 GB |

### HTTP goes through the converter

**The converter takes the packages HTTP and ModelContextProtocol.** The owner decided this on 2026-12-29: "No, let's keep http and push the converter until it's sufficient", and "We can of course implement missing features in Giulia too". The agent then gets the same tools by the same way as in Julia, and other parts of the editor can use HTTP later, such as the web window.

The work starts after a person has the folder with the chat, because the chat needs no HTTP. It follows the way of JSON:

1. **A measure comes first.** The search starts at the calls of [McpServer.jl](../../source/adapter/mcp/McpServer.jl), with a server at 127.0.0.1. The plan gets the count of the reached methods, the count that Giulia takes, and the causes of the others in groups. Encryption, compression and the second version of HTTP count only when the search reaches them.
2. **The measure sorts each cause into three groups:** a general rule of the converter, a feature or a library function that Giulia gets, and an edge that needs code by hand. For each feature, the plan says how Julia does it, and how many methods it opens in HTTP and in the other packages with a count: JSON, StructUtils, and DataFrames.jl with the packages below it. So the owner sees which features help the most packages.
3. **The owner gets this list with a fixed limit** before the work starts, as for JSON.
4. **The first two groups come first.** Code by hand is for a gap that they can not close.
5. **A C library or a change of the language is a question of its own** to the owner. A change of the language comes with an example.

**The measure, on 2026-12-30.** A client sent each kind of request to the server at 127.0.0.1 in Julia: a start, the lists, calls of tools, a resource, a wrong secret, a text that is no JSON, and the end of the session, which the server refuses. Julia wrote down which methods ran. Then the converter and Giulia (`main` 216c65c21) judged these methods. The methods of the editor itself in `McpServer.jl` are not in this count.

| Packages | Methods that ran | Go through | Open |
|---|---:|---:|---:|
| HTTP | 122 | 57 | 65 |
| ModelContextProtocol | 98 | 64 | 34 |
| URIs | 20 | 9 | 11 |
| OrderedCollections | 12 | 2 | 10 |
| **together** | **252** | **132** | **120** |
| JSON3, StructTypes and Parsers | 162 | 114 | 48 |

By their names, the server can reach 1,152 methods, and 708 of these go through. The others stop with a message that names the method, when a call reaches them.

**The plain server reaches no encryption, no compression and no second version of HTTP.** Only the load of HTTP makes an empty encryption context and three empty lists for the connections of a client, and the program leaves them out.

**The 120 open methods have these causes.** Each method stands in one row, the one with its hardest cause. The last column counts the methods in DataFrames.jl and the packages below it that have a cause of this kind.

| | What is missing | Methods | What we do | DataFrames.jl |
|---|---|---:|---|---:|
| | **A general rule of the converter** | **75** | | |
| 1 | the types and functions of connections, such as `TCPSocket`, `IPAddr` and `accept`. Giulia has them now, but the converter does not know it. | 20 | rows in the table of the converter | 0 |
| 2 | a struct whose parameter has a limit with another parameter, such as `LittleDict{K,V,KS<:StoreType{K}}`. ModelContextProtocol makes its answers with this struct. | 18 | the struct has no such limit, because only a wrong call can see it | 80 |
| 3 | the struct `Server`: one field gets its first value from the random source of the system, and one is a `DefaultDict` of DataStructures | 14 | the function of row 13, and the program takes this one file of DataStructures | 1 |
| 4 | the macros `@require` and `@ensure`, which ask for the name of the function around them | 8 | the name is known at the conversion | 0 |
| 5 | own methods for `parse`, `tryparse` and `string`, such as `parse(URI, text)`. In Giulia these names belong to the language. The run found the same for `read`, `readavailable` and `VersionNumber`. | 6 | the methods get a name of their own, and a call with such a type uses it | 4 |
| 6 | the question whether a function has a method, with `hasmethod` | 2 | the rules file names the questions, as for the editor | 4 |
| 7 | the messages of the log name their module and their file | 2 | the texts are known at the conversion | 4 |
| 8 | small forms: `rethrow(e)` (2), a type as the value of a call, and `raw isa Array` | 4 | small rules | not counted |
| 9 | `Threads.@spawn :interactive`, which names the group of threads | 1 | a task as for `@async`, because the program has one thread | 5 |
| | **A function that the library does not have** | **11** | | |
| 10 | `flush` for a stream of the program, and `bytesavailable` for an `IOBuffer` | 1 | the library of Giulia gets them, with the results of Julia. `bytesavailable` hides behind the type `Connection`. | not counted |
| 11 | `Semaphore`, `acquire` and `release` | 1 | the library of Giulia gets them | 0 |
| 12 | `VersionNumber` and `v"1.1"`, which HTTP compares with the version of a request | 6 | the support code of the converter gets a struct with three numbers and its order | 3 |
| 13 | `uuid4` and `RandomDevice`: the name of a session and a secret key | 2 | the support code reads the bytes from the system, as Julia does | 1 |
| 14 | a range of two bytes, `UInt8('A'):UInt8('Z')` | 1 | one more method in the library | not counted |
| | **Code by hand in the rules for the packages** | **34** | | |
| 15 | the methods that read and write with an address of an own list, or that use the inner fields of an `IOBuffer` or a `TCPSocket` | 14 | the same methods with lists of bytes. `Stream` and `Connection` also get `write` for a text and for a list of bytes, which are 4 more methods. | 5 |
| 16 | the inner functions of `Regex`, which read an address of the C library. The same file is in HTTP and in URIs, so 7 texts are enough. | 13 | the same functions with `match` | 0 |
| 17 | the start of the module HTTP: the encryption context, the three empty lists, and one buffer for each thread | 3 | the program has one thread, and no such lists | 0 |
| 18 | `task_local_storage`, the store of a task. ModelContextProtocol keeps four values there. | 2 | a scoped value in its place, as in the editor. The loop of the server opens it, and it knows its task, because a new task in Julia has an empty store. | 0 |
| 19 | a jump with `@goto` in `parse_header_field`, and a number with 128 bits in `is_loopback_host` | 2 | the same function without the jump, and with the two halves that `IPv6` has in Giulia | 0 |

**The state of the rows on 2026-12-30.** The rules and the support code are on the branch `converter-connections`. "Passes in Giulia" says that a sample program with this form gives the results of Julia in Giulia.

| Row | State |
|---|---|
| 1 | the rules exist, and the sample passes in Giulia, with a server and many clients. A `Listener` with keywords is code by hand. |
| 2 | the rule exists. In the declaration of the struct, the limit has no type parameter: `Union{Tuple,AbstractVector}` in place of `Union{Tuple{Vararg{K}},AbstractVector{K}}`. Giulia refuses two constructors of a struct when two parts of such a limit name a parameter, although the program is correct. This is a gap of the checker of Giulia. |
| 4, 5, 6, 9 | the rules exist, and their samples pass in Julia |
| 7 | the rule exists. A module inside another one has its whole name in a line, `HTTP.Servers`, as in the text of Julia. |
| 8 | the rule exists. A call of a type that only the run knows, `type(values...)`, goes to one function that the rules file names. |
| 3 | the general rules exist, and no code by hand is necessary for `DefaultDict`. One thing is open: DataStructures makes the struct `DefaultDict` and its methods in a loop with `@eval`, and the rule for such a loop waits for a decision of the owner. |
| 10, 11 | on a branch of Giulia, not landed. A trial with this branch passes. |
| 12, 13 | the support code exists |
| 14 | open, a later branch of Giulia |
| 15, 16, 17 | the files `library/HTTP.gl` and `library/URIs.gl` of the converter exist, and the checker of Giulia takes each text in them |
| 18 | a rule and support code in place of code by hand. The store ends with the outermost named function, and in Julia it ends with the task. |
| 19 | the converter removes a label that no jump names. The check of the address is code by hand in `library/ModelContextProtocol.gl`. |

**HTTP and URIs in Giulia.** The two packages with their test have 444 definitions, and Giulia loads them. The program reads addresses, and the server starts. It does not take a connection yet, because `listenloop` has no text.

**ModelContextProtocol in Giulia.** With this package, JSON and the test, the program has 1,602 definitions. The checker of Giulia refuses 127 of them, and most of these are not on the way of the server.
With this loop of DataStructures written out by hand, the program has 1,657 definitions, and the checker refuses 90. This shows what a rule for the loop gives. The number was 158 before these general rules:

| Rule | What it does |
|---|---|
| a function in the body of a struct | It stands outside of the struct. `check_D` of `DefaultDictBase` became a constructor before, which was a wrong conversion. |
| `AbstractArray{T}` | The type stays, because it names no count of dimensions. |
| a type of the language with a part that only the run knows, such as `AbstractDict{K,V}` | An added function gives the type. |
| a method that gets a closure of its caller | It gets a written result type. |
| `DefaultDictBase{K,V,F,Dict{K,V}}(x, dict)`, where the method has no exact type for `x` | The call names the types that the braces give: `x::F` and `dict::Dict{K,V}`. |

These causes still stop the server:

- The loop with `@eval` of row 3. 42 definitions of ModelContextProtocol wait only for it, because the struct `Server` has a field with the type `DefaultDict`.
- The first three causes of the table below. Giulia gets them as small forms of Julia in the join after its fifth one, so they wait for no decision.
- The range of bytes of row 14.
- `Dates.now`, which a later version of Giulia has.

**The rules for JSON hold for version 1.8.0.** With JSON 1.10.0, 7 of them are old, and 4 new functions of the package use numbers with 128 bits or more. So the environment keeps 1.8.0, or the rules follow the new version.

**The checker gives only the first cause of each method.** So a new cause can appear behind one that is repaired. When the method is in a row, the new cause belongs to this row. The run found these causes in methods that are in no row:

| Cause | Methods | State |
|---|---|---|
| the macro `@try` of HTTP, with one type of error, gives `\|(e isa IOError)`, a call of `\|` with one value | `closebody`, `handle_connection`; the server reaches both. Also `close` of a `Stream` and `monitor_idle_connection`. | small forms of Julia, which Giulia gets in the join after its fifth one (2026-12-31) |
| `notify`, `wait` and `fetch` take only a value whose type the text shows. HTTP gives an `Event` through an argument with no type. | `listenloop`; the server reaches it | small forms of Julia, which Giulia gets in the join after its fifth one (2026-12-31) |
| `reference[] = closure` for a `Ref{Any}`. The method `setindex!` of the library has no written result type, and Giulia wants one for a method that gets a closure. | `install_task_notifications!`; the server reaches it | small forms of Julia, which Giulia gets in the join after its fifth one (2026-12-31). In a trial, the result type `::Ref{T}` was enough. |
| `sizehint!` for a list, `read(io, Char)` for an `IOBuffer`, and `isnumeric` | `escapeuri`, `unescapeuri`, `normpath`, `issafe`; the server reaches none of them | no work now |

**Two things do not go into the library of Giulia,** and so the rows 15 and 18 are code by hand:

- **`unsafe_read` and `unsafe_write`.** HTTP calls them with an address of its own lists. In Giulia an address comes only from C.
- **`PipeBuffer`.** It needs a change of the compiler. With the code of row 15, `read_to_buffer` makes a new `IOBuffer` from the bytes that are left and the new ones, so the program does not need it.

23 tables have a computed value, such as `STATUS_MESSAGES`. The rules file names them, and the measure has these names already.

**A change of the language is not necessary.** No row needs a new C library.

**JSON3 leaves all our Julia packages.** ModelContextProtocol reads JSON in 15 places and writes it in 30, and it uses JSON3 with StructTypes for this. The owner decided on 2026-12-30: "So we could switch all our Julia packages to JSON from JSON3 and support that on Giulia?", and then "Yes to all" to these two steps, on branches without a land or a push:

1. ~~**The fork of ModelContextProtocol moves to the package JSON.**~~ *Done on 2026-12-30, on the branch `json-package` of the fork, commit 27c283d, not pushed.* Its tests and the messages of the measure are the proof: each message has the same bytes before and after, or the plan names the difference with its reason. The step also measures the time to read and to write one large message with both packages.
2. **The packages of ProjecturEd move too:** `ollama`, `anthropic`, `web`, `openrouter`, the language server, two tools and the tests. Then JSON3 and StructTypes leave the environments. *Written on 2026-12-30, on the branch `json-package` of this repository. The guards and the suites of the web backend, Ollama, the language server, Anthropic, OpenRouter and the umbrella package pass on GitHub, in the run 52712520011. The adapter to an agent has no job there yet.*

The main risk is the keys of an object. JSON3 has symbols, and JSON has texts, so `message[:method]` becomes `message["method"]`. A person looks at each place that reads a key.

**The result of step 1.** All 2,075 tests of the fork pass. The old and the new fork got the same 144 requests in the process and the same 35 requests through HTTP. 111 and 34 answers have the same bytes. The others differ for these reasons:

- **The text of an error, 27 answers in the process and 1 through HTTP.** The old text named the error types of JSON3. The code of the error is the same.
- **The answer to a client that sends a result, 2.** The old server sent an error back. That was a fault of the old code: JSON3 gave an object with symbols, where the type needs texts.
- **`[1.5, 2]`, 1.** JSON3 makes the 2 a `2.0`. JSON keeps the whole number.
- **The same key two times in one inner object, 1.** JSON3 kept both. JSON keeps the last one.
- **`roots` with 1 in place of true, and a text after the end of the message, 2.** Both are errors now.

Three rules of the new file `json.jl` keep the old behaviour, because the package JSON does it in another way. A `Dict` keeps its own order of the keys, where JSON sorts them. `42.0` is the whole number 42. A function in a result is an error, where JSON writes its name.

*A fault of the package JSON:* a text with one half of a pair of surrogates gets one wrong character more. `JSON.parse("\"\\ud83d\"")` gives the half and then the letter `d`, which is the last digit of the escape. JSON3 refused the text. The function `unsafe_unescape_to_buffer` does not step over the last digit in this case. The fault is in 1.8 and also in 1.13. Nobody reported it to its authors; this is a decision of the owner.

| The time, the best run | JSON3 | JSON |
|---|---|---|
| read 10,000 small objects, 1.35 MB, and use no value | 2.7 ms | 12.6 ms |
| read the same, and use each value one time | 17 and 29 ms in two runs | 21 ms |
| read one text of 1.24 MB with many escapes | 0.5 ms | 1.5 ms |
| write 10,000 small objects | 61 ms | 13 ms |
| the server answers a small call of a tool | 0.012 ms | 0.006 ms |
| the server lists its tools | 0.031 ms | 0.013 ms |

**A loss is possible only when a program reads a large message and uses few of its values.** JSON3 makes a value at its first use, and JSON makes all values at once. A long text is also slower, by 1 ms for 1.24 MB. The messages to this server are small. In step 2 the answers of a language server are the place to look at, because they can have thousands of small objects.

**The result of step 2, before its tests.** A read gives a dictionary with texts as keys. 67 values and texts of the kinds that these packages use went through both packages. 54 gave the same result, 7 texts of errors have other words, and 6 results differ:

- **A large `Dict`** has its keys in the order of the alphabet. No reader of these messages uses the order.
- **A number above `Int64`** stays exact. JSON3 made a `Float64`. It counts 2 times: the read with a type and without one.
- **One half of a pair of surrogates** gives a wrong character. JSON3 refused the text. This is the fault above. It counts 2 times too.
- **Text after the end of a message** is an error now. JSON3 gave the message.

A whole number with a point, such as `1.0`, stays a `Float64`. The tools of the kernel round such a number, so they take both.

| The time, the best run | JSON3 | JSON |
|---|---|---|
| read the colours of a source file, 100,000 numbers, 283 kB | 2.8 ms | 5.2 ms |
| read 5,000 symbols of a source file, 566 kB | 3.0 ms | 7.1 ms |
| write a source file of 1.1 MB to the language server | 1.7 ms | 1.5 ms |
| write a frame of the web backend with 3,000 texts | 12.2 ms | 2.5 ms |

**The order of the two pushes is free, with one line of the manifest.** The line of ModelContextProtocol in `environment/all/Manifest.toml` names the packages that the fork loads. With JSON3 alone in this line, the new fork does not load: "package ModelContextProtocol does not have JSON in its dependencies". With both names, `ProjecturedMCP` loads with the old and with the new fork. A check on 2026-12-30 showed all three cases. The branch has the line with both names.

The best order is `main` of ProjecturEd first, and the `main` of the fork after it. The second push then breaks only branches of ProjecturEd that do not have the new line yet. They get it with their next merge of `main`.

**Two things stay open for step 2.** The manifest keeps JSON3 and StructTypes until the branch of the fork is on its `main`. The recorded calls of seven test packages name JSON3. A stale list gives a warning and no error, and a new record needs a yes of the owner.

**The original package also moved from JSON3 to JSON,** on its `main` on 2026-12-22, for its version 0.8.0. No release has it yet. It needs JSON 1.12 or later and gives a handler a `JSON.Object`, where the branch of the fork gives a `Dict{String,Any}`. The fork keeps its own branch for now, because the rules of the converter are for JSON 1.8.0. A later merge of the original package replaces this branch.

*Rejected:*

- **The converter takes JSON3, StructTypes and Parsers too.** 48 more methods are open. 6 more rows open 33 of them, and 15 methods and 2 types need code by hand. The server can reach 154 open methods there, and 34 of them need a number type that Giulia does not have.
- **Only in Giulia, the calls of JSON3 go to the package JSON.** It needs about 6 functions by hand, and Julia and Giulia then run different code.

**The order:** step 1, then the general rules of the converter with the largest rows first, then the code by hand, then step 2.

**The limit.** The owner approved the 19 rows as the limit on 2026-12-30, with the same "Yes to all". If the work finds a gap that is in no row, the session stops and asks. It is probable that some gaps show only later: Giulia did not run a method that goes through, and a method that uses `Connection` can have a second cause behind the first one.

*Done when* the server gives the same answers in Giulia and in Julia to all requests of the measure, for the tools that the program has. A request with a wrong secret gets the same refusal.

**Rejected:**

- **A small server in the rules of the converter,** in the place of `McpServer.jl`. It is less code, but it helps only the tools.
- **A small helper program** that speaks MCP with the agent on its standard input and output, and with the window through a local socket. It needs no HTTP, but the executable then has another way to the tools than Julia.

## 5. The steps

The number of steps is fixed. Each step ends with its tests green, the documents up to date, and one commit. Each land needs its own word of the owner.

- [x] **Step 1: the chat with a separate agent.** *The points 1 to 3 are right since 2026-12-29, as section 4 shows. Point 4 is right since 2026-12-30: the owner used the folder with their own agent on their own screen, and wrote "the assistant works perfectly".* It starts with a measure: the converter reads JSON, AgentClientProtocol and the ACP adapter, and the plan gets the count of the methods that can run and the causes of the others.
  Then the connection goes into the program, with the answer that streams, the tool calls of the agent, its questions for permission, the Stop button, its options, and the list of its earlier sessions. *Done when* these four points are right:
  1. The test sets of the ACP adapter pass in Giulia, or the plan names the cause of each other one.
  2. In a window without a screen, a small agent of the test suite in a process of its own gets a message, streams an answer, asks for permission, and is stopped. The close of the window ends its process.
  3. A key press during an answer that streams needs at most twice the time of Julia. The plan has the size of the program, its start and its memory before and after.
  4. A person used the folder with their own agent. *The executable starts the agent as a program of its own, with the name `claude-code-acp`. The package ClaudeCodeACP.jl gives no such program, so the person needs a small script with this name in a folder of the `PATH`, which starts `julia -m ClaudeCodeACP`.*
- [ ] **Step 2: the tool server.** It starts with the measure of the packages HTTP and ModelContextProtocol, and with the list for the owner, as section 4 says. Then the converter takes what the server reaches, and the agent gets `search_api`, `search_guides` and `read_resource`. The folder gets the guides, which are 0.5 MB; the complete `documentation` has 3.7 MB.
  The tool `execute_julia_code` is not in the list yet, so the agent does not try it. *Done when* a client in a test lists the tools and calls each one, a request without the secret gets the status 401, and the MCP test sets that need no code pass. *Needs* step 1 and the network connections.
- [ ] **Step 3: the help texts.** The texts are in the program already. `read_function_documentation` joins the tools, and `search_api` also finds a function by the words of its docstring. The Help tab has a second table with the docstrings of the types, `HelpTable.jl` of the converter.
  This step makes one table of both. *Done when* 100 searches give the same hits in the same order as in Julia, the Help tab shows the same texts as before, and the plan has the time of the first search and its memory. *Needs* step 2.
- [ ] **Step 4: the code tool.** `execute_julia_code` runs the code of the agent in the window. The description of the tool says which language it is. An error of the checker is an answer for the agent, and then no line of the code ran. *Done when* these four points are right:
  1. 20 recorded requests, such as "sort the entries by key" or "open this file in a new tab", change the document as the same requests in Julia.
  2. One `Ctrl+Z` takes back the change of one call.
  3. A loop without an end stops with the Stop button, and the window goes on.
  4. The agent gets a picture of the window and of the selection.

  *Needs* step 3, and the steps 2, 3, 4 and 6 of the plan for new code in a program.
- [ ] **Step 5: an application that is built on ProjecturEd.** Its executable gets the same chat and the same tools, and the tools also find the names and the guides of its own packages. *Done when* the points of the steps 1 to 4 are right there too. The plan of that application has its part of the work.

*Where the code of step 1 is:* on the branch `whole-executable`, which took the branch `assistant-chat-build` with all its code. On 2026-12-30, `git log --no-merges assistant-chat-build --not whole-executable main` lists 14 commits, and each of them changes only this plan. So the code lands with `whole-executable`.

Step 1 brings the first value for a person: they chat with their agent in the window, and the agent works on their files with its own tools.

## 6. Not in this plan

- **The agent inside the process of the editor.** The separate process gives the same chat. A conversion of the package ClaudeCodeACP is a possible later step, after the work on HTTP.
- **Models without an agent:** Ollama needs the client side of HTTP, and the interfaces of Anthropic and OpenRouter need encryption. They come later, and the work on HTTP in step 2 helps them.
- **The search by meaning,** because it needs a model of Ollama. `search_api` uses the search by words.
- **The language server.** It also starts a separate program, so it can use the work of step 1 later.

## 7. The risks

| Risk | What we do |
|---|---|
| The generated types of AgentClientProtocol are 11,000 lines, and the program gets larger. | The editor names about 60 names of this package. An executable holds only the methods that the program can reach. Step 1 measures the size. |
| A wait for the agent holds the window, because Giulia has one thread. | All waits for the agent are waits of a task for an open file, and the window goes on during them. Point 3 of step 1 measures it. |
| The agent and the program do not agree about the version of the protocol. | The program refuses an agent with another version and names both, as in Julia. |
| Step 4 waits long for the plan for new code. | The steps 1 to 3 do not depend on it, and each one can land alone. |
| The reader and the writer of JSON are slower than in Julia, because the rules replace the addresses. | Point 3 of step 1 measures a key press during an answer. The plan also gets the time to read and to write one long message, in Giulia and in Julia. |
| A program on the same computer uses the tools of the window. | Decision 9, and a test for a request without the secret. |
