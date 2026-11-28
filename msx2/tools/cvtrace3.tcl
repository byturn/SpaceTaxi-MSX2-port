proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 8]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 8 }
set ::log {}
proc lg {n} { if {[peek 0xC3E0]==8 && [peek 0xC3A9] >= 218 && [peek 0xC3A9] < 225} { lappend ::log "[format %.3f [machine_info time]] $n A=[format %02X [reg A]] HL=[format %04X [reg HL]] IX=[format %04X [reg IX]] x=[peek 0xC3A9] y=[peek 0xC3AB]" } }
after time 41 {
 foreach {a n} {0x8FF2 entry 0x901A b1 0x903F t2 0x9053 c0 0x906F in 0x907C c1 0x908B rl 0x90A2 cl 0x90B9 no 0x90BB hit 0x9018 cb} {
   debug set_bp $a {[peek 0xC300]==9} "lg $n" } }
after time 43 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/cvtrace3.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
