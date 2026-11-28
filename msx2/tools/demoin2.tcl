set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.2f $t] cnt=[peek 0xDA20] joy=[format %02X [peek 0xCC69]] ptr=[format %02X [peek 0xC040]][format %02X [peek 0xC03F]] y=[peek 0xC101] sync=[peek 0xC301]"
  if {$t < 68} { after time 0.05 s } }
after time 64.5 s
after time 69 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demoin2.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
