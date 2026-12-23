#!/bin/sh
# smithy-gen against eider-aws: generates the 13 service modules eider-aws ships, and its
# protocol test clients (tests/protocol/{json10,json11,query,restjson,restxml,ec2,rpcv2}.ei) and test
# programs (tests/protocol_<module>_test.ei and .out), and compares each, byte for byte,
# with eider-aws's committed file:
# `git show $EIDER_AWS_REF:<file>` (EIDER_AWS_REF defaults to HEAD; set it empty to compare
# with the working tree's files).
#
#   sh scripts/gen-check.sh [api-models-aws checkout] [eider-aws checkout] [smithy checkout]
#
# The models: the first argument, else $API_MODELS_AWS, else target/api-models-aws, fetched
# there at the commit tools/smithy-gen/aws.ei names (MODELS_PIN; network, once). eider-aws:
# the second argument, else $EIDER_AWS, else ../eider-aws. Smithy (its protocol test models):
# the third argument, else $SMITHY_SRC, else target/smithy, fetched at aws.ei's SMITHY_PIN.
# The protocol clients and tests are generated twice: from the .smithy files, and from
# scripts/smithy-ast.ei's JSON AST of them. Builds target/bin/smithy-gen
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
spin=$(sed -n 's/^pub const SMITHY_PIN: str = "\(.*\)"$/\1/p' "$here/tools/smithy-gen/aws.ei")
smithy=${3:-${SMITHY_SRC:-}}
if [ -z "$smithy" ]; then
  smithy=$here/target/smithy
  if [ "$(git -C "$smithy" rev-parse HEAD 2>/dev/null)" != "$spin" ]; then
    echo "fetching smithy at $spin into $smithy"
    rm -rf "$smithy"
    git init -q "$smithy"
    git -C "$smithy" fetch -q --depth 1 https://github.com/smithy-lang/smithy.git "$spin"
    git -C "$smithy" checkout -q FETCH_HEAD
  fi
fi
[ -d "$smithy/smithy-aws-protocol-tests/model" ] || die "$smithy is not a smithy checkout"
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
mkdir -p "$out/protocol" "$out/protocol-ast" "$out/tests" "$out/tests-ast"
"$here/target/bin/smithy-gen" aws-protocol-tests "$smithy" -o "$out/protocol" --tests "$out/tests" >> "$out.log"
files=$(find "$smithy/smithy-aws-protocol-tests/model" "$smithy/smithy-protocol-tests/model" -name '*.smithy' | LC_ALL=C sort)
# shellcheck disable=SC2086
ei run "$here/scripts/smithy-ast.ei" -- --flatten "$out/protocol-tests.json" $files
"$here/target/bin/smithy-gen" aws-protocol-tests "$out/protocol-tests.json" -o "$out/protocol-ast" --tests "$out/tests-ast" >> "$out.log"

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
# check <generated file> <its path in eider-aws> <label>
check() {
  want=$awsdir/$2
  if [ -n "$ref" ]; then
    want=$1.want
    git -C "$awsdir" show "$ref:$2" > "$want" || die "no $2 at $ref in $awsdir"
  fi
  if same "$want" "$1"; then echo "same $3"; else echo "DIFF $3"; first_diff "$want" "$1"; fail=1; fi
}
for f in "$out"/*.ei; do
  m=$(basename "$f" .ei)
  check "$f" "$m.ei" "$m"
done
for m in json10 json11 query restjson restxml ec2 rpcv2; do
  check "$out/protocol/$m.ei" "tests/protocol/$m.ei" "tests/protocol/$m (.smithy)"
  check "$out/protocol-ast/$m.ei" "tests/protocol/$m.ei" "tests/protocol/$m (JSON AST)"
  for f in "protocol_${m}_test.ei" "protocol_${m}_test.out"; do
    check "$out/tests/$f" "tests/$f" "tests/$f (.smithy)"
    check "$out/tests-ast/$f" "tests/$f" "tests/$f (JSON AST)"
  done
done
echo "compared with eider-aws ${ref:-working tree} ($awsdir)"
n=$(ls "$out"/*.ei | wc -l)
echo "$n modules generated in $(( (t1 - t0) / 1000000 )) ms (api-models-aws $pin); protocol clients from smithy $spin"
[ $fail = 0 ] && echo "ALL SAME"
exit $fail
