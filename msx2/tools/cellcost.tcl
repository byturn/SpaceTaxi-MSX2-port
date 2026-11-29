proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::log {}
after time 40 {
  debug set_bp 0x$::env(FLUSH) {[peek 0xC300]==3} { set ::t0 [machine_info time]; set ::cnt [expr {[peek 0xC3F8]+256*[peek 0xC3F9]}] }
  debug set_bp 0x$::env(MUSE) {[peek 0xC300]==3} { lappend ::log "$::cnt [expr {1000*([machine_info time]-$::t0)}]" }
}
after time 44 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/cellcost.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
