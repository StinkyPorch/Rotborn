# godot.sh <project> <save-name> <godot args...>  : runs the game with its own save folder. Needs GODOT (the console exe).
: "${GODOT:?set GODOT to the Godot console exe}"
S="${ROTBORN_TMP:-${TMPDIR:-/tmp}/rotborn}"; P="$1"; N="$2"; shift 2
mkdir -p "$S/saves/$N"; export APPDATA="$(cygpath -w "$S/saves/$N" 2>/dev/null || echo "$S/saves/$N")"
cd "$P" && exec timeout ${T:-75} "$GODOT" --path . "$@"
