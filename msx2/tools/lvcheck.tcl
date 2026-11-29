# hold CTRL + the level letter (env ROW, MASK), start a game; at t=34 dump FBUF (screen codes + colours), LVP (params + hook module) -> build/lvc_<LV>.bin
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc dump {name addr n} { set f [open $name wb]; fconfigure $f -translation binary; set s ""; for {set i 0} {$i < $n} {incr i} { append s [binary format c [peek [expr {$addr+$i}]]] }; puts -nonewline $f $s; close $f }
after time 34 { dump D:/MSX/__work/_spacetaxi/msx2/build/lvc_$::env(LV).bin 0xDF00 2000; dump D:/MSX/__work/_spacetaxi/msx2/build/lvp_$::env(LV).bin 0xCE00 1000 }
after time 35 exit
