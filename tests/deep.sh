#!/bin/sh
# How hard is the tower further up? Bots start there with the loot of a climb. RELICS is how many they found per floor: 2 for a hurried climb (the default), 5 for one that opens everything.
# Usage: RELICS=5 tests/deep.sh <godot> <floors...>
G="$1"; shift; OUT="$(mktemp -d)"
for st in $@; do for sd in 1 2 3; do
	START=$st timeout 58 "$G" --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- $sd longsword 5 climb > "$OUT/$st.$sd.log" 2>&1 &
done; done; wait
grep -hE "FAIL|SCRIPT ERROR" "$OUT"/*.log
for st in $@; do for sd in 1 2 3; do echo "from $st: $(grep -h "ended" "$OUT/$st.$sd.log" | sed 's/.*| //')"; done; done
grep -hoE 'F[0-9]+ [0-9]+s low.*gold [0-9]+' "$OUT"/*.log | sort -V
rm -r "$OUT"
