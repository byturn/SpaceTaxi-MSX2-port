proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
array set ::c {}
after time 38 { debug set_bp 0x$::env(MAPP) {} { set r [format %04X [peek16 [reg SP]]]; set b [peek 0xC300]; set k "$b:$r"; if {![info exists ::c($k)]} {set ::c($k) 0}; incr ::c($k) } }
after time 44 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/mappcallers_$::env(LV).txt" w]; foreach k [array names ::c] { puts $f "$::c($k) $k" }; close $f; exit }
