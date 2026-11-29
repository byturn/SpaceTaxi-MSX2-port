#!/usr/bin/env bash
# lvall.sh "A B ..." : lvsteady for many levels with the emulator unthrottled and muted (emulated time is what counts), sequentially
cd "$(dirname "$0")/.."
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
for L in ${1:-A B C D E F G H I J K L M N O P Q R S T U V W X Y}; do
  n=$(( $(printf '%d' "'$L") - 65 ))
  if [ $n -lt 2 ]; then row=2; mask=$((0x40 << n)); elif [ $n -lt 10 ]; then row=3; mask=$((1 << (n-2))); elif [ $n -lt 18 ]; then row=4; mask=$((1 << (n-10))); else row=5; mask=$((1 << (n-18))); fi
  LV=$L ROW=$row MASK=$mask timeout 120 /d/MSX/_openMSX/openmsx.exe -machine Daewoo_CPC-400S -cart build/spacetaxi.rom -romtype ASCII16SRAM2 -command "set save_settings_on_exit false" -command "set master_volume 0" -command "set throttle off" -script tools/lvsec.tcl > build/lvs_$L.log 2>&1
  awk -v L=$L '$1>=36 && $1<=45 {s+=$2;n++} END {printf "%s:%.0f ", L, s/(n?n:1)}' build/sec_$L.txt
done; echo
