# ending jump (song 5 plays at about t=57); log the SCC registers (frequency / volume / enable / wave of channel 1) and the scc variables; optionally record the audio
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown 2 0x40]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup 2 0x40 }
after time 36 { debug set_bp $::env(ML) {} { poke 0xCD15 25; poke 0xCD21 4; reg PC $::env(CT); debug remove_bp [lindex [debug list_bp] 0 0] } }
set ::f [open D:/MSX/__work/_spacetaxi/msx2/build/sccend.txt w]
proc sr {a} { return [debug read "Empty Konami SCC Cartridge SCC SCC" $a] }
proc snap {t} {
  if {[catch { snap2 $t } err]} { puts $::f "t=$t ERROR $err"; flush $::f }
}
proc snap2 {t} {
  set fr0 [expr {[sr 0x80] + 256 * ([sr 0x81] & 15)}]
  set fr1 [expr {[sr 0x82] + 256 * ([sr 0x83] & 15)}]
  puts $::f "t=$t playing=[peek 0xF2B1] act=[peek 0xDC58] scc_ok=[peek 0xDC50] vol=[sr 0x8A],[sr 0x8B],[sr 0x8C] fr=$fr0,$fr1 en=[sr 0x8F] wave1=[sr 0x00],[sr 0x04],[sr 0x08],[sr 0x0C],[sr 0x10]"
  flush $::f
}
for {set t 56} {$t < 64} {set t [expr {$t + 0.5}]} { after time $t [list snap $t] }
if {[info exists ::env(REC)]} { after time 56 { record start -audioonly $::env(REC) }; after time 72 { record stop } }
after time 78 { close $::f; exit }
