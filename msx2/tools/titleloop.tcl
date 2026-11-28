set ::log {}
after time 19 { 
 debug set_bp 0x8980 {[peek 0xC300]==1} { lappend ::log "[format %.3f [machine_info time]] L" }
 debug set_bp 0x8986 {[peek 0xC300]==1} { lappend ::log "[format %.3f [machine_info time]] a" }
 debug set_bp 0x898F {[peek 0xC300]==1} { lappend ::log "[format %.3f [machine_info time]] b" } }
after time 21 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/titleloop.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
