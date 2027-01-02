#!/bin/bash
# watch.sh <minutes> <log> <command…>: runs a command on a machine that runs nothing else, and stops it before the machine ends.
#
# Each 20 seconds the log gets the time, the memory and the disk that the machine uses now, their peaks, the memory of the five largest processes, the shared
# memory with the files of /dev/shm, the load, and the last line of the output. So a machine that ends without a word leaves its last number. The command stops, with all its
# processes, in three cases:
#   - it needs more than <minutes>
#   - the machine uses more than MEMORY_LIMIT megabytes, 14,000 without this variable
#   - a large circle of questions computed its first round more than PASS_LIMIT times, 20 without this variable. Only a Giulia that writes the file
#     GIULIA_NOTES says this.
# The exit code is that of the command, or 75 after a stop.
set -u
minutes=$1; log=$2; shift 2
memory_limit=${MEMORY_LIMIT:-14000}; pass_limit=${PASS_LIMIT:-20}
mkdir -p "$(dirname "$log")"

read_memory() { awk '{ value[$1] = $2 } END { printf "%d", (value["MemTotal:"] - value["MemAvailable:"] + value["SwapTotal:"] - value["SwapFree:"]) / 1024 }' /proc/meminfo; }
read_disk() { df --output=used -m . | tail -n 1 | tr -d " "; }
list_processes() { ps -eo rss=,comm= --sort=-rss | head -n 5 | awk '{ printf "%s%s %d", (NR > 1 ? ", " : ""), $2, $1 / 1024 }'; awk '$1 == "Shmem:" { printf ", shared %d", $2 / 1024 }' /proc/meminfo; }
count_passes() { if [ -e "${GIULIA_NOTES:-/no notes}" ]; then grep -cE "^note [0-9]+ round 1 of [0-9]{4,}" "$GIULIA_NOTES"; else echo 0; fi; }
write_line() { echo "$(date +%T) | ${seconds} s | memory $memory MB, peak $peak MB: $(list_processes) | disk $disk MB, peak $disk_peak MB | load $(cut -d' ' -f1 /proc/loadavg) | $*" | tee -a "$log"; }

begin=$(date +%s); peak=0; disk_peak=0; shown=-20; stop=
setsid "$@" > "$log.output" 2>&1 &
child=$!
while kill -0 $child 2>/dev/null; do
  memory=$(read_memory); seconds=$(($(date +%s) - begin)); [ "$memory" -gt "$peak" ] && peak=$memory
  if [ $((seconds - shown)) -ge 20 ]; then
    shown=$seconds; disk=$(read_disk); [ "$disk" -gt "$disk_peak" ] && disk_peak=$disk; write_line "$(tail -n 1 "$log.output" | cut -c1-160)"
    passes=$(count_passes); [ "$passes" -gt "$pass_limit" ] && stop="a large circle computed its first round $passes times"
  fi
  [ "$memory" -gt "$memory_limit" ] && stop="the machine uses more than $memory_limit MB"
  [ "$seconds" -gt $((minutes * 60)) ] && stop="the command needs more than $minutes minutes"
  if [ -n "$stop" ]; then
    write_line "STOPPED: $stop"
    kill -TERM -- -$child; for _ in $(seq 20); do kill -0 -- -$child 2>/dev/null || break; sleep 0.5; done; kill -KILL -- -$child 2>/dev/null
    break
  fi
  sleep 1
done
wait $child; code=$?; [ -n "$stop" ] && code=75
kill -TERM -- -$child 2>/dev/null   # a server that the command left
memory=$(read_memory); seconds=$(($(date +%s) - begin)); disk=$(read_disk); [ "$disk" -gt "$disk_peak" ] && disk_peak=$disk; write_line "the command ended with the code $code"
exit $code
