proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 4]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 5 4 }
set ::last -1
set ::out [open "D:/MSX/__work/_spacetaxi/msx2/build/ucheck.txt" w]
proc dumprows {tag} {
  puts $::out "== $tag cnt=[peek 0xCEE2]"
  for {set r 5} {$r<19} {incr r} {
    set s ""; set c ""
    for {set x 0} {$x<40} {incr x} { append s [format %02X [peek [expr {0xC400+$r*40+$x}]]]; append c [format %X [expr {[peek [expr {0xC800+$r*40+$x}]] & 15}]] }
    puts $::out "S$r $s"; puts $::out "C$r $c"
  } }
proc poll {} {
  set n [peek 0xCEE2]
  set t [machine_info time]
  if {$t > 36 && ($n & 15) == 14 && $n != $::last} { set ::last $n; dumprows $t }
  if {$t < 75} { after time 0.01 poll } }
after time 36 poll
after time 76 { close $::out; exit }
