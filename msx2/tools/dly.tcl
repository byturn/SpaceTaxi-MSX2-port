set ::log {}
after time 29 { debug set_bp 0x781E {} {lappend ::log "[format %.3f [machine_info time]] X=[reg C] ret=[format %04X [expr {[peek [expr {[reg SP]}]] + 256*[peek [expr {[reg SP]+1}]]}]]"} }
after time 31 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
