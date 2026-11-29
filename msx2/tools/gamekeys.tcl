# start a game, F1 pause (pause_on = F2B8), L O C U S while paused (-> next level), ESC abort: shots build/shots/g_<n>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
proc shot {n} { screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/g_$n.png"; set f [open "D:/MSX/__work/_spacetaxi/msx2/build/gk.log" a]; puts $f "t=$n pause_on=[peek 0xF2B8] cheat_next=[peek 0xF2BD]"; close $f }
after time 12 [list press 8 0x01 0.3]
foreach t {15 18 21 24 27 30 34 38 42 46} { after time $t [list press 8 0x01 0.4] }
after time 56 [list shot 0]
after time 57 [list press 6 0x20 0.2]
after time 58 [list shot 1]
after time 60.5 [list shot 7]
set t 61
foreach {r b} {4 0x02 4 0x10 3 0x01 5 0x04 5 0x01} { after time $t [list press $r $b 0.2]; set t [expr {$t+0.6}] }
after time 67 [list shot 2]
after time 70 [list shot 3]
after time 74 [list press 7 0x04 1.0]
after time 78 [list shot 4]
after time 82 [list shot 5]
after time 88 [list shot 6]
after time 90 exit
