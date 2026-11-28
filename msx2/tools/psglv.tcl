# level LV (cheat): PSG register log T1..T2 -> build/psglv_<LV>.txt (time + R0-R10)
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::log {}; set ::last ""
proc s {} {
  set v ""
  for {set i 0} {$i<11} {incr i} { append v [format "%02X " [debug read "PSG regs" $i]] }
  if {$v ne $::last} { lappend ::log "[format %.2f [machine_info time]] $v"; set ::last $v }
  if {[machine_info time] < 46} { after time 0.02 s } }
after time 36 s
after time 47 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/psglv_$::env(LV).txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
