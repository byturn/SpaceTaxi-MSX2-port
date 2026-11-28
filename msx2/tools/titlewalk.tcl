set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.2f $t] walk=[peek 0xCC63] px=[peek 0xCC76] py=[peek 0xCC86] tm=[peek 0xCD5D] tx=[peek 0xC100]"
  if {$t < 40} { after time 0.04 s } }
after time 12 s
foreach t {14 18 22 26 30 34} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/tw_$t.png"] }
after time 41 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/titlewalk.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
