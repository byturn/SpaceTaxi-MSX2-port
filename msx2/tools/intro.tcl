# no cheat: fire at 12 s, shots every 1.5 s from 9 to 40 s + pointers -> build/shots/i_<k>.png, build/intro.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
set ::log {}
proc s {} { set t [machine_info time]; set p {}; for {set i 0} {$i<8} {incr i} { lappend p [format %02X [peek [expr {0xC7F8+$i}]]] }
  lappend ::log "[format %.1f $t] en=[format %02X [peek 0xC115]] ptr=$p mode=[peek 0xCD21] lvl=[peek 0xC303]"
  if {$t < 41} { after time 0.5 s } }
after time 9 s
for {set k 0} {$k < 22} {incr k} { after time [expr {12 + $k*1.5}] [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/i_$k.png"] }
after time 42 { set f [open "build/intro.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
