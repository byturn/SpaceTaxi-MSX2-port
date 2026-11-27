proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
set ::h {}
proc samp {} {
  lappend ::h [format "%.4f %04X/%02X" [machine_info time] [reg PC] [peek 0xC300]]
  if {[machine_info time] < 53.7} { after time 0.0011 samp }
}
after time 53.0 samp
after time 53.8 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/pc.txt" w]; foreach l $::h { puts $f $l }; close $f; exit }
