# freeze level LV at 36 s (CPU parked), apply env EDIT, screenshot hw4_<TAG>.png
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 36 {
  poke 0xC0F0 0xF3; poke 0xC0F1 0x18; poke 0xC0F2 0xFE; reg PC 0xC0F0
  after time 0.1 {
    eval $::env(EDIT)
    after time 0.3 { screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/hw4_$::env(TAG).png" }
    after time 0.6 exit } }
