# press UP on the title at 14 s (hiscore screen), sample PC / interrupt state to build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 14 [list press 8 0x20 1]
set ::log {}
proc s {} { lappend ::log "[format %.1f [machine_info time]] PC=[format %04X [reg PC]] SP=[format %04X [reg SP]]"; after time 0.5 s }
after time 15 s
after time 26 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
