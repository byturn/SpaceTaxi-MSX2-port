# PC profile while the taxi moves: (bank2, PC) every 0.5 ms from 39 to 42 -> build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 38.5 [list press 8 0x20 0.25]
after time 39.5 [list press 8 0x80 1.2]
set ::log {}
proc s {} { lappend ::log "[peek 0xC300] [format %04X [reg PC]]"; if {[machine_info time] < 42} { after time 0.0005 s } }
after time 39 s
after time 43 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/prof.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
