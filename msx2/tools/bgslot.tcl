proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 4 32]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 4 32 }
array set ::d {}; array set ::n {}
set ::t0 0
after time 40 {
  debug set_bp 0x$::env(S) {[peek 0xC300]==9} { set ::t0 [machine_info time]; set ::cur [peek 0xC3E0] }
  debug set_bp 0x$::env(N) {[peek 0xC300]==9} { set k [peek 0xC3E0]; if {![info exists ::d($k)]} {set ::d($k) 0; set ::n($k) 0}; set ::d($k) [expr {$::d($k)+[machine_info time]-$::t0}]; incr ::n($k) }
}
after time 46 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/bgslot.txt" w]; foreach k [lsort -integer [array names ::d]] { puts $f [format "slotbit %d n=%d avg %.3f ms" $k $::n($k) [expr {1000*$::d($k)/$::n($k)}]] }; close $f; exit }
