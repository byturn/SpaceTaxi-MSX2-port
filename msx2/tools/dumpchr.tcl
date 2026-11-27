# dump CHR (c64 glyph bytes) and CH6 for T I M at time DUMP_AT; env PRESS list of times to tap space
set out "D:/MSX/__work/_spacetaxi/msx2/build/chrdump.txt"
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t $::env(PRESS) { after time $t [list press 8 1 0.4] }
after time $::env(DUMP_AT) {
  set f [open $out w]
  foreach {name code} {T 84 I 73 M 77} {
    set chr ""; set ch6 ""
    for {set i 0} {$i < 8} {incr i} {
      append chr [format "%02X " [peek [expr {0xD200 + $code*8 + $i}]]]
      append ch6 [format "%02X " [peek [expr {0xDF00 + $code*8 + $i}]]]
    }
    puts $f "$name CHR: $chr  CH6: $ch6"
  }
  close $f
  exit
}
