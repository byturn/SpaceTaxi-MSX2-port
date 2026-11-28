# env LV ROW MASK: syncs per second of emulated time (30..46 s) and the fraction of time in plat_wait_vblank -> build/sec_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
array set ::s {}
set fh [open build/core.sym]; set sy [read $fh]; close $fh
regexp {plat_wait_vblank: EQU 0x([0-9A-F]+)} $sy -> pw
debug set_bp 0x$pw {} { set k [expr {int([machine_info time])}]; if {![info exists ::s($k)]} {set ::s($k) 0}; incr ::s($k) }
after time 46 {
  set f [open "build/sec_$::env(LV).txt" w]
  foreach k [lsort -integer [array names ::s]] { puts $f "$k $::s($k)" }
  close $f; exit }
