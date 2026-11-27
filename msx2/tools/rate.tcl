# per phase emulated time between T1 and T2 -> build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
array set acc {wait 0 spr 0 flush 0 muse 0 engine 0}
set ::cnt 0
set ::log {}
proc now {} { return [machine_info time] }
proc hit {name} {
  global acc last lastname
  if {[llength $::log] < 90} { lappend ::log "$name [format %.4f [now]]" }
  set t [now]
  if {[info exists lastname]} { set acc($lastname) [expr {$acc($lastname) + $t - $last}] }
  set last $t; set lastname $name
}
after time $::env(T1) {
  debug set_bp 0x80CD {} {hit wait; incr ::cnt}
  debug set_bp 0x80D8 {} {hit spr}
  debug set_bp 0x8597 {} {hit upd_spr}
  debug set_bp 0x83D8 {} {hit chr}
  debug set_bp 0x8163 {} {hit flush}
  debug set_bp 0x7898 {} {hit coll}
  debug set_bp 0x78B8 {} {hit gather}
  debug set_bp 0x799D {} {hit bg}
  debug set_bp 0x7A92 {} {hit ss}
  debug set_bp 0x879A {} {hit muse}
  debug set_bp 0x77EA {} {hit engine_enter}
}
after time $::env(T2) {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]
  puts $f $::log
  puts $f "window=[expr {$::env(T2)-$::env(T1)}] calls=$::cnt"
  foreach k [array names acc] { puts $f "$k [format %.3f $acc($k)]" }
  close $f }
after time [expr {$::env(T2)+0.5}] { exit }
