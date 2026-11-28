# env LV ROW MASK: CPU cost per engine sync (ms) over 30..45 s: samples every 0.4 ms, those outside the halt of frame_sync count as busy -> build/cost_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set fh [open build/core.sym]; set sy [read $fh]; close $fh
regexp {plat_wait_vblank: EQU 0x([0-9A-F]+)} $sy -> pw
set fh [open build/plat2.sym]; set sy [read $fh]; close $fh
regexp {frame_sync.wl: EQU 0x([0-9A-F]+)} $sy -> wl
set ::wl [expr {0x$wl}]
set ::sync 0; set ::busy 0; set ::tot 0
debug set_bp 0x$pw {} { if {[machine_info time] > 30} { incr ::sync } }
proc s {} { incr ::tot; set pc [reg PC]; if {$pc < $::wl || $pc > $::wl+4} { incr ::busy }; if {[machine_info time] < 45} { after time 0.001 s } }
after time 38 s
after time 43 {
  set f [open "build/cost_$::env(LV).txt" w]
  puts $f "sync=$::sync busy=$::busy tot=$::tot ms_per_sync=[format %.2f [expr {double($::busy)*1.0/$::sync}]]"
  close $f; exit }
