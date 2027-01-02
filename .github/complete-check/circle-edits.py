# circle-edits.py <giulia> <store folder> <branch> <text.gl> <edits.json> <out folder> [<seconds for one request>]
#
# The time of small edits of a program in a store that is checked already. The store must have no server now: this script starts one with GIULIA_NOTES, makes the branch
# `circle-edits` from <branch>, and sends one edit after the other. It changes the store, so give it a copy or a store that nobody needs after it. <text.gl> is the text of the program.
# The script takes each definition from it, changes one line, and after the measure gives the first form back, which is a measure too.
# <edits.json>: {"test": name, "edits": [{"label", "head", "from", "to"} or {"label", "head", "before_first_line"}]}. `head` is the start of the first line of the definition.
# It writes <out folder>/results.txt (the same as its output), and the notes and the answer of each request.
import sys; sys.excepthook = sys.__excepthook__
import collections, json, os, re, signal, subprocess, threading, time
GIULIA, STORE, BRANCH, TEXT, EDITS, OUT = sys.argv[1:7]; LIMIT = int(sys.argv[7]) if len(sys.argv) > 7 else 1800
os.makedirs(OUT, exist_ok=True); NOTES = os.path.join(OUT, "notes"); open(NOTES, "w").close()
RESULTS = open(os.path.join(OUT, "results.txt"), "w")
def say(line=""): print(line, flush=True); RESULTS.write(line + "\n"); RESULTS.flush()

lines = open(TEXT, errors="replace").read().split("\n")
def find_definition(head):
    found = [i for i, l in enumerate(lines) if l.startswith(head)]
    if len(found) != 1: sys.exit(f"the text has {len(found)} definitions that start with {head!r}")
    first = last = found[0]
    while lines[last] != "end": last += 1
    return lines[first:last + 1]
def change(definition, edit):
    if "before_first_line" in edit:
        body = 1                                   # the first line behind the head, whose brackets can close in a later line
        depth = lambda i: sum(l.count("(") - l.count(")") for l in definition[:i])
        while depth(body) > 0: body += 1
        return definition[:body] + ["    " + edit["before_first_line"]] + definition[body:]
    text = "\n".join(definition)
    if text.count(edit["from"]) != 1: sys.exit(f"{edit['label']}: the definition has {text.count(edit['from'])} times {edit['from']!r}")
    return text.replace(edit["from"], edit["to"]).split("\n")

plan = json.load(open(EDITS)); requests = []
for edit in plan["edits"]:
    first_form = find_definition(edit["head"])
    requests.append((edit["label"], "\n".join(change(first_form, edit)) + "\n")); requests.append((edit["label"] + ", and back", "\n".join(first_form) + "\n"))

def read_tree(parent):
    tree = [parent]
    for p in tree:
        try:
            for task in os.listdir(f"/proc/{p}/task"): tree += [int(c) for c in open(f"/proc/{p}/task/{task}/children").read().split()]
        except OSError: pass
    return tree
def read_processor_time(parent):
    """Seconds of all processes under the server, with those that ended and that their parent took."""
    total = 0
    for p in read_tree(parent):
        try: total += sum(int(v) for v in open(f"/proc/{p}/stat").read().rsplit(")", 1)[1].split()[11:15])
        except OSError: pass
    return total / os.sysconf("SC_CLK_TCK")
