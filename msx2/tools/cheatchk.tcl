# env CHEAT_ROW CHEAT_BIT: hold the letter, start a game with fire presses, log curlevel (C303) every 2 s to build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
if {![info exists ::env(NOCTRL)]} { after time 1 [list keymatrixdown 6 2] }
after time 1 [list keymatrixdown $::env(CHEAT_ROW) $::env(CHEAT_BIT)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
set ::log ""
for {set t 4} {$t <= 40} {incr t 2} { after time $t [list apply {{t} { append ::log "$t:[peek 0xC303] " }} $t] }
after time 41 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]
  puts $f $::log; close $f; exit }
