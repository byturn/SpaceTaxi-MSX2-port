#!/usr/bin/env bash
# collcost.sh "P 4 32" : average time of one collide_calc (and its phases) on a level (letter row mask)
cd "$(dirname "$0")/.."
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
set -- $1
g() { grep "^$1: EQU" build/$2.sym | sed 's/.*0x0000//'; }
CC=$(g collide_calc core) GA=$(g cv_gather collcode) BG=$(g cv_bg collcode) SS=$(g cv_ss collcode) EN=$(g cc_end core)
ROW=$2 MASK=$3 CC=$CC GA=$GA BG=$BG SS=$SS EN=$EN timeout 100 /d/MSX/_openMSX/openmsx.exe -machine Daewoo_CPC-400S -cart build/spacetaxi.rom -romtype ASCII16SRAM2 -command "set save_settings_on_exit false" -command "set master_volume 0" -command "set throttle off" -script tools/collcost.tcl >/dev/null 2>&1
cat build/collcost.txt
