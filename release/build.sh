#!/bin/sh
# Makes the download: builds/ChaosLadder-<version>-windows.zip. Usage: release/build.sh <godot>
G="$1"; V="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"; OUT="builds/Chaos Ladder $V"
[ -n "$V" ] || { echo "no version"; exit 1; }
sed -i "s/_version=\"[0-9.]*\"/_version=\"$V.0\"/" export_presets.cfg
mkdir -p "$OUT"; rm -f "$OUT/NOT FOR RELEASE.pck"
timeout 110 "$G" --headless --path . --export-release Windows "$OUT/Chaos Ladder.exe" 2>&1 | grep -iE "error|warn" | sort | uniq -c | head
[ -s "$OUT/Chaos Ladder.exe" ] && [ -s "$OUT/Chaos Ladder.pck" ] || { echo "export failed"; exit 1; }
cp release/READ_ME.txt "$OUT/READ ME.txt"; cp CREDITS.md "$OUT/CREDITS.txt"
"$G" --headless --path . --script res://release/licenses.gd -- "$OUT/LICENSES.txt" > /dev/null 2>&1
[ -s "$OUT/LICENSES.txt" ] || { echo "no licenses"; exit 1; }
# Only the game itself goes out. Anything else in the folder or in the .pck, and there is no release.
python release/check.py "$OUT" || { mv "$OUT/Chaos Ladder.pck" "$OUT/NOT FOR RELEASE.pck"; exit 1; }
python -c "import shutil,sys; shutil.make_archive(sys.argv[1],'zip','builds',sys.argv[2])" "builds/ChaosLadder-$V-windows" "Chaos Ladder $V"
ls -l builds/*.zip "$OUT"
