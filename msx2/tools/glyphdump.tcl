# level LV (cheat): histogram of the screen chars + CHR (8x8) and CH6 (6x8) rows of the most frequent non-space chars -> build/glyphdump_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 36 {
  array set h {}
  for {set i 0} {$i<880} {incr i} { set c [peek [expr {0xC400+$i}]]; if {$c != 0x20} { if {![info exists h($c)]} {set h($c) 0}; incr h($c) } }
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/glyphdump_$::env(LV).txt" w]
  foreach c [lsort -command {apply {{a b} {upvar h hh; expr {$hh($b) - $hh($a)}}}} [array names h]] {
    set r8 {}; set r6 {}
    for {set i 0} {$i<8} {incr i} { lappend r8 [format %02X [peek [expr {0xD200+$c*8+$i}]]]; lappend r6 [format %02X [peek [expr {0xE000+$c*8+$i}]]] }
    puts $f [format "%02X n=%d chr8=%s ch6=%s" $c $h($c) $r8 $r6]
  }
  close $f; exit }
