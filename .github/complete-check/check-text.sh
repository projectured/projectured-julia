#!/bin/bash
# check-text.sh <giulia> <text> <folder> [<count of rounds>]: one request of Giulia with the whole text, in a new store.
#
# The folder gets `answer.json`, the answer, `errors.tsv`, a line for each error, `summary.txt`, and the folder `store`. The exit code is 0 when Giulia takes each
# definition. Then the branch `main` of the store has the program.
# With 2 rounds, a second request replaces each value of a table that Giulia refused, and its files have the names `answer-2.json` and `errors-2.tsv`. The exit code
# is 0 then when the second request has no error.
set -u
here=$(cd "$(dirname "$0")" && pwd)
giulia=$(realpath "$1"); text=$(realpath "$2"); rounds=${4:-1}; mkdir -p "$3"; cd "$3" || exit 1
"$giulia" start store > server.log 2>&1 &
server=$!
until grep -q "is ready" server.log; do kill -0 $server || { cat server.log; exit 1; }; sleep 0.2; done

# send <round> <text> <answer> <errors> <words of the command…>
send() {
    local round=$1 part=$2 answer=$3 errors=$4 begin; shift 4
    begin=$(date +%s); echo "round $round: the request starts"
    store/giulia set main "$@" --all < "$part" > "$answer" 2> fault.txt
    code=$?
    python3 -I - "$round" "$code" "$(($(date +%s) - begin))" "$answer" "$errors" <<'P' | tee -a summary.txt
import json, sys
round_number, code, seconds, answer_path, errors_path = sys.argv[1:]
text = open(answer_path).read()
try:
    answer = json.loads(text)
except ValueError:
    answer = {}
if 'program' not in answer:
    print('round %s: no program after %s s, exit code %s: %s %s' % (round_number, seconds, code, text[:400], open('fault.txt').read()[:400])); open(errors_path, 'w').write('no answer\n'); sys.exit()
errors = answer.get('errors', [])
with open(errors_path, 'w') as file:
    for error in errors:
        file.write('%s\t%s\t%s\n' % (error.get('slot'), error.get('line'), ' '.join(str(error.get('message')).split())))
tests = {key: value for key, value in answer.get('tests', {}).items() if isinstance(value, int)}
print('round %s: %d errors, %s blocked, %d warnings, %d changes, tests %s, %s s, program %s' % (round_number, len(errors), answer.get('blocked_count'), len(answer.get('warnings', [])), len(answer.get('changes', [])), tests, seconds, answer.get('program')))
for error in errors[:40]:
    print('%s, line %s: %s' % (error.get('slot'), error.get('line'), str(error.get('message'))[:300]))
P
}

: > summary.txt
send 1 "$text" answer.json errors.tsv --from 1 --whole; last_errors=errors.tsv
if [ "$rounds" -gt 1 ] && [ "$code" = 0 ] && [ -s errors.tsv ] && python3 -I "$here/lose-values.py" "$text" errors.tsv round-2.gl | tee -a summary.txt && [ "${PIPESTATUS[0]}" = 0 ]; then
    program=$(python3 -I -c 'import json; print(json.load(open("answer.json"))["program"])')
    send 2 round-2.gl answer-2.json errors-2.tsv --from "$program"; last_errors=errors-2.tsv
fi
kill -TERM $server; wait $server; rm -f store/socket
[ "$code" = 0 ] && [ ! -s "$last_errors" ]
