# log snd_playing after the ending jump
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 36 { debug set_bp 0x9D7E {} { poke 0xCD15 25; poke 0xCD21 4; reg PC 0x988F; debug remove_bp [lindex [debug list_bp] 0 0] } }
debug set_bp 0x7656 {} { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/musicchk.txt" a]; puts $f "wait_song A=[reg A] t=[machine_info time]"; close $f }
foreach t {58 60 62 64 66 68 70 75} { after time $t "set f \[open D:/MSX/__work/_spacetaxi/msx2/build/musicchk.txt a\]; puts \$f \"t=$t playing=\[peek 0xF2B1\] song=\[peek 0xF2B0\] vol=\[debug read \"PSG regs\" 8\],\[debug read \"PSG regs\" 9\],\[debug read \"PSG regs\" 10\] f0=\[debug read \"PSG regs\" 0\]\"; close \$f" }
after time 76 exit
