# env AI (atlas_inval address), T1 T2: log glyph id, time and CHR bytes whenever a glyph is invalidated (= its pattern changed)
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
set ::g {}
after time $::env(T1) { debug set_bp $::env(AI) {} {set c [reg A]; set v ""; for {set i 0} {$i<8} {incr i} { append v [format %02X [peek [expr {0xD200+$c*8+$i}]]] }; lappend ::g "[format %.3f [machine_info time]] [format %02X $c] $v"} }
after time $::env(T2) { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::g { puts $f $l }; close $f; exit }
