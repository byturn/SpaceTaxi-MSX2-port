set ::log {}
after time 29 { debug set_bp 0x7818 {} {lappend ::log "[format %.4f [machine_info time]]:[peek 0xC301]:[peek 0xC302]"} }
after time 30 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::log; close $f; exit }
