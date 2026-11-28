# env LV (letter), ROW, MASK: hold CTRL + the letter, start a game with fire presses, screenshots build/shots/h_<LV>_<t>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
foreach t {36 39 42 46 50 54} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/h_$::env(LV)_$t.png"] }
after time 55 { exit }
