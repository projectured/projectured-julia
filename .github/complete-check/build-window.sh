#!/bin/bash
# build-window.sh <giulia> <folder> <branch> <call>: the executable `program/bin/window` of the program in the store of the folder. It runs on each x86-64 processor,
# because a person starts it on another computer.
set -u
giulia=$(realpath "$1"); cd "$2" || exit 1
"$giulia" start store > server.log 2>&1 &
server=$!
until grep -q "is ready" server.log; do kill -0 $server || { cat server.log; exit 1; }; sleep 0.2; done
mkdir -p program/bin; begin=$(date +%s); echo "the store is open, $(du -sm store | cut -f1) MB, and the build starts"
store/giulia build "$3" "$4" "$PWD/program/bin/window" --processor x86-64 > build.txt 2>&1
code=$?; echo "the build ended with the code $code after $(($(date +%s) - begin)) s, $(stat -c %s program/bin/window 2>/dev/null || echo 0) bytes"; cut -c1-1500 build.txt | head -20
kill -TERM $server; wait $server; rm -f store/socket
exit $code
