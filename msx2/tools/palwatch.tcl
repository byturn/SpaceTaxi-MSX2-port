proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 64]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 5 64 }
set ::log {}; set ::prev ""
proc s {} { set t [machine_info time]
  set v "[format %02X [debug read "VDP palette" 26]][format %02X [debug read "VDP palette" 27]] [format %02X [debug read "VDP palette" 28]][format %02X [debug read "VDP palette" 29]] set=[peek 0xC370]"
  if {$v ne $::prev} { lappend ::log "[format %.2f $t] $v"; set ::prev $v }
  if {$t < 42} { after time 0.02 s } }
after time 9 s
after time 43 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/palwatch.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
