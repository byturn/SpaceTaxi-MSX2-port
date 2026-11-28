proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 8]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 8 }
proc dump {} {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/stardump.txt" w]
  puts $f "t=[machine_info time] slot5=[peek 0xC10A],[peek 0xC10B] msb=[format %02X [peek 0xC110]] ptr=[peek 0xC7FD]"
  for {set r 5} {$r<16} {incr r} { set l ""; for {set c 8} {$c<26} {incr c} { append l [format %02X [peek [expr {0xC400+$r*40+$c}]]] " " }; puts $f "r$r $l" }
  close $f; screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/sd.png"; exit }
after time 40.0 dump
