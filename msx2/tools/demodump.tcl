# title idle: at 66 s (inside the demo) dump SCR (rows 0..24 as codes), COL, FBUF first 400 bytes, VIC mem ptr -> build/demodump.txt
after time 66 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demodump.txt" w]
  puts $f "VIC18=[format %02X [peek 0xC118]] D016=[format %02X [peek 0xC116]] D021=[format %02X [peek 0xC121]] curlvl=[peek 0xC303] intro=[peek 0xCD1C]"
  for {set r 0} {$r<25} {incr r} { set s {}; for {set c 0} {$c<40} {incr c} { lappend s [format %02X [peek [expr {0xC400+$r*40+$c}]]] }; puts $f "SCR$r $s" }
  for {set r 0} {$r<10} {incr r} { set s {}; for {set c 0} {$c<40} {incr c} { lappend s [format %X [expr {[peek [expr {0xC800+$r*40+$c}]] & 15}]] }; puts $f "COL$r $s" }
  set s {}; for {set i 0} {$i<48} {incr i} { lappend s [format %02X [peek [expr {0xE800+$i}]]] }; puts $f "FBUF $s"
  close $f; exit }
