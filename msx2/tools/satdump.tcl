# env LV ROW MASK: CTRL+letter level, at times in AT dump the VIC shadow (C100) and the VDP sprite attribute table (7600) to build/sat_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
if {![info exists ::env(NOCHEAT)]} {
  after time 1 [list keymatrixdown 6 2]
  after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
}
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
set ::out [open "D:/MSX/__work/_spacetaxi/msx2/build/sat_$::env(LV).txt" w]
proc dump {t} {
  set s "t=$t VIC15=[format %02X [peek 0xC115]] VIC10=[format %02X [peek 0xC110]] pos:"
  for {set i 0} {$i < 16} {incr i} { append s " [format %02X [peek [expr {0xC100 + $i}]]]" }
  append s " lvl=[peek 0xC303] spr_set=[peek 0xC370] ptr:"
  for {set i 0} {$i < 8} {incr i} { append s " [format %02X [peek [expr {0xC7F8 + $i}]]]" }
  puts $::out $s
  set s "  SAT:"
  for {set i 0} {$i < 32} {incr i} { append s " [vpeek [expr {0x7600 + 4*$i}]]" }
  puts $::out $s
}
foreach t {36 38 40 42 44 46} { after time $t [list dump $t] }
after time 47 { close $::out; exit }
