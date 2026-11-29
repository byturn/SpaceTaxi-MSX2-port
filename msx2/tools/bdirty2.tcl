proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::log {}
after time 40 { debug set_bp 0x$::env(FLUSH) {[peek 0xC300]==3} { lappend ::log "[format %.3f [machine_info time]] cnt=[expr {[peek 0xC3F8]+256*[peek 0xC3F9]}] pend=[peek 0xC3F7] full=[peek 0xC30A] pages=[peek 0xC3FD]" } }
after time 46 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/bdirty2.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
