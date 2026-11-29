# CTRL+letter level; dump VRAM pages 0..2 (screen part) at the given times -> build/pg_<t>.bin (3 x 27136 bytes); also R#2 each frame sampled into build/pg_r2.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc dumpp {t} {
  set f [open D:/MSX/__work/_spacetaxi/msx2/build/pg_$t.bin wb]
  fconfigure $f -translation binary
  foreach base {0 0x8000 0x10000} { puts -nonewline $f [debug read_block VRAM $base 27136] }
  close $f
}
foreach t $::env(DT) { after time $t [list dumpp $t] }
set ::r2 {}
proc samp {} { lappend ::r2 [debug read "VDP regs" 2]; after frame samp }
after time 40 samp
after time [expr {[lindex $::env(DT) end] + 1}] { set f [open D:/MSX/__work/_spacetaxi/msx2/build/pg_r2.txt w]; puts $f $::r2; close $f; exit }
