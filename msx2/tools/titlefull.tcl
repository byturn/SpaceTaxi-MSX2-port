set ::log {}
after time 12 { debug set_watchpoint write_mem 0xC3F9 {} { set v [expr {[peek 0xC3F9]*256+[peek 0xC3F8]}]; if {$v > 100} { lappend ::log "[format %.2f [machine_info time]] pc=[format %04X [reg PC]] cnt=$v" } } }
after time 45 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/titlefull.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
