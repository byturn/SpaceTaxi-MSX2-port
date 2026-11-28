# level LV (cheat): coll_sb (C3D1), coll_ss (C3D0), the VIC positions of the slots 1..7 every 0.25 s 36..44 s -> build/sbwatch_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::log {}
proc s {} { set t [machine_info time]
  set p {}; for {set i 1} {$i<8} {incr i} { lappend p "[peek [expr {0xC100+2*$i}]],[peek [expr {0xC101+2*$i}]]" }
  lappend ::log "[format %.2f $t] sb=[format %02X [peek 0xC3D1]] ss=[format %02X [peek 0xC3D0]] en=[format %02X [peek 0xC115]] sbm=[format %02X [peek 0xC1D8]] pos: $p"
  if {$t < 44} { after time 0.25 s } }
after time 36 s
after time 45 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/sbwatch_$::env(LV).txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
