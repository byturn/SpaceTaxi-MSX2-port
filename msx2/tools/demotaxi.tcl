set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.1f $t] intro=[peek 0xCD1C] lvl=[peek 0xC303] x=[peek 0xC100] y=[peek 0xC101] ptr=[format %02X [peek 0xC7F8]] walk=[peek 0xCC63] score=[peek 0xC7A0]"
  if {$t < 100} { after time 1 s } }
after time 50 s
after time 101 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demotaxi.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
