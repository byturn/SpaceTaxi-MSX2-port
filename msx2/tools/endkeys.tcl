# ending jump, then (from KT) type letters A B and watch the name entry. shots build/shots/k_<t>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 36 { debug set_bp 0x00009D23 {} { poke 0xCD15 25; poke 0xCD21 4; reg PC 0x00009835; debug remove_bp [lindex [debug list_bp] 0 0] } }
foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/k_$t.png"] }
foreach t $::env(KEYT) { after time $t [list press 2 0x40 0.3]; after time [expr {$t+1}] [list press 2 0x80 0.3]; after time [expr {$t+2}] [list press 7 0x80 0.3] }
after time [expr {[lindex $::env(SHOTS) end] + 1}] exit
