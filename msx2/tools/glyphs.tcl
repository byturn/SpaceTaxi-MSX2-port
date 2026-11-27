set ::g {}
after time 29 { debug set_bp [expr {$::env(CG)}] {} {set c [peek 0xC318]; set s ""; for {set i 0} {$i<8} {incr i} { append s [format %02X [peek [expr {0xD200+$c*8+$i}]]] }; lappend ::g "$c:$s"} }
after time 31 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::g; close $f; exit }
