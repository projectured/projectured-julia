# The assistant works in the executable of Giulia

> **Status (2026-12-29):** new. The owner gave the subject and the five steps on this day. Section 4 says which decision comes from the owner and which one is a proposal of the assistant.
> No step starts before the owner says so.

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
| read and write JSON: the package JSON | 3,200 | 1 | not measured |
| the client side of ACP: the package AgentClientProtocol | 900, and 11,000 of generated types | 1 | not measured |
| the ACP adapter, `source/adapter/acp` | 1,800 | 1 | 14 of its 124 methods could run in an older count. 92 of the others waited for a function of the library. |
| the agent inside the editor: the package ClaudeCodeACP | 3,800 | none | stays out |
| network connections at 127.0.0.1 | | 2 | part 4 of step 4 of [the plan for tasks, files and processes](https://github.com/projectured/giulia/blob/main/plan/pending/a-program-has-tasks-files-and-processes.md), in work since 2026-12-29 |
| an HTTP server and MCP: the packages HTTP and ModelContextProtocol | 8,700 and 4,500 | 2 | not measured |
| the MCP adapter, `source/adapter/mcp` | 600 | 2 | 5 of its 24 methods could run in the same older count |
| the names and the docstrings of the modules, types and functions | | 2 and 3 | done: a table of 3.4 MB in the program, `ToolNames.jl` of the converter |
| code that comes while the program runs | | 4 | [a program runs new code in its own process](https://github.com/projectured/giulia/blob/main/plan/pending/a-program-runs-new-code-in-its-own-process.md), step 1 in work |

The documents of the conversation and the view of the tab are already in the program.

## 4. The decisions

| | Decision | Source |
|---|---|---|
| 1 | The plan has the five steps of section 5, in this order. | the owner, 2026-12-29 |
| 2 | The agent is a separate process that speaks ACP. The first agent is the ACP agent for Claude Code. | the owner, 2026-12-29 |
| 3 | The code that the assistant writes is Giulia. | the owner, 2026-12-26 |
| 4 | An empty command starts `claude-code-acp` from the `PATH`, because the program has no agent inside. When this program is not there, the tab says how a person installs it, and where the command stands in the Settings tab. | proposal of the assistant |
| 5 | The folder for a person does not hold an agent. Its README says how to install one. | proposal of the assistant |
| 6 | JSON and AgentClientProtocol go through the converter, so other programs can use these rules later. The rules stand in `tool/converter/library/`, one file for each package. | proposal of the assistant |
| 7 | The source of the editor does not change for a gap of Giulia. | the owner, 2026-12-27 |
| 8 | No test reaches a model. The tests talk to the agent of the test suite, [FakeAcpAgent.jl](../../test/adapter/acp/FakeAcpAgent.jl). A person tries the real agent. | the rule of the tests |
| 9 | The tool server listens only at 127.0.0.1 on a free port, and it answers only a request with its secret, as in Julia. | as in Julia |
| 10 | The tools ask for a docstring as in Julia, through the same functions. In Julia, the answer comes from the tables of `Base.Docs`. An executable of Giulia has no such tables, so the converter reads them one time, when it makes the program, and puts the texts into the program. There is no separate file. | the owner asked for this on 2026-12-29; the converter does it already |

**One decision comes after a measure.** The tool server needs a small part of HTTP: one address, a request with JSON, an answer with JSON, and the check of the secret. There are two ways:

- **A. The converter takes HTTP and ModelContextProtocol.** Other parts of the editor can use them later, such as the web window. But HTTP also brings packages for encryption and compression, which call C libraries.
- **B. A small server in the rules of the converter,** which takes the place of [McpServer.jl](../../source/adapter/mcp/McpServer.jl). It is less code, but it helps only the tools.

Step 2 counts for A how much Giulia takes. Then the owner decides. The assistant recommends B if the server of A needs a C library, and A if not.

## 5. The steps

The number of steps is fixed. Each step ends with its tests green, the documents up to date, and one commit. Each land needs its own word of the owner.

- [ ] **Step 1: the chat with a separate agent.** It starts with a measure: the converter reads JSON, AgentClientProtocol and the ACP adapter, and the plan gets the count of the methods that can run and the causes of the others.
  Then the connection goes into the program, with the answer that streams, the tool calls of the agent, its questions for permission, the Stop button, its options, and the list of its earlier sessions. *Done when* these four points are right:
  1. The test sets of the ACP adapter pass in Giulia, or the plan names the cause of each other one.
  2. In a window without a screen, a small agent of the test suite in a process of its own gets a message, streams an answer, asks for permission, and is stopped. The close of the window ends its process.
  3. A key press during an answer that streams needs at most twice the time of Julia. The plan has the size of the program, its start and its memory before and after.
  4. A person used the folder with their own agent.
- [ ] **Step 2: the tool server.** The decision about HTTP comes first. Then the agent gets `search_api`, `search_guides` and `read_resource`. The folder gets the guides, which are 0.5 MB; the complete `documentation` has 3.7 MB.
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

Step 1 brings the first value for a person: they chat with their agent in the window, and the agent works on their files with its own tools.

## 6. Not in this plan

- **The agent inside the process of the editor.** The separate process gives the same chat.
- **Models without an agent:** Ollama needs the client side of HTTP, and the interfaces of Anthropic and OpenRouter need encryption. They come later, and way A of section 4 helps them.
- **The search by meaning,** because it needs a model of Ollama. `search_api` uses the search by words.
- **The language server.** It also starts a separate program, so it can use the work of step 1 later.

## 7. The risks

| Risk | What we do |
|---|---|
| The generated types of AgentClientProtocol are 11,000 lines, and the program gets larger. | The editor names about 60 names of this package. An executable holds only the methods that the program can reach. Step 1 measures the size. |
| A wait for the agent holds the window, because Giulia has one thread. | All waits for the agent are waits of a task for an open file, and the window goes on during them. Point 3 of step 1 measures it. |
| The agent and the program do not agree about the version of the protocol. | The program refuses an agent with another version and names both, as in Julia. |
| Step 4 waits long for the plan for new code. | The steps 1 to 3 do not depend on it, and each one can land alone. |
| A program on the same computer uses the tools of the window. | Decision 9, and a test for a request without the secret. |
