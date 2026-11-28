# title idle -> demo: log the joystick value the engine uses (VARB+0x69 JOY_STATE $7169), the demo pointer ZP $3F/$40, counter ($4740 -> EMB), taxi y every 0.2 s from 60 s
set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.1f $t] intro=[peek 0xCD1C] joy=[format %02X [peek 0xCC69]] ptr=[format %02X [peek 0xC040]][format %02X [peek 0xC03F]] x=[peek 0xC100] y=[peek 0xC101] fbuf_id=[peek 0xC1C0]"
  if {$t < 72} { after time 0.25 s } }
after time 61 s
after time 73 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demoin.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
