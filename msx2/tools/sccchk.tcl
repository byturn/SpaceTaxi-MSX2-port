# start level A, play song SONG with music_play, log scc_ok / scc_act / volumes and record the audio to REC for DUR seconds
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
set ::ML $::env(MAINLOOP)
set ::MP $::env(MUSICPLAY)
proc playsong {n} {
  foreach b [debug list_bp] { debug remove_bp $b }
  set sp [expr {[reg SP] - 2}]
  poke $sp [expr {$::ML & 255}]
  poke [expr {$sp + 1}] [expr {($::ML >> 8) & 255}]
  reg SP $sp
  reg A $n
  reg PC $::MP
}
after time 38 { debug set_bp $::ML {} [list playsong $::env(SONG)] }
set ::f [open D:/MSX/__work/_spacetaxi/msx2/build/sccchk.txt w]
proc snap {t} { puts $::f "t=$t scc_ok=[peek 0xDC50] slotbits=[peek 0xDC51] act=[peek 0xDC58] cur=[peek 0xDC52],[peek 0xDC53],[peek 0xDC54] vol=[peek 0xDC5F],[peek 0xDC60],[peek 0xDC61] fr=[peek 0xDC59],[peek 0xDC5A],[peek 0xDC5B],[peek 0xDC5C] playing=[peek 0xF2B1]"; flush $::f }
foreach t {20 40 42 44 46 50} { after time $t [list snap $t] }
if {[info exists ::env(REC)]} { after time 37 { record start -audioonly $::env(REC) } }
after time [expr {38 + $::env(DUR) + 1}] { if {[info exists ::env(REC)]} { record stop }; close $::f; exit }
