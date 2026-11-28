set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.0f $t] lvl=[peek 0xCD15] flag=[peek 0xCD1C] walk=[peek 0xCC63] frozen=[peek 0xCC64] x=[peek 0xC100] y=[peek 0xC101] pass=[peek 0xCCCD]"
  if {$t < 700} { after time 2 s } }
set ::shot 0
proc shot {} { incr ::shot; screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/da_[format %03d $::shot].png"; after time 10 shot }
after time 50 s
after time 50 {shot}
after time 701 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demoall.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
