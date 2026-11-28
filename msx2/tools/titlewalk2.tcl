set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.2f $t] walk=[peek 0xCC63] px=[peek 0xCC76] py=[peek 0xCC86]"
  if {$t < 63} { after time 0.5 s } }
after time 62 s
foreach t {32.5 33 33.5 34 34.6 35.2 36} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/tx_$t.png"] }
after time 64 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/titlewalk2.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
