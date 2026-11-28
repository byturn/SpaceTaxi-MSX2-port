proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 8]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 8 }
set ::log {}
proc s {} { set t [machine_info time]
  set sp {}
  for {set i 0} {$i<8} {incr i} { lappend sp "[peek [expr {0xC100+$i}]],[peek [expr {0xC101+$i}]]" }
  lappend ::log "[format %.2f $t] frozen=[peek 0xCC64] x=[peek 0xC100] y=[peek 0xC101]"
  if {$t < 60} { after time 0.1 s } }
after time 38 s
set n 0
foreach t {40 40.3 40.6 40.9 41.2 41.5 41.8 42.1} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/st_$t.png"] }
after time 61 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/starshots.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
