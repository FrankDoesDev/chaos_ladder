#!/bin/sh
# Rule checks, real inputs, plus bot climbs with several first weapons, with a new and an experienced
# save, twelve at a time. Takes one to two minutes, and may take longer on a busy computer. Usage: tests/run_all.sh <godot> [seed]
G="$1"; SEED="${2:-1}"; OUT="$(mktemp -d)"
# Stop at once if a script does not compile.
BAD="$(timeout 30 "$G" --headless --path . --check-only --script res://scripts/game.gd 2>&1 | grep -A1 'SCRIPT ERROR')"
[ -n "$BAD" ] && { echo "$BAD"; exit 1; }
# A busy computer must not look like a broken game: wait for a free place, and give each part time.
room() { while [ "$(jobs -rp | wc -l)" -ge 12 ]; do sleep 0.3; done; }
go() { timeout 170 "$G" --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- "$@" > "$OUT/$3_$2_$4.log" 2>&1 || echo "exit $? : $*"; }
for part in rules moves loot wild events kin foes1 foes2 foes3 charms unlocks saves music floors still pound secrets threats holds roof strays footing marks; do room; go "$SEED" longsword 1 $part & done
for t in input pad; do
	room; (timeout 170 "$G" --headless --fixed-fps 60 --path . --script res://tests/$t.gd > "$OUT/$t.log" 2>&1 || echo "$t checks failed") &
done
room; (timeout 170 "$G" --headless --path . --script res://tests/planes.gd -- 8 "$SEED" > "$OUT/planes.log" 2>&1 || echo 'surfaces flicker') &
for c in longsword rapier; do room; go "$SEED" $c 1 climb & done
for c in katana greatsword; do room; go "$SEED" $c 8 climb & done
wait
grep -hE 'FAIL|SCRIPT ERROR|RESULT|ended' -A2 "$OUT"/*.log | grep -vE '^(--|)$' | cut -c1-700
rm -r "$OUT"
