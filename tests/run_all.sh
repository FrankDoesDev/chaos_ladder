#!/bin/sh
# Rule checks, real inputs, plus bot climbs with several first weapons, with a new and an experienced
# save, side by side. Takes under a minute. Usage: tests/run_all.sh <godot> [seed]
G="$1"; SEED="${2:-1}"; OUT="$(mktemp -d)"
# Stop at once if a script does not compile.
BAD="$(timeout 30 "$G" --headless --path . --check-only --script res://scripts/game.gd 2>&1 | grep -A1 'SCRIPT ERROR')"
[ -n "$BAD" ] && { echo "$BAD"; exit 1; }
go() { timeout 58 "$G" --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- "$@" > "$OUT/$3_$2_$4.log" 2>&1 || echo "exit $? : $*"; }
for part in rules moves loot wild events kin foes1 foes2 foes3 charms unlocks saves music floors still pound secrets threats holds roof strays footing marks; do go "$SEED" longsword 1 $part & done
for t in input pad; do
	(timeout 50 "$G" --headless --fixed-fps 60 --path . --script res://tests/$t.gd > "$OUT/$t.log" 2>&1 || echo "$t checks failed") &
done
(timeout 55 "$G" --headless --path . --script res://tests/planes.gd -- 8 "$SEED" > "$OUT/planes.log" 2>&1 || echo 'surfaces flicker') &
for c in longsword rapier; do go "$SEED" $c 1 climb & done
for c in katana greatsword; do go "$SEED" $c 8 climb & done
wait
grep -hE 'FAIL|SCRIPT ERROR|RESULT|ended' -A2 "$OUT"/*.log | grep -vE '^(--|)$' | cut -c1-700
rm -r "$OUT"
