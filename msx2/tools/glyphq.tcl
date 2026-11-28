after time 66.1 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/glyphq.txt" w]
  foreach c {0x91 0x92 0x93} {
    set r8 {}; set r6 {}
    for {set i 0} {$i<8} {incr i} { lappend r8 [format %02X [peek [expr {0xD200+$c*8+$i}]]]; lappend r6 [format %02X [peek [expr {0xE000+$c*8+$i}]]] }
    puts $f [format "%02X chr8=%s ch6=%s" $c $r8 $r6] }
  close $f; exit }
