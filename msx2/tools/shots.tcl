# env TIMES "t1 t2 ...", no key presses: screenshots of the title -> build/shots/t_<t>.png
foreach t $::env(TIMES) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/t_$t.png"] }
after time [expr {[lindex $::env(TIMES) end] + 0.5}] { exit }
