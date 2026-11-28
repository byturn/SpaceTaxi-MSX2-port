set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.2f $t] seed=[format %02X [peek 0xCC71]] [format %02X [peek 0xCC72]] cdn=[peek 0xDA20] intro=[peek [expr {0xCC00+0x11C}]]"
  if {$t < 64.5} { after time 0.03 s } }
after time 64.6 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demoseed.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
after time 62.9 s
