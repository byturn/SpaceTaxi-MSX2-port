# title logo colours over time: per sample, the colour of every logo cell (rows 1..11, non-blank) -> build/peek.txt
set ::log {}
proc s {} {
  set row ""
  foreach r {1 2 3 4 5 7 8 9 10 11} {
    set line ""
    for {set c 0} {$c<40} {incr c} {
      set i [expr {$r*40+$c}]
      if {[peek [expr {0xC400+$i}]] != 0x20} { append line [format %X [expr {[peek [expr {0xC800+$i}]] & 15}]] } else { append line . }
    }
    lappend row $line
  }
  lappend ::log [list [format %.2f [machine_info time]] $row]
  after time 0.1 s
}
after time 16 s
after time 60 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f [lindex $l 0]; foreach x [lindex $l 1] { puts $f "  $x" } }; close $f; exit }
