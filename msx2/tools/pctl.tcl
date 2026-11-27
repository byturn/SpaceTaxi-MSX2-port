set ::h {}
proc samp {} {
  lappend ::h [format "%.4f %04X/%02X" [machine_info time] [reg PC] [peek 0xC300]]
  if {[machine_info time] < 31.05} { after time 0.0011 samp }
}
after time 30.65 samp
after time 31.2 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/pc.txt" w]; foreach l $::h { puts $f $l }; close $f; exit }
