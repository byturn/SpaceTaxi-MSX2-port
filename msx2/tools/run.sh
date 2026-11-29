#!/usr/bin/env bash
# run.sh [tcl script] : openMSX (real BIOS from the Sabotage port's system ROMs) with build/spacetaxi.rom
cd "$(dirname "$0")/.."
S=${1:-tools/shot.tcl}
export OPENMSX_USER_DATA="D:/MSX/__work/_a2sabotage/msx2/build/ud"
timeout ${TMO:-90} /d/MSX/_openMSX/openmsx.exe -machine ${MACHINE:-Daewoo_CPC-400S} $EXTRA -cart build/spacetaxi.rom -romtype KonamiSCC -script $S > build/openmsx.log 2>&1
echo "exit $?"; tail -4 build/openmsx.log
