proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 8]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 8 }
set ::log {}
proc s {} { set t [machine_info time]
  set sp {}
  set msb [peek 0xC110]
  for {set i 0} {$i<8} {incr i} { lappend sp "[expr {[peek [expr {0xC100+2*$i}]] + (($msb>>$i)&1)*256}],[peek [expr {0xC101+2*$i}]]" }
  lappend ::log "[format %.2f $t] fz=[peek 0xCC64] ena=[format %02X [peek 0xC115]] $sp p=[peek 0xC7FB],[peek 0xC7FC],[peek 0xC7FD],[peek 0xC7FE],[peek 0xC7FF] sb=[format %02X [peek 0xC3D1]] ss=[format %02X [peek 0xC3D0]]"
  if {$t < 52} { after time 0.04 s } }
after time 38 s
after time 53 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/starlog.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
