#!/usr/bin/env bash
# pcollcost.sh : average time of one collide_calc in level P (collprof.tcl)
cd "$(dirname "$0")/.."
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
g() { grep "^$1: EQU" build/core.sym | sed 's/.*0x0000//'; }
CC=$(g collide_calc) GA=$(g cv_gather) BG=$(g cv_bg) SS=$(g cv_ss)
EN=$(grep "^collide_calc" -n build/core.sym >/dev/null; g collide_end)
echo "CC=$CC GA=$GA BG=$BG SS=$SS EN=$EN"
