proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc snap {} {
  set f [open $::env(OUTF) w]
  set s {}; for {set i 0} {$i<128} {incr i} { lappend s [format %02X [vpeek [expr {0x7600+$i}]]] }; puts $f "SAT $s"
  set s {}; for {set i 0} {$i<512} {incr i} { lappend s [format %02X [vpeek [expr {0x7400+$i}]]] }; puts $f "COL $s"
  close $f }
after time 21.2 snap
after time 21.2 { screenshot $::env(SHOT) }
after time 21.5 exit
