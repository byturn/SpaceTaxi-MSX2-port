# level LV (cheat), force the VIC sprite enable shadow to ENMASK from 34 s, screenshot at 36 s -> build/shots/en_<TAG>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
proc force {} { poke 0xC115 $::env(ENMASK); if {[machine_info time] < 36.5} { after time 0.001 force } }
after time 34 force
after time 36 { screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/en_$::env(TAG).png" }
after time 37 exit
