proc press {row bit dur} { keymatrixdown $row $bit; after time $dur [list keymatrixup $row $bit] }
foreach t {14 22 30 38} { after time $t [list press 8 1 0.4] }
set ::h [dict create]
set ::n 0
proc samp {} {
  set pc [reg PC]
  set p2 [peek 0xC300]
  dict incr ::h [format "%04X/%02X" $pc $p2]
  incr ::n
  if {$::n < 3000} { after time 0.0011 samp }
}
after time 29.5 samp
after time 35 { set f [open "D:/MSX/__work/_spacetaxi/msx2/build/pc.txt" w]; dict for {k v} $::h { puts $f "$k $v" }; close $f }
after time 35.5 { exit }
