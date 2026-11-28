proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 20 [list press 8 64 1000]
after time 24 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach a {0xC800 0xC810 0xC900 0xCA00 0xCBE0} { set v ""; for {set i 0} {$i<16} {incr i} { append v [format "%02X " [peek [expr {$a+$i}]]] }; puts $f "$a: $v" }; puts $f "bg [peek 0xC121] brd [peek 0xC120]"; close $f; exit }
