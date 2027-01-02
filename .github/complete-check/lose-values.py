# lose-values.py <text.leia> <errors.tsv> <out.leia>
#
# Write the table functions of the text again without the values that Leia refused. The line of an error gives the row, and its value is a `LostValue` then, as
# `lose_table_values!` of the converter does it. So a check with one value that the language does not have yet can run its tests in a second round.
# The exit code is 1 when an error is not in such a row: the second round would have an error too.
import sys; sys.excepthook = sys.__excepthook__
import re
lines = open(sys.argv[1], errors="replace").read().split("\n")
rows = {}
for error in open(sys.argv[2], errors="replace").read().splitlines():
    slot, line = (error.split("\t") + ["", ""])[:2]
    name = slot.split("(")[0]
    found = [i for i, text in enumerate(lines) if text.startswith("function " + name + "(")]
    if not name.startswith("read_table_of_") or not line.isdigit() or len(found) != 1:
        sys.exit("no row of a table: " + error[:300])
    row = found[0] + int(line) - 1
    while not (row_name := re.match(r"    if \(name === (.+)\)$", lines[row])):
        row -= 1
        if row <= found[0]: sys.exit("no row of a table: " + error[:300])
    rows.setdefault(found[0], {})[row + 1] = "        return LostValue(%s)" % row_name[1]
with open(sys.argv[3], "w") as out:
    for first, lost in rows.items():
        last = lines.index("end", first)
        for i in range(first, last + 1): out.write(lost.get(i, lines[i]) + "\n")
        for i, text in sorted(lost.items()): print("lost:", lines[i].strip(), "->", text.strip())
