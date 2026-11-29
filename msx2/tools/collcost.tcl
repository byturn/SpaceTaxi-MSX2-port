# env ROW MASK CC GA BG SS EN: average ms of collide_calc and its phases in 40..46 s -> build/collcost.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::n 0; array set ::a {g 0 b 0 s 0 t 0}
proc mark {} { return [machine_info time] }
after time 40 {
  debug set_bp 0x$::env(CC) {} {set ::t0 [mark]; incr ::n}
  debug set_bp 0x$::env(GA) {[peek 0xC300]==9} {set ::tg [mark]}
  debug set_bp 0x$::env(BG) {[peek 0xC300]==9} {set ::tb [mark]; set ::a(g) [expr {$::a(g)+$::tb-$::tg}]}
  debug set_bp 0x$::env(SS) {[peek 0xC300]==9} {set ::ts [mark]; set ::a(b) [expr {$::a(b)+$::ts-$::tb}]}
  debug set_bp 0x$::env(EN) {} {set te [mark]; set ::a(s) [expr {$::a(s)+$te-$::ts}]; set ::a(t) [expr {$::a(t)+$te-$::t0}]}
}
after time 46 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/collcost.txt" w]
  puts $f [format "calls %d  total %.3f ms/call  gather %.3f  bg %.3f  ss %.3f" $::n [expr {1000*$::a(t)/$::n}] [expr {1000*$::a(g)/$::n}] [expr {1000*$::a(b)/$::n}] [expr {1000*$::a(s)/$::n}]]
  close $f; exit }
