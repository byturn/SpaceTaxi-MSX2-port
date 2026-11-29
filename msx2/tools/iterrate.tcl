proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::it 0; set ::sy 0; set ::hist {}
after time 40 {
  debug set_bp 0x$::env(ML) {[peek 0xC300]==1} { incr ::it }
  debug set_bp 0x$::env(WV) {} { incr ::sy }
}
after time 46 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/iterrate.txt" w]; puts $f "iterations [expr {$::it/6.0}]/s  syncs [expr {$::sy/6.0}]/s"; close $f; exit }
