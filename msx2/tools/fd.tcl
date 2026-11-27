set ::log {}
after time 29 { debug set_bp 0x8193 {} {set n 0; for {set i 0} {$i<125} {incr i} { set b [peek [expr {0xDD00+$i}]]; while {$b} { incr n [expr {$b & 1}]; set b [expr {$b >> 1}] } }; lappend ::log "[format %.3f [machine_info time]] dq=[peek 0xC30A] full=[peek 0xC30A] bits=$n"} }
after time 32 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
