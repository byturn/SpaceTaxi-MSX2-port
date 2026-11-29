#!/usr/bin/env bash
# lvcost.sh "A B ..." [msx2 dir] : CPU ms per engine sync (36..42 s), busy = not halted in frame_sync (60 Hz frame = 16.7 ms)
D=${2:-$(dirname "$0")/..}
cd "$D"
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
for L in $1; do
  n=$(( $(printf '%d' "'$L") - 65 ))
  if [ $n -lt 2 ]; then row=2; mask=$((0x40 << n)); elif [ $n -lt 10 ]; then row=3; mask=$((1 << (n-2))); elif [ $n -lt 18 ]; then row=4; mask=$((1 << (n-10))); else row=5; mask=$((1 << (n-18))); fi
  LV=$L ROW=$row MASK=$mask timeout 200 /d/MSX/_openMSX/openmsx.exe -machine Daewoo_CPC-400S -cart build/spacetaxi.rom -romtype ASCII16SRAM2 -command "set save_settings_on_exit false" -command "set master_volume 0" -script /d/MSX/__work/_spacetaxi/msx2/tools/lvcost.tcl > build/lvc_$L.log 2>&1 &
done
wait
for L in $1; do echo -n "$L:$(sed 's/.*ms_per_sync=//' build/cost_$L.txt) "; done; echo
