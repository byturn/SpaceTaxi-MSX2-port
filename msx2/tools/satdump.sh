#!/usr/bin/env bash
# satdump.sh LETTER : build/sat_<LETTER>.txt
cd "$(dirname "$0")/.."
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
L=$1; n=$(( $(printf '%d' "'$L") - 65 ))
if [ $n -lt 2 ]; then row=2; mask=$((0x40 << n)); elif [ $n -lt 10 ]; then row=3; mask=$((1 << (n-2))); elif [ $n -lt 18 ]; then row=4; mask=$((1 << (n-10))); else row=5; mask=$((1 << (n-18))); fi
LV=$L ROW=$row MASK=$mask timeout 90 /d/MSX/_openMSX/openmsx.exe -machine Daewoo_CPC-400S -cart build/spacetaxi.rom -romtype ASCII16SRAM2 -script tools/satdump.tcl > build/sat_$L.log 2>&1
