proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 44 {
  array set h {}
  for {set i 0} {$i<1000} {incr i} { set g [peek [expr {0xC400+$i}]]; if {$g==0x20} continue; set c [expr {[peek [expr {0xC800+$i}]] & 15}]; if {![info exists h($c)]} {set h($c) 0}; incr h($c) }
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/colhist2.txt" w]
  foreach k [lsort -integer [array names h]] { puts $f "$k $h($k)" }
  puts $f "sprite colours: [peek 0xC127] [peek 0xC128] [peek 0xC129] [peek 0xC12A] [peek 0xC12B] [peek 0xC12C] [peek 0xC12D] [peek 0xC12E]"
  close $f; exit }
