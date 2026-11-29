proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 64]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 64 }
set ::n 0; set ::prev -1; set ::seq {}
proc s {} { set v [peek 0xF05A]; if {$v != $::prev} { incr ::n; set ::prev $v; lappend ::seq $v }
  if {[machine_info time] < 44} { after time 0.01 s } }
after time 40 s
after time 45 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/gatepat.txt" w]; puts $f "changes $::n in 4 s: $::seq"; close $f; exit }
