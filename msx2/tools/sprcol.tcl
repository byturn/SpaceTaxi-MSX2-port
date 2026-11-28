# env LV ROW MASK: sprite colour registers of the VIC shadow (C100+27..2E, 1C multicolor, 25/26) in level LV at 36 s -> build/sprcol_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 36 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/sprcol_$::env(LV).txt" w]
  puts $f "colors 27..2E: [lmap i {0 1 2 3 4 5 6 7} {format %02X [peek [expr {0xC127+$i}]]}]"
  puts $f "mc 1C=[format %02X [peek 0xC11C]] mc0 25=[format %02X [peek 0xC125]] mc1 26=[format %02X [peek 0xC126]] en 15=[format %02X [peek 0xC115]] ptr=[lmap i {0 1 2 3 4 5 6 7} {format %02X [peek [expr {0xC7F8+$i}]]}]"
  close $f; exit }
