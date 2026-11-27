set ::log {}
after time 29 { debug set_bp 0x80F1 {} {lappend ::log [format %.4f [machine_info time]]} }
after time 31 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::log; close $f; exit }
