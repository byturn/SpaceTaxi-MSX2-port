# start level A, then play the song SONG (music_play with A = SONG) and record the audio to REC for DUR seconds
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
after time 37 { record start -audioonly $::env(REC) }
after time [expr {38 + $::env(DUR) + 1}] { record stop; exit }
