#!/bin/sh
# Takes two minutes, or the later floors would not be seen. The power curve: average of ten climbs by a bot that takes the best of everything, floor by floor. Usage: tests/curve.sh <godot> [seed]
G="$1"; S="${2:-1}"; OUT="$(mktemp -d)"; i=0
for a in "swordsman 1" "swordsman 1" "swordsman 9" "vanguard 1" "vanguard 9" "spellblade 1" "spellblade 9" "caller 1" "caller 1" "caller 9"; do
	i=$((i+1)); SECS=108 timeout 116 "$G" --headless --fixed-fps 60 --path . --script res://tests/bot.gd -- $((S*10+i)) $a climb > "$OUT/$i.log" 2>&1 &
done
wait
grep -h "ended" "$OUT"/*.log | sed 's/.*| //' | sort | uniq -c
echo "floor climbs lowest% relics damage/health cuts-per-husk seconds-fighting seconds-per-kill gold"
grep -hoE 'F[0-9]+ [0-9]+s low.*gold [0-9]+' "$OUT"/*.log | tr -d ',%s' | awk '{f=substr($1,2)+0; n[f]++; match($0,/low[0-9]+/); l[f]+=substr($0,RSTART+3,RLENGTH-3);
 for(i=1;i<=NF;i++){ if($i~/^r[0-9]+$/)r[f]+=substr($i,2); if($i=="took")d[f]+=$(i+1)/$(i+3); if($i=="cut"&&$(i+1)=="to"){}; if($i=="to"&&$(i+1)=="kill")c[f]+=$(i-2); if($i=="fighting")t[f]+=$(i+1); if($i=="a"&&$(i+1)=="kill")k[f]+=$(i-1); if($i=="gold")g[f]+=$(i+1)}}
 END{for(f=1;f<40;f++)if(n[f])printf "%3d %3d %5.0f %6.1f %6.2f %6.1f %6.0f %6.2f %6.0f\n",f,n[f],l[f]/n[f],r[f]/n[f],d[f]/n[f],c[f]/n[f],t[f]/n[f],k[f]/n[f],g[f]/n[f]}'
rm -r "$OUT"
