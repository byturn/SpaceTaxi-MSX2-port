after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 0x80]
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 40 { keymatrixup 6 2; keymatrixup 5 0x80 }
for {set t 20} {$t < 44} {incr t 2} { after time $t "set f \[open D:/MSX/__work/_spacetaxi/msx2/build/zdbg.txt a\]; puts \$f \"t=$t end=\[peek 0xC36D\] on=\[peek 0xC374\] lvl=\[peek 0xCD15\] mode=\[peek 0xCD21\]\"; close \$f" }
after time 45 exit
