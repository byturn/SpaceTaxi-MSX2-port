proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
after time $::env(AT) {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/scr.txt" w]
  for {set i 0} {$i<1000} {incr i} { puts $f [format "%02X %X" [peek [expr {0xC400+$i}]] [peek [expr {0xC800+$i}]]] }
  close $f }
after time [expr {$::env(AT)+0.5}] { exit }
