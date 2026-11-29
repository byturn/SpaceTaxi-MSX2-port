# start a game (level A), at t=36 arm a breakpoint at MAIN_LOOP; there: set the level counter / mode and continue at EXIT_DISPATCH. shots -> build/shots/j_<t>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 36 { debug set_bp 0x9D7A {} { poke 0xCD15 $::env(CNT); poke 0xCD21 $::env(MODE); reg PC 0x988B; debug remove_bp [lindex [debug list_bp] 0 0] } }
foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/j_$t.png"] }
after time 60 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/scr60.txt" w]
  set l ""
  for {set i 0} {$i < 1000} {incr i} { append l [format %02X [peek [expr {0xC400+$i}]]] }
  puts $f $l
  set l ""
  for {set i 0} {$i < 1000} {incr i} { append l [format %02X [peek [expr {0xC800+$i}]]] }
  puts $f $l
  puts $f "bg=[peek 0xF2FB] inst=[peek 0xC398] "
  set l ""
  for {set i 0} {$i < 32} {incr i} { append l [format %02X [debug read "VDP palette" $i]] " " }
  puts $f $l
  close $f }
after time [expr {[lindex $::env(SHOTS) end] + 1}] exit
