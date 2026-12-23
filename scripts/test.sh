#!/bin/sh
# eider-smithy's tests.
#
#   sh scripts/test.sh             scripts/build.sh, then every test
#   NOBUILD=1 sh scripts/test.sh   skip scripts/build.sh (the locks are already fetched)
#
# Every tests/*.ei and examples/*/tests/*.ei is run with the toolchain's compiler (`eider run`) and its
# output compared with the .out next to it. The tests in TSAN (they use threads) are then
# built once under ThreadSanitizer and run once each, when $CC can build a TSan program
# (else `skip`). Prints `ok   <test>` or `FAIL <test>` with a diff, then `ALL OK`; exits 1
# on a failure, 2 when there is no usable toolchain (scripts/env.sh).
TSAN=""
here=$(cd "$(dirname "$0")/.." && pwd -P)
if [ -z "$NOBUILD" ]; then
  sh "$here/scripts/build.sh" || exit $?
fi
. "$here/scripts/env.sh"
cd "$here" || exit 1
fail=0
for f in tests/*.ei examples/*/tests/*.ei; do
  [ -f "$f" ] && [ -f "${f%.ei}.out" ] || continue
  got=$(ei run "$f" 2>&1 < /dev/null)
  if [ "$got" = "$(cat "${f%.ei}.out")" ]; then echo "ok   $f"; else echo "FAIL $f"; echo "$got" | diff "${f%.ei}.out" - | head -10; fail=1; fi
done
# smithy-gen on its fixtures (tools/smithy-gen/tests): each model, as IDL and as JSON AST,
# gives the module committed next to it (the .ei). The
# full check against eider-aws's 11 services is scripts/gen-check.sh (it needs api-models-aws).
gen=$here/target/bin/smithy-gen
if [ ! -x "$gen" ]; then
  mkdir -p "$here/target/bin"
  ei build tools/smithy-gen/main.ei -o "$gen" > "$here/target/smithy-gen.log" 2>&1 || { echo "FAIL eiderc build (tools/smithy-gen/main.ei)"; cat "$here/target/smithy-gen.log"; fail=1; }
fi
t=tools/smithy-gen/tests
for c in "weather:smithy:--module weather" "weather:json:--module weather" \
         "echo:smithy:--module echo --service example.echo#EchoB --header $t/echo.header" \
         "echo:json:--module echo --service example.echo#EchoB --header $t/echo.header" \
         "names:smithy:--module names"; do
  [ -x "$gen" ] || break
  name=${c%%:*}; rest=${c#*:}; ext=${rest%%:*}; opts=${rest#*:}
  # shellcheck disable=SC2086
  if "$gen" model $opts "$t/$name.$ext" -o "$here/target/$name.ei" && [ "$(cat "$here/target/$name.ei"; echo .)" = "$(cat "$t/$name.ei"; echo .)" ]; then
    echo "ok   smithy-gen $t/$name.$ext"
  else
    echo "FAIL smithy-gen $t/$name.$ext (differs from $t/$name.ei)"; fail=1
  fi
done
# the example (examples/notes): its client and server are what smithy-gen makes of its model
for side in client server; do
  [ -x "$gen" ] || break
  if "$gen" $side -o "$here/target/notes_$side.ei" examples/notes/model/notes.smithy && [ "$(cat "$here/target/notes_$side.ei"; echo .)" = "$(cat examples/notes/$side.ei; echo .)" ]; then
    echo "ok   smithy-gen $side examples/notes/model/notes.smithy"
  else
    echo "FAIL smithy-gen $side (differs from examples/notes/$side.ei)"; fail=1
  fi
done
# the example with authentication (examples/vault)
for side in client server; do
  [ -x "$gen" ] || break
  if "$gen" $side -o "$here/target/vault_$side.ei" examples/vault/model/vault.smithy && [ "$(cat "$here/target/vault_$side.ei"; echo .)" = "$(cat examples/vault/$side.ei; echo .)" ]; then
    echo "ok   smithy-gen $side examples/vault/model/vault.smithy"
  else
    echo "FAIL smithy-gen $side (differs from examples/vault/$side.ei)"; fail=1
  fi
done
# models whose authentication can't be honoured are refused, for a server and for a client,
# with the message on the model's `// refused:` line
for m in tools/smithy-gen/tests/refused/*.smithy; do
  [ -x "$gen" ] || break
  want=$(sed -n 's/^\/\/ refused: //p' "$m")
  # `// refused for: server`: a client is generated all the same
  sides=$(sed -n 's/^\/\/ refused for: //p' "$m")
  for side in ${sides:-client server}; do
    if got=$("$gen" $side -o "$here/target/refused.ei" "$m" 2>&1); then
      echo "FAIL smithy-gen $side $m (generated, but should be refused)"; fail=1
    elif printf '%s\n' "$got" | grep -qF -- "$want"; then
      echo "ok   smithy-gen $side refuses $m"
    else
      echo "FAIL smithy-gen $side $m: $got"; fail=1
    fi
  done
done
if [ -n "$TSAN" ]; then
  T=$(mktemp -d)
  trap 'rm -rf "$T"' EXIT
  printf 'int main(void) { return 0; }\n' > "$T/probe.c"
  if ${CC:-cc} -fsanitize=thread -o "$T/probe" "$T/probe.c" 2>/dev/null && "$T/probe"; then
    for f in $TSAN; do
      if ! (EIDER_CACHE=off EIDER_CFLAGS="-fsanitize=thread -g"; export EIDER_CACHE EIDER_CFLAGS; ei build "$f" -o "$T/t") > "$T/log" 2>&1; then
        echo "FAIL $f (tsan): build"; cat "$T/log"; fail=1; continue
      fi
      got=$(TSAN_OPTIONS="halt_on_error=1 exitcode=66" "$T/t" < /dev/null 2>&1)
      if [ "$got" = "$(cat "${f%.ei}.out")" ]; then echo "ok   $f (tsan)"; else echo "FAIL $f (tsan)"; echo "$got" | diff "${f%.ei}.out" - | head -20; fail=1; fi
    done
  else
    echo "skip tsan runs ($TSAN): ${CC:-cc} cannot build a -fsanitize=thread program"
  fi
fi
[ $fail = 0 ] && echo "ALL OK"
exit $fail
