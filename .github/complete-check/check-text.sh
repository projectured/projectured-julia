#!/bin/bash
# check-text.sh <giulia> <text> <folder>: one request of Giulia with the whole text, in a new store.
#
# The folder gets `answer.json`, the answer, `errors.tsv`, a line for each error, `summary.txt`, and the folder `store`. The exit code is 0 when Giulia takes each
# definition. Then the branch `main` of the store has the program.
set -u
giulia=$(realpath "$1"); text=$(realpath "$2"); mkdir -p "$3"; cd "$3" || exit 1
"$giulia" start store > server.log 2>&1 &
server=$!
until grep -q "is ready" server.log; do kill -0 $server || { cat server.log; exit 1; }; sleep 0.2; done
begin=$(date +%s); echo "the server is ready, and the request starts"
store/giulia set main --from 1 --whole --all < "$text" > answer.json 2> fault.txt
code=$?; seconds=$(($(date +%s) - begin))
python3 -I - "$code" "$seconds" <<'P' | tee summary.txt
import json, sys
code, seconds = sys.argv[1:]
text = open('answer.json').read()
try:
    answer = json.loads(text)
except ValueError:
    print('no answer after %s s, exit code %s: %s %s' % (seconds, code, text[:400], open('fault.txt').read()[:400])); open('errors.tsv', 'w').write('no answer\n'); sys.exit()
errors = answer.get('errors', [])
with open('errors.tsv', 'w') as file:
    for error in errors:
        file.write('%s\t%s\t%s\n' % (error.get('slot'), error.get('line'), ' '.join(str(error.get('message')).split())))
print('%d errors, %s blocked, %d warnings, %d changes, %s s, program %s' % (len(errors), answer.get('blocked_count'), len(answer.get('warnings', [])), len(answer.get('changes', [])), seconds, answer.get('program')))
for error in errors[:40]:
    print('%s, line %s: %s' % (error.get('slot'), error.get('line'), str(error.get('message'))[:300]))
P
kill -TERM $server; wait $server; rm -f store/socket
[ "$code" = 0 ] && [ ! -s errors.tsv ]
