set ::log {}
after time 5 { debug set_watchpoint write_mem 0xCC71 {} { set pc [reg PC]; if {$pc != 0x8683 && $pc != 0x8689} { set sp [reg SP]; lappend ::log "[format %.3f [machine_info time]] pc=[format %04X $pc] val=[format %02X [peek 0xCC71]] flag=[peek 0xCD1C] stk=[format %04X [expr {[peek16 $sp]}]] [format %04X [peek16 [expr {$sp+2}]]] [format %04X [peek16 [expr {$sp+4}]]]" } } }
after time 66 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demorng.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
