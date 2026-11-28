# start a game (CTRL+A -> level A), never touch the stick: the taxi crashes until the game is over; shots every 10 s from 36 to END
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
for {set t 36} {$t <= $::env(END)} {incr t 8} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/g_$t.png"] }
after time [expr {$::env(END)+1}] exit
