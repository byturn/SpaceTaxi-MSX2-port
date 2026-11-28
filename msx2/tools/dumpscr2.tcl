proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 14 [list press 8 0x20 1]
after time 22 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f "VIC20-22: [peek 0xC120] [peek 0xC121] [peek 0xC122] D018=[peek 0xC118] D016=[peek 0xC116] D011=[peek 0xC111]"
  close $f; exit }
