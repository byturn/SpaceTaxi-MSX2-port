# no input: let the attract mode run; shots build/shots/d_<t>.png
foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/d_$t.png"] }
after time [expr {[lindex $::env(SHOTS) end] + 1}] exit
