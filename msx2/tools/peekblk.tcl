# peekblk.tcl: env PRESS, AT, BLOCKS "name:addr:len ..." (hex addr) -> build/peek.txt as hex lines
set out "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt"
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t $::env(PRESS) { after time $t [list press 8 1 0.4] }
foreach at $::env(AT) {
  after time $at [list apply {{at out} {
    set f [open $out a]
    puts $f "== t=$at"
    foreach item $::env(BLOCKS) {
      lassign [split $item ":"] name addr len
      set s ""
      for {set i 0} {$i < [expr "0x$len"]} {incr i} { append s [format "%02X " [peek [expr {"0x$addr" + $i}]]] }
      puts $f "$name: $s"
    }
    close $f
  }} $at $out]
}
set last [lindex $::env(AT) end]
after time [expr {$last + 1}] { exit }
