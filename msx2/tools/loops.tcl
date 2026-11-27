set ::n 0
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
after time 48 { debug set_bp 0x9D7A {} {incr ::n} }
after time 56 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f "iterations in 8 s: $::n"; close $f }
after time 56.5 { exit }
