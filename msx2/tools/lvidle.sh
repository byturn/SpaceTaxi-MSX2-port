#!/usr/bin/env bash
# lvidle.sh "A B ..." : syncs in 8 s (38..46 s) of a level with NO input after the start (deterministic) -> build/si_<L>.txt
cd "$(dirname "$0")/.."
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
for L in $1; do
  n=$(( $(printf '%d' "'$L") - 65 ))
  if [ $n -lt 2 ]; then row=2; mask=$((0x40 << n)); elif [ $n -lt 10 ]; then row=3; mask=$((1 << (n-2))); elif [ $n -lt 18 ]; then row=4; mask=$((1 << (n-10))); else row=5; mask=$((1 << (n-18))); fi
  LV=$L ROW=$row MASK=$mask timeout 100 /d/MSX/_openMSX/openmsx.exe -machine Daewoo_CPC-400S -cart build/spacetaxi.rom -romtype ASCII16SRAM2 -command "set save_settings_on_exit false" -command "set master_volume 0" -script tools/lvidle.tcl > build/lvi_$L.log 2>&1 &
done
wait
for L in $1; do echo -n "$L $(head -1 build/si_$L.txt) | "; done; echo
