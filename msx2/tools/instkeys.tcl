# title -> DOWN (instructions) -> F5 (clear scores) -> SPACE -> UP (high scores): shots build/shots/i_<n>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
proc shot {n} { screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/i_$n.png" }
after time 10 [list shot 0]
after time 11 [list press 8 0x20 0.3]
after time 14 [list shot 1]
after time 15 [list press 8 0x20 0.3]
after time 17 [list shot 2]
after time 18 [list press 8 0x40 0.3]
after time 21 [list shot 3]
after time 22 [list press 7 0x02 0.4]
after time 24 [list press 8 0x01 0.3]
after time 27 [list shot 4]
after time 28 [list press 8 0x20 0.3]
after time 31 [list shot 5]
after time 33 exit
