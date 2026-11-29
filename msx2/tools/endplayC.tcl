# real path to the ending: hold Y (level 24), start a game, set the level counter so that the exit ends the game, fly up out of the screen.
# env MODE (VARB+0x121, default keep), CNT (VARB+0x115), UPAT (time to hold up)
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
set ::log ""
after time 36 { append ::log "mode=[peek 0xCD21] cnt=[peek 0xCD15] lvl=[peek 0xC303]\n" }
if {[info exists ::env(CNT)]} { after time 37 { poke 0xCD15 $::env(CNT); if {[info exists ::env(MODE)]} { poke 0xCD21 $::env(MODE) } } }
foreach t {38 39 40 41 42 43 44 45 46 47 48} { after time $t { poke 0xCD15 25; poke 0xCD21 4 } }
after time 38 { keymatrixup 2 0x40; keymatrixdown 8 0x20 }
foreach t {40 42 44 46 48 50 52 55 60 70 80 90} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/s_$t.png"] }
after time 60 { append ::log "end mode=[peek 0xCD21] cnt=[peek 0xCD15] lvl=[peek 0xC303]\n"; set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; puts $f $::log; close $f; exit }
