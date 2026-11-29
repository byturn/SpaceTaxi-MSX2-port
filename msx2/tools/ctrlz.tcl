# hold CTRL+Z and start a game: the ending must come. shots build/shots/z_<t>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 0x80]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 40 { keymatrixup 6 2; keymatrixup 5 0x80 }
foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/z_$t.png"] }
after time [expr {[lindex $::env(SHOTS) end] + 1}] exit
