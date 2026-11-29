proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 64]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 64 }
set ::log {}
proc s {} { set t [machine_info time]
  set ch6 0x$::env(CH6)
  set b ""
  for {set i 0} {$i<8} {incr i} { append b [format %02X [peek [expr {$ch6+0x67*8+$i}]]] }
  lappend ::log "[format %.2f $t] gate_on=[peek 0xF2FD] dirty=[peek 0xF2FE] sig=[peek 0xF2FF] ch6=$b chr=[format %02X%02X%02X%02X [peek 0xD538] [peek 0xD539] [peek 0xD53A] [peek 0xD53B]] flag=[peek 0xDE67] n=[peek 0xC3EB] ovf=[peek 0xC3EC] any=[peek 0xC30C]"
  if {$t < 41} { after time 0.02 s } }
after time 40 s
after time 42 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/gatewatch.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
