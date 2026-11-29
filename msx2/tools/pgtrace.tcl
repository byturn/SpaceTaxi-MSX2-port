proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
set ::f [open D:/MSX/__work/_spacetaxi/msx2/build/pgtrace.txt w]
set ::pd [lindex $::env(PD) 0]
debug set_bp $::pd {} { puts $::f "t=[format %.2f [machine_info time]] pages_decide arm=[peek 0xC3FE] on=[peek 0xC3FD] dirty=[expr {[peek 0xC3F8]+256*[peek 0xC3F9]}]" }
after time 40 { close $::f; exit }
