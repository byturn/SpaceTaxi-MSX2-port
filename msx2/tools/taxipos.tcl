# level LV (cheat): taxi (VIC slot 0) position + sprite pointer every 0.5 s 33..46 s -> build/taxipos_<LV>.txt
proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
after time 1 [list keymatrixdown 6 2]
after time 1 [list keymatrixdown $::env(ROW) $::env(MASK)]
foreach t {12 15 18 21 24 27} { after time $t [list press 8 1 0.4] }
after time 31 { keymatrixup 6 2; keymatrixup $::env(ROW) $::env(MASK) }
set ::log {}
proc s {} { set t [machine_info time]; lappend ::log "[format %.1f $t] x=[peek 0xC100] y=[peek 0xC101] msb=[format %02X [peek 0xC110]] ptr=[format %02X [peek 0xC7F8]] sb=[format %02X [peek 0xC1D8]] en=[format %02X [peek 0xC115]]"; if {$t < 46} { after time 0.5 s } }
after time 33 s
after time 47 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/taxipos_$::env(LV).txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
