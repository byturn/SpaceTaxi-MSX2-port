# env LV ROW MASK: counts of dirty_hl / draw_cell / atlas miss / chr_update calls and syncs in 40..46 s -> build/cnt_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 38.2 [list press 8 0x20 0.2]
after time 39.5 [list press 8 0x80 1.0]
after time 41.5 [list press 8 0x10 1.0]
array set ::c {dirty 0 draw 0 miss 0 chr 0 sync 0 spr 0}
proc arm {} {
  debug set_bp 0x77FF {} { incr ::c(dirty) }
  debug set_bp 0x811F {} { incr ::c(draw) }
  debug set_bp 0x8873 {} { incr ::c(chr) }
  debug set_bp 0x78FA {} { incr ::c(sync) }
  debug set_bp 0x8D6D {} { incr ::c(spr) }
}
after time 40 arm
after time 46 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/cnt_$::env(LV).txt" w]; puts $f [array get ::c]; close $f; exit }
