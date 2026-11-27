proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
set ::log {}
after time 52 { debug set_bp 0x78BE {} {lappend ::log "[format %.4f [machine_info time]]:[peek 0xC301]:[peek 0xC302]"} }
after time 55 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::log; close $f; exit }