def read_free(): return int(re.search(r"MemAvailable: +(\d+)", open("/proc/meminfo").read())[1]) // 1024
class Sampler:
    def __init__(self): self.over, self.least, self.largest = False, read_free(), 0; self.thread = threading.Thread(target=self.run, daemon=True); self.thread.start()
    def run(self):
        while not self.over:
            self.least = min(self.least, read_free())
            for p in read_tree(server.pid):
                try: self.largest = max(self.largest, int(re.search(r"VmHWM:\s+(\d+)", open(f"/proc/{p}/status").read())[1]) // 1024)
                except (OSError, TypeError): pass
            time.sleep(0.25)

def show_phases(path):
    """The time of each phase from the notes of one request, and the part in the circles."""
    rows, spans, start = [], [], None
    for l in open(path, errors="replace"):
        m = re.match(r"note (\d+) (.*?)(, memory .*)?$", l)
        if not m: continue
        t, text = int(m[1]), m[2]
        if text.startswith("phase "): rows.append((t, text[6:])); start = None
        elif text.startswith("closed group of"):
            if start is not None: spans.append((start, t)); start = None
        elif start is None and re.match(r"walk starts|list with|round |again round|finish with", text): start = t
    for (a, _), (b, name) in zip(rows, rows[1:]):
        if b - a >= 20: say("    %8d ms, %8d in circles: %s" % (b - a, sum(min(b, y) - max(a, x) for x, y in spans if x < b and y > a), name))
    if not rows: say("    no notes of phases: this giulia does not write them")

def run(*words, data=None):
    return subprocess.run([os.path.join(STORE, "giulia"), *words], input=data, stdin=None if data is not None else subprocess.DEVNULL, capture_output=True, text=True, timeout=LIMIT)
count = 0
def measure(label, data):
    """Send one `set` and show its time. Return false when the request took too long or changed nothing."""
    global number, count
    count += 1; size = os.path.getsize(NOTES); before = read_processor_time(server.pid); free = read_free(); sampler = Sampler(); start = time.time()
    try: answer = run("set", NEW, "--from", str(number), data=data).stdout
    except subprocess.TimeoutExpired: answer = None
    seconds = time.time() - start; sampler.over = True; sampler.thread.join(); spent = read_processor_time(server.pid) - before
    with open(NOTES, "rb") as notes: notes.seek(size); part = notes.read()
    notes_path = os.path.join(OUT, f"notes-{count:02}.txt"); open(notes_path, "wb").write(part)
    if answer is None: say(f"{count:2} {label}: no answer after {LIMIT} s, {spent:.1f} s of the processor"); show_phases(notes_path); return False
    open(os.path.join(OUT, f"answer-{count:02}.json"), "w").write(answer)
    try: value = json.loads(answer)
    except ValueError: value = {}
    if "program" not in value: say(f"{count:2} {label}: NO NEW PROGRAM: {answer[:400]}"); return False
    number = value["program"]; tests = value.get("tests", {}); counts = {k: v for k, v in tests.items() if isinstance(v, int)}
    results = collections.Counter("same" if c["result"]["old"] == c["result"]["new"] else "other" for c in value.get("changes", []) if isinstance(c.get("result"), dict))
    say(f"{count:2} {label}: {seconds:.2f} s, processor {spent:.2f} s, largest process {sampler.largest} MB, memory of the computer {free - sampler.least} MB more; "
        f"changes {len(value.get('changes', []))}, result types {dict(results)}, errors {value.get('error_count', len(value.get('errors', [])))}, blocked {value.get('blocked_count')}, tests {counts}")
    show_phases(notes_path); return True

log = open(os.path.join(OUT, "server.txt"), "w+"); NEW = "circle-edits"
server = subprocess.Popen([GIULIA, "start", STORE], stdout=log, stderr=subprocess.STDOUT, env={**os.environ, "GIULIA_NOTES": os.path.abspath(NOTES)})
try:
    while "is ready" not in open(log.name).read():
        if server.poll() is not None: sys.exit("no server: " + open(log.name).read()[-800:])
        time.sleep(0.1)
    made = run("branch", NEW, BRANCH); branches = json.loads(run("branches").stdout)["branches"]
    found = [b["program"] for b in branches if b["branch"] == NEW]
    if not found: sys.exit(f"no branch {NEW}: {made.stdout[:300]}{made.stderr[:300]}")
    number = found[0]; test = plan["test"]; has_test = "function " + test in run("show", NEW, test).stdout
    say(f"program {number} of {BRANCH}; the test {test} is {'there' if has_test else 'not there, so the first request adds it'}")
    first = "const CIRCLE_EDITS_TRIAL = 1\n"
    if not has_test: first += "\n".join(find_definition("function " + test + "(")) + "\n"
    if measure("the first request of the server, a new constant", first) and measure("another value of this constant", "const CIRCLE_EDITS_TRIAL = 2\n"):
        for label, data in requests:
            if not measure(label, data): break
finally:
    ids = read_tree(server.pid); server.send_signal(signal.SIGTERM); time.sleep(1)
    for p in ids:
        try: os.kill(p, signal.SIGKILL)
        except OSError: pass
