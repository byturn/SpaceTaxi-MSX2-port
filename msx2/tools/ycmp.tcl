proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc dump {name addr n} { set f [open $name wb]; fconfigure $f -translation binary; set s ""; for {set i 0} {$i < $n} {incr i} { append s [binary format c [peek [expr {$addr+$i}]]] }; puts -nonewline $f $s; close $f }
foreach t {34 35 36 37 38 39 40 41} {
  after time $t [list dump D:/MSX/__work/_spacetaxi/msx2/build/yc_chr_$t.bin 0xD200 2048]
  after time $t [list dump D:/MSX/__work/_spacetaxi/msx2/build/yc_scr_$t.bin 0xC400 1024]
}
after time 42 exit
