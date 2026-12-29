#!/bin/sh
# How hard is the tower further up? Bots start there with the loot of a usual climb.
# Usage: tests/deep.sh <godot> <floors...>
G="$1"; shift; OUT="$(mktemp -d)"
for st in $@; do for sd in 1 2; do
	START=$st timeout 58 "$G" --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- $sd swordsman 5 climb > "$OUT/$st.$sd.log" 2>&1 &
done; done; wait
grep -E "FAIL|SCRIPT ERROR|ended" -A1 "$OUT"/*.log | sed "s#$OUT/##" | cut -c1-900
rm -r "$OUT"
