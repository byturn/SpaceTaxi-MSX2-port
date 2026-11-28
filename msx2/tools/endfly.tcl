# CTRL+A (level A), game start, poke the level counter (CNT, MODE) so that the exit ends the game, fly with SEQ "t mask dur ..." (row 8), shots every 1 s -> build/shots/f_<t>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 36 { poke 0xCD15 $::env(CNT); poke 0xCD21 $::env(MODE) }
foreach {t m d} $::env(SEQ) { after time $t [list press 8 $m $d] }
for {set t 36} {$t <= $::env(END)} {incr t} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/f_$t.png"] }
after time [expr {$::env(END)+1}] { exit }
