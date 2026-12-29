#!/bin/sh
# Pictures of the worlds, menus and items, side by side. Usage: tests/shots.sh <godot> <folder> [parts]
G="$1"; S="$2"; shift 2
"$G" --headless --path . --check-only --script res://tests/screenshots.gd 2>&1 | grep -A1 'SCRIPT ERROR' && exit 1
for w in ${@:-world menus items}; do
	(timeout 58 "$G" --disable-vsync --path . --resolution 1280x720 --script res://tests/screenshots.gd -- "$S" $w > "$S/$w.log" 2>&1; echo "$w $?") &
done; wait
grep -hE "ERROR" -A2 "$S"/*.log | cut -c1-260 | sort | uniq -c | sort -rn | head -40
