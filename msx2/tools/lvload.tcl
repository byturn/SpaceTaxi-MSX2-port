# CTRL+level; the first time the level loader writes the last byte of LVP (CE00 + 3E7 = D1E7 ... the stream is 1000 bytes: CE00..D1E7) dump LVP and FBUF right there -> build/lvl_<LV>.bin
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
proc dump {name addr n} { set f [open $name wb]; fconfigure $f -translation binary; set s ""; for {set i 0} {$i < $n} {incr i} { append s [binary format c [peek [expr {$addr+$i}]]] }; puts -nonewline $f $s; close $f }
set ::done 0
after time 26 {
  debug set_watchpoint write_mem 0xD1E7 {} {
    if {!$::done && [machine_info time] > 26} { set ::done 1; dump D:/MSX/__work/_spacetaxi/msx2/build/lvl_$::env(LV).bin 0xCE00 1000 }
  }
}
after time 36 exit
