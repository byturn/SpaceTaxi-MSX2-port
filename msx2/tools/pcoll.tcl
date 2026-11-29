proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 4 32]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 4 32 }
array set ::c {}
proc cnt {k} { if {![info exists ::c($k)]} {set ::c($k) 0}; incr ::c($k) }
after time 40 {
 foreach {a n} $::env(BPS) { debug set_bp 0x$a {[peek 0xC300]==9} "cnt $n" }
 debug set_bp 0x$::env(CALC) {} "cnt calc"
}
after time 45 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/pcoll.txt" w]; foreach k [lsort [array names ::c]] { puts $f "$k $::c($k)" }; close $f; exit }
