#!/usr/bin/env bash
# lvsteady.sh "A B ..." [msx2 dir] : steady-state engine syncs per second (average over 36..45 s of emulated time, level started with the cheat, the taxi idle)
D=${2:-$(dirname "$0")/..}
cd "$D"
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
for L in $1; do
  n=$(( $(printf '%d' "'$L") - 65 ))
  if [ $n -lt 2 ]; then row=2; mask=$((0x40 << n)); elif [ $n -lt 10 ]; then row=3; mask=$((1 << (n-2))); elif [ $n -lt 18 ]; then row=4; mask=$((1 << (n-10))); else row=5; mask=$((1 << (n-18))); fi
  LV=$L ROW=$row MASK=$mask timeout 100 /d/MSX/_openMSX/openmsx.exe -machine Daewoo_CPC-400S -cart build/spacetaxi.rom -romtype ASCII16SRAM2 -command "set master_volume 0" -script /d/MSX/__work/_spacetaxi/msx2/tools/lvsec.tcl > build/lvs_$L.log 2>&1 &
done
wait
for L in $1; do awk -v L=$L '$1>=36 && $1<=45 {s+=$2;n++} END {printf "%s:%.0f ", L, s/(n?n:1)}' build/sec_$L.txt; done; echo
