# peek.tcl: env PRESS (times), AT (seconds), ADDRS "name:addr ..." (hex) -> build/peek.txt
set out "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt"
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t $::env(PRESS) { after time $t [list press 8 1 0.4] }
after time $::env(AT) {
  set f [open $out w]
  foreach item $::env(ADDRS) {
    lassign [split $item ":"] name addr
    set n 1; if {[string match *x* $name]} { }
    puts $f [format "%s %s = %02X" $name $addr [peek [expr "0x$addr"]]]
  }
  puts $f [format "PC=%04X SP=%04X" [reg PC] [reg SP]]
  close $f
  exit
}
