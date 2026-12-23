# upg.sh <project> <tag> [heroes...]  : the upgrade bench: x1, x3 and builds of every hero, in runs under 75 s
D="$(cd "$(dirname "$0")"; pwd)"; S="${ROTBORN_TMP:-${TMPDIR:-/tmp}/rotborn}"; P="$1"; TAG="$2"; shift 2
export SKIP="Swift boots,Lodestone,Feather cloak,Prospector,Scavenger,Fleet foot,Scholar,Gilded touch,Dragon's hoard,Boots of the gale,Second wind,Second heart"
mkdir -p "$S/balance/out"
for h in ${*:-delver huntress sellsword witch bulwark emily reaper}; do for st in 1 3; do for part in 0 1 2; do
  PART=$part/3 HERO=$h STACKS=$st ONLY=$([ $st = 1 ] && echo "x1" || echo "x3,B:") T=75 bash "$D/godot.sh" "$P" balance_u --headless --fixed-fps 30 -s "$(cygpath -m "$D" 2>/dev/null || echo "$D")/upg.gd" 2>&1 | grep --line-buffered -aE "^U\||SCRIPT ERROR"
done; done; done > "$S/balance/out/upg_$TAG.txt"
