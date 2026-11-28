# env HOLD ("t mask dur ..."), T1 T2: log PSG register changes (R0-R10) -> build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27 30 33} { after time $t [list press 8 1 0.4] }
if {[info exists ::env(HOLD)]} { foreach {t m d} $::env(HOLD) { after time $t [list press 8 $m $d] } }
set ::log {}; set ::last ""
proc s {} {
  set v ""
  for {set i 0} {$i<11} {incr i} { append v [format "%02X " [debug read "PSG regs" $i]] }
  if {$v ne $::last} { lappend ::log "[format %.2f [machine_info time]] $v"; set ::last $v }
  after time 0.03 s
}
after time $::env(T1) s
after time $::env(T2) { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
