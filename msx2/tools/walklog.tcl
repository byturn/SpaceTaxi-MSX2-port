# title screen idle: log WALK (VARB+0x63), POS_SAVE (VARB+0x5F), VARB+0x60, the walker position every 2 s -> build/walklog.txt
set ::log {}
proc s {} { set t [machine_info time]
  lappend ::log "[format %.0f $t] walk=[peek 0xCC63] v5f=[peek 0xCC5F] v60=[peek 0xCC60] x=[peek 0xCC76] timer=[peek 0xCC5D] lvl=[peek 0xCC15] intro=[peek 0xCE1C] vic15=[format %02X [peek 0xC115]]"
  if {$t < 100} { after time 2 s } }
after time 6 s
after time 101 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/walklog.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
