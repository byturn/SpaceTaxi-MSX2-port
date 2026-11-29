# ending jump (CNT=25 MODE=4), report opll_on / snd_playing over time; optionally record the audio (REC=file) between t=RS and t=RE
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 36 { debug set_bp 0x00009D23 {} { poke 0xCD15 25; poke 0xCD21 4; reg PC 0x00009835; debug remove_bp [lindex [debug list_bp] 0 0] } }
set ::f [open D:/MSX/__work/_spacetaxi/msx2/build/opllchk.txt w]
proc snap {t} { puts $::f "t=$t opll_on=[peek 0xF2B2] playing=[peek 0xF2B1] song=[peek 0xF2B0] slotpac=[peek 0xF2B8] cnt=[peek 0xF2B5]"; flush $::f }
foreach t {5 40 55 58 60 62 65 70 80} { after time $t [list snap $t] }
if {[info exists ::env(REC)]} {
  after time $::env(RS) { record start -audioonly $::env(REC) }
  after time $::env(RE) { record stop }
}
after time 82 { close $::f; exit }
