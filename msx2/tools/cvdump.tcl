proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 8]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 8 }
after time 42.6 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/cvdump.txt" w]
  puts $f "sbm=[format %02X [peek 0xC1D8]] blk=[peek 0xC3E8] spr_set=[peek 0xC370]"
  for {set i 0} {$i<8} {incr i} { set l ""; for {set k 0} {$k<8} {incr k} { append l [format %02X [peek [expr {0xC390+$i*8+$k}]]] " " }; puts $f "slot$i $l" }
  for {set r 12} {$r<18} {incr r} { set l ""; for {set c 32} {$c<40} {incr c} { append l [format %02X [peek [expr {0xC400+$r*40+$c}]]] " " }; puts $f "r$r $l" }
  close $f; exit }
