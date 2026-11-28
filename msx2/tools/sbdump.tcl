# level LV (cheat): at 40 s freeze the CPU and dump SCR, VIC, coll_sb, pointers -> build/sbdump_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 40 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/sbdump_$::env(LV).txt" w]
  set s {}; for {set i 0} {$i<1000} {incr i} { lappend s [peek [expr {0xC400+$i}]] }; puts $f "SCR $s"
  set s {}; for {set i 0} {$i<64} {incr i} { lappend s [peek [expr {0xC100+$i}]] }; puts $f "VIC $s"
  set s {}; for {set i 0} {$i<8} {incr i} { lappend s [peek [expr {0xC7F8+$i}]] }; puts $f "PTR $s"
  puts $f "SB [peek 0xC3D1] SS [peek 0xC3D0] SBM [peek 0xC1D8] SPRSET [peek 0xC370]"
  close $f; exit }
