set ::g {}
proc s {} {
  set v ""
  for {set i 0} {$i<8} {incr i} { append v [format %02X [peek [expr {0xD200+0x84*8+$i}]]] }
  lappend ::g $v
  after time 0.02 s
}
after time 50 s
after time 53 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::g; close $f; exit }
