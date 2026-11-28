# env LV ROW MASK: PC profile in play 40..46 s -> build/prof_<LV>.txt  ("bank pc")
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 38.2 [list press 8 0x20 0.2]
after time 39.5 [list press 8 0x80 1.0]
after time 41.5 [list press 8 0x10 1.0]
set ::log {}
proc s {} { lappend ::log "[peek 0xC300] [format %04X [reg PC]]"; if {[machine_info time] < 46} { after time 0.0003 s } }
after time 40 s
after time 47 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/prof_$::env(LV).txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
