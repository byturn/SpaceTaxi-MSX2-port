proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 2]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 5 2 }
set i 0
foreach t {40.0 40.08 40.16 40.24 40.32 40.40 40.48 40.56 40.64 40.72} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/ts_$t.png"] }
after time 41 exit
