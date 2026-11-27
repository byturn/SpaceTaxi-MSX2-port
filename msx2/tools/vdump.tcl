# vdump.tcl: env AT, VADDR (hex), VLEN -> build/peek.txt (VRAM bytes)
set out "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt"
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t $::env(PRESS) { after time $t [list press 8 1 0.4] }
after time $::env(AT) [list apply {{out} {
  set f [open $out w]
  foreach a $::env(VADDR) {
    set s ""
    for {set i 0} {$i < 32} {incr i} { append s [format "%02X " [vpeek [expr {"0x$a" + $i}]]] }
    puts $f "$a: $s"
  }
  close $f
}} $out]
after time [expr {$::env(AT) + 1}] { exit }
