# no cheat: fire presses, dump VIC shadow + SAT + sprite colour/pattern state during the level change screen -> build/warpdump.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc dump {} {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/warpdump.txt" a]
  puts $f "t=[machine_info time] en=[format %02X [peek 0xC115]] msb=[format %02X [peek 0xC110]] ptr=[lmap i {0 1 2 3 4 5 6 7} {format %02X [peek [expr {0xC7F8+$i}]]}]"
  set xy {}; for {set i 0} {$i<16} {incr i} { lappend xy [peek [expr {0xC100+$i}]] }; puts $f "vic xy: $xy"
  set sat {}; for {set p 0} {$p<24} {incr p} { set a [expr {0x7600+$p*4}]; lappend sat "[vpeek $a],[vpeek [expr {$a+1}]],[vpeek [expr {$a+2}]]" }; puts $f "sat: $sat"
  set c {}; for {set p 0} {$p<24} {incr p} { lappend c "p$p=[format %02X [vpeek [expr {0x7400+$p*16+4}]]]" }; puts $f "col: $c"
  set pt {}; for {set i 0} {$i<32} {incr i} { lappend pt [format %02X [vpeek [expr {0x7800+256+$i}]]] }; puts $f "pat n8: $pt"
  set pt {}; for {set i 0} {$i<16} {incr i} { lappend pt [format %02X [vpeek [expr {0x7400+18*16+$i}]]] }; puts $f "col p18: $pt"
  puts $f "vdp R8=[format %02X [vpeek 0]] "
  close $f }
file delete "D:/MSX/__work/_spacetaxi/msx2/build/warpdump.txt"
foreach t {20.0 21.0 22.5} { after time $t dump; after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/wd_$t.png"] }
after time 24 exit
