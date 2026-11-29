# start level A, then play the songs 0..7 one after the other (hijacking MAIN_LOOP once per song: music_play with A = song) and record the audio -> REC (env)
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
set ::ML $::env(MAINLOOP)
set ::MP $::env(MUSICPLAY)
proc hijack {n} {
  set id [debug set_bp $::ML {} [list playsong $n]]
}
proc playsong {n} {
  foreach b [debug list_bp] { debug remove_bp $b }
  set sp [expr {[reg SP] - 2}]
  poke $sp [expr {$::ML & 255}]
  poke [expr {$sp + 1}] [expr {($::ML >> 8) & 255}]
  reg SP $sp
  reg A $n
  reg PC $::MP
}
set durs {1.8 1.8 1.64 1.64 2.44 14.64 16.72 16.84}
set t 38.0
set f [open D:/MSX/__work/_spacetaxi/msx2/build/songtimes.txt w]
for {set n 0} {$n < 8} {incr n} {
  after time $t [list hijack $n]
  puts $f "$n $t [lindex $durs $n]"
  set t [expr {$t + [lindex $durs $n] + 1.5}]
}
close $f
after time 37 { record start -audioonly $::env(REC) }
after time [expr {$t + 1}] { record stop; exit }
