# env LV ROW MASK: which sprite pointers appear in which slot (enabled) 30..60 s -> build/slot_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
foreach {t d} {38.2 0x20 39.5 0x80 41.5 0x10 44 0x20 45 0x80 47 0x10 50 0x80 52 0x20} { after time $t [list press 8 $d 0.8] }
set fh [open build/plat2.sym]; set sy [read $fh]; close $fh
regexp {update_sprites: EQU 0x([0-9A-F]+)} $sy -> us
array set ::seen {}
debug set_bp 0x$us {} { set en [peek 0xC115]; for {set s 0} {$s<8} {incr s} { if {$en & (1<<$s)} { set ::seen($s,[format %02X [peek [expr {0xC7F8+$s}]]]) 1 } } }
after time 58 { set f [open "build/slot_$::env(LV).txt" w]; puts $f [lsort [array names ::seen]]; close $f; exit }
