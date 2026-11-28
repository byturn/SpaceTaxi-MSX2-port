set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.1f $t] walk=[peek 0xCC63] intro=[peek 0xCD1C] curlvl=[peek 0xC303] mode=[peek 0xCD21] sbm=[format %02X [peek 0xC1D8]] en=[format %02X [peek 0xC115]] ptr=[format %02X [peek 0xC7F8]]"
  if {$t < 95} { after time 0.5 s } }
after time 44 s
foreach t {50 52 54 58 62 70 80 90} { after time $t [list screenshot "D:/MSX/__work/_spacetaxi/msx2/build/shots/wl_$t.png"] }
after time 100 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/walklog2.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
