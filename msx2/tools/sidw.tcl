# log writes to SID voice 3 freq lo (C14E) with machine time and PC
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
set ::log {}
debug set_watchpoint write_mem 0xC14E {} { lappend ::log "[format %.3f [machine_info time]] <- PC=[format %04X [reg PC]] bank2=[peek 0xC0E0]" }
after time 60 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
