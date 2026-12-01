# env LV ROW MASK: SAT / colour tables of planes 10..19 (hazard slots 3-7) of level LV at 46 s -> build/mcdump_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 46 {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/mcdump_$::env(LV).txt" w]
  for {set p 10} {$p < 20} {incr p} {
    set a [expr {0x7600 + $p*4}]
    set c [expr {0x7400 + $p*16}]
    puts $f "plane $p y=[vpeek $a] x=[vpeek [expr {$a+1}]] pat=[expr {[vpeek [expr {$a+2}]]/4}] col=[lmap i {0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15} {format %02X [vpeek [expr {$c+$i}]]}]"
  }
  close $f; exit }
