proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
array set ::c {draw 0 miss 0}
debug set_bp 0x8122 {} { incr ::c(draw) }
debug set_bp 0x830F {} { incr ::c(miss) }
after time 38 { set ::c(draw) 0; set ::c(miss) 0 }
after time 44 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/atlcnt_$::env(LV).txt" w]; puts $f "6 s: [array get ::c]"; close $f; exit }
