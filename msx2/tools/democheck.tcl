# no input: the attract mode; every 3 s a screenshot and a dump of FBUF (DF00, 2 KB) -> build/dm_<t>.png / dm_<t>.bin
proc dump {name addr n} { set f [open $name wb]; fconfigure $f -translation binary; set s ""; for {set i 0} {$i < $n} {incr i} { append s [binary format c [peek [expr {$addr+$i}]]] }; puts -nonewline $f $s; close $f }
foreach t $::env(DT) {
  after time $t [list screenshot D:/MSX/__work/_spacetaxi/msx2/build/shots/dm_$t.png]
  after time $t [list dump D:/MSX/__work/_spacetaxi/msx2/build/dm_$t.bin 0xDF00 2048]
}
after time [expr {[lindex $::env(DT) end] + 1}] exit
