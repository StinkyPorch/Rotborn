# many.sh <project> <tag> <to> <jobs> "team:seed team:seed ..."  : whole runs from round 1, <jobs> at a time
D="$(cd "$(dirname "$0")"; pwd)"; P="$1"; TAG="$2"; TO="$3"; J="$4"; shift 4
for r in $*; do echo "$r"; done | xargs -P $J -I{} bash -c 'r={}; bash '"$D"'/one.sh "'"$P"'" '"$TAG"' ${r%%:*} ${r##*:} 1 '"$TO"
echo done $TAG
