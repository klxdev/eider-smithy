#!/bin/sh
# Smithy's protocol tests, server cases, against generated servers (restJson1, awsJson1_0,
# awsJson1_1), compared with tests/server-protocol/<name>.out, which lists what passes, what
# fails and what is skipped. `--update` rewrites those files.
#
#   sh scripts/server-protocol.sh [--update] [smithy checkout]
#
# Smithy: the argument, else $SMITHY_SRC, else target/smithy (scripts/gen-check.sh fetches it).
set -e
here=$(cd "$(dirname "$0")/.." && pwd -P)
update=
if [ "$1" = "--update" ]; then update=1; shift; fi
NOBUILD=1
. "$here/scripts/env.sh"
smithy=${1:-${SMITHY_SRC:-$here/target/smithy}}
[ -e "$smithy" ] || die "no smithy checkout at $smithy"
out=$here/target/server-protocol
mkdir -p "$out" "$here/tests/server-protocol"
eider_pkg -C "$here/tools/smithy-gen" fetch > "$here/target/fetch.log" 2>&1 || { cat "$here/target/fetch.log"; exit 1; }
ei build "$here/tools/smithy-gen/main.ei" -o "$here/target/bin/smithy-gen" > "$here/target/smithy-gen.log" 2>&1 || { cat "$here/target/smithy-gen.log"; exit 1; }
"$here/target/bin/smithy-gen" server-tests "$smithy" "$out"
fail=0
for n in json10 json11 restjson validation rpcv2; do
  # built beside the example, whose manifest grants what a server needs
  cp "$out/server_$n.ei" "$here/examples/notes/target_server_$n.ei"
  (cd "$here" && ei run "examples/notes/target_server_$n.ei" > "$out/$n.out" 2>&1 < /dev/null) || true
  rm "$here/examples/notes/target_server_$n.ei"
  echo "$n: $(grep -c '^ok ' "$out/$n.out") ok, $(grep -c '^FAIL' "$out/$n.out") fail, $(grep -c '^skip' "$out/$n.out") skip"
  if [ -n "$update" ]; then cp "$out/$n.out" "$here/tests/server-protocol/$n.out"
  elif [ "$(cat "$out/$n.out")" != "$(cat "$here/tests/server-protocol/$n.out")" ]; then
    echo "DIFF $n (tests/server-protocol/$n.out)"; fail=1
  fi
done
exit $fail
