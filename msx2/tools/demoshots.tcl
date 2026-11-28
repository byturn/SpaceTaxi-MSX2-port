foreach t {65.6 65.8 66.0 66.1 66.2 66.3} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/ds_$t.png"] }
set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.2f $t] sb=[format %02X [peek 0xC3D1]] x=[peek 0xC100] msb=[format %02X [peek 0xC110]] y=[peek 0xC101] frozen=[peek 0xCC64] ptr=[format %02X [peek 0xC7F8]]"
  if {$t < 67.2} { after time 0.03 s } }
after time 65.9 s
after time 67 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demoshots.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
