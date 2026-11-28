# env LV ROW MASK: CTRL+letter level, start a game, 38..46 s: count the engine frame syncs (plat_wait_vblank) and histogram of the sync interval (1/60 s) -> build/sp_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 38.2 [list press 8 0x20 0.2]
after time 39.5 [list press 8 0x80 1.0]
after time 41.5 [list press 8 0x10 1.0]
after time 43.5 [list press 8 0x20 0.2]
set ::last 0; set ::n 0; array set ::h {}
after time 38 { debug set_bp 0x78FA {} { set t [machine_info time]; incr ::n; if {$::last>0} { set d [expr {int(round(($t-$::last)*60))}]; if {![info exists ::h($d)]} {set ::h($d) 0}; incr ::h($d) }; set ::last $t } }
after time 46 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/sp_$::env(LV).txt" w]
  puts $f "syncs=$::n lvl=[peek 0xC303]"
  foreach k [lsort -integer [array names ::h]] { puts $f "$k $::h($k)" }
  close $f; exit }
