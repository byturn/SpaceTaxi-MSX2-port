# glyph list at each chr_update + pages_on/anim_pal in 40..46 s -> build/cnt2_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 38.2 [list press 8 0x20 0.2]
after time 39.5 [list press 8 0x80 1.0]
after time 41.5 [list press 8 0x10 1.0]
set ::log {}
proc arm {} { debug set_bp 0x88C4 {} {
  set n [peek 0xC3EB]; set l {}
  for {set i 0} {$i<$n} {incr i} { lappend l [format %02X [peek [expr {0xDDF0+$i}]]] }
  lappend ::log "n=$n g=$l anim_g=[format %02X [peek 0xC1D2]] pages=[peek 0xC3FD] pal=[peek 0xC1D5] ovf=[peek [expr {0xC300+0xEC}]]" } }
after time 40 arm
after time 43 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/cnt2_$::env(LV).txt" w]; foreach l $::log {puts $f $l}; close $f; exit }
