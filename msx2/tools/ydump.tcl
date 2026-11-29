proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc dump {name addr n} { set f [open $name wb]; fconfigure $f -translation binary; set s ""; for {set i 0} {$i < $n} {incr i} { append s [binary format c [peek [expr {$addr+$i}]]] }; puts -nonewline $f $s; close $f }
after time 36 { dump D:/MSX/__work/_spacetaxi/msx2/build/y_scr.bin $::env(SCR) 1024; dump D:/MSX/__work/_spacetaxi/msx2/build/y_col.bin $::env(COL) 1024; dump D:/MSX/__work/_spacetaxi/msx2/build/y_chr.bin $::env(CHR) 2048; screenshot D:/MSX/__work/_spacetaxi/msx2/build/shots/y_dump.png }
after time 37 exit
