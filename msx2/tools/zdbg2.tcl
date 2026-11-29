after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 5 0x80]
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
debug set_watchpoint write_mem 0xC392 {} { set f [open D:/MSX/__work/_spacetaxi/msx2/build/zdbg2.txt a]; puts $f "t=[machine_info time] PC=[format %04X [reg PC]] val=[peek 0xC392] A=[reg A]"; close $f }
after time 32 exit
