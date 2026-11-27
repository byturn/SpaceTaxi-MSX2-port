set ::g {}
after time 50 { debug set_bp 0x82A7 {} {lappend ::g [format %02X [reg A]]} }
after time 52 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::g; close $f; exit }
