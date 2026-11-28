proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 128]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 128 }
array set ::h {}; set ::n 0
proc dump {} {
  incr ::n
  if {$::n > 60} return
  set base [expr {0x$::env(DMAP)}]
  for {set i 0} {$i<125} {incr i} { set v [peek [expr {$base+$i}]]; if {$v} { for {set b 0} {$b<8} {incr b} { if {$v & (0x80>>$b)} { set c [expr {$i*8+$b}]; set r [expr {$c/40}]; if {![info exists ::h($r)]} {set ::h($r) 0}; incr ::h($r) } } } }
}
after time 40 { debug set_bp 0x$::env(FLUSH) {[peek 0xC300]==3} {dump} }
after time 46 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/bdirty.txt" w]; foreach k [lsort -integer [array names ::h]] { puts $f "row $k $::h($k)" }; puts $f "n $::n"; close $f; exit }
