# env KEYS "t mask dur ..." (row 8 keys), SHOTS times -> build/shots/k_<t>.png (no fire presses)
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach {t m d} $::env(KEYS) { after time $t [list press 8 $m $d] }
foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/k_$t.png"] }
after time [expr {[lindex $::env(SHOTS) end] + 0.5}] { exit }
