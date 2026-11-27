# env T1 T2 (emulated seconds): count main loop iterations (engine MAIN_LOOP) -> build/peek.txt
set ::n 0
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
after time $::env(T1) { debug set_bp 0x9D7A {} {incr ::n} }
after time $::env(T2) { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f [format "%.1f iterations/s over %.0f s" [expr {$::n / ($::env(T2) - $::env(T1))}] [expr {$::env(T2) - $::env(T1)}]]; close $f; exit }
