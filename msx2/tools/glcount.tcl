proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 41 {
  array set cnt {}
  for {set i 0} {$i<1000} {incr i} { set g [peek [expr {0xC400+$i}]]; if {![info exists cnt($g)]} {set cnt($g) 0}; incr cnt($g) }
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/glc_$::env(LV).txt" w]
  foreach k [lsort -integer [array names cnt]] { puts $f [format "%02X %d" $k $cnt($k)] }
  puts $f "pages_arm=[peek 0xC3FC] "
  close $f; exit }
