proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 128]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 128 }
array set ::g {}; set ::fl 0; set ::cells 0
after time 40 {
  debug set_bp 0x$::env(CONV) {[peek 0xC300]==3} { set k [format %02X [peek 0xC318]]; if {![info exists ::g($k)]} {set ::g($k) 0}; incr ::g($k) }
  debug set_bp 0x$::env(FLUSH) {[peek 0xC300]==3} { incr ::fl; incr ::cells [expr {[peek 0xC3F8]+256*[peek 0xC3F9]}] }
}
after time 46 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/bglyph.txt" w]; foreach k [lsort [array names ::g]] { puts $f "glyph $k $::g($k)" }; puts $f "flushes $::fl cells_flagged $::cells"; close $f; exit }
