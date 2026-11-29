# F1 bell check: PSG registers 4, 10 sampled every 0.1 s after F1 -> build/bell.log
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 12 [list press 8 0x01 0.3]
foreach t {15 18 21 24 27 30 34 38 42 46} { after time $t [list press 8 0x01 0.4] }
after time 57 [list press 6 0x20 0.2]
set f [open "D:/MSX/__work/_spacetaxi/msx2/build/bell.log" w]
for {set i 0} {$i < 40} {incr i} { after time [expr {57.0 + $i * 0.1}] [list apply {{f i} { puts $f "$i r4=[debug read "PSG regs" 4] r10=[debug read "PSG regs" 10] pause=[peek 0xF2B8] bell=[peek 0xF2BE]"; flush $f }} $f $i] }
after time 62 exit
