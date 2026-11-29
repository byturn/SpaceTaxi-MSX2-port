proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::log {}
proc lg {name} { lappend ::log "[format %.5f [machine_info time]] $name" }
proc b {addr name} { debug set_bp $addr {[peek 0xC300]==3} "lg $name" }
after time 40 { b 0x8273 S; b 0x929F spr; b 0x964D panel; b 0x9753 gate; b 0x8BEF chr; b 0x89A0 wave; b 0x8574 flush; b 0x95EB muse }
after time 41 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/syncprof_$::env(LV).txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
