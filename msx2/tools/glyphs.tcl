proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
set ::g {}
after time 50 { debug set_bp 0x81EA {} {lappend ::g [peek 0xC318]} }
after time 52 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::g; close $f }
after time 52.5 { exit }
