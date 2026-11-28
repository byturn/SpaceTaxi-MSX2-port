# env UP "t dur": hold up (row 8 mask 0x20); log the SID shadow (C140, 25 bytes) + PSG R0-R10 every 0.1 s from T1 to T2 -> build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
lassign $::env(UP) ut ud
after time $ut [list press 8 0x20 $ud]
set ::log {}; set ::last ""
proc s {} {
  set v ""
  for {set i 0} {$i<25} {incr i} { append v [format "%02X" [peek [expr {0xC140+$i}]]] [expr {$i%7==6 ? "|" : " "}] }
  append v " PSG:"
  for {set i 0} {$i<11} {incr i} { append v [format "%02X " [debug read "PSG regs" $i]] }
  if {$v ne $::last} { lappend ::log "[format %.2f [machine_info time]] $v"; set ::last $v }
  after time 0.05 s
}
after time $::env(T1) s
after time $::env(T2) { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
