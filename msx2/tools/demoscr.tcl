after time 66.1 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demoscr.txt" w]
  puts $f "x=[peek 0xC100] y=[peek 0xC101]"
  for {set r 0} {$r<25} {incr r} { set s {}; for {set c 0} {$c<16} {incr c} { lappend s [format %02X [peek [expr {0xC400+$r*40+$c}]]] }; puts $f "r$r $s" }
  close $f; exit }
