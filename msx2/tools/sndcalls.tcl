# log the engine's sound calls (music_play / music_play_sel / plat_stop_music / voice_speak) with time, song number and snd_playing -> build/peek.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {12 15 18 21 24 27 30 33} { after time $t [list press 8 1 0.4] }
set ::log {}
proc L {what} { lappend ::log "[format %.2f [machine_info time]] $what A=[format %02X [reg A]] song=[peek 0xC201] playing=[peek 0xF2B1]" }
debug set_bp 0x7632 {} { L play_sel }
debug set_bp 0x7635 {} { L play }
debug set_bp 0x7645 {} { L stop }
debug set_bp 0x763D {} { L speak }
after time 50 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/peek.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
