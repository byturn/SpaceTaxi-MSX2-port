# env PRESS (fire taps), HOLD "t mask dur ..." (row 8), AT times, BLOCKS "name:addr:len", SHOTS times -> build/peek.txt, build/shots/h_<t>.png
set out "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt"
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t $::env(PRESS) { after time $t [list press 8 1 0.4] }
foreach {t m d} $::env(HOLD) { after time $t [list press 8 $m $d] }
set f [open $out w]
foreach at $::env(AT) {
  after time $at [list apply {{at f} {
    set s "t=$at"
    foreach item $::env(BLOCKS) {
      lassign [split $item ":"] name addr len
      append s " $name="
      for {set i 0} {$i < [expr "0x$len"]} {incr i} { append s [format "%02X " [peek [expr {"0x$addr" + $i}]]] }
    }
    puts $f $s; flush $f
  }} $at $f]
}
if {[info exists ::env(SHOTS)]} { foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/h_$t.png"] } }
after time $::env(END) { exit }
