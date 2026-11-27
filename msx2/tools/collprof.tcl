# env T1 T2 CC GA BG SS EN (addresses): time spent in collide_calc phases, per call statistics -> build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
array set acc {gather 0 bg 0 ss 0 pre 0}
set ::calls 0; set ::tot 0.0; set ::max 0.0; set ::t0 0
proc mark {} { return [machine_info time] }
after time $::env(T1) {
  debug set_bp $::env(CC) {} {set ::t0 [mark]; incr ::calls}
  debug set_bp $::env(GA) {} {set ::tg [mark]}
  debug set_bp $::env(BG) {} {set ::tb [mark]; set ::acc(gather) [expr {$::acc(gather)+$::tb-$::tg}]}
  debug set_bp $::env(SS) {} {set ::ts [mark]; set ::acc(bg) [expr {$::acc(bg)+$::ts-$::tb}]}
  debug set_bp $::env(EN) {} {set te [mark]; set ::acc(ss) [expr {$::acc(ss)+$te-$::ts}]; set d [expr {$te-$::t0}]; set ::tot [expr {$::tot+$d}]; if {$d>$::max} {set ::max $d}}
}
after time $::env(T2) {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]
  set w [expr {$::env(T2)-$::env(T1)}]
  puts $f [format "calls %d (%.1f/s)  avg %.2f ms  max %.2f ms   gather %.2f  bg %.2f  ss %.2f ms per call   = %.1f%% of the time" $::calls [expr {$::calls/$w}] [expr {1000*$::tot/$::calls}] [expr {1000*$::max}] [expr {1000*$::acc(gather)/$::calls}] [expr {1000*$::acc(bg)/$::calls}] [expr {1000*$::acc(ss)/$::calls}] [expr {100*$::tot/$w}]]
  close $f; exit }
