#!/bin/sh
# smithy-gen against eider-aws: generates the 11 service modules eider-aws ships and compares
# each, byte for byte, with eider-aws's committed <module>.ei (which eider-aws's
# scripts/codegen.py wrote from the same models): `git show $EIDER_AWS_REF:<module>.ei`
# (EIDER_AWS_REF defaults to HEAD; set it empty to compare with the working tree's files).
#
#   sh scripts/gen-check.sh [api-models-aws checkout] [eider-aws checkout]
#
# The models: the first argument, else $API_MODELS_AWS, else target/api-models-aws, fetched
# there at the commit tools/smithy-gen/aws.ei names (MODELS_PIN; network, once). eider-aws:
# the second argument, else $EIDER_AWS, else ../eider-aws. Builds target/bin/smithy-gen
# first (scripts/env.sh's toolchain). Prints `same <module>` or `DIFF <module>` with the first
# line that differs, and the time the generation took; exits 1 on a difference.
set -e
here=$(cd "$(dirname "$0")/.." && pwd -P)
. "$here/scripts/env.sh"
pin=$(sed -n 's/^pub const MODELS_PIN: str = "\(.*\)"$/\1/p' "$here/tools/smithy-gen/aws.ei")
models=${1:-${API_MODELS_AWS:-}}
if [ -z "$models" ]; then
  models=$here/target/api-models-aws
  if [ "$(git -C "$models" rev-parse HEAD 2>/dev/null)" != "$pin" ]; then
    echo "fetching api-models-aws at $pin into $models"
    rm -rf "$models"
    git init -q "$models"
    git -C "$models" fetch -q --depth 1 https://github.com/aws/api-models-aws.git "$pin"
    git -C "$models" checkout -q FETCH_HEAD
  fi
fi
awsdir=${2:-${EIDER_AWS:-$here/../eider-aws}}
[ -d "$models/models" ] || die "$models is not an api-models-aws checkout"
[ -f "$awsdir/sts.ei" ] || die "$awsdir is not an eider-aws checkout"

mkdir -p "$here/target/bin"
eider_pkg -C "$here/tools/smithy-gen" fetch > "$here/target/fetch.log" 2>&1 || { cat "$here/target/fetch.log"; exit 1; }
ei build "$here/tools/smithy-gen/main.ei" -o "$here/target/bin/smithy-gen" > "$here/target/smithy-gen.log" 2>&1 || { cat "$here/target/smithy-gen.log"; exit 1; }

out=$here/target/gen-check
rm -rf "$out"
mkdir -p "$out"
t0=$(date +%s%N)
"$here/target/bin/smithy-gen" aws "$models" -o "$out" > "$out.log"
t1=$(date +%s%N)

# the first line where two files differ (python3 when there is one; else just that they do)
first_diff() {
  if command -v python3 >/dev/null 2>&1; then
    python3 -I -c '
import sys
a = open(sys.argv[1], "rb").read().split(b"\n")
b = open(sys.argv[2], "rb").read().split(b"\n")
for i in range(max(len(a), len(b))):
    x = a[i] if i < len(a) else b"<end of file>"
    y = b[i] if i < len(b) else b"<end of file>"
    if x != y:
        print("  line %d" % (i + 1))
        print("  eider-aws:  %s" % x.decode("utf-8", "replace")[:200])
        print("  smithy-gen: %s" % y.decode("utf-8", "replace")[:200])
        break
' "$1" "$2"
  fi
}
same() {
  if command -v cmp >/dev/null 2>&1; then cmp -s "$1" "$2"; return; fi
  [ "$(cat "$1"; echo .)" = "$(cat "$2"; echo .)" ]
}

ref=${EIDER_AWS_REF-HEAD}
fail=0
for f in "$out"/*.ei; do
  m=$(basename "$f" .ei)
  want=$awsdir/$m.ei
  if [ -n "$ref" ]; then
    want=$out/$m.ei.want
    git -C "$awsdir" show "$ref:$m.ei" > "$want" || die "no $m.ei at $ref in $awsdir"
  fi
  if same "$want" "$f"; then echo "same $m"; else echo "DIFF $m"; first_diff "$want" "$f"; fail=1; fi
done
echo "compared with eider-aws ${ref:-working tree} ($awsdir)"
n=$(ls "$out"/*.ei | wc -l)
echo "$n modules generated in $(( (t1 - t0) / 1000000 )) ms (api-models-aws $pin)"
[ $fail = 0 ] && echo "ALL SAME"
exit $fail
