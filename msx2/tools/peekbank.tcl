proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 3 32]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 3 32 }
after time 44 {
 set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peekbank.txt" w]
 set b ""; for {set i 0x8238} {$i<0x8250} {incr i} { append b [format %02X [peek $i]] }
 puts $f "bank2var=[peek 0xC300] mem8238=$b pc=[format %04X [reg PC]] sp=[format %04X [reg SP]]"
 close $f; exit }
