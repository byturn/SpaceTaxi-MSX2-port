# start a game (level A via CTRL+A), set mode/counter, jump to EXIT_DISPATCH; then fire pulses (env PRESS list) and shots (SHOTS)
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
set ::done 0
proc jmp {} {
  if {$::done} return
  if {[peek 0xC303] == 0 && [reg PC] >= 0x8000 && [reg PC] < 0xC000} { set ::done 1; poke 0xCD15 8; poke 0xCD21 1; reg PC 0x$::env(ENTRY); set ::t0 [machine_info time]; return }
  after time 0.002 jmp
}
after time 36 jmp
foreach t $::env(PRESS) { after time $t [list press 8 1 0.4] }
foreach t $::env(SHOTS) { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/e2_$t.png"] }
after time [expr {[lindex $::env(SHOTS) end] + 1}] exit
