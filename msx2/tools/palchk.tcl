proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 64]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 5 64 }
after time 40 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/palchk.txt" w]
  for {set i 0} {$i<16} {incr i} { puts $f "$i [format %02X [debug read "VDP palette" [expr {$i*2}]]] [format %02X [debug read "VDP palette" [expr {$i*2+1}]]]" }
  puts $f "spr_set=[peek 0xC370]"
  close $f; exit }
