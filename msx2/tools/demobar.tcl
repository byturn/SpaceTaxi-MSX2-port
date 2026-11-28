set ::log {}
proc s {} { set t [machine_info time]
  set cols {}
  for {set c 0} {$c<40} {incr c} { set mn -1; set mx -1; for {set r 0} {$r<25} {incr r} { set ch [peek [expr {0xC400+$r*40+$c}]]; if {$ch==0x91 || $ch==0x92 || $ch==0x93} { if {$mn<0} {set mn $r}; set mx $r } }; if {$mn>=0} { lappend cols "$c:$mn-$mx" } }
  lappend ::log "[format %.2f $t] x=[peek 0xC100] y=[peek 0xC101] cdn=[peek 0xDA20] cols=$cols"
  if {$t < 100} { after time 1 s } }
after time 63 s
after time 101 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/demobar.txt" w]; foreach l $::log { puts $f $l }; close $f; exit }
