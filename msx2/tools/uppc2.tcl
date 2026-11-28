proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 14 [list press 8 0x20 1]
array set ::cnt {}
after time 17 { debug set_bp 0x7950 {} { set r [format %04X [expr {[peek [reg SP]] + 256*[peek [expr {[reg SP]+1}]]}]]; incr ::cnt($r) } }
after time 19 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach k [array names ::cnt] { puts $f "$k $::cnt($k)" }; close $f; exit }
