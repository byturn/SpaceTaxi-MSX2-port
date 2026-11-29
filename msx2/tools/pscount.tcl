proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 32]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 32 }
set ::n 0; array set ::c {}
proc hit {} { incr ::n; set k "str=[format %02X%02X [peek 0xC069] [peek 0xC068]] y0=[peek 0xCCB8]"; if {![info exists ::c($k)]} {set ::c($k) 0}; incr ::c($k) }
after time 40 { debug set_bp 0x$::env(PS) {} hit }
after time 44 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/pscount.txt" w]; puts $f "total $::n"; foreach k [lsort [array names ::c]] { puts $f "$::c($k) $k" }; close $f; exit }
