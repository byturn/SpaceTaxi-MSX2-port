proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 8]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 8 }
set ::log {}
proc lg {n} { if {[peek 0xC3E0]==8} { lappend ::log "[format %.3f [machine_info time]] $n x=[peek 0xC3A9] y=[peek 0xC3AB] r0=[peek 0xC31A] r1=[peek 0xC31B] c0=[peek 0xC31C] c1=[peek 0xC31D] blk=[peek 0xC3E8]" } }
after time 42 {
 debug set_bp 0x8FF2 {[peek 0xC300]==9} {lg approx}
 debug set_bp 0x90BB {[peek 0xC300]==9} {lg approx_hit}
 debug set_bp 0x90B9 {[peek 0xC300]==9} {lg approx_no}
 debug set_bp 0x91B2 {[peek 0xC300]==9} {lg one_hit}
 debug set_bp 0x91B0 {[peek 0xC300]==9} {lg one_no}
}
after time 43 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/cvtrace.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
