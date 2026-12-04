#!/bin/zsh
# Liveprog parameter gate, offline: every bundled script's header parameters parse, setting each
# one changes exactly one line of the script to the new value, and names match whole words only.
set -u
cd "$(dirname "$0")/.."
CONF=$PWD/build/DerivedData/Build/Products/Debug/jdspconf
TMP=$(mktemp -d)
trap 'rm -rf ${TMP:?}' EXIT
PASS=0; FAIL=0
result() { if [[ $2 == 0 ]]; then echo "PASS  $1"; PASS=$((PASS+1)); else echo "FAIL  $1"; FAIL=$((FAIL+1)); fi; }

SCRIPTS=0; PARAMS=0; BAD=0
for f in Resources/Library/liveprog/*.eel; do
  list=$($CONF liveprog-params "$f")
  [[ -z $list ]] && continue
  SCRIPTS=$((SCRIPTS+1))
  while IFS=$'\t' read -r name value default range label; do
    PARAMS=$((PARAMS+1))
    value=${value#value }
    [[ $value == - ]] && { BAD=$((BAD+1)); echo "      no value to change: $(basename $f) $name"; continue; }
    max=${${range%% *}#*...}
    $CONF liveprog-params "$f" "$name=$max" > $TMP/out.eel || { BAD=$((BAD+1)); continue; }
    changed=$(diff "$f" $TMP/out.eel | grep -c '^>')
    now=$($CONF liveprog-params $TMP/out.eel | awk -F'\t' -v n="$name" '$1 == n { sub(/^value /, "", $2); print $2 }')
    # The value is already at max, or exactly one line now holds it.
    if ! { { [[ $changed == 0 && $value == $now ]] || [[ $changed == 1 ]]; } && awk -v a="$now" -v b="$max" 'BEGIN { exit !(a + 0 == b + 0) }'; }; then
      BAD=$((BAD+1)); echo "      $(basename $f) $name: set $max, now $now, $changed lines changed"
    fi
  done <<< "$list"
done
(( SCRIPTS >= 24 && PARAMS >= 100 )); result "$SCRIPTS bundled scripts declare $PARAMS parameters" $?
(( BAD == 0 )); result "each one can be set, changing one line to the new value" $?

cat > $TMP/words.eel <<'S'
bass:2<0,10,1>Bass
mix:0.5<0,1,0.1>Mix
@init
xbass = 7;
a.bass = 8;
bass = 2;
mix = 0.50;
S
$CONF liveprog-params $TMP/words.eel bass=5 > $TMP/w2.eel
grep -q '^xbass = 7;$' $TMP/w2.eel && grep -q '^a.bass = 8;$' $TMP/w2.eel && grep -q '^bass = 5;$' $TMP/w2.eel
result "a name matches whole words only (xbass and a.bass untouched)" $?
$CONF liveprog-params $TMP/words.eel mix=0.3 | grep -q '^mix = 0.30;$'
result "a fractional step is written with two decimals, as RootlessJamesDSP does" $?
! $CONF liveprog-params $TMP/words.eel nothere=1 2>/dev/null
result "an undeclared name is refused" $?

echo "$PASS passed, $FAIL failed"
exit $(( FAIL > 0 ))
