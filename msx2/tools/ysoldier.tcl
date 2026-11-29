proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 36 { set f [open D:/MSX/__work/_spacetaxi/msx2/build/ysol.txt w]; puts $f "D01C=[format %02X [peek 0xC11C]] D025=[peek 0xC125] D026=[peek 0xC126]"; for {set i 0} {$i < 8} {incr i} { puts $f "slot $i ptr=[format %02X [peek [expr {0xC400 + 0x3F8 + $i}]]] col=[peek [expr {0xC127+$i}]] x=[peek [expr {0xC100+$i*2}]] y=[peek [expr {0xC101+$i*2}]]" }; close $f }
after time 37 exit
