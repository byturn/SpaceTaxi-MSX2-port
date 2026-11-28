# freeze the warp scene at 21.0, apply env EDIT (tcl script text), wait, screenshot hw3_<TAG>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 21.0 {
  poke 0xC0F0 0xF3; poke 0xC0F1 0x18; poke 0xC0F2 0xFE; reg PC 0xC0F0
  after time 0.1 {
    eval $::env(EDIT)
    after time 0.3 { screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/hw3_$::env(TAG).png" }
    after time 0.6 exit } }
