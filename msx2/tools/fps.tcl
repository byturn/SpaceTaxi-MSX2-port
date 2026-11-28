# count the engine's frame syncs (plat_wait_vblank) per second in a level (CTRL+A), taxi idle; also the VDP frame counter
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
set ::n 0; set ::log {}
after time 34 { debug set_bp 0x78FA {} { incr ::n } }
for {set t 35} {$t <= 42} {incr t} { after time $t { lappend ::log "[format %.2f [machine_info time]] syncs=$::n"; set ::n 0 } }
after time 43 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
