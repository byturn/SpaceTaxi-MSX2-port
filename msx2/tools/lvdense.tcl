# env ROW MASK (CTRL+letter), SHOTS: dense screenshots after the level started -> build/shots/y_<t>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/y_$t.png"] }
after time [expr {[lindex $::env(SHOTS) end] + 1}] exit
