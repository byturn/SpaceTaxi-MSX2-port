proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
set ::log {}
set ::last ""
proc s {} {
  set v ""
  foreach c {930 931 970 971} { append v [format "%02X/%X " [peek [expr {0xC400+$c}]] [expr {[peek [expr {0xC800+$c}]] & 15}]] }
  if {$v ne $::last} { lappend ::log "[format %.2f [machine_info time]] $v"; set ::last $v }
  after time 0.02 s
}
after time 50 s
after time 60 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
