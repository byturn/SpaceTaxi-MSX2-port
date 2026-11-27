# usage: tools/run.sh tools/shot.tcl   (env SHOT_AT = seconds, SHOT_OUT = png path)
set at 20
if {[info exists ::env(SHOT_AT)]} { set at $::env(SHOT_AT) }
set out "D:/MSX/__work/_spacetaxi/msx2/build/shots/shot.png"
if {[info exists ::env(SHOT_OUT)]} { set out $::env(SHOT_OUT) }
after time $at { screenshot $out; after time 0.5 { exit } }
