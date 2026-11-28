proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
proc snap {} {
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/hzsat.txt" w]
  for {set p 0} {$p<22} {incr p} { set a [expr {0x7600+$p*4}]; if {[vpeek $a] != 217} { puts $f "plane $p: y=[vpeek $a] x=[vpeek [expr {$a+1}]] pat=[vpeek [expr {$a+2}]] col=[format %02X [vpeek [expr {0x7400+$p*16+3}]]]" } }
  puts $f "en=[format %02X [peek 0xC115]] ptr=[lmap i {0 1 2 3 4 5 6 7} {format %02X [peek [expr {0xC7F8+$i}]]}]"
  close $f
  screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/hz.png" }
after time 36 snap
after time 37 exit
