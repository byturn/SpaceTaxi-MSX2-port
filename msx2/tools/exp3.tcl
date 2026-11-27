proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30} { after time $t [list press 8 1 0.4] }
after time 34 { for {set i 0} {$i<16} {incr i} { vpoke [expr {0x75C0+$i}] 1; vpoke [expr {0x75D0+$i}] 0; vpoke [expr {0x7B80+$i}] 0xFF; vpoke [expr {0x7B90+$i}] 0xFF } }
after time 34.04 { screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/exp3.png" }
after time 34.5 { exit }
