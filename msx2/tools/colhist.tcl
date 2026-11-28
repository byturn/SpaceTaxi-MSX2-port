# env LV ROW MASK: histogram (char,colour RAM) of the screen of level LV at 36 s + VIC d016/d018/bg regs -> build/colhist_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
after time 36 {
  array set h {}
  for {set i 0} {$i<1000} {incr i} { set c [peek [expr {0xC400+$i}]]; set k [peek [expr {0xC800+$i}]]; set key [format "%02X/%02X" $c $k]; if {![info exists h($key)]} {set h($key) 0}; incr h($key) }
  set f [open "D:/MSX/__work/_spacetaxi/msx2/build/colhist_$::env(LV).txt" w]
  puts $f "d016=[format %02X [peek 0xC116]] d018=[format %02X [peek 0xC118]] bg: d020=[format %02X [peek 0xC120]] d021=[format %02X [peek 0xC121]] d022=[format %02X [peek 0xC122]] d023=[format %02X [peek 0xC123]] d024=[format %02X [peek 0xC124]]"
  foreach k [lsort [array names h]] { if {$h($k) > 0 && ![string match "20/*" $k]} { puts $f "$k $h($k)" } }
  close $f; exit }
