# one.sh <project> <tag> <N> <seed> <from> <to>  : one whole run, in 60 s pieces that carry on from a state file
D="$(cd "$(dirname "$0")"; pwd)"; S="${ROTBORN_TMP:-${TMPDIR:-/tmp}/rotborn}"
P="$1"; export TAG="$2" TEAM="$3" SEED="$4" FROM="$5" TO="$6" SECS=${SECS:-60}
mkdir -p "$S/balance/out"; export STATE="$S/balance/out/$TAG.$TEAM.$SEED.state"; O="$S/balance/out/$TAG.$TEAM.$SEED.txt"
rm -f "$STATE" "$STATE.done"; : > "$O"
for i in $(seq 1 30); do
  [ -f "$S/balance/stop" ] && break   # touch that file to stop all runs
  T=75 bash "$D/godot.sh" "$P" balance_$3_$4 --headless --fixed-fps ${FPS:-30} -s "$(cygpath -m "$D" 2>/dev/null || echo "$D")/run.gd" >> "$O.log" 2>&1
  [ -f "$STATE.done" ] && break
  tail -5 "$O.log" | grep -qE "^R\|[^|]*\|$SEED\|$TEAM\|$TO\|[^|]*\|ok\|" && break
done
grep -aE "^(R|B|P|S|T)\||SCRIPT ERROR" "$O.log" | tr -d "\r" > "$O"; rm -f "$O.log"
