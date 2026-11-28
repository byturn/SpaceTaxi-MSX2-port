proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 18 22 26} { after time $t [list press 8 1 0.4] }
set ::done 0
proc jmp {} {
  if {$::done} return
  if {[peek 0xC300] == 1 && [reg PC] >= 0x8000 && [reg PC] < 0xC000} { set ::done 1; reg PC 0x98EA; return }
  after time 0.002 jmp
}
after time 36 jmp
foreach t {80 100 130 160} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/e_$t.png"] }
after time 161 exit
